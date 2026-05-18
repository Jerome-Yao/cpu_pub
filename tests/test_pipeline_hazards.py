import cocotb
from cocotb.triggers import Timer

from cpu_riscv_top_utils import (
    DMEMModel,
    IMEMModel,
    encode_addi,
    encode_beq,
    encode_bgeu,
    encode_bltu,
    encode_jal,
    encode_lui,
    encode_lw,
    encode_sw,
    read_reg,
    reset_dut,
    run_program,
)


NOP = 0x00000013


def load_program(imem: IMEMModel, program: list[tuple[int, int]]):
    for address, instruction in program:
        imem.load_instruction(address, instruction)


async def reset_pipeline_core(dut):
    dut.debug_halt.value = 0
    dut.debug_step.value = 0
    await reset_dut(dut)


@cocotb.test()
async def test_pipeline_exmem_forwarding(dut):
    """Dependent ALU op should consume EX/MEM forwarded result without NOPs."""
    await reset_pipeline_core(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_addi(1, 0, 5)),   # x1 = 5
        (0x04, encode_addi(2, 1, 3)),   # x2 = x1 + 3 = 8 (needs EX/MEM fwd)
        (0x08, encode_addi(3, 2, 4)),   # x3 = x2 + 4 = 12 (needs EX/MEM fwd)
        (0x0C, NOP),
        (0x10, NOP),
        (0x14, NOP),
    ]
    load_program(imem, program)

    await run_program(dut, imem, dmem, 20)

    assert await read_reg(dut, 1) == 5
    assert await read_reg(dut, 2) == 8
    assert await read_reg(dut, 3) == 12


@cocotb.test()
async def test_pipeline_load_use_stall(dut):
    """Immediate load consumer should complete correctly via one-cycle hazard stall."""
    await reset_pipeline_core(dut)

    imem = IMEMModel()
    dmem = DMEMModel()
    dmem.write(0x1000, 9)

    program = [
        (0x00, encode_lui(1, 0x00001)),  # x1 = 0x1000
        (0x04, NOP),
        (0x08, NOP),
        (0x0C, encode_lw(2, 1, 0)),      # x2 = 9
        (0x10, encode_addi(3, 2, 1)),    # x3 = 10, requires load-use stall
        (0x14, encode_addi(4, 3, 2)),    # x4 = 12, uses forwarded x3
        (0x18, NOP),
        (0x1C, NOP),
        (0x20, NOP),
    ]
    load_program(imem, program)

    await run_program(dut, imem, dmem, 24)

    assert await read_reg(dut, 2) == 9
    assert await read_reg(dut, 3) == 10
    assert await read_reg(dut, 4) == 12


@cocotb.test()
async def test_pipeline_load_to_store_data_forwarding(dut):
    """Store data should forward in MEM without a load-use stall when address is independent."""
    await reset_pipeline_core(dut)

    imem = IMEMModel()
    dmem = DMEMModel()
    dmem.write(0x1000, 0x55AA1234)

    program = [
        (0x00, encode_lui(1, 0x00001)),  # x1 = 0x1000
        (0x04, NOP),
        (0x08, NOP),
        (0x0C, encode_lw(2, 1, 0)),      # x2 = MEM[0x1000]
        (0x10, encode_sw(1, 2, 4)),      # MEM[0x1004] = x2, data forwarded in MEM
        (0x14, NOP),
        (0x18, NOP),
        (0x1C, NOP),
    ]
    load_program(imem, program)

    await run_program(dut, imem, dmem, 24)

    assert dmem.read(0x1004) == 0x55AA1234


@cocotb.test()
async def test_pipeline_branch_flush(dut):
    """Taken branch should flush younger instructions in IF/ID and ID/EX."""
    await reset_pipeline_core(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_addi(1, 0, 5)),
        (0x04, encode_addi(2, 0, 5)),
        (0x08, encode_beq(1, 2, 8)),      # jump to 0x10
        (0x0C, encode_addi(3, 0, 99)),    # must be flushed
        (0x10, encode_addi(3, 0, 42)),
        (0x14, encode_jal(4, 8)),         # x4 = 0x18, jump to 0x1C
        (0x18, encode_addi(5, 0, 77)),    # must be flushed
        (0x1C, encode_addi(5, 0, 13)),
        (0x20, NOP),
        (0x24, NOP),
        (0x28, NOP),
    ]
    load_program(imem, program)

    await run_program(dut, imem, dmem, 24)

    assert await read_reg(dut, 3) == 42
    assert await read_reg(dut, 4) == 0x18
    assert await read_reg(dut, 5) == 13


@cocotb.test()
async def test_pipeline_unsigned_branch_paths(dut):
    """BLTU and BGEU should follow unsigned comparison semantics in pipeline mode."""
    await reset_pipeline_core(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_addi(1, 0, -1)),      # x1 = 0xFFFF_FFFF
        (0x04, encode_addi(2, 0, 1)),       # x2 = 1
        (0x08, encode_bltu(2, 1, 8)),       # 1 < 0xFFFF_FFFF, taken to 0x10
        (0x0C, encode_addi(3, 0, 99)),      # flushed
        (0x10, encode_addi(3, 0, 42)),
        (0x14, encode_bgeu(1, 2, 8)),       # 0xFFFF_FFFF >= 1, taken to 0x1C
        (0x18, encode_addi(4, 0, 77)),      # flushed
        (0x1C, encode_addi(4, 0, 13)),
        (0x20, NOP),
        (0x24, NOP),
        (0x28, NOP),
    ]
    load_program(imem, program)

    await run_program(dut, imem, dmem, 24)

    assert await read_reg(dut, 3) == 42
    assert await read_reg(dut, 4) == 13


@cocotb.test()
async def test_pipeline_memory_wait_state_hold(dut):
    """Pipeline should hold on LSU wait-state and complete once memory becomes ready."""
    await reset_pipeline_core(dut)

    imem = IMEMModel()
    dmem = DMEMModel()
    dmem.write(0x1000, 9)

    program = [
        (0x00, encode_lui(1, 0x00001)),
        (0x04, NOP),
        (0x08, NOP),
        (0x0C, encode_lw(2, 1, 0)),
        (0x10, encode_addi(3, 2, 1)),
        (0x14, NOP),
        (0x18, NOP),
        (0x1C, NOP),
    ]
    load_program(imem, program)

    for cycle_idx in range(28):
        try:
            dut.imem_rdata.value = imem.read(int(dut.imem_addr.value))
        except ValueError:
            dut.imem_rdata.value = NOP

        dut.dmem_ready.value = 1 if cycle_idx >= 6 else 0
        await Timer(1, unit="ns")
        try:
            if int(dut.dmem_valid.value):
                addr_val = int(dut.dmem_addr.value)
                if int(dut.dmem_we.value):
                    dmem.write(addr_val, int(dut.dmem_wdata.value))
                else:
                    dut.dmem_rdata.value = dmem.read(addr_val)
            else:
                dut.dmem_rdata.value = 0
        except ValueError:
            dut.dmem_rdata.value = 0

        dut.clk.value = 0
        await Timer(1, unit="ns")
        dut.clk.value = 1
        await Timer(1, unit="ns")
        dut.clk.value = 0
        await Timer(1, unit="ns")

    assert await read_reg(dut, 2) == 9
    assert await read_reg(dut, 3) == 10

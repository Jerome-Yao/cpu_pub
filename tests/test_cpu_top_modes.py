import cocotb
from cocotb.triggers import Timer

from cpu_riscv_top_utils import (
    DMEMModel,
    IMEMModel,
    encode_addi,
    encode_bgeu,
    encode_bltu,
    encode_lb,
    encode_lbu,
    encode_lh,
    encode_lhu,
    encode_sb,
    encode_sh,
    encode_lui,
    encode_lw,
    read_reg,
    reset_dut,
    run_program,
)


NOP = 0x00000013
CUSTOM0_OPCODE = 0x0B
FIB_OP = 0b0001
POP8_OP = 0b0010


def load_program(imem: IMEMModel, program: list[tuple[int, int]]):
    for address, instruction in program:
        imem.load_instruction(address, instruction)


def encode_acc(instr_rd: int, instr_rs1: int, instr_rs2: int, acc_op: int) -> int:
    return (
        ((acc_op & 0xF) << 28)
        | ((instr_rs2 & 0x1F) << 20)
        | ((instr_rs1 & 0x1F) << 15)
        | ((instr_rd & 0x1F) << 7)
        | CUSTOM0_OPCODE
    )


@cocotb.test()
async def test_top_mode_single_cycle(dut):
    """Mode 0 should run through single_cycle_core path."""
    dut.mode.value = 0
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_addi(1, 0, 5)),
        (0x04, encode_addi(2, 1, 3)),
        (0x08, NOP),
    ]
    load_program(imem, program)

    await run_program(dut, imem, dmem, 6)

    assert await read_reg(dut, 1) == 5
    assert await read_reg(dut, 2) == 8
    assert int(dut.dbg_mode.value) == 0


@cocotb.test()
async def test_top_mode_pipeline(dut):
    """Mode 1 should run through pipeline_core path and preserve memory behavior."""
    dut.mode.value = 1
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()
    dmem.write(0x1000, 9)

    program = [
        (0x00, encode_lui(1, 0x00001)),
        (0x04, NOP),
        (0x08, NOP),
        (0x0C, encode_lw(2, 1, 0)),
        (0x10, encode_addi(3, 2, 1)),
        (0x14, encode_addi(4, 3, 2)),
        (0x18, NOP),
        (0x1C, NOP),
        (0x20, NOP),
    ]
    load_program(imem, program)

    await run_program(dut, imem, dmem, 24)

    assert await read_reg(dut, 2) == 9
    assert await read_reg(dut, 3) == 10
    assert await read_reg(dut, 4) == 12
    assert int(dut.dbg_mode.value) == 0


@cocotb.test()
async def test_top_mode_pipeline_wait_state(dut):
    """Mode 1 should hold on LSU wait-state and retire once memory becomes ready."""
    dut.mode.value = 1
    await reset_dut(dut)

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


@cocotb.test()
async def test_top_mode_subword_load_equivalence(dut):
    """Mode 0 and mode 1 should agree on LB/LH/LBU/LHU behavior."""
    for mode in (0, 1):
        dut.mode.value = mode
        await reset_dut(dut)

        imem = IMEMModel()
        dmem = DMEMModel()
        dmem.write(0x1000, 0x80FF1234)

        program = [
            (0x00, encode_lui(1, 0x00001)),
            (0x04, encode_lb(2, 1, 0)),
            (0x08, encode_lh(3, 1, 0)),
            (0x0C, encode_lbu(4, 1, 2)),
            (0x10, encode_lhu(5, 1, 2)),
            (0x14, encode_lb(6, 1, 3)),
            (0x18, NOP),
            (0x1C, NOP),
            (0x20, NOP),
        ]
        load_program(imem, program)

        await run_program(dut, imem, dmem, 24)

        assert await read_reg(dut, 2) == 0x34, f"mode {mode} lb mismatch"
        assert await read_reg(dut, 3) == 0x1234, f"mode {mode} lh mismatch"
        assert await read_reg(dut, 4) == 0xFF, f"mode {mode} lbu mismatch"
        assert await read_reg(dut, 5) == 0x80FF, f"mode {mode} lhu mismatch"
        assert await read_reg(dut, 6) == 0xFFFFFF80, f"mode {mode} signed lb mismatch"


@cocotb.test()
async def test_top_mode_subword_store_equivalence(dut):
    """Mode 0 and mode 1 should agree on SB/SH memory updates."""
    for mode in (0, 1):
        dut.mode.value = mode
        await reset_dut(dut)

        imem = IMEMModel()
        dmem = DMEMModel()
        dmem.write(0x1000, 0x11223344)

        program = [
            (0x00, encode_lui(1, 0x00001)),
            (0x04, encode_addi(2, 0, -86 & 0xFFF)),
            (0x08, encode_addi(3, 0, 0x555)),
            (0x0C, encode_sb(1, 2, 1)),
            (0x10, encode_sh(1, 3, 2)),
            (0x14, encode_lbu(4, 1, 1)),
            (0x18, encode_lhu(5, 1, 2)),
            (0x1C, NOP),
            (0x20, NOP),
            (0x24, NOP),
        ]
        load_program(imem, program)

        await run_program(dut, imem, dmem, 28)

        assert dmem.read(0x1000) == 0x0555AA44, f"mode {mode} memory mismatch"
        assert await read_reg(dut, 4) == 0xAA, f"mode {mode} store->lbu mismatch"
        assert await read_reg(dut, 5) == 0x0555, f"mode {mode} store->lhu mismatch"


@cocotb.test()
async def test_top_mode_unsigned_branch_equivalence(dut):
    """Mode 0 and mode 1 should agree on BLTU/BGEU behavior."""
    for mode in (0, 1):
        dut.mode.value = mode
        await reset_dut(dut)

        imem = IMEMModel()
        dmem = DMEMModel()

        program = [
            (0x00, encode_addi(1, 0, -1)),
            (0x04, encode_addi(2, 0, 1)),
            (0x08, encode_bltu(2, 1, 8)),
            (0x0C, encode_addi(3, 0, 99)),
            (0x10, encode_addi(3, 0, 42)),
            (0x14, encode_bgeu(1, 2, 8)),
            (0x18, encode_addi(4, 0, 77)),
            (0x1C, encode_addi(4, 0, 13)),
            (0x20, NOP),
            (0x24, NOP),
            (0x28, NOP),
        ]
        load_program(imem, program)

        await run_program(dut, imem, dmem, 24)

        assert await read_reg(dut, 3) == 42, f"mode {mode} BLTU result mismatch"
        assert await read_reg(dut, 4) == 13, f"mode {mode} BGEU result mismatch"


@cocotb.test()
async def test_top_mode_pipeline_accelerator_writeback(dut):
    """Mode 1 should execute accelerator instructions and forward the writeback result."""
    dut.mode.value = 1
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_addi(1, 0, 0xA7)),
        (0x04, encode_acc(2, 1, 0, POP8_OP)),
        (0x08, encode_addi(3, 2, 1)),
        (0x0C, NOP),
        (0x10, NOP),
        (0x14, NOP),
    ]
    load_program(imem, program)

    await run_program(dut, imem, dmem, 20)

    assert await read_reg(dut, 2) == 5
    assert await read_reg(dut, 3) == 6


@cocotb.test()
async def test_top_mode_pipeline_fib_writeback(dut):
    """Mode 1 should stall for multicycle fib and then write back the result."""
    dut.mode.value = 1
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_addi(1, 0, 10)),
        (0x04, encode_acc(2, 1, 0, FIB_OP)),
        (0x08, encode_addi(3, 2, 1)),
        (0x0C, NOP),
        (0x10, NOP),
        (0x14, NOP),
    ]
    load_program(imem, program)

    await run_program(dut, imem, dmem, 40)

    assert await read_reg(dut, 2) == 55
    assert await read_reg(dut, 3) == 56

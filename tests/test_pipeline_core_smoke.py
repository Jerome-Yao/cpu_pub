import cocotb

from cpu_riscv_top_utils import (
    DMEMModel,
    IMEMModel,
    encode_add,
    encode_addi,
    encode_beq,
    encode_jal,
    encode_lui,
    encode_lw,
    read_reg,
    reset_dut,
    run_program,
)


NOP = 0x00000013


def load_program(imem: IMEMModel, program: list[tuple[int, int]]):
    for address, instruction in program:
        imem.load_instruction(address, instruction)


def encode_sw_word(instr_rs1: int, instr_rs2: int, imm: int) -> int:
    return ((imm & 0xFE0) << 25) | ((instr_rs2 & 0x1F) << 20) | \
           ((instr_rs1 & 0x1F) << 15) | (2 << 12) | ((imm & 0x1F) << 7) | 0x23


async def reset_pipeline_core(dut):
    dut.debug_halt.value = 0
    dut.debug_step.value = 0
    await reset_dut(dut)


@cocotb.test()
async def test_pipeline_core_arith_mem_smoke(dut):
    """Pipeline smoke test with explicit NOP spacing and no hazard assumptions."""
    await reset_pipeline_core(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_lui(1, 0x00001)),      # x1 = 0x1000
        (0x04, encode_addi(2, 0, 7)),        # x2 = 7
        (0x08, NOP),
        (0x0C, NOP),
        (0x10, NOP),
        (0x14, encode_addi(3, 2, 5)),        # x3 = 12
        (0x18, NOP),
        (0x1C, NOP),
        (0x20, NOP),
        (0x24, encode_sw_word(1, 3, 0)),     # mem[0x1000] = 12
        (0x28, encode_lw(4, 1, 0)),          # x4 = 12
        (0x2C, NOP),
        (0x30, NOP),
        (0x34, NOP),
        (0x38, encode_addi(5, 4, 1)),        # x5 = 13
        (0x3C, NOP),
    ]
    load_program(imem, program)

    await run_program(dut, imem, dmem, 32)

    x1 = await read_reg(dut, 1)
    x2 = await read_reg(dut, 2)
    x3 = await read_reg(dut, 3)
    x4 = await read_reg(dut, 4)
    x5 = await read_reg(dut, 5)

    assert x1 == 0x00001000, f"x1 expected 0x1000, got 0x{x1:08X}"
    assert x2 == 7, f"x2 expected 7, got {x2}"
    assert x3 == 12, f"x3 expected 12, got {x3}"
    assert dmem.read(0x1000) == 12, f"mem[0x1000] expected 12, got 0x{dmem.read(0x1000):08X}"
    assert x4 == 12, f"x4 expected load result 12, got 0x{x4:08X}"
    assert x5 == 13, f"x5 expected 13, got 0x{x5:08X}"


@cocotb.test()
async def test_pipeline_core_redirect_smoke(dut):
    """Pipeline redirect smoke test for branch flush and JAL link/target behavior."""
    await reset_pipeline_core(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_addi(1, 0, 5)),        # x1 = 5
        (0x04, encode_addi(2, 0, 5)),        # x2 = 5
        (0x08, NOP),
        (0x0C, NOP),
        (0x10, NOP),
        (0x14, encode_beq(1, 2, 8)),         # branch to 0x1C
        (0x18, encode_addi(3, 0, 99)),       # skipped
        (0x1C, encode_addi(3, 0, 42)),       # taken path
        (0x20, encode_jal(4, 8)),            # x4 = 0x24, jump to 0x28
        (0x24, encode_addi(5, 0, 77)),       # skipped
        (0x28, encode_addi(5, 0, 13)),       # target
        (0x2C, NOP),
        (0x30, NOP),
        (0x34, NOP),
    ]
    load_program(imem, program)

    await run_program(dut, imem, dmem, 30)

    x3 = await read_reg(dut, 3)
    x4 = await read_reg(dut, 4)
    x5 = await read_reg(dut, 5)

    assert x3 == 42
    assert x4 == 0x24
    assert x5 == 13

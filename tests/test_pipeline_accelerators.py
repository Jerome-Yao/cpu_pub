import cocotb

from cpu_riscv_top_utils import (
    DMEMModel,
    IMEMModel,
    encode_addi,
    encode_lui,
    read_reg,
    reset_dut,
    run_program,
)


NOP = 0x00000013
CUSTOM0_OPCODE = 0x0B
FIB_OP = 0b0001
POP8_OP = 0b0010
FP16_CLASSIFY_OP = 0b0011
FP16_Q34_OP = 0b0100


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


async def reset_pipeline_core(dut):
    dut.debug_halt.value = 0
    dut.debug_step.value = 0
    await reset_dut(dut)


@cocotb.test()
async def test_pipeline_popcount8_writeback_and_consume(dut):
    """Pipeline accelerator path should write back popcount8 and feed the next dependent op."""
    await reset_pipeline_core(dut)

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
async def test_pipeline_fp16_classify_writeback_and_consume(dut):
    """Pipeline accelerator path should classify FP16 input and feed the next dependent op."""
    await reset_pipeline_core(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_lui(1, 0x8)),
        (0x04, encode_addi(1, 1, -1024)),
        (0x08, encode_acc(2, 1, 0, FP16_CLASSIFY_OP)),
        (0x0C, encode_addi(3, 2, 1)),
        (0x10, NOP),
        (0x14, NOP),
        (0x18, NOP),
    ]
    load_program(imem, program)

    await run_program(dut, imem, dmem, 24)

    assert await read_reg(dut, 2) == 1
    assert await read_reg(dut, 3) == 2


@cocotb.test()
async def test_pipeline_fp16_q34_writeback_and_consume(dut):
    """Pipeline accelerator path should quantize FP16 input and feed the next dependent op."""
    await reset_pipeline_core(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_lui(1, 0x4)),
        (0x04, encode_addi(1, 1, 0x200)),
        (0x08, encode_acc(2, 1, 0, FP16_Q34_OP)),
        (0x0C, encode_addi(3, 2, -8)),
        (0x10, NOP),
        (0x14, NOP),
        (0x18, NOP),
    ]
    load_program(imem, program)

    await run_program(dut, imem, dmem, 24)

    assert await read_reg(dut, 2) == 0x30
    assert await read_reg(dut, 3) == 0x28


@cocotb.test()
async def test_pipeline_fib_writeback_and_consume(dut):
    """Pipeline accelerator path should stall in EX until fib completes, then write back and feed a dependent op."""
    await reset_pipeline_core(dut)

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

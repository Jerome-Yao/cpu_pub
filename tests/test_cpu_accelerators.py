import cocotb

from cpu_riscv_top_utils import (
    DMEMModel,
    IMEMModel,
    clock_tick,
    encode_addi,
    encode_lui,
    read_reg,
    reset_dut,
    run_program,
)


CUSTOM0_OPCODE = 0x0B
FIB_OP = 0b0001
POP8_OP = 0b0010
FP16_CLASSIFY_OP = 0b0011
FP16_Q34_OP = 0b0100


def encode_acc(instr_rd: int, instr_rs1: int, instr_rs2: int, acc_op: int) -> int:
    return (
        ((acc_op & 0xF) << 28)
        | ((instr_rs2 & 0x1F) << 20)
        | ((instr_rs1 & 0x1F) << 15)
        | ((instr_rd & 0x1F) << 7)
        | CUSTOM0_OPCODE
    )


@cocotb.test()
async def test_cpu_fib_writeback(dut):
    imem = IMEMModel()
    dmem = DMEMModel()

    imem.load_instruction(0x0000, encode_addi(1, 0, 10))
    imem.load_instruction(0x0004, encode_acc(2, 1, 0, FIB_OP))
    imem.load_instruction(0x0008, encode_addi(3, 2, 1))
    imem.load_instruction(0x000C, encode_addi(0, 0, 0))

    await reset_dut(dut)
    await run_program(dut, imem, dmem, num_cycles=20)

    result_x2 = await read_reg(dut, 2)
    result_x3 = await read_reg(dut, 3)
    assert result_x2 == 55, f"expected x2=55 after fib(10), got {result_x2}"
    assert result_x3 == 56, f"expected x3=56 after addi from fib result, got {result_x3}"


@cocotb.test()
async def test_cpu_popcount8_writeback(dut):
    imem = IMEMModel()
    dmem = DMEMModel()

    imem.load_instruction(0x0000, encode_addi(1, 0, 0xA7))
    imem.load_instruction(0x0004, encode_acc(2, 1, 0, POP8_OP))
    imem.load_instruction(0x0008, encode_addi(3, 2, 1))
    imem.load_instruction(0x000C, encode_addi(0, 0, 0))

    await reset_dut(dut)
    await run_program(dut, imem, dmem, num_cycles=5)

    result_x2 = await read_reg(dut, 2)
    result_x3 = await read_reg(dut, 3)
    assert result_x2 == 5, f"expected x2=5 after popcount8(0xA7), got {result_x2}"
    assert result_x3 == 6, f"expected x3=6 after addi x3, x2, 1, got {result_x3}"


@cocotb.test()
async def test_cpu_popcount8_uses_low_byte_only(dut):
    imem = IMEMModel()
    dmem = DMEMModel()

    imem.load_instruction(0x0000, encode_addi(1, 0, -1))
    imem.load_instruction(0x0004, encode_acc(2, 1, 0, POP8_OP))
    imem.load_instruction(0x0008, encode_addi(0, 0, 0))

    await reset_dut(dut)
    await run_program(dut, imem, dmem, num_cycles=4)
    await clock_tick(dut)

    result_x2 = await read_reg(dut, 2)
    assert result_x2 == 8, f"expected x2=8 for low-byte popcount of 0xFF, got {result_x2}"


@cocotb.test()
async def test_cpu_fp16_classify_writeback(dut):
    imem = IMEMModel()
    dmem = DMEMModel()

    imem.load_instruction(0x0000, encode_lui(1, 0x8))
    imem.load_instruction(0x0004, encode_addi(1, 1, -1024))
    imem.load_instruction(0x0008, encode_acc(2, 1, 0, FP16_CLASSIFY_OP))
    imem.load_instruction(0x000C, encode_addi(3, 2, 1))

    await reset_dut(dut)
    await run_program(dut, imem, dmem, num_cycles=6)

    result_x2 = await read_reg(dut, 2)
    result_x3 = await read_reg(dut, 3)
    assert result_x2 == 1, f"expected x2=1 for +inf classify, got {result_x2}"
    assert result_x3 == 2, f"expected x3=2 after addi from classify result, got {result_x3}"


@cocotb.test()
async def test_cpu_fp16_q34_writeback(dut):
    imem = IMEMModel()
    dmem = DMEMModel()

    imem.load_instruction(0x0000, encode_lui(1, 0x4))
    imem.load_instruction(0x0004, encode_addi(1, 1, 0x200))
    imem.load_instruction(0x0008, encode_acc(2, 1, 0, FP16_Q34_OP))
    imem.load_instruction(0x000C, encode_addi(3, 2, -8))

    await reset_dut(dut)
    await run_program(dut, imem, dmem, num_cycles=6)

    result_x2 = await read_reg(dut, 2)
    result_x3 = await read_reg(dut, 3)
    assert result_x2 == 0x30, f"expected x2=0x30 for q34(3.0), got 0x{result_x2:02X}"
    assert result_x3 == 0x28, f"expected x3=0x28 after addi from q34 result, got 0x{result_x3:02X}"

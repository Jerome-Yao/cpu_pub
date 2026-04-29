import cocotb
from cocotb.triggers import Timer

from cpu_riscv_top_utils import (
    DMEMModel,
    IMEMModel,
    encode_addi,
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


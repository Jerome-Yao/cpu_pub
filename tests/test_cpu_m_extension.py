import cocotb
from cocotb.triggers import Timer

from cpu_riscv_top_utils import (
    DMEMModel,
    IMEMModel,
    encode_addi,
    encode_beq,
    encode_div,
    encode_divu,
    encode_jal,
    encode_lui,
    encode_mul,
    encode_mulh,
    encode_mulhsu,
    encode_mulhu,
    encode_rem,
    encode_remu,
    encode_sw,
    read_reg,
    run_program,
)


NOP = 0x00000013


async def reset_with_mode(dut, mode: int, cycles: int = 5):
    dut.mode.value = mode
    dut.dbg_pause_req.value = 0
    dut.dbg_step_req.value = 0
    dut.dbg_continue_req.value = 0
    dut.dbg_snapshot_req.value = 0
    dut.rst_n.value = 0
    for _ in range(cycles):
        dut.clk.value = 0
        await Timer(1, unit="ns")
        dut.clk.value = 1
        await Timer(1, unit="ns")
    dut.mode.value = mode
    dut.rst_n.value = 1
    dut.clk.value = 0
    await Timer(1, unit="ns")


def load_program(imem: IMEMModel, program: list[tuple[int, int]]):
    for address, instruction in program:
        imem.load_instruction(address, instruction)


def append_li(program: list[tuple[int, int]], addr: int, rd: int, value: int) -> int:
    value &= 0xFFFFFFFF
    low = value & 0xFFF
    upper = ((value + 0x800) >> 12) & 0xFFFFF
    signed_low = low if low < 0x800 else low - 0x1000

    if upper != 0:
        program.append((addr, encode_lui(rd, upper)))
        addr += 4
        if signed_low != 0:
            program.append((addr, encode_addi(rd, rd, signed_low)))
            addr += 4
    else:
        program.append((addr, encode_addi(rd, 0, signed_low)))
        addr += 4
    return addr


def build_m_extension_program() -> list[tuple[int, int]]:
    program = []
    addr = 0

    addr = append_li(program, addr, 1, -7)
    addr = append_li(program, addr, 2, 3)
    program.append((addr, encode_mul(3, 1, 2)))
    addr += 4

    program.append((addr, encode_beq(3, 0, 12)))
    addr += 4
    program.append((addr, encode_addi(24, 0, 5)))
    addr += 4
    program.append((addr, encode_jal(0, 8)))
    addr += 4
    program.append((addr, encode_addi(24, 0, 99)))
    addr += 4

    program.append((addr, encode_addi(22, 3, 1)))
    addr += 4
    program.append((addr, encode_div(4, 1, 2)))
    addr += 4
    program.append((addr, encode_rem(5, 1, 2)))
    addr += 4

    addr = append_li(program, addr, 6, 0)
    program.append((addr, encode_div(7, 1, 6)))
    addr += 4
    program.append((addr, encode_rem(8, 1, 6)))
    addr += 4

    addr = append_li(program, addr, 9, 0x80000000)
    addr = append_li(program, addr, 10, -1)
    program.append((addr, encode_div(11, 9, 10)))
    addr += 4
    program.append((addr, encode_rem(12, 9, 10)))
    addr += 4

    addr = append_li(program, addr, 13, -2)
    program.append((addr, encode_mulh(17, 13, 9)))
    addr += 4
    program.append((addr, encode_mulhsu(18, 13, 9)))
    addr += 4

    addr = append_li(program, addr, 15, -1)
    program.append((addr, encode_mulhu(16, 15, 15)))
    addr += 4

    addr = append_li(program, addr, 19, 0xFFFFFFFE)
    addr = append_li(program, addr, 20, 2)
    program.append((addr, encode_divu(21, 19, 20)))
    addr += 4
    program.append((addr, encode_remu(25, 19, 20)))
    addr += 4

    addr = append_li(program, addr, 23, 0x1000)
    program.append((addr, encode_sw(23, 3, 0)))
    addr += 4

    for _ in range(6):
        program.append((addr, NOP))
        addr += 4

    return program


@cocotb.test()
async def test_rv32m_cross_mode_results(dut):
    """The same RV32M program should produce identical results in both core modes."""
    expected_regs = {
        3: 0xFFFFFFEB,
        4: 0xFFFFFFFE,
        5: 0xFFFFFFFF,
        7: 0xFFFFFFFF,
        8: 0xFFFFFFF9,
        11: 0x80000000,
        12: 0x00000000,
        16: 0xFFFFFFFE,
        17: 0x00000001,
        18: 0xFFFFFFFF,
        21: 0x7FFFFFFF,
        22: 0xFFFFFFEC,
        24: 0x00000005,
        25: 0x00000000,
    }

    for mode in (0, 1):
        await reset_with_mode(dut, mode)
        imem = IMEMModel()
        dmem = DMEMModel()
        load_program(imem, build_m_extension_program())

        # Each mul/div now takes ~33 cycles (shift-add multiplier + restoring divider),
        # so this program needs ~500 cycles; pick 800 with generous margin.
        await run_program(dut, imem, dmem, 800)

        for reg_idx, expected in expected_regs.items():
            actual = await read_reg(dut, reg_idx)
            assert actual == expected, (
                f"mode {mode} x{reg_idx} expected 0x{expected:08X}, got 0x{actual:08X}"
            )
        assert dmem.read(0x1000) == 0xFFFFFFEB, f"mode {mode} store result mismatch"
        assert await read_reg(dut, 0) == 0

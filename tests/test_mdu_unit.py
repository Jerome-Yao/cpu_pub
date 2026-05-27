import cocotb
from cocotb.triggers import Timer


MUL = 0
MULH = 1
MULHSU = 2
MULHU = 3
DIV = 4
DIVU = 5
REM = 6
REMU = 7


def u32(value: int) -> int:
    return value & 0xFFFFFFFF


async def drive_mdu(dut, op: int, src1: int, src2: int, run_en: int = 1) -> int:
    """Drive an MDU op and clock until done.

    With the structural shift-and-add multiplier all ops (mul + div) take
    multiple cycles, so we loop until mdu_done is observed. run_en=0 is
    expected to keep mdu_done = 0 (debug halt freezes progress).
    """
    dut.clk.value = 0
    dut.rst_n.value = 1
    dut.run_en.value = run_en
    dut.mdu_valid.value = 1
    dut.mdu_op.value = op
    dut.src1.value = u32(src1)
    dut.src2.value = u32(src2)
    await Timer(1, unit="ns")
    if not run_en:
        assert int(dut.mdu_done.value) == 0
        return int(dut.mdu_result.value)

    for _ in range(40):
        dut.clk.value = 1
        await Timer(1, unit="ns")
        dut.clk.value = 0
        await Timer(1, unit="ns")
        if int(dut.mdu_done.value):
            result = int(dut.mdu_result.value)
            dut.mdu_valid.value = 0
            dut.clk.value = 1
            await Timer(1, unit="ns")
            dut.clk.value = 0
            await Timer(1, unit="ns")
            return result
    raise AssertionError("MDU operation did not complete")


@cocotb.test()
async def test_mul_low_word_cases(dut):
    assert await drive_mdu(dut, MUL, 0, 123) == 0
    assert await drive_mdu(dut, MUL, -1, 7) == 0xFFFFFFF9
    assert await drive_mdu(dut, MUL, 0x80000000, 2) == 0
    assert await drive_mdu(dut, MUL, -3, -5) == 15


@cocotb.test()
async def test_multiply_high_variants(dut):
    assert await drive_mdu(dut, MULH, -2, 0x80000000) == 0x00000001
    assert await drive_mdu(dut, MULH, -2, 7) == 0xFFFFFFFF
    assert await drive_mdu(dut, MULHSU, -2, 0x80000000) == 0xFFFFFFFF
    assert await drive_mdu(dut, MULHU, 0xFFFFFFFF, 0xFFFFFFFF) == 0xFFFFFFFE


@cocotb.test()
async def test_div_signed_edge_cases(dut):
    assert await drive_mdu(dut, DIV, 7, 3) == 2
    assert await drive_mdu(dut, DIV, -7, 3) == 0xFFFFFFFE
    assert await drive_mdu(dut, DIV, 7, -3) == 0xFFFFFFFE
    assert await drive_mdu(dut, DIV, 0x12345678, 0) == 0xFFFFFFFF
    assert await drive_mdu(dut, DIV, 0x80000000, 0xFFFFFFFF) == 0x80000000


@cocotb.test()
async def test_div_unsigned_edge_cases(dut):
    assert await drive_mdu(dut, DIVU, 0xFFFFFFFE, 2) == 0x7FFFFFFF
    assert await drive_mdu(dut, DIVU, 0xFFFFFFFF, 0) == 0xFFFFFFFF


@cocotb.test()
async def test_remainder_edge_cases(dut):
    assert await drive_mdu(dut, REM, 7, 3) == 1
    assert await drive_mdu(dut, REM, -7, 3) == 0xFFFFFFFF
    assert await drive_mdu(dut, REM, 7, -3) == 1
    assert await drive_mdu(dut, REM, 0x12345678, 0) == 0x12345678
    assert await drive_mdu(dut, REM, 0x80000000, 0xFFFFFFFF) == 0
    assert await drive_mdu(dut, REMU, 0xFFFFFFFE, 3) == 2
    assert await drive_mdu(dut, REMU, 0xABCDEF01, 0) == 0xABCDEF01


@cocotb.test()
async def test_run_en_gates_done(dut):
    await drive_mdu(dut, DIV, 84, 2, run_en=0)
    assert int(dut.mdu_busy.value) == 1

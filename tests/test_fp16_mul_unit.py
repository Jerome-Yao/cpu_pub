"""Unit test for fp16_mul_unit.v (IEEE-754 binary16 multiply, FTZ, RTZ)."""
import struct

import cocotb
from cocotb.triggers import Timer


FP16_MUL_OP = 0b0110


def f16_bits(value: float) -> int:
    return struct.unpack('<H', struct.pack('<e', value))[0]


def bits_to_f16(bits: int) -> float:
    return struct.unpack('<e', struct.pack('<H', bits & 0xFFFF))[0]


async def run_op(dut, src1_bits: int, src2_bits: int) -> int:
    dut.acc_valid.value = 1
    dut.acc_op.value    = FP16_MUL_OP
    dut.acc_src1.value  = src1_bits & 0xFFFF
    dut.acc_src2.value  = src2_bits & 0xFFFF
    await Timer(1, unit="ns")
    assert int(dut.acc_done.value) == 1
    return int(dut.acc_result.value) & 0xFFFF


def f16_mul_ref(a: float, b: float) -> int:
    a16 = bits_to_f16(f16_bits(a))
    b16 = bits_to_f16(f16_bits(b))
    return f16_bits(a16 * b16)


@cocotb.test()
async def test_fp16_mul_simple(dut):
    samples = [(1.0, 1.0), (2.0, 3.0), (4.0, 0.5), (-2.0, 3.0),
               (0.25, 4.0), (-0.5, -8.0), (16.0, 0.0625)]
    for a, b in samples:
        expected = f16_mul_ref(a, b)
        got = await run_op(dut, f16_bits(a), f16_bits(b))
        assert got == expected, (
            f"{a}*{b}: expected 0x{expected:04X} ({bits_to_f16(expected)}), "
            f"got 0x{got:04X} ({bits_to_f16(got)})"
        )


@cocotb.test()
async def test_fp16_mul_zero(dut):
    pos_zero = 0x0000
    neg_zero = 0x8000
    three = f16_bits(3.0)
    minus_three = f16_bits(-3.0)

    assert await run_op(dut, three, pos_zero) == 0x0000
    assert await run_op(dut, minus_three, pos_zero) == 0x8000
    assert await run_op(dut, three, neg_zero) == 0x8000
    assert await run_op(dut, pos_zero, pos_zero) == 0x0000


@cocotb.test()
async def test_fp16_mul_inf(dut):
    pos_inf = 0x7C00
    neg_inf = 0xFC00
    five = f16_bits(5.0)

    assert await run_op(dut, pos_inf, five) == pos_inf
    assert await run_op(dut, neg_inf, five) == neg_inf
    assert await run_op(dut, pos_inf, neg_inf) == neg_inf
    assert await run_op(dut, pos_inf, pos_inf) == pos_inf
    got = await run_op(dut, pos_inf, 0x0000)
    assert got == 0x7E00, f"Inf*0 expected qNaN, got 0x{got:04X}"


@cocotb.test()
async def test_fp16_mul_nan(dut):
    qnan = 0x7E00
    two = f16_bits(2.0)
    assert await run_op(dut, qnan, two) == qnan
    assert await run_op(dut, two, qnan) == qnan


@cocotb.test()
async def test_fp16_mul_overflow_underflow(dut):
    big = f16_bits(60000.0)
    got = await run_op(dut, big, big)
    assert got == 0x7C00, f"big*big expected +Inf, got 0x{got:04X}"

    tiny = f16_bits(6.0e-5)
    got = await run_op(dut, tiny, tiny)
    assert got == 0x0000, f"tiny*tiny expected +0 (FTZ), got 0x{got:04X}"

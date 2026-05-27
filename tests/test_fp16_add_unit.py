"""Unit test for fp16_add_unit.v (IEEE-754 binary16 addition, FTZ, RTZ).

Reference values are computed via Python struct ('e' = half-precision).
We deliberately keep operands such that the rounding mode boundary is not
exercised, so the DUT's truncation (RTZ) matches struct's RNE result.
"""
import math
import struct

import cocotb
from cocotb.triggers import Timer


FP16_ADD_OP = 0b0101


def f16_bits(value: float) -> int:
    """Convert a Python float to its IEEE-754 binary16 bit pattern."""
    return struct.unpack('<H', struct.pack('<e', value))[0]


def bits_to_f16(bits: int) -> float:
    return struct.unpack('<e', struct.pack('<H', bits & 0xFFFF))[0]


async def run_op(dut, src1_bits: int, src2_bits: int) -> int:
    dut.acc_valid.value = 1
    dut.acc_op.value    = FP16_ADD_OP
    dut.acc_src1.value  = src1_bits & 0xFFFF
    dut.acc_src2.value  = src2_bits & 0xFFFF
    await Timer(1, unit="ns")
    assert int(dut.acc_done.value) == 1
    return int(dut.acc_result.value) & 0xFFFF


def f16_add_ref(a: float, b: float) -> int:
    """Reference: round each input to f16, add as Python double, round result."""
    a16 = bits_to_f16(f16_bits(a))
    b16 = bits_to_f16(f16_bits(b))
    return f16_bits(a16 + b16)


@cocotb.test()
async def test_fp16_add_simple_positives(dut):
    """Exact-result cases where RNE and RTZ agree."""
    samples = [(1.0, 2.0), (1.5, 2.5), (0.5, 0.25), (10.0, 5.0), (8.0, 8.0)]
    for a, b in samples:
        expected = f16_add_ref(a, b)
        got = await run_op(dut, f16_bits(a), f16_bits(b))
        assert got == expected, (
            f"{a}+{b}: expected 0x{expected:04X} ({bits_to_f16(expected)}), "
            f"got 0x{got:04X} ({bits_to_f16(got)})"
        )


@cocotb.test()
async def test_fp16_add_signs(dut):
    cases = [(5.0, -3.0), (-5.0, 3.0), (-5.0, -3.0), (3.0, -3.0), (-3.0, 3.0)]
    for a, b in cases:
        expected = f16_add_ref(a, b)
        got = await run_op(dut, f16_bits(a), f16_bits(b))
        assert got == expected, (
            f"{a}+{b}: expected 0x{expected:04X} ({bits_to_f16(expected)}), "
            f"got 0x{got:04X} ({bits_to_f16(got)})"
        )


@cocotb.test()
async def test_fp16_add_zero_identity(dut):
    """x + 0 = x; -0 + -0 = -0; +0 + 0 = +0."""
    pos_zero = 0x0000
    neg_zero = 0x8000
    one = f16_bits(1.0)
    minus_one = f16_bits(-1.0)

    assert await run_op(dut, one, pos_zero) == one
    assert await run_op(dut, pos_zero, one) == one
    assert await run_op(dut, minus_one, pos_zero) == minus_one
    assert await run_op(dut, pos_zero, pos_zero) == pos_zero
    assert await run_op(dut, neg_zero, neg_zero) == neg_zero
    assert await run_op(dut, pos_zero, neg_zero) == pos_zero


@cocotb.test()
async def test_fp16_add_inf(dut):
    pos_inf = 0x7C00
    neg_inf = 0xFC00
    one = f16_bits(1.0)

    assert await run_op(dut, pos_inf, one) == pos_inf
    assert await run_op(dut, one, pos_inf) == pos_inf
    assert await run_op(dut, neg_inf, one) == neg_inf
    assert await run_op(dut, pos_inf, pos_inf) == pos_inf
    got = await run_op(dut, pos_inf, neg_inf)
    assert got == 0x7E00, f"Inf + -Inf expected qNaN, got 0x{got:04X}"


@cocotb.test()
async def test_fp16_add_nan_propagation(dut):
    qnan = 0x7E00
    one = f16_bits(1.0)
    assert await run_op(dut, qnan, one) == qnan
    assert await run_op(dut, one, qnan) == qnan

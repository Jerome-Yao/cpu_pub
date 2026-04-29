import math
import random
import struct

import cocotb
from cocotb.triggers import Timer


FP16_Q34_OP = 0b0100


def half_to_float(bits: int) -> float:
    return struct.unpack(">e", bits.to_bytes(2, "big"))[0]


def q34_ref(bits: int) -> tuple[int, int]:
    value = half_to_float(bits)
    if math.isnan(value):
        return 0x00, 1
    if math.isinf(value):
        return (0x7F if value > 0 else 0x80), 1

    scaled = math.trunc(value * 16.0)
    if scaled > 0x7F:
        scaled = 0x7F
    if scaled < -0x80:
        scaled = -0x80
    return scaled & 0xFF, 0


async def drive_q34(dut, bits: int):
    dut.acc_valid.value = 1
    dut.acc_op.value = FP16_Q34_OP
    dut.acc_src1.value = bits & 0xFFFF
    dut.acc_src2.value = 0
    await Timer(1, unit="ns")
    return (
        int(dut.acc_done.value),
        int(dut.acc_result.value),
        int(dut.acc_err.value),
    )


@cocotb.test()
async def test_fp16_q34_directed(dut):
    vectors = {
        0x0000: (0x00, 0),  # +0
        0x3E00: (0x18, 0),  # 1.5
        0x4200: (0x30, 0),  # 3.0
        0xBC00: (0xF0, 0),  # -1.0
        0xBE00: (0xE8, 0),  # -1.5
        0x0001: (0x00, 0),  # denorm -> 0
        0x7C00: (0x7F, 1),  # +inf
        0xFC00: (0x80, 1),  # -inf
        0x7E00: (0x00, 1),  # NaN
        0x5000: (0x7F, 0),  # overflow positive
        0xD000: (0x80, 0),  # overflow negative
    }
    for bits, (expected_result, expected_err) in vectors.items():
        done, result, err = await drive_q34(dut, bits)
        assert done == 1, f"bits=0x{bits:04X}: expected acc_done=1, got {done}"
        assert result == expected_result, (
            f"bits=0x{bits:04X}: expected 0x{expected_result:02X}, got 0x{result:02X}"
        )
        assert err == expected_err, (
            f"bits=0x{bits:04X}: expected acc_err={expected_err}, got {err}"
        )


@cocotb.test()
async def test_fp16_q34_randomized(dut):
    random.seed(2)
    for _ in range(64):
        bits = random.randint(0, 0xFFFF)
        expected_result, expected_err = q34_ref(bits)
        done, result, err = await drive_q34(dut, bits)
        assert done == 1, f"bits=0x{bits:04X}: expected acc_done=1, got {done}"
        assert result == expected_result, (
            f"bits=0x{bits:04X}: expected 0x{expected_result:02X}, got 0x{result:02X}"
        )
        assert err == expected_err, (
            f"bits=0x{bits:04X}: expected acc_err={expected_err}, got {err}"
        )

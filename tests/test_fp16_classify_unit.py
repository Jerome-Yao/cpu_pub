import random

import cocotb
from cocotb.triggers import Timer


FP16_CLASSIFY_OP = 0b0011


def classify_ref(bits: int) -> int:
    exp = (bits >> 10) & 0x1F
    frac = bits & 0x3FF
    if exp == 0:
        return 0 if frac == 0 else 4
    if exp == 0x1F:
        return 1 if frac == 0 else 2
    return 3


async def drive_classify(dut, bits: int):
    dut.acc_valid.value = 1
    dut.acc_op.value = FP16_CLASSIFY_OP
    dut.acc_src1.value = bits & 0xFFFF
    dut.acc_src2.value = 0
    await Timer(1, unit="ns")
    return (
        int(dut.acc_done.value),
        int(dut.acc_result.value),
        int(dut.acc_err.value),
    )


@cocotb.test()
async def test_fp16_classify_directed(dut):
    vectors = {
        0x0000: 0,  # +0
        0x8000: 0,  # -0
        0x7C00: 1,  # +inf
        0xFC00: 1,  # -inf
        0x7E00: 2,  # qNaN
        0x3555: 3,  # normal
        0x0001: 4,  # denorm
    }
    for bits, expected in vectors.items():
        done, result, err = await drive_classify(dut, bits)
        assert done == 1, f"bits=0x{bits:04X}: expected acc_done=1, got {done}"
        assert result == expected, (
            f"bits=0x{bits:04X}: expected class={expected}, got {result}"
        )
        assert err == 0, f"bits=0x{bits:04X}: expected acc_err=0, got {err}"


@cocotb.test()
async def test_fp16_classify_randomized(dut):
    random.seed(1)
    for _ in range(64):
        bits = random.randint(0, 0xFFFF)
        expected = classify_ref(bits)
        done, result, err = await drive_classify(dut, bits)
        assert done == 1, f"bits=0x{bits:04X}: expected acc_done=1, got {done}"
        assert result == expected, (
            f"bits=0x{bits:04X}: expected class={expected}, got {result}"
        )
        assert err == 0, f"bits=0x{bits:04X}: expected acc_err=0, got {err}"

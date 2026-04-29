import random

import cocotb
from cocotb.triggers import Timer


POP8_OP = 0b0010


async def drive_popcount(dut, value: int):
    dut.acc_valid.value = 0
    dut.acc_op.value = 0
    dut.acc_src1.value = 0
    dut.acc_src2.value = 0
    await Timer(1, unit="ns")

    dut.acc_valid.value = 1
    dut.acc_op.value = POP8_OP
    dut.acc_src1.value = value & 0xFF
    await Timer(1, unit="ns")

    return (
        int(dut.acc_done.value),
        int(dut.acc_result.value),
        int(dut.acc_err.value),
    )


@cocotb.test()
async def test_popcount_zero(dut):
    done, result, err = await drive_popcount(dut, 0x00)
    assert done == 1, f"expected acc_done=1, got {done}"
    assert result == 0, f"expected popcount(0x00)=0, got {result}"
    assert err == 0, f"expected acc_err=0, got {err}"


@cocotb.test()
async def test_popcount_all_ones(dut):
    done, result, err = await drive_popcount(dut, 0xFF)
    assert done == 1, f"expected acc_done=1, got {done}"
    assert result == 8, f"expected popcount(0xFF)=8, got {result}"
    assert err == 0, f"expected acc_err=0, got {err}"


@cocotb.test()
async def test_popcount_directed_patterns(dut):
    vectors = {
        0x01: 1,
        0x03: 2,
        0x55: 4,
        0x81: 2,
        0xA7: 5,
    }
    for value, expected in vectors.items():
        done, result, err = await drive_popcount(dut, value)
        assert done == 1, f"value=0x{value:02X}: expected acc_done=1, got {done}"
        assert result == expected, (
            f"value=0x{value:02X}: expected {expected}, got {result}"
        )
        assert err == 0, f"value=0x{value:02X}: expected acc_err=0, got {err}"


@cocotb.test()
async def test_popcount_randomized(dut):
    random.seed(0)
    for _ in range(32):
        value = random.randint(0, 0xFF)
        expected = bin(value).count("1")
        done, result, err = await drive_popcount(dut, value)
        assert done == 1, f"value=0x{value:02X}: expected acc_done=1, got {done}"
        assert result == expected, (
            f"value=0x{value:02X}: expected {expected}, got {result}"
        )
        assert err == 0, f"value=0x{value:02X}: expected acc_err=0, got {err}"


@cocotb.test()
async def test_popcount_ignores_nonmatching_opcode(dut):
    dut.acc_valid.value = 1
    dut.acc_op.value = 0b1111
    dut.acc_src1.value = 0xFF
    dut.acc_src2.value = 0
    await Timer(1, unit="ns")

    assert int(dut.acc_done.value) == 0, "nonmatching opcode must not assert acc_done"
    assert int(dut.acc_result.value) == 0, "nonmatching opcode must drive zero result"
    assert int(dut.acc_err.value) == 0, "nonmatching opcode must not assert acc_err"

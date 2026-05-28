# Calculator FSM Cocotb Unit Test Suite

import cocotb
from cocotb.triggers import Timer, RisingEdge


_SEND_DELAY = 10


async def _bg_clock(dut):
    while True:
        dut.clk.value = 0
        await Timer(1, unit="ns")
        dut.clk.value = 1
        await Timer(1, unit="ns")


async def _reset(dut):
    dut.rst_n.value = 0
    for _ in range(5):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)


async def _press_key(dut, scancode):
    """Pulse key_valid with a scancode, then wait processing delay."""
    dut.keycode.value = scancode
    dut.key_valid.value = 1
    await RisingEdge(dut.clk)
    dut.key_valid.value = 0
    for _ in range(_SEND_DELAY):
        await RisingEdge(dut.clk)


async def _press_enter(dut):
    """Press Enter and wait for result_valid, return result."""
    dut.keycode.value = 0x5A
    dut.key_valid.value = 1
    await RisingEdge(dut.clk)
    dut.key_valid.value = 0
    while True:
        await RisingEdge(dut.clk)
        if int(dut.result_valid.value):
            await Timer(1, unit="ns")
            return int(dut.result.value)


@cocotb.test()
async def test_simple_add(dut):
    """13 + 12 = 25"""
    cocotb.start_soon(_bg_clock(dut))
    await _reset(dut)

    await _press_key(dut, 0x16)  # 1
    await _press_key(dut, 0x26)  # 3
    await _press_key(dut, 0x79)  # +
    await _press_key(dut, 0x16)  # 1
    await _press_key(dut, 0x1E)  # 2
    result = await _press_enter(dut)
    assert result == 25, f"Expected 25, got {result}"


@cocotb.test()
async def test_single_digit_mul(dut):
    """5 * 3 = 15"""
    cocotb.start_soon(_bg_clock(dut))
    await _reset(dut)

    await _press_key(dut, 0x2E)  # 5
    await _press_key(dut, 0x7C)  # *
    await _press_key(dut, 0x26)  # 3
    result = await _press_enter(dut)
    assert result == 15, f"Expected 15, got {result}"


@cocotb.test()
async def test_subtract(dut):
    """50 - 8 = 42"""
    cocotb.start_soon(_bg_clock(dut))
    await _reset(dut)

    await _press_key(dut, 0x2E)  # 5
    await _press_key(dut, 0x45)  # 0
    await _press_key(dut, 0x7B)  # -
    await _press_key(dut, 0x3E)  # 8
    result = await _press_enter(dut)
    assert result == 42, f"Expected 42, got {result}"


@cocotb.test()
async def test_divide(dut):
    """99 / 10 = 9"""
    cocotb.start_soon(_bg_clock(dut))
    await _reset(dut)

    await _press_key(dut, 0x46)  # 9
    await _press_key(dut, 0x46)  # 9
    await _press_key(dut, 0x4A)  # /
    await _press_key(dut, 0x16)  # 1
    await _press_key(dut, 0x45)  # 0
    result = await _press_enter(dut)
    assert result == 9, f"Expected 9, got {result}"


@cocotb.test()
async def test_div_by_zero_clamped(dut):
    """5 / 0 → clamped to 0"""
    cocotb.start_soon(_bg_clock(dut))
    await _reset(dut)

    await _press_key(dut, 0x2E)  # 5
    await _press_key(dut, 0x4A)  # /
    await _press_key(dut, 0x45)  # 0
    result = await _press_enter(dut)
    assert result == 0, f"Expected 0, got {result}"


@cocotb.test()
async def test_invalid_key_resets(dut):
    """1 + space → reset, then 2*3=6 works"""
    cocotb.start_soon(_bg_clock(dut))
    await _reset(dut)

    await _press_key(dut, 0x16)  # 1
    await _press_key(dut, 0x79)  # +
    await _press_key(dut, 0x29)  # SPACE (invalid → reset)

    await _press_key(dut, 0x1E)  # 2
    await _press_key(dut, 0x7C)  # *
    await _press_key(dut, 0x26)  # 3
    result = await _press_enter(dut)
    assert result == 6, f"Expected 6, got {result}"


@cocotb.test()
async def test_restart_after_result(dut):
    """3+4=7, then press key → restart, 8-2=6"""
    cocotb.start_soon(_bg_clock(dut))
    await _reset(dut)

    await _press_key(dut, 0x26)  # 3
    await _press_key(dut, 0x79)  # +
    await _press_key(dut, 0x25)  # 4
    result = await _press_enter(dut)
    assert result == 7, f"Expected 7, got {result}"

    await _press_key(dut, 0x3E)  # 8
    await _press_key(dut, 0x7B)  # -
    await _press_key(dut, 0x1E)  # 2
    result = await _press_enter(dut)
    assert result == 6, f"Expected 6, got {result}"

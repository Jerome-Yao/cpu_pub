# seg7_driver cocotb unit tests
#
# Verifies the two recent fixes:
#   1. Physical digit ordering — K4 (dig0_sel[3]) is the *rightmost* digit
#      on the EGo1 board and must carry the ones place.  K1 (dig0_sel[0])
#      is the leftmost and carries the thousands place.
#      Bug symptom before the fix: value 70 rendered as "07" instead of "70".
#
#   2. Thousands-place blanking — when value < 1000 the thousands digit
#      (digit3=0) must be blanked unconditionally.
#      Bug symptom before the fix: value 999 rendered as "0999".
#
# The driver internally drives `scan_cnt` with a free-running counter and
# picks digit_idx = scan_cnt[14:13].  Waiting for the counter to walk
# through all 4 digits in real time would take ~32k cycles per digit.
# To keep tests fast we drive `scan_cnt` directly and then sample the
# combinational outputs.

import cocotb
from cocotb.triggers import Timer, RisingEdge


# 7-segment LUT used by the driver: {A,B,C,D,E,F,G}, active high.
SEG_LUT = {
    0: 0b1111110,
    1: 0b0110000,
    2: 0b1101101,
    3: 0b1111001,
    4: 0b0110011,
    5: 0b1011011,
    6: 0b1011111,
    7: 0b1110000,
    8: 0b1111111,
    9: 0b1111011,
}

# dig0_sel one-hot encoding after the fix:
#   digit_idx=0  →  K4 (4'b1000)  rightmost  ones
#   digit_idx=1  →  K3 (4'b0100)              tens
#   digit_idx=2  →  K2 (4'b0010)              hundreds
#   digit_idx=3  →  K1 (4'b0001)  leftmost   thousands
EXPECTED_SEL = {0: 0b1000, 1: 0b0100, 2: 0b0010, 3: 0b0001}


async def _bg_clock(dut):
    while True:
        dut.clk.value = 0
        await Timer(1, unit="ns")
        dut.clk.value = 1
        await Timer(1, unit="ns")


async def _reset(dut):
    dut.rst_n.value = 0
    dut.value.value = 0
    dut.value_valid.value = 0
    for _ in range(5):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)


async def _latch_value(dut, value):
    dut.value.value = value
    dut.value_valid.value = 1
    await RisingEdge(dut.clk)
    dut.value_valid.value = 0
    await RisingEdge(dut.clk)


async def _sample_digit(dut, digit_idx):
    """Force scan_cnt so the driver outputs the requested digit slot,
    then return (dig0_sel, seg0) after combinational settle."""
    dut.scan_cnt.value = digit_idx << 13
    await Timer(1, unit="ns")
    return int(dut.dig0_sel.value), int(dut.seg0.value)


# ============================================================
# Tests
# ============================================================


@cocotb.test()
async def test_dig_sel_one_hot_mapping(dut):
    """Every digit_idx slot drives the correct one-hot K-line after the swap."""
    cocotb.start_soon(_bg_clock(dut))
    await _reset(dut)
    await _latch_value(dut, 1234)   # all four digits non-zero, no blanking

    for idx in range(4):
        sel, _ = await _sample_digit(dut, idx)
        assert sel == EXPECTED_SEL[idx], (
            f"digit_idx={idx}: expected dig0_sel={bin(EXPECTED_SEL[idx])}, "
            f"got {bin(sel)} — K1/K4 mapping is wrong"
        )


@cocotb.test()
async def test_value_70_renders_as_seven_zero(dut):
    """The original bug: '70' must light 7 on the second-from-right and 0
    on the rightmost, not the other way around."""
    cocotb.start_soon(_bg_clock(dut))
    await _reset(dut)
    await _latch_value(dut, 70)

    # K4 rightmost: ones = 0
    sel, seg = await _sample_digit(dut, 0)
    assert sel == 0b1000, f"K4 not active for ones, got {bin(sel)}"
    assert seg == SEG_LUT[0], f"K4 (ones=0) expected SEG_LUT[0]={bin(SEG_LUT[0])}, got {bin(seg)}"

    # K3 next-to-rightmost: tens = 7
    sel, seg = await _sample_digit(dut, 1)
    assert sel == 0b0100, f"K3 not active for tens"
    assert seg == SEG_LUT[7], f"K3 (tens=7) expected SEG_LUT[7]={bin(SEG_LUT[7])}, got {bin(seg)}"

    # K2 hundreds: blank (hundreds=0 and thousands=0)
    sel, seg = await _sample_digit(dut, 2)
    assert sel == 0b0010
    assert seg == 0, f"K2 (hundreds) must blank for value < 100, got {bin(seg)}"

    # K1 leftmost thousands: blank (thousands=0)
    sel, seg = await _sample_digit(dut, 3)
    assert sel == 0b0001
    assert seg == 0, f"K1 (thousands) must blank for value < 1000, got {bin(seg)}"


@cocotb.test()
async def test_value_999_no_leading_zero(dut):
    """The thousands-blank bug: 999 must show as '999', not '0999'."""
    cocotb.start_soon(_bg_clock(dut))
    await _reset(dut)
    await _latch_value(dut, 999)

    # K1 (thousands) — value<1000, must blank (was the bug)
    sel, seg = await _sample_digit(dut, 3)
    assert sel == 0b0001
    assert seg == 0, (
        f"REGRESSION: K1 (thousands) must blank when value=999, but got "
        f"{bin(seg)}. Old code wrongly required d2==0 && d1==0 too, causing "
        "'0999' rendering."
    )

    # Hundreds, tens, ones all = 9 → all show 9
    for idx in range(3):
        _, seg = await _sample_digit(dut, idx)
        assert seg == SEG_LUT[9], f"digit_idx={idx}: expected 9, got {bin(seg)}"


@cocotb.test()
async def test_value_0_only_ones_lit(dut):
    """value=0 must light a single '0' on K4 (rightmost); higher digits blank."""
    cocotb.start_soon(_bg_clock(dut))
    await _reset(dut)
    await _latch_value(dut, 0)

    # K4 ones — ones digit always lit (even when 0)
    _, seg = await _sample_digit(dut, 0)
    assert seg == SEG_LUT[0], f"K4 must show '0' for value=0, got {bin(seg)}"

    # K3, K2, K1 all blank
    for idx in [1, 2, 3]:
        _, seg = await _sample_digit(dut, idx)
        assert seg == 0, f"K{4 - idx} must blank for value=0, got {bin(seg)}"


@cocotb.test()
async def test_value_1234_all_four_lit(dut):
    """4-digit value lights all four digits with no blanking."""
    cocotb.start_soon(_bg_clock(dut))
    await _reset(dut)
    await _latch_value(dut, 1234)

    expected = [4, 3, 2, 1]  # digit_idx 0=ones, 1=tens, 2=hundreds, 3=thousands
    for idx, digit in enumerate(expected):
        _, seg = await _sample_digit(dut, idx)
        assert seg == SEG_LUT[digit], (
            f"digit_idx={idx}: expected '{digit}' (seg={bin(SEG_LUT[digit])}), got {bin(seg)}"
        )


@cocotb.test()
async def test_block1_always_dark(dut):
    """Block 1 (DN1) is unused — must always output 0 segments and 0 selects."""
    cocotb.start_soon(_bg_clock(dut))
    await _reset(dut)
    await _latch_value(dut, 4321)

    for idx in range(4):
        dut.scan_cnt.value = idx << 13
        await Timer(1, unit="ns")
        assert int(dut.seg1.value) == 0, f"seg1 must stay dark, got {bin(int(dut.seg1.value))}"
        assert int(dut.seg1_dp.value) == 0
        assert int(dut.dig1_sel.value) == 0

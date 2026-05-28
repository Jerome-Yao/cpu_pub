# PS/2 Receiver (ps2_rx) Cocotb Unit Test Suite
#
# Tests the PS/2 keyboard protocol receiver:
#   - 2-flop synchroniser for CDC on ps2_clk / ps2_data
#   - Falling-edge detection on synchronised ps2_clk
#   - 11-bit frame validation (start=0, stop=1, odd parity)
#   - key_valid is a single-cycle pulse
#
# System clock: 2 ns period (500 MHz), PS/2 half period: 500 ns.

import cocotb
from cocotb.triggers import Timer, RisingEdge

from tests.ps2_model import PS2Model


# ── Clock / reset helpers ──────────────────────────────────────────────

async def run_clock(dut: object) -> None:
    """Background coroutine: continuously toggles system clock at 500 MHz."""
    while True:
        dut.clk.value = 0
        await Timer(1, unit="ns")
        dut.clk.value = 1
        await Timer(1, unit="ns")


async def reset_dut(dut: object, cycles: int = 5) -> None:
    """Assert rst_n low for `cycles` RisingEdges of clk, then release."""
    dut.rst_n.value = 0
    for _ in range(cycles):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)  # one extra cycle for reset release to take effect


# ── cocotb 2.x compatible send-and-wait ────────────────────────────────
#
# ps2_model.send_and_wait() uses cocotb.start_soon(RisingEdge(...))
# which is incompatible with cocotb 2.x (RisingEdge is a trigger,
# not a coroutine).  This helper implements the same anti-race pattern
# using the 2.x API: schedule an async wrapper that awaits RisingEdge
# BEFORE calling send_keycode.

async def _send_and_wait(dut: object, ps2: PS2Model, keycode: int) -> int:
    """Send a keycode with anti-race handling and return the received value."""
    async def _wait_valid() -> None:
        await RisingEdge(dut.key_valid)

    waiter = cocotb.start_soon(_wait_valid())
    await ps2.send_keycode(keycode)
    await waiter
    await Timer(1, unit="ns")
    return int(dut.keycode.value)


# ── Test 1: Single valid keycode ───────────────────────────────────────

@cocotb.test()
async def test_single_valid_keycode(dut: object) -> None:
    """Send keycode 0x29 (space) and verify correct reception.

    Also verify key_valid is a single-cycle pulse (already 0 after reception).
    """
    cocotb.start_soon(run_clock(dut))
    ps2 = PS2Model(dut, half_period_ns=500)
    await reset_dut(dut)

    received = await _send_and_wait(dut, ps2, 0x29)
    assert received == 0x29, f"Expected 0x29, got 0x{received:02X}"

    # key_valid should already be back to 0 (single-cycle pulse)
    await Timer(2, unit="ns")
    assert dut.key_valid.value == 0, "key_valid should be 0 after single-cycle pulse"


# ── Test 2: Back-to-back keycodes ─────────────────────────────────────

@cocotb.test()
async def test_back_to_back_keycodes(dut: object) -> None:
    """Send 0x1C ('A') then 0x32 ('B') back-to-back and verify both received."""
    cocotb.start_soon(run_clock(dut))
    ps2 = PS2Model(dut, half_period_ns=500)
    await reset_dut(dut)

    received1 = await _send_and_wait(dut, ps2, 0x1C)
    assert received1 == 0x1C, f"First: expected 0x1C, got 0x{received1:02X}"

    received2 = await _send_and_wait(dut, ps2, 0x32)
    assert received2 == 0x32, f"Second: expected 0x32, got 0x{received2:02X}"


# ── Test 3: Invalid parity ────────────────────────────────────────────

@cocotb.test()
async def test_invalid_parity(dut: object) -> None:
    """Send a frame with intentionally wrong parity.

    The DUT must NOT assert key_valid, and must recover to receive
    a subsequent valid frame.
    """
    cocotb.start_soon(run_clock(dut))
    ps2 = PS2Model(dut, half_period_ns=500)
    await reset_dut(dut)

    # Send frame with invalid parity
    await ps2.send_invalid_parity(0x29)

    # Allow DUT to process through DONE state (where invalid frame is rejected)
    for _ in range(20):
        await RisingEdge(dut.clk)

    # Verify key_valid was never asserted
    assert dut.key_valid.value == 0, "key_valid should be 0 after invalid parity frame"

    # Verify recovery: send a valid frame and confirm it is received
    received = await _send_and_wait(dut, ps2, 0x1C)
    assert received == 0x1C, f"Recovery: expected 0x1C, got 0x{received:02X}"


# ── Test 4: Invalid stop bit ──────────────────────────────────────────

@cocotb.test()
async def test_invalid_stop(dut: object) -> None:
    """Send a frame with stop bit = 0 (invalid).

    The DUT must NOT assert key_valid, and must recover to receive
    a subsequent valid frame.
    """
    cocotb.start_soon(run_clock(dut))
    ps2 = PS2Model(dut, half_period_ns=500)
    await reset_dut(dut)

    # Send frame with invalid stop bit
    await ps2.send_invalid_stop(0x29)

    # Allow DUT to process through DONE state
    for _ in range(20):
        await RisingEdge(dut.clk)

    # Verify key_valid was never asserted
    assert dut.key_valid.value == 0, "key_valid should be 0 after invalid stop frame"

    # Verify recovery
    received = await _send_and_wait(dut, ps2, 0x1C)
    assert received == 0x1C, f"Recovery: expected 0x1C, got 0x{received:02X}"


# ── Test 5: All 256 keycodes with valid odd parity ────────────────────

@cocotb.test()
async def test_all_valid_keycodes(dut: object) -> None:
    """Loop through all 256 possible keycodes (0x00–0xFF).

    Each is sent with valid odd parity and the received keycode must match.
    Validates the parity calculation and full 8-bit data path.
    """
    cocotb.start_soon(run_clock(dut))
    ps2 = PS2Model(dut, half_period_ns=500)
    await reset_dut(dut)

    for kc in range(256):
        received = await _send_and_wait(dut, ps2, kc)
        assert received == kc, (
            f"Keycode 0x{kc:02X}: expected 0x{kc:02X}, got 0x{received:02X}"
        )


# ── Test 6: Reset behaviour ───────────────────────────────────────────

@cocotb.test()
async def test_reset_behavior(dut: object) -> None:
    """Verify reset clears key_valid, then DUT resumes normal operation."""
    cocotb.start_soon(run_clock(dut))
    ps2 = PS2Model(dut, half_period_ns=500)
    await reset_dut(dut)

    # Send a valid keycode before reset
    received = await _send_and_wait(dut, ps2, 0x29)
    assert received == 0x29, f"Before reset: expected 0x29, got 0x{received:02X}"

    # Assert rst_n low for 3 cycles
    dut.rst_n.value = 0
    for _ in range(3):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

    # Verify key_valid is 0 after reset
    await Timer(2, unit="ns")
    assert dut.key_valid.value == 0, "key_valid should be 0 after reset"

    # keycode_reg is cleared to 0 on reset (per RTL)
    assert int(dut.keycode.value) == 0, (
        f"keycode should be 0 after reset, got 0x{int(dut.keycode.value):02X}"
    )

    # Verify DUT resumes normal operation after reset
    received2 = await _send_and_wait(dut, ps2, 0x1C)
    assert received2 == 0x1C, f"After reset: expected 0x1C, got 0x{received2:02X}"


# ── Test 7: Idle stability ────────────────────────────────────────────

@cocotb.test()
async def test_idle_stability(dut: object) -> None:
    """After reset, verify stability with no PS/2 activity.

    key_valid must stay 0 and keycode must stay stable for 100 system
    clock cycles with no PS/2 bus activity.
    """
    cocotb.start_soon(run_clock(dut))
    ps2 = PS2Model(dut, half_period_ns=500)
    await reset_dut(dut)

    # keycode_reg is 0 immediately after reset
    initial_keycode = int(dut.keycode.value)

    for cycle in range(100):
        await RisingEdge(dut.clk)
        assert dut.key_valid.value == 0, (
            f"key_valid asserted at cycle {cycle} with no PS/2 activity"
        )
        assert int(dut.keycode.value) == initial_keycode, (
            f"keycode changed from 0x{initial_keycode:02X} "
            f"to 0x{int(dut.keycode.value):02X} at cycle {cycle}"
        )

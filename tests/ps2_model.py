# PS/2 Keyboard Simulation Model
# Generates PS/2 protocol waveforms (clk + data) to simulate keyboard input.
# Half period = 500 ns for simulation acceleration (real PS/2 is ~30-50 us).

import cocotb
from cocotb.triggers import Timer, RisingEdge


class PS2Model:
    """Simulates a PS/2 keyboard by driving ps2_clk and ps2_data pins."""

    def __init__(self, dut, half_period_ns: int = 500):
        """
        Args:
            dut: cocotb DUT handle with ps2_clk and ps2_data ports
            half_period_ns: half clock period in ns for simulation acceleration
        """
        self._dut = dut
        self.half_period = half_period_ns

        # Initialise PS/2 bus to idle (both high)
        self._dut.ps2_clk.value = 1
        self._dut.ps2_data.value = 1

    async def _send_bit(self, bit: int) -> None:
        """Send a single PS/2 bit:
        1. Place data on the line
        2. Generate clock falling edge (receiver samples here)
        3. Release clock high
        """
        self._dut.ps2_data.value = bit
        await Timer(self.half_period, unit="ns")
        self._dut.ps2_clk.value = 0  # falling edge
        await Timer(self.half_period, unit="ns")
        self._dut.ps2_clk.value = 1  # rising edge
        await Timer(self.half_period, unit="ns")

    async def send_keycode(self, keycode: int) -> None:
        """Send an 11-bit PS/2 frame: start(0) + 8 data bits (LSB first) +
        odd parity + stop(1).

        Args:
            keycode: 8-bit scancode
        """
        kc = keycode & 0xFF

        # Start bit (always 0)
        await self._send_bit(0)

        # 8 data bits, LSB first
        for i in range(8):
            await self._send_bit((kc >> i) & 1)

        # Odd parity: total number of 1s in (data + parity) must be odd
        popcount = bin(kc).count("1")
        parity = 1 ^ (popcount & 1)  # 0 if popcount odd, 1 if popcount even
        await self._send_bit(parity)

        # Stop bit (always 1)
        await self._send_bit(1)

        # Release bus to idle
        self._dut.ps2_data.value = 1
        self._dut.ps2_clk.value = 1

    async def send_invalid_parity(self, keycode: int) -> None:
        """Send keycode with intentionally wrong parity (even parity instead of odd)."""
        kc = keycode & 0xFF

        await self._send_bit(0)  # start

        for i in range(8):
            await self._send_bit((kc >> i) & 1)

        # Wrong parity: force even parity
        popcount = bin(kc).count("1")
        parity = popcount & 1  # even parity (1 if odd count, 0 if even)
        await self._send_bit(parity)

        await self._send_bit(1)  # stop

        self._dut.ps2_data.value = 1
        self._dut.ps2_clk.value = 1

    async def send_invalid_stop(self, keycode: int) -> None:
        """Send keycode with stop bit = 0 (invalid)."""
        kc = keycode & 0xFF

        await self._send_bit(0)  # start

        for i in range(8):
            await self._send_bit((kc >> i) & 1)

        popcount = bin(kc).count("1")
        parity = 1 ^ (popcount & 1)
        await self._send_bit(parity)

        await self._send_bit(0)  # INVALID stop bit

        self._dut.ps2_data.value = 1
        self._dut.ps2_clk.value = 1

    async def send_and_wait(self, keycode: int) -> int:
        """Send a keycode and wait for the DUT to assert key_valid.
        Returns the received keycode value.

        IMPORTANT: RisingEdge must be registered BEFORE send_keycode
        (via cocotb.start_soon) because key_valid is a single-cycle pulse.
        """
        kc = keycode & 0xFF

        # Start listening for key_valid BEFORE sending (anti-race)
        valid_trigger = cocotb.start_soon(RisingEdge(self._dut.key_valid))

        await self.send_keycode(kc)

        await valid_trigger
        # Wait for NBA values to settle
        await Timer(1, unit="ns")
        return int(self._dut.keycode.value)

    async def send_and_wait_no_trigger(self, keycode: int) -> bool:
        """Send a keycode and check that key_valid is NOT asserted.
        Returns True if no trigger occurred within a timeout.
        """
        await self.send_keycode(keycode)
        # Wait several system clock cycles for any potential trigger
        for _ in range(20):
            if int(self._dut.key_valid.value):
                return False
            await Timer(2, unit="ns")
        return True

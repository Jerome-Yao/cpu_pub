"""
Cocotb test suite for regfile (Register File)

Tests RF-001: 32x32 register file with 2 read ports, 1 write port
x0 is hardwired to zero, writes to x0 are ignored

Run with:
make SIM=icarus COCOTB_TEST_MODULES=test_regfile TOPLEVEL=regfile \
  VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v"
"""

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import Timer, RisingEdge


async def reset_dut(dut, cycles=5):
    """Reset the DUT"""
    dut.rst_n.value = 0
    for _ in range(cycles):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)


@cocotb.test()
async def test_reset_values(dut):
    """T003: Test reset values - all registers init to 0"""
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())

    dut.rst_n.value = 0
    dut.rd_addr1.value = 0
    dut.rd_addr2.value = 0
    dut.wr_en.value = 0
    dut.wr_addr.value = 0
    dut.wr_data.value = 0
    dut.bypass_en.value = 0

    await reset_dut(dut)

    # All registers should read as 0 after reset
    assert dut.rd_data1.value == 0, f"rd_data1 after reset: expected 0, got {int(dut.rd_data1.value)}"
    assert dut.rd_data2.value == 0, f"rd_data2 after reset: expected 0, got {int(dut.rd_data2.value)}"

    # Test x0 specifically - should always be 0
    dut.rd_addr1.value = 0  # x0
    await Timer(1, units="ns")
    assert dut.rd_data1.value == 0, f"x0 should always read 0, got {int(dut.rd_data1.value)}"


@cocotb.test()
async def test_write_and_readback(dut):
    """T004: Test write and readback - write to reg, read same reg"""
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut)

    # Write value 0xDEADBEEF to register 5
    wr_addr = 5
    wr_data = 0xDEADBEEF

    dut.wr_en.value = 1
    dut.wr_addr.value = wr_addr
    dut.wr_data.value = wr_data
    dut.bypass_en.value = 0

    await RisingEdge(dut.clk)

    # Read back immediately (write happens on clk edge)
    dut.wr_en.value = 0

    # Read from same register
    dut.rd_addr1.value = wr_addr
    await Timer(1, units="ns")

    assert dut.rd_data1.value == wr_data, \
        f"Write/readback failed: expected 0x{ wr_data:08X}, got 0x{int(dut.rd_data1.value):08X}"


@cocotb.test()
async def test_x0_write_ignore(dut):
    """T005: Test x0 write ignore - write to x0, verify still reads 0"""
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut)

    # Try to write to x0 (address 0)
    dut.wr_en.value = 1
    dut.wr_addr.value = 0
    dut.wr_data.value = 0xFFFFFFFF
    dut.bypass_en.value = 0

    await RisingEdge(dut.clk)
    dut.wr_en.value = 0

    # x0 should still read 0
    dut.rd_addr1.value = 0
    await Timer(1, units="ns")

    assert dut.rd_data1.value == 0, \
        f"x0 write ignore failed: x0 should be 0, got 0x{int(dut.rd_data1.value):08X}"


@cocotb.test()
async def test_dual_read_ports(dut):
    """T006: Test dual read ports - write to reg, read via both ports simultaneously"""
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut)

    # Write to register 10
    wr_addr = 10
    wr_data = 0x12345678

    dut.wr_en.value = 1
    dut.wr_addr.value = wr_addr
    dut.wr_data.value = wr_data
    dut.bypass_en.value = 0

    await RisingEdge(dut.clk)
    dut.wr_en.value = 0

    # Read via both ports - port1 gets addr10, port2 gets addr10
    dut.rd_addr1.value = wr_addr
    dut.rd_addr2.value = wr_addr
    await Timer(1, units="ns")

    assert dut.rd_data1.value == wr_data, \
        f"Port1 read failed: expected 0x{ wr_data:08X}, got 0x{int(dut.rd_data1.value):08X}"
    assert dut.rd_data2.value == wr_data, \
        f"Port2 read failed: expected 0x{ wr_data:08X}, got 0x{int(dut.rd_data2.value):08X}"


@cocotb.test()
async def test_back_to_back_writes(dut):
    """T007: Test back-to-back writes edge case"""
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut)

    # Write to reg1
    dut.bypass_en.value = 0
    dut.wr_en.value = 1
    dut.wr_addr.value = 1
    dut.wr_data.value = 0x11111111
    await RisingEdge(dut.clk)

    # Immediately write to reg2
    dut.wr_addr.value = 2
    dut.wr_data.value = 0x22222222
    await RisingEdge(dut.clk)

    dut.wr_en.value = 0

    # Verify both registers have correct values
    dut.rd_addr1.value = 1
    dut.rd_addr2.value = 2
    await Timer(1, units="ns")

    assert dut.rd_data1.value == 0x11111111, \
        f"Reg1 back-to-back write failed: expected 0x11111111, got 0x{int(dut.rd_data1.value):08X}"
    assert dut.rd_data2.value == 0x22222222, \
        f"Reg2 back-to-back write failed: expected 0x22222222, got 0x{int(dut.rd_data2.value):08X}"


@cocotb.test()
async def test_internal_write_forwarding(dut):
    """Pipeline support: same-cycle write/read should bypass wr_data on both read ports."""
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut)

    dut.bypass_en.value = 1
    dut.wr_en.value = 1
    dut.wr_addr.value = 5
    dut.wr_data.value = 0xDEADBEEF
    dut.rd_addr1.value = 5
    dut.rd_addr2.value = 5
    await Timer(1, units="ns")

    assert dut.rd_data1.value == 0xDEADBEEF, \
        f"Port1 bypass failed: expected 0xDEADBEEF, got 0x{int(dut.rd_data1.value):08X}"
    assert dut.rd_data2.value == 0xDEADBEEF, \
        f"Port2 bypass failed: expected 0xDEADBEEF, got 0x{int(dut.rd_data2.value):08X}"

    dut.wr_addr.value = 0
    dut.wr_data.value = 0xFFFFFFFF
    dut.rd_addr1.value = 0
    await Timer(1, units="ns")

    assert dut.rd_data1.value == 0, \
        f"x0 should not forward pending writes, got 0x{int(dut.rd_data1.value):08X}"

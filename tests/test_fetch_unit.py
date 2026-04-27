# Fetch Unit (IFU) Cocotb Test Suite
# Test-First: These tests should FAIL before Fetch Unit implementation

import cocotb
from cocotb.triggers import Timer


async def reset_dut(dut, cycles=5):
    """Reset the fetch unit"""
    dut.rst_n.value = 0
    for _ in range(cycles):
        dut.clk.value = 0
        await Timer(1, unit="ns")
        dut.clk.value = 1
        await Timer(1, unit="ns")
    dut.rst_n.value = 1
    dut.clk.value = 0
    await Timer(1, unit="ns")


@cocotb.test()
async def test_reset_pc_value(dut):
    """Test that PC resets to 0x0000_0000 after reset deassertion"""
    await reset_dut(dut)

    # After reset, PC should be 0x0000_0000
    assert dut.pc_if.value.to_unsigned() == 0x0000_0000, \
        f"PC should reset to 0x0000_0000, got {hex(dut.pc_if.value.to_unsigned())}"
    assert dut.imem_addr.value.to_unsigned() == 0x0000_0000, \
        f"imem_addr should be 0x0000_0000 after reset, got {hex(dut.imem_addr.value.to_unsigned())}"


@cocotb.test()
async def test_sequential_fetch(dut):
    """Test that PC increments by 4 each cycle during normal operation"""
    await reset_dut(dut)

    # Enable fetch
    dut.fetch_en.value = 1
    dut.redirect_valid.value = 0
    dut.stall_if.value = 0
    dut.flush_if.value = 0

    # Clock toggles to advance simulation
    # Wait for first increment (one full clock cycle)
    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")

    expected_pc = 0x0000_0004
    assert dut.pc_if.value.to_unsigned() == expected_pc, \
        f"PC should be {hex(expected_pc)} after one cycle, got {hex(dut.pc_if.value.to_unsigned())}"

    # Second cycle
    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")

    expected_pc = 0x0000_0008
    assert dut.pc_if.value.to_unsigned() == expected_pc, \
        f"PC should be {hex(expected_pc)} after two cycles, got {hex(dut.pc_if.value.to_unsigned())}"


@cocotb.test()
async def test_redirect_handling(dut):
    """Test that redirect_valid=1 sets PC to redirect_pc"""
    await reset_dut(dut)

    # Set up redirect
    dut.fetch_en.value = 1
    dut.stall_if.value = 0
    dut.flush_if.value = 0
    dut.redirect_valid.value = 1
    dut.redirect_pc.value = 0x0000_1234

    # Clock to take effect
    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")

    expected_pc = 0x0000_1234
    assert dut.pc_if.value.to_unsigned() == expected_pc, \
        f"PC should be redirect_pc {hex(expected_pc)}, got {hex(dut.pc_if.value.to_unsigned())}"


@cocotb.test()
async def test_stall_behavior(dut):
    """Test that stall_if=1 freezes PC"""
    await reset_dut(dut)

    # Enable fetch and let PC advance to 0x4
    dut.fetch_en.value = 1
    dut.redirect_valid.value = 0
    dut.stall_if.value = 0
    dut.flush_if.value = 0

    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")
    pc_after_one = dut.pc_if.value.to_unsigned()

    # Now stall
    dut.stall_if.value = 1
    pc_before_stall = dut.pc_if.value.to_unsigned()

    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")

    assert dut.pc_if.value.to_unsigned() == pc_before_stall, \
        f"PC should hold at {hex(pc_before_stall)} during stall, got {hex(dut.pc_if.value.to_unsigned())}"


@cocotb.test()
async def test_flush_behavior(dut):
    """Test that flush_if=1 sets instr_valid_if=0"""
    await reset_dut(dut)

    # Enable fetch
    dut.fetch_en.value = 1
    dut.redirect_valid.value = 0
    dut.stall_if.value = 0
    dut.flush_if.value = 0

    # Let it run normally first
    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")

    # Now assert flush and clock to sample it
    dut.flush_if.value = 1
    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")

    assert dut.instr_valid_if.value == 0, \
        f"instr_valid_if should be 0 during flush, got {dut.instr_valid_if.value}"


@cocotb.test()
async def test_redirect_priority_over_stall(dut):
    """Test that redirect_valid=1 with stall_if=1 should redirect (not stall)"""
    await reset_dut(dut)

    # Set up both redirect and stall
    dut.fetch_en.value = 1
    dut.redirect_valid.value = 1
    dut.redirect_pc.value = 0x0000_BEEF
    dut.stall_if.value = 1
    dut.flush_if.value = 0

    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")

    expected_pc = 0x0000_BEEF
    assert dut.pc_if.value.to_unsigned() == expected_pc, \
        f"PC should be redirect_pc {hex(expected_pc)} even with stall, got {hex(dut.pc_if.value.to_unsigned())}"


@cocotb.test()
async def test_redirect_priority_over_increment(dut):
    """Test that redirect_valid=1 takes priority over pc+4"""
    await reset_dut(dut)

    # Let PC advance first
    dut.fetch_en.value = 1
    dut.redirect_valid.value = 0
    dut.stall_if.value = 0
    dut.flush_if.value = 0

    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")
    pc_before = dut.pc_if.value.to_unsigned()

    # Now assert redirect
    dut.redirect_valid.value = 1
    dut.redirect_pc.value = 0x0000_CAFE

    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")

    expected_pc = 0x0000_CAFE
    assert dut.pc_if.value.to_unsigned() == expected_pc, \
        f"PC should be redirect_pc {hex(expected_pc)}, got {hex(dut.pc_if.value.to_unsigned())}"


@cocotb.test()
async def test_imem_addr_mirrors_pc(dut):
    """Test that imem_addr reflects the current PC value"""
    await reset_dut(dut)

    dut.fetch_en.value = 1
    dut.redirect_valid.value = 0
    dut.stall_if.value = 0
    dut.flush_if.value = 0

    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")

    pc_value = dut.pc_if.value.to_unsigned()
    imem_value = dut.imem_addr.value.to_unsigned()

    assert imem_value == pc_value, \
        f"imem_addr {hex(imem_value)} should mirror pc_if {hex(pc_value)}"
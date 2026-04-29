# LSU Cocotb Test Suite
# Test-First: These tests should FAIL before LSU implementation

import cocotb
from cocotb.triggers import Timer, RisingEdge


async def reset_dut(dut, cycles=5):
    """Reset the LSU"""
    dut.lsu_valid.value = 0
    dut.is_load.value = 0
    dut.is_store.value = 0
    dut.funct3.value = 0b010
    dut.addr_base.value = 0
    dut.addr_offs.value = 0
    dut.store_data.value = 0
    dut.dmem_rdata.value = 0
    dut.dmem_ready.value = 0
    dut.rst_n.value = 0
    for _ in range(cycles):
        dut.clk.value = 0
        await Timer(1, units="ns")
        dut.clk.value = 1
        await Timer(1, units="ns")
    dut.rst_n.value = 1
    dut.clk.value = 0
    await Timer(1, units="ns")


async def clock_tick(dut):
    """Single clock cycle"""
    dut.clk.value = 0
    await Timer(1, units="ns")
    dut.clk.value = 1
    await Timer(1, units="ns")
    dut.clk.value = 0
    await Timer(1, units="ns")


@cocotb.test()
async def test_load_operation(dut):
    """Test load operation sets correct signals (US1)"""
    await reset_dut(dut)

    # Set up load request
    dut.lsu_valid.value = 1
    dut.is_load.value = 1
    dut.is_store.value = 0
    dut.addr_base.value = 0x1000
    dut.addr_offs.value = 0x0020
    dut.store_data.value = 0
    dut.dmem_rdata.value = 0xDEADBEEF
    dut.dmem_ready.value = 1

    # Wait for handshake
    await Timer(1, units="ns")

    # Should assert dmem_valid when dmem_ready=1
    assert dut.dmem_valid.value == 1, f"dmem_valid should be 1, got {dut.dmem_valid.value}"
    # Address should be base + offset
    assert dut.dmem_addr.value == 0x1020, f"dmem_addr should be 0x1020, got {hex(dut.dmem_addr.value)}"
    # Should not write
    assert dut.dmem_we.value == 0, f"dmem_we should be 0 for load, got {dut.dmem_we.value}"


@cocotb.test()
async def test_store_operation(dut):
    """Test store operation sets correct signals (US1)"""
    await reset_dut(dut)

    # Set up store request
    dut.lsu_valid.value = 1
    dut.is_load.value = 0
    dut.is_store.value = 1
    dut.addr_base.value = 0x2000
    dut.addr_offs.value = 0x0010
    dut.store_data.value = 0xCAFEBABE
    dut.dmem_rdata.value = 0
    dut.dmem_ready.value = 1

    await Timer(1, units="ns")

    # Should assert dmem_valid when dmem_ready=1
    assert dut.dmem_valid.value == 1, f"dmem_valid should be 1, got {dut.dmem_valid.value}"
    # Address should be base + offset
    assert dut.dmem_addr.value == 0x2010, f"dmem_addr should be 0x2010, got {hex(dut.dmem_addr.value)}"
    # Should write
    assert dut.dmem_we.value == 1, f"dmem_we should be 1 for store, got {dut.dmem_we.value}"
    # Write data should match
    assert dut.dmem_wdata.value == 0xCAFEBABE, f"dmem_wdata should be 0xCAFEBABE, got {hex(dut.dmem_wdata.value)}"


@cocotb.test()
async def test_effective_address_generation(dut):
    """Test effective address equals base + offset (SC-001)"""
    await reset_dut(dut)

    dut.lsu_valid.value = 1
    dut.is_load.value = 1
    dut.is_store.value = 0
    dut.addr_base.value = 0x10000000
    dut.addr_offs.value = 0x00001234
    dut.store_data.value = 0
    dut.dmem_rdata.value = 0
    dut.dmem_ready.value = 1

    await Timer(1, units="ns")

    expected_addr = 0x10000000 + 0x00001234
    assert dut.dmem_addr.value == expected_addr, f"dmem_addr should be {hex(expected_addr)}, got {hex(dut.dmem_addr.value)}"


@cocotb.test()
async def test_handshake_flow(dut):
    """Test handshake completes when dmem_ready=1 (US1)"""
    await reset_dut(dut)

    dut.lsu_valid.value = 1
    dut.is_load.value = 1
    dut.is_store.value = 0
    dut.addr_base.value = 0x1000
    dut.addr_offs.value = 0
    dut.store_data.value = 0
    dut.dmem_rdata.value = 0x12345678
    dut.dmem_ready.value = 1

    await clock_tick(dut)

    # After handshake, lsu_done should be 1
    assert dut.lsu_done.value == 1, f"lsu_done should be 1 after handshake, got {dut.lsu_done.value}"


@cocotb.test()
async def test_ready_late_behavior(dut):
    """Test backpressure: holds request when dmem_ready=0 (Edge Case)"""
    await reset_dut(dut)

    dut.lsu_valid.value = 1
    dut.is_load.value = 1
    dut.is_store.value = 0
    dut.addr_base.value = 0x1000
    dut.addr_offs.value = 0
    dut.store_data.value = 0
    dut.dmem_rdata.value = 0
    dut.dmem_ready.value = 0  # Memory not ready

    # Hold for several cycles
    for _ in range(5):
        await clock_tick(dut)
        assert dut.dmem_valid.value == 1, f"dmem_valid should stay asserted while waiting, got {dut.dmem_valid.value}"
        assert dut.lsu_stall.value == 1, f"lsu_stall should be 1 while waiting, got {dut.lsu_stall.value}"
        assert dut.dmem_addr.value == 0x1000, f"dmem_addr should hold at 0x1000, got {hex(int(dut.dmem_addr.value))}"

    # LSU should not complete while dmem_ready=0
    assert dut.lsu_done.value == 0, f"lsu_done should be 0 when dmem_ready=0, got {dut.lsu_done.value}"

    # Now dmem_ready=1
    dut.dmem_ready.value = 1
    await clock_tick(dut)

    # Should complete
    assert dut.lsu_done.value == 1, f"lsu_done should be 1 after dmem_ready=1, got {dut.lsu_done.value}"
    assert dut.lsu_stall.value == 0, f"lsu_stall should deassert after completion, got {dut.lsu_stall.value}"


@cocotb.test()
async def test_request_fields_hold_while_waiting(dut):
    """Pipeline support: held request fields must remain stable through ACT state."""
    await reset_dut(dut)

    dut.lsu_valid.value = 1
    dut.is_load.value = 0
    dut.is_store.value = 1
    dut.addr_base.value = 0x2000
    dut.addr_offs.value = 0x0010
    dut.store_data.value = 0xCAFEBABE
    dut.dmem_rdata.value = 0
    dut.dmem_ready.value = 0

    await clock_tick(dut)

    assert dut.dmem_valid.value == 1, f"dmem_valid should remain asserted in ACT, got {dut.dmem_valid.value}"
    assert dut.dmem_we.value == 1, f"dmem_we should remain asserted for held store, got {dut.dmem_we.value}"
    assert dut.dmem_addr.value == 0x2010, f"held address should be 0x2010, got {hex(int(dut.dmem_addr.value))}"
    assert dut.dmem_wdata.value == 0xCAFEBABE, f"held write data should be 0xCAFEBABE, got {hex(int(dut.dmem_wdata.value))}"

    dut.addr_base.value = 0x3000
    dut.addr_offs.value = 0x0020
    dut.store_data.value = 0x12345678
    await Timer(1, units="ns")

    assert dut.dmem_addr.value == 0x2010, f"held address changed unexpectedly to {hex(int(dut.dmem_addr.value))}"
    assert dut.dmem_wdata.value == 0xCAFEBABE, f"held write data changed unexpectedly to {hex(int(dut.dmem_wdata.value))}"


@cocotb.test()
async def test_misaligned_access_blocked(dut):
    """Test misaligned access is blocked (FR-007)"""
    await reset_dut(dut)

    dut.lsu_valid.value = 1
    dut.is_load.value = 1
    dut.is_store.value = 0
    dut.addr_base.value = 0x1000
    dut.addr_offs.value = 0x0001  # Results in dmem_addr[1:0] = 2'b01
    dut.store_data.value = 0
    dut.dmem_rdata.value = 0xDEADBEEF
    dut.dmem_ready.value = 1

    await Timer(1, units="ns")

    # Should block - no dmem_valid
    assert dut.dmem_valid.value == 0, f"dmem_valid should be 0 for misaligned, got {dut.dmem_valid.value}"
    # lsu_done should be 1 (completed without doing anything)
    assert dut.lsu_done.value == 1, f"lsu_done should be 1 for misaligned, got {dut.lsu_done.value}"
    # load_result should be 0
    assert dut.load_result.value == 0, f"load_result should be 0 for misaligned, got {hex(dut.load_result.value)}"


@cocotb.test()
async def test_misaligned_load_result_zero(dut):
    """Test misaligned load returns 0 (FR-007)"""
    await reset_dut(dut)

    dut.lsu_valid.value = 1
    dut.is_load.value = 1
    dut.is_store.value = 0
    dut.addr_base.value = 0x1000
    dut.addr_offs.value = 0x0003  # Misaligned
    dut.store_data.value = 0
    dut.dmem_rdata.value = 0xDEADBEEF  # Should NOT be returned
    dut.dmem_ready.value = 1

    await Timer(1, units="ns")

    assert dut.load_result.value == 0, f"load_result should be 0 for misaligned, got {hex(dut.load_result.value)}"


@cocotb.test()
async def test_aligned_access_proceeds(dut):
    """Test aligned access proceeds normally (FR-007)"""
    await reset_dut(dut)

    dut.lsu_valid.value = 1
    dut.is_load.value = 1
    dut.is_store.value = 0
    dut.addr_base.value = 0x1000
    dut.addr_offs.value = 0x0004  # Aligned: dmem_addr[1:0] = 2'b00
    dut.store_data.value = 0
    dut.dmem_rdata.value = 0xABCD1234
    dut.dmem_ready.value = 1

    await clock_tick(dut)

    # Should complete
    assert dut.lsu_done.value == 1, f"lsu_done should be 1 for aligned access, got {dut.lsu_done.value}"
    # load_result should have data
    assert dut.load_result.value == 0xABCD1234, f"load_result should be 0xABCD1234, got {hex(dut.load_result.value)}"

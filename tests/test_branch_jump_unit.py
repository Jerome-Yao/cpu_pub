# Branch/Jump Unit (BJU) Cocotb Test Suite
# Test-First: These tests should FAIL before BJU implementation

import cocotb
from cocotb.triggers import Timer


@cocotb.test()
async def test_jal_target(dut):
    """Test JAL target: redirect_pc = pc_curr + imm_j (T003)"""
    dut.pc_curr.value = 0x0040_0000
    dut.imm_j.value = 0x0000_1000
    dut.is_jal.value = 1
    dut.is_jalr.value = 0
    dut.is_branch.value = 0
    dut.branch_taken.value = 0

    await Timer(1, units="ns")

    assert dut.redirect_valid.value == 1, f"JAL: redirect_valid should be 1, got {dut.redirect_valid.value}"
    expected_pc = 0x0040_0000 + 0x0000_1000
    assert dut.redirect_pc.value.integer == expected_pc, f"JAL: expected {hex(expected_pc)}, got {hex(dut.redirect_pc.value.integer)}"


@cocotb.test()
async def test_jal_link_pc(dut):
    """Test JAL link_pc = pc_curr + 4 (T004)"""
    dut.pc_curr.value = 0x0040_0000
    dut.imm_j.value = 0x0000_1000
    dut.is_jal.value = 1
    dut.is_jalr.value = 0
    dut.is_branch.value = 0

    await Timer(1, units="ns")

    expected_link = 0x0040_0000 + 4
    assert dut.link_pc.value.integer == expected_link, f"JAL link: expected {hex(expected_link)}, got {hex(dut.link_pc.value.integer)}"


@cocotb.test()
async def test_jalr_target_with_bitmask(dut):
    """Test JALR target: redirect_pc = (rs1_val + imm_i) & ~1 (T005)"""
    dut.pc_curr.value = 0x0040_0000
    dut.rs1_val.value = 0x0040_2000
    dut.imm_i.value = 0x0000_1000
    dut.is_jal.value = 0
    dut.is_jalr.value = 1
    dut.is_branch.value = 0

    await Timer(1, units="ns")

    assert dut.redirect_valid.value == 1, f"JALR: redirect_valid should be 1, got {dut.redirect_valid.value}"
    raw_target = 0x0040_2000 + 0x0000_1000
    expected_pc = raw_target & 0xFFFF_FFFE
    assert dut.redirect_pc.value.integer == expected_pc, f"JALR: expected {hex(expected_pc)}, got {hex(dut.redirect_pc.value.integer)}"


@cocotb.test()
async def test_jalr_bit0_masking(dut):
    """Test JALR bit0 masking when target is odd (T005 edge case)"""
    dut.pc_curr.value = 0x0040_0000
    dut.rs1_val.value = 0x0040_2000
    dut.imm_i.value = 0x0000_0001
    dut.is_jal.value = 0
    dut.is_jalr.value = 1
    dut.is_branch.value = 0

    await Timer(1, units="ns")

    raw_target = 0x0040_2000 + 0x0000_0001
    expected_pc = raw_target & 0xFFFF_FFFE
    assert dut.redirect_pc.value.integer == expected_pc, f"JALR bitmask: expected {hex(expected_pc)}, got {hex(dut.redirect_pc.value.integer)}"
    assert dut.redirect_pc.value.integer & 0x1 == 0, "JALR bit0 must be masked to 0"


@cocotb.test()
async def test_jalr_link_pc(dut):
    """Test JALR link_pc = pc_curr + 4 (T006)"""
    dut.pc_curr.value = 0x0040_0000
    dut.rs1_val.value = 0x0040_2000
    dut.imm_i.value = 0x0000_1000
    dut.is_jal.value = 0
    dut.is_jalr.value = 1
    dut.is_branch.value = 0

    await Timer(1, units="ns")

    expected_link = 0x0040_0000 + 4
    assert dut.link_pc.value.integer == expected_link, f"JALR link: expected {hex(expected_link)}, got {hex(dut.link_pc.value.integer)}"


@cocotb.test()
async def test_branch_taken_redirect(dut):
    """Test branch redirect when is_branch=1 && branch_taken=1 (T007)"""
    dut.pc_curr.value = 0x0040_0000
    dut.imm_b.value = 0xFFFF_F000
    dut.is_branch.value = 1
    dut.is_jal.value = 0
    dut.is_jalr.value = 0
    dut.branch_taken.value = 1

    await Timer(1, units="ns")

    assert dut.redirect_valid.value == 1, f"Branch taken: redirect_valid should be 1, got {dut.redirect_valid.value}"
    # 0xFFFF_F000 as signed 32-bit is -4096, so pc + (-4096) = 0x003F_F000
    expected_pc = 0x003F_F000
    assert dut.redirect_pc.value.integer == expected_pc, f"Branch taken: expected {hex(expected_pc)}, got {hex(dut.redirect_pc.value.integer)}"


@cocotb.test()
async def test_branch_not_taken_no_redirect(dut):
    """Test branch no-redirect when is_branch=1 && branch_taken=0 (T008)"""
    dut.pc_curr.value = 0x0040_0000
    dut.imm_b.value = 0xFFFF_F000
    dut.is_branch.value = 1
    dut.is_jal.value = 0
    dut.is_jalr.value = 0
    dut.branch_taken.value = 0

    await Timer(1, units="ns")

    assert dut.redirect_valid.value == 0, f"Branch not taken: redirect_valid should be 0, got {dut.redirect_valid.value}"


@cocotb.test()
async def test_auipc_plus_jal(dut):
    """Test auipc+jal scenario: large PC-relative offset (T009)"""
    dut.pc_curr.value = 0x0040_0000
    dut.imm_j.value = 0x0001_F000
    dut.is_jal.value = 1
    dut.is_jalr.value = 0
    dut.is_branch.value = 0

    await Timer(1, units="ns")

    assert dut.redirect_valid.value == 1, f"auipc+jal: redirect_valid should be 1"
    expected_pc = 0x0040_0000 + 0x0001_F000
    assert dut.redirect_pc.value.integer == expected_pc, f"auipc+jal: expected {hex(expected_pc)}, got {hex(dut.redirect_pc.value.integer)}"


@cocotb.test()
async def test_no_operation_default(dut):
    """Test default case: no operation selected, redirect_valid=0 (T015)"""
    dut.pc_curr.value = 0x0040_0000
    dut.rs1_val.value = 0x0040_2000
    dut.imm_i.value = 0x0000_1000
    dut.imm_b.value = 0xFFFF_F000
    dut.imm_j.value = 0x0000_1000
    dut.is_branch.value = 0
    dut.is_jal.value = 0
    dut.is_jalr.value = 0
    dut.branch_taken.value = 0

    await Timer(1, units="ns")

    assert dut.redirect_valid.value == 0, f"Default: redirect_valid should be 0, got {dut.redirect_valid.value}"

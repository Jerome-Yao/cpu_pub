# Writeback Mux (WBM-001) Cocotb Test Suite
# Test-First (TDD): These tests should FAIL before wb_mux implementation
# wb_sel: 3'b000=alu, 3'b001=lsu, 3'b010=link, 3'b011=acc, invalid=>0

import cocotb
from cocotb.triggers import Timer


# ── Valid selector tests ───────────────────────────────────

@cocotb.test()
async def test_wb_sel_alu(dut):
    """wb_sel=3'b000: alu_res selected"""
    dut.wb_sel.value = 0b000
    dut.alu_res.value = 0xDEADBEEF
    dut.lsu_res.value = 0xCAFEBABE
    dut.link_res.value = 0x12345678
    dut.acc_res.value = 0xABCD1234
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0xDEADBEEF, (
        f"wb_sel=000: expected 0xDEADBEEF, got 0x{dut.wb_data.value.integer:08X}"
    )
    assert dut.wb_valid.value == 1, (
        f"wb_sel=000: expected wb_valid=1, got {dut.wb_valid.value}"
    )


@cocotb.test()
async def test_wb_sel_lsu(dut):
    """wb_sel=3'b001: lsu_res selected"""
    dut.wb_sel.value = 0b001
    dut.alu_res.value = 0xDEADBEEF
    dut.lsu_res.value = 0xCAFEBABE
    dut.link_res.value = 0x12345678
    dut.acc_res.value = 0xABCD1234
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0xCAFEBABE, (
        f"wb_sel=001: expected 0xCAFEBABE, got 0x{dut.wb_data.value.integer:08X}"
    )
    assert dut.wb_valid.value == 1, (
        f"wb_sel=001: expected wb_valid=1, got {dut.wb_valid.value}"
    )


@cocotb.test()
async def test_wb_sel_link(dut):
    """wb_sel=3'b010: link_res selected"""
    dut.wb_sel.value = 0b010
    dut.alu_res.value = 0xDEADBEEF
    dut.lsu_res.value = 0xCAFEBABE
    dut.link_res.value = 0x12345678
    dut.acc_res.value = 0xABCD1234
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0x12345678, (
        f"wb_sel=010: expected 0x12345678, got 0x{dut.wb_data.value.integer:08X}"
    )
    assert dut.wb_valid.value == 1, (
        f"wb_sel=010: expected wb_valid=1, got {dut.wb_valid.value}"
    )


@cocotb.test()
async def test_wb_sel_acc(dut):
    """wb_sel=3'b011: acc_res selected"""
    dut.wb_sel.value = 0b011
    dut.alu_res.value = 0xDEADBEEF
    dut.lsu_res.value = 0xCAFEBABE
    dut.link_res.value = 0x12345678
    dut.acc_res.value = 0xABCD1234
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0xABCD1234, (
        f"wb_sel=011: expected 0xABCD1234, got 0x{dut.wb_data.value.integer:08X}"
    )
    assert dut.wb_valid.value == 1, (
        f"wb_sel=011: expected wb_valid=1, got {dut.wb_valid.value}"
    )


# ── Invalid selector tests ─────────────────────────────────

@cocotb.test()
async def test_wb_sel_invalid_100(dut):
    """wb_sel=3'b100: invalid - output 0, wb_valid=0"""
    dut.wb_sel.value = 0b100
    dut.alu_res.value = 0xDEADBEEF
    dut.lsu_res.value = 0xCAFEBABE
    dut.link_res.value = 0x12345678
    dut.acc_res.value = 0xABCD1234
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0, (
        f"wb_sel=100: expected 0, got 0x{dut.wb_data.value.integer:08X}"
    )
    assert dut.wb_valid.value == 0, (
        f"wb_sel=100: expected wb_valid=0, got {dut.wb_valid.value}"
    )


@cocotb.test()
async def test_wb_sel_invalid_101(dut):
    """wb_sel=3'b101: invalid - output 0, wb_valid=0"""
    dut.wb_sel.value = 0b101
    dut.alu_res.value = 0xDEADBEEF
    dut.lsu_res.value = 0xCAFEBABE
    dut.link_res.value = 0x12345678
    dut.acc_res.value = 0xABCD1234
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0, (
        f"wb_sel=101: expected 0, got 0x{dut.wb_data.value.integer:08X}"
    )
    assert dut.wb_valid.value == 0, (
        f"wb_sel=101: expected wb_valid=0, got {dut.wb_valid.value}"
    )


@cocotb.test()
async def test_wb_sel_invalid_110(dut):
    """wb_sel=3'b110: invalid - output 0, wb_valid=0"""
    dut.wb_sel.value = 0b110
    dut.alu_res.value = 0xDEADBEEF
    dut.lsu_res.value = 0xCAFEBABE
    dut.link_res.value = 0x12345678
    dut.acc_res.value = 0xABCD1234
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0, (
        f"wb_sel=110: expected 0, got 0x{dut.wb_data.value.integer:08X}"
    )
    assert dut.wb_valid.value == 0, (
        f"wb_sel=110: expected wb_valid=0, got {dut.wb_valid.value}"
    )


@cocotb.test()
async def test_wb_sel_invalid_111(dut):
    """wb_sel=3'b111: invalid - output 0, wb_valid=0"""
    dut.wb_sel.value = 0b111
    dut.alu_res.value = 0xDEADBEEF
    dut.lsu_res.value = 0xCAFEBABE
    dut.link_res.value = 0x12345678
    dut.acc_res.value = 0xABCD1234
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0, (
        f"wb_sel=111: expected 0, got 0x{dut.wb_data.value.integer:08X}"
    )
    assert dut.wb_valid.value == 0, (
        f"wb_sel=111: expected wb_valid=0, got {dut.wb_valid.value}"
    )

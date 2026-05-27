# Writeback Mux (WBM-001) Cocotb Test Suite
# wb_sel: 3'b000=alu, 3'b001=lsu, 3'b010=link, 3'b011=acc, 3'b100=csr, invalid=>0

import cocotb
from cocotb.triggers import Timer


def drive_all_sources(dut):
    dut.alu_res.value  = 0xDEADBEEF
    dut.lsu_res.value  = 0xCAFEBABE
    dut.link_res.value = 0x12345678
    dut.acc_res.value  = 0xABCD1234
    dut.csr_res.value  = 0x55AA_55AA


# ── Valid selector tests ───────────────────────────────────

@cocotb.test()
async def test_wb_sel_alu(dut):
    """wb_sel=3'b000: alu_res selected"""
    dut.wb_sel.value = 0b000
    drive_all_sources(dut)
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0xDEADBEEF
    assert dut.wb_valid.value == 1


@cocotb.test()
async def test_wb_sel_lsu(dut):
    """wb_sel=3'b001: lsu_res selected"""
    dut.wb_sel.value = 0b001
    drive_all_sources(dut)
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0xCAFEBABE
    assert dut.wb_valid.value == 1


@cocotb.test()
async def test_wb_sel_link(dut):
    """wb_sel=3'b010: link_res selected"""
    dut.wb_sel.value = 0b010
    drive_all_sources(dut)
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0x12345678
    assert dut.wb_valid.value == 1


@cocotb.test()
async def test_wb_sel_acc(dut):
    """wb_sel=3'b011: acc_res selected"""
    dut.wb_sel.value = 0b011
    drive_all_sources(dut)
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0xABCD1234
    assert dut.wb_valid.value == 1


@cocotb.test()
async def test_wb_sel_csr(dut):
    """wb_sel=3'b100: csr_res selected (new path for CSR ops)"""
    dut.wb_sel.value = 0b100
    drive_all_sources(dut)
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0x55AA_55AA
    assert dut.wb_valid.value == 1


# ── Invalid selector tests ─────────────────────────────────

@cocotb.test()
async def test_wb_sel_invalid_101(dut):
    """wb_sel=3'b101: invalid - output 0, wb_valid=0"""
    dut.wb_sel.value = 0b101
    drive_all_sources(dut)
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0
    assert dut.wb_valid.value == 0


@cocotb.test()
async def test_wb_sel_invalid_110(dut):
    """wb_sel=3'b110: invalid - output 0, wb_valid=0"""
    dut.wb_sel.value = 0b110
    drive_all_sources(dut)
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0
    assert dut.wb_valid.value == 0


@cocotb.test()
async def test_wb_sel_invalid_111(dut):
    """wb_sel=3'b111: invalid - output 0, wb_valid=0"""
    dut.wb_sel.value = 0b111
    drive_all_sources(dut)
    await Timer(1, unit="ns")

    assert dut.wb_data.value.integer == 0
    assert dut.wb_valid.value == 0

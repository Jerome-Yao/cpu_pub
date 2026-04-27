# Controller Cocotb Test Suite
# Test-First (TDD): These tests should FAIL before controller implementation
# Covers and, sll, sra, lui, add, jal, jalr, auipc decode + invalid instruction

import cocotb
from cocotb.triggers import Timer


# Helper: build a RISC-V instruction from fields
def rv_instr(opcode, rd=0, rs1=0, rs2=0, funct3=0, funct7=0):
    return (funct7 << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode


# Helper: check all control outputs match expected
def check_ctrl(dut, exp_alu_op, exp_reg_write_en, exp_src2_is_imm, exp_ctrl_valid):
    alu_op = dut.alu_op.value.integer
    reg_write_en = dut.reg_write_en.value
    src2_is_imm = dut.src2_is_imm.value
    ctrl_valid = dut.ctrl_valid.value
    assert alu_op == exp_alu_op, f"alu_op: expected {exp_alu_op}, got {alu_op}"
    assert reg_write_en == exp_reg_write_en, f"reg_write_en: expected {exp_reg_write_en}, got {reg_write_en}"
    assert src2_is_imm == exp_src2_is_imm, f"src2_is_imm: expected {exp_src2_is_imm}, got {src2_is_imm}"
    assert ctrl_valid == exp_ctrl_valid, f"ctrl_valid: expected {exp_ctrl_valid}, got {ctrl_valid}"


@cocotb.test()
async def test_and_decode(dut):
    """and: alu_op=4'b0000, reg_write_en=1, src2_is_imm=1, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b0110011, funct3=0b111, funct7=0b0000000)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0000, 1, 1, 1)


@cocotb.test()
async def test_sll_decode(dut):
    """sll: alu_op=4'b0001, reg_write_en=1, src2_is_imm=1, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b0110011, funct3=0b001, funct7=0b0000000)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0001, 1, 1, 1)


@cocotb.test()
async def test_sra_decode(dut):
    """sra: alu_op=4'b0010, reg_write_en=1, src2_is_imm=1, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b0110011, funct3=0b101, funct7=0b0100000)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0010, 1, 1, 1)


@cocotb.test()
async def test_lui_decode(dut):
    """lui: reg_write_en=1, src2_is_imm=1, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b0110111)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0000, 1, 1, 1)


@cocotb.test()
async def test_add_decode(dut):
    """add: reg_write_en=1, src2_is_imm=1, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b0110011, funct3=0b000, funct7=0b0000000)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0000, 1, 1, 1)


@cocotb.test()
async def test_jal_decode(dut):
    """jal: reg_write_en=1, src2_is_imm=0, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b1101111)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0000, 1, 0, 1)


@cocotb.test()
async def test_jalr_decode(dut):
    """jalr: reg_write_en=1, src2_is_imm=0, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b1100111, funct3=0b000)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0000, 1, 0, 1)


@cocotb.test()
async def test_auipc_decode(dut):
    """auipc: reg_write_en=1, src2_is_imm=1, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b0010111)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0000, 1, 1, 1)


@cocotb.test()
async def test_invalid_decode(dut):
    """Invalid instruction: ctrl_valid=0"""
    dut.instr.value = rv_instr(0b0000000)
    await Timer(1, unit="ns")
    ctrl_valid = dut.ctrl_valid.value
    assert ctrl_valid == 0, f"ctrl_valid: expected 0 for invalid opcode, got {ctrl_valid}"

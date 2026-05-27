# Controller Cocotb Test Suite
# Tests controller decode output signals for RISC-V instructions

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


def check_acc(dut, exp_acc_valid, exp_acc_op):
    acc_valid = dut.acc_valid.value
    acc_op = dut.acc_op.value.integer
    assert acc_valid == exp_acc_valid, f"acc_valid: expected {exp_acc_valid}, got {acc_valid}"
    assert acc_op == exp_acc_op, f"acc_op: expected {exp_acc_op}, got {acc_op}"


def check_mdu(dut, exp_mdu_valid, exp_mdu_op):
    mdu_valid = dut.mdu_valid.value
    mdu_op = dut.mdu_op.value.integer
    assert mdu_valid == exp_mdu_valid, f"mdu_valid: expected {exp_mdu_valid}, got {mdu_valid}"
    assert mdu_op == exp_mdu_op, f"mdu_op: expected {exp_mdu_op}, got {mdu_op}"


@cocotb.test()
async def test_and_decode(dut):
    """and: alu_op=4'b0000, reg_write_en=1, src2_is_imm=0, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b0110011, funct3=0b111, funct7=0b0000000)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0000, 1, 0, 1)


@cocotb.test()
async def test_sll_decode(dut):
    """sll: alu_op=4'b0101, reg_write_en=1, src2_is_imm=0, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b0110011, funct3=0b001, funct7=0b0000000)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0101, 1, 0, 1)


@cocotb.test()
async def test_sra_decode(dut):
    """sra: alu_op=4'b0111, reg_write_en=1, src2_is_imm=0, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b0110011, funct3=0b101, funct7=0b0100000)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0111, 1, 0, 1)


@cocotb.test()
async def test_lui_decode(dut):
    """lui: alu_op=4'b1100, reg_write_en=1, src2_is_imm=1, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b0110111)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b1100, 1, 1, 1)


@cocotb.test()
async def test_add_decode(dut):
    """add: alu_op=4'b0011, reg_write_en=1, src2_is_imm=0, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b0110011, funct3=0b000, funct7=0b0000000)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0011, 1, 0, 1)


@cocotb.test()
async def test_jal_decode(dut):
    """jal: alu_op=4'b1110, reg_write_en=1, src2_is_imm=0, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b1101111)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b1110, 1, 0, 1)


@cocotb.test()
async def test_jalr_decode(dut):
    """jalr: alu_op=4'b1110, reg_write_en=1, src2_is_imm=0, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b1100111, funct3=0b000)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b1110, 1, 0, 1)


@cocotb.test()
async def test_auipc_decode(dut):
    """auipc: alu_op=4'b1101, reg_write_en=1, src2_is_imm=1, ctrl_valid=1"""
    dut.instr.value = rv_instr(0b0010111)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b1101, 1, 1, 1)


@cocotb.test()
async def test_invalid_decode(dut):
    """Invalid instruction: ctrl_valid=0"""
    dut.instr.value = rv_instr(0b0000000)
    await Timer(1, unit="ns")
    ctrl_valid = dut.ctrl_valid.value
    assert ctrl_valid == 0, f"ctrl_valid: expected 0 for invalid opcode, got {ctrl_valid}"
    check_acc(dut, 0, 0)
    check_mdu(dut, 0, 0)


@cocotb.test()
async def test_acc_popcount_decode(dut):
    """custom-0 popcount8: writeback enabled and acc_op extracted from instr[31:28]"""
    instr = (0b0010 << 28) | (1 << 15) | (2 << 7) | 0x0B
    dut.instr.value = instr
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0000, 1, 0, 1)
    check_acc(dut, 1, 0b0010)
    check_mdu(dut, 0, 0)


@cocotb.test()
async def test_rv32m_decode_all_funct3_values(dut):
    """RV32M: funct7=0000001 under OP opcode asserts mdu_valid and maps funct3."""
    for funct3 in range(8):
        dut.instr.value = rv_instr(0b0110011, rd=3, rs1=1, rs2=2, funct3=funct3, funct7=0b0000001)
        await Timer(1, unit="ns")
        check_ctrl(dut, 0b0011, 1, 0, 1)
        check_acc(dut, 0, 0)
        check_mdu(dut, 1, funct3)


@cocotb.test()
async def test_rv32m_decode_does_not_disturb_rv32i(dut):
    """Regular R-type encodings must remain ALU instructions, not MDU instructions."""
    dut.instr.value = rv_instr(0b0110011, rd=3, rs1=1, rs2=2, funct3=0b000, funct7=0b0000000)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0011, 1, 0, 1)
    check_acc(dut, 0, 0)
    check_mdu(dut, 0, 0)

    dut.instr.value = rv_instr(0b0110011, rd=3, rs1=1, rs2=2, funct3=0b000, funct7=0b0100000)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0b0100, 1, 0, 1)
    check_acc(dut, 0, 0)
    check_mdu(dut, 0, 0)


@cocotb.test()
async def test_unsupported_rtype_funct7_remains_invalid(dut):
    """Unsupported OP/funct7 combinations must not alias into RV32M."""
    dut.instr.value = rv_instr(0b0110011, rd=3, rs1=1, rs2=2, funct3=0b000, funct7=0b0000010)
    await Timer(1, unit="ns")
    check_ctrl(dut, 0, 0, 0, 0)
    check_acc(dut, 0, 0)
    check_mdu(dut, 0, 0)

# Decode Unit Cocotb Test Suite
# Test-First (TDD): These tests should FAIL before decode_unit implementation
# Covers R, I, S, B, U, J type field extraction + invalid/unknown opcode handling

import cocotb
from cocotb.triggers import Timer


# Helper: build a RISC-V instruction from fields
def rv_instr(opcode, rd=0, rs1=0, rs2=0, funct3=0, funct7=0):
    return (funct7 << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode


@cocotb.test()
async def test_r_type_add(dut):
    """R-type add: opcode=0110011, rd=5, rs1=6, rs2=7, funct3=000, funct7=0000000"""
    dut.instr.value = rv_instr(0b0110011, rd=5, rs1=6, rs2=7, funct3=0b000, funct7=0b0000000)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 1, "R-type add: dec_valid should be 1"
    assert dut.opcode.value.integer == 0b0110011, f"opcode: expected 0b0110011, got {dut.opcode.value}"
    assert dut.rd_idx.value.integer == 5, f"rd_idx: expected 5, got {dut.rd_idx.value}"
    assert dut.rs1_idx.value.integer == 6, f"rs1_idx: expected 6, got {dut.rs1_idx.value}"
    assert dut.rs2_idx.value.integer == 7, f"rs2_idx: expected 7, got {dut.rs2_idx.value}"
    assert dut.funct3.value.integer == 0b000, f"funct3: expected 0, got {dut.funct3.value}"
    assert dut.funct7.value.integer == 0b0000000, f"funct7: expected 0, got {dut.funct7.value}"


@cocotb.test()
async def test_r_type_and(dut):
    """R-type and: funct3=111, funct7=0000000"""
    dut.instr.value = rv_instr(0b0110011, rd=5, rs1=6, rs2=7, funct3=0b111, funct7=0b0000000)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 1, "R-type and: dec_valid should be 1"
    assert dut.opcode.value.integer == 0b0110011
    assert dut.funct3.value.integer == 0b111, f"funct3: expected 7, got {dut.funct3.value}"
    assert dut.funct7.value.integer == 0b0000000


@cocotb.test()
async def test_r_type_sll(dut):
    """R-type sll: funct3=001, funct7=0000000"""
    dut.instr.value = rv_instr(0b0110011, rd=8, rs1=9, rs2=10, funct3=0b001, funct7=0b0000000)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 1
    assert dut.opcode.value.integer == 0b0110011
    assert dut.funct3.value.integer == 0b001
    assert dut.funct7.value.integer == 0b0000000
    assert dut.rd_idx.value.integer == 8
    assert dut.rs1_idx.value.integer == 9
    assert dut.rs2_idx.value.integer == 10


@cocotb.test()
async def test_r_type_sra(dut):
    """R-type sra: funct3=101, funct7=0100000"""
    dut.instr.value = rv_instr(0b0110011, rd=11, rs1=12, rs2=13, funct3=0b101, funct7=0b0100000)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 1
    assert dut.opcode.value.integer == 0b0110011
    assert dut.funct3.value.integer == 0b101
    assert dut.funct7.value.integer == 0b0100000


@cocotb.test()
async def test_i_type_addi(dut):
    """I-type addi: opcode=0010011, rd=5, rs1=6, funct3=000, imm_sel=000"""
    dut.instr.value = rv_instr(0b0010011, rd=5, rs1=6, funct3=0b000)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 1, "I-type addi: dec_valid should be 1"
    assert dut.opcode.value.integer == 0b0010011
    assert dut.rd_idx.value.integer == 5
    assert dut.rs1_idx.value.integer == 6
    assert dut.funct3.value.integer == 0b000
    assert dut.imm_sel.value.integer == 0b000, f"imm_sel: expected 0 (I-type), got {dut.imm_sel.value}"


@cocotb.test()
async def test_i_type_jalr(dut):
    """I-type jalr: opcode=1100111, funct3=000, imm_sel=000"""
    dut.instr.value = rv_instr(0b1100111, rd=1, rs1=2, funct3=0b000)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 1
    assert dut.opcode.value.integer == 0b1100111
    assert dut.funct3.value.integer == 0b000
    assert dut.imm_sel.value.integer == 0b000, f"imm_sel: expected 0 (I-type), got {dut.imm_sel.value}"


@cocotb.test()
async def test_s_type_sw(dut):
    """S-type sw: opcode=0100011, funct3=010, imm_sel=001"""
    dut.instr.value = rv_instr(0b0100011, rs1=6, rs2=7, funct3=0b010)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 1, "S-type sw: dec_valid should be 1"
    assert dut.opcode.value.integer == 0b0100011
    assert dut.funct3.value.integer == 0b010
    assert dut.imm_sel.value.integer == 0b001, f"imm_sel: expected 1 (S-type), got {dut.imm_sel.value}"


@cocotb.test()
async def test_s_type_sb(dut):
    """S-type sb: funct3=000, imm_sel=001"""
    dut.instr.value = rv_instr(0b0100011, rs1=6, rs2=7, funct3=0b000)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 1
    assert dut.opcode.value.integer == 0b0100011
    assert dut.funct3.value.integer == 0b000
    assert dut.imm_sel.value.integer == 0b001, f"imm_sel: expected 1 (S-type), got {dut.imm_sel.value}"


@cocotb.test()
async def test_b_type_beq(dut):
    """B-type beq: opcode=1100011, funct3=000, imm_sel=010"""
    dut.instr.value = rv_instr(0b1100011, rs1=4, rs2=5, funct3=0b000)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 1, "B-type beq: dec_valid should be 1"
    assert dut.opcode.value.integer == 0b1100011
    assert dut.funct3.value.integer == 0b000
    assert dut.imm_sel.value.integer == 0b010, f"imm_sel: expected 2 (B-type), got {dut.imm_sel.value}"


@cocotb.test()
async def test_b_type_bne(dut):
    """B-type bne: funct3=001, imm_sel=010"""
    dut.instr.value = rv_instr(0b1100011, rs1=4, rs2=5, funct3=0b001)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 1
    assert dut.opcode.value.integer == 0b1100011
    assert dut.funct3.value.integer == 0b001
    assert dut.imm_sel.value.integer == 0b010, f"imm_sel: expected 2 (B-type), got {dut.imm_sel.value}"


@cocotb.test()
async def test_u_type_lui(dut):
    """U-type lui: opcode=0110111, imm_sel=011"""
    dut.instr.value = rv_instr(0b0110111, rd=10)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 1, "U-type lui: dec_valid should be 1"
    assert dut.opcode.value.integer == 0b0110111
    assert dut.rd_idx.value.integer == 10
    assert dut.imm_sel.value.integer == 0b011, f"imm_sel: expected 3 (U-type), got {dut.imm_sel.value}"


@cocotb.test()
async def test_u_type_auipc(dut):
    """U-type auipc: opcode=0010111, imm_sel=011"""
    dut.instr.value = rv_instr(0b0010111, rd=15)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 1
    assert dut.opcode.value.integer == 0b0010111
    assert dut.rd_idx.value.integer == 15
    assert dut.imm_sel.value.integer == 0b011, f"imm_sel: expected 3 (U-type), got {dut.imm_sel.value}"


@cocotb.test()
async def test_j_type_jal(dut):
    """J-type jal: opcode=1101111, imm_sel=100"""
    dut.instr.value = rv_instr(0b1101111, rd=1)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 1, "J-type jal: dec_valid should be 1"
    assert dut.opcode.value.integer == 0b1101111
    assert dut.rd_idx.value.integer == 1
    assert dut.imm_sel.value.integer == 0b100, f"imm_sel: expected 4 (J-type), got {dut.imm_sel.value}"


@cocotb.test()
async def test_instr_valid_low(dut):
    """instr_valid=0: dec_valid=0, all outputs forced to zero"""
    dut.instr.value = rv_instr(0b0110011, rd=5, rs1=6, rs2=7, funct3=0b000, funct7=0b0000000)
    dut.instr_valid.value = 0
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 0, "instr_valid=0: dec_valid should be 0"
    assert dut.opcode.value.integer == 0, f"opcode: expected 0, got {dut.opcode.value}"
    assert dut.rd_idx.value.integer == 0, f"rd_idx: expected 0, got {dut.rd_idx.value}"
    assert dut.rs1_idx.value.integer == 0, f"rs1_idx: expected 0, got {dut.rs1_idx.value}"
    assert dut.rs2_idx.value.integer == 0, f"rs2_idx: expected 0, got {dut.rs2_idx.value}"
    assert dut.funct3.value.integer == 0, f"funct3: expected 0, got {dut.funct3.value}"
    assert dut.funct7.value.integer == 0, f"funct7: expected 0, got {dut.funct7.value}"
    assert dut.imm_sel.value.integer == 0b000, f"imm_sel: expected 0, got {dut.imm_sel.value}"


@cocotb.test()
async def test_unknown_opcode(dut):
    """Unknown opcode: dec_valid=0, imm_sel=000, all decoded outputs forced to zero"""
    # opcode 0b0000000 is not a valid RISC-V base opcode
    dut.instr.value = rv_instr(0b0000000, rd=5, rs1=6, rs2=7, funct3=0b000, funct7=0b0000000)
    dut.instr_valid.value = 1
    await Timer(1, unit="ns")

    assert dut.dec_valid.value == 0, "Unknown opcode: dec_valid should be 0"
    assert dut.opcode.value.integer == 0, f"opcode: expected 0, got {dut.opcode.value}"
    assert dut.rd_idx.value.integer == 0, f"rd_idx: expected 0, got {dut.rd_idx.value}"
    assert dut.rs1_idx.value.integer == 0, f"rs1_idx: expected 0, got {dut.rs1_idx.value}"
    assert dut.rs2_idx.value.integer == 0, f"rs2_idx: expected 0, got {dut.rs2_idx.value}"
    assert dut.funct3.value.integer == 0, f"funct3: expected 0, got {dut.funct3.value}"
    assert dut.funct7.value.integer == 0, f"funct7: expected 0, got {dut.funct7.value}"
    assert dut.imm_sel.value.integer == 0b000, f"imm_sel: expected 0, got {dut.imm_sel.value}"

# Immediate Generator (IMM-001) Cocotb Test Suite
# Test-First (TDD): These tests should FAIL before imm_gen implementation
# Encoding matches decode_unit: U=3'b011, J=3'b100
# I=3'b000, S=3'b001, B=3'b010, U=3'b011, J=3'b100

import cocotb
from cocotb.triggers import Timer


# Bit-manipulation helpers for RISC-V instruction construction
def sign_extend(value, bits):
    if value & (1 << (bits - 1)):
        return value | ((~0) << bits)
    return value


def build_i_type_instr(imm12, rs1=0, funct3=0, rd=0, opcode=0b0010011):
    return (imm12 << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode


def build_s_type_instr(imm12, rs1=0, rs2=0, funct3=0, opcode=0b0100011):
    imm_11_5 = (imm12 >> 5) & 0x7F
    imm_4_0 = imm12 & 0x1F
    return (imm_11_5 << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | (imm_4_0 << 7) | opcode


def build_b_type_instr(imm13, rs1=0, rs2=0, funct3=0, opcode=0b1100011):
    imm_12 = (imm13 >> 12) & 0x1
    imm_11 = (imm13 >> 11) & 0x1
    imm_10_5 = (imm13 >> 5) & 0x3F
    imm_4_1 = (imm13 >> 1) & 0xF
    return (imm_12 << 31) | (imm_10_5 << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | (imm_4_1 << 8) | (imm_11 << 7) | opcode


def build_u_type_instr(imm20, rd=0, opcode=0b0110111):
    return (imm20 << 12) | (rd << 7) | opcode


def build_j_type_instr(imm21, rd=0, opcode=0b1101111):
    # RISC-V J-type: imm[20|10:1|11|19:12] -> instr[31|30:21|20|19:12|0]
    # Mask each field to exact width to prevent Python integer overflow
    # (Python integers are arbitrary precision; Verilog truncates each field to declared width)
    imm_20    = ((imm21 >> 20) & 0x1) << 31
    imm_10_1  = ((imm21 >>  1) & 0x3FF) << 21
    imm_11    = ((imm21 >> 11) & 0x1) << 20
    imm_19_12 = ((imm21 >> 12) & 0xFF) << 12
    return imm_20 | imm_10_1 | imm_11 | imm_19_12 | (rd << 7) | opcode


# ── I-type tests ──────────────────────────────────────────

@cocotb.test()
async def test_itype_positive(dut):
    """I-type: imm_sel=3'b000, positive immediate"""
    imm_val = 0x555
    dut.instr.value = build_i_type_instr(imm_val)
    dut.imm_sel.value = 0b000
    await Timer(1, unit="ns")

    expected = sign_extend(imm_val, 12) & 0xFFFFFFFF
    assert dut.imm_out.value.integer == expected, (
        f"I-type positive: expected 0x{expected:08X}, got 0x{dut.imm_out.value.integer:08X}"
    )


@cocotb.test()
async def test_itype_negative(dut):
    """I-type: imm_sel=3'b000, negative immediate (sign-extension)"""
    imm_val = 0xFFF  # -1
    dut.instr.value = build_i_type_instr(imm_val)
    dut.imm_sel.value = 0b000
    await Timer(1, unit="ns")

    expected = sign_extend(imm_val, 12) & 0xFFFFFFFF  # 0xFFFFFFFF
    assert dut.imm_out.value.integer == expected, (
        f"I-type negative: expected 0x{expected:08X} (sign-extended), got 0x{dut.imm_out.value.integer:08X}"
    )


@cocotb.test()
async def test_itype_max_positive(dut):
    """I-type: imm_sel=3'b000, max positive (0x7FF)"""
    imm_val = 0x7FF
    dut.instr.value = build_i_type_instr(imm_val)
    dut.imm_sel.value = 0b000
    await Timer(1, unit="ns")

    expected = 0x000007FF
    assert dut.imm_out.value.integer == expected, (
        f"I-type max+: expected 0x{expected:08X}, got 0x{dut.imm_out.value.integer:08X}"
    )


# ── S-type tests ──────────────────────────────────────────

@cocotb.test()
async def test_stype_positive(dut):
    """S-type: imm_sel=3'b001, positive immediate"""
    imm_val = 0x555
    dut.instr.value = build_s_type_instr(imm_val)
    dut.imm_sel.value = 0b001
    await Timer(1, unit="ns")

    expected = sign_extend(imm_val, 12) & 0xFFFFFFFF
    assert dut.imm_out.value.integer == expected, (
        f"S-type positive: expected 0x{expected:08X}, got 0x{dut.imm_out.value.integer:08X}"
    )


@cocotb.test()
async def test_stype_negative(dut):
    """S-type: imm_sel=3'b001, negative immediate (sign-extension)"""
    imm_val = 0xFFF  # -1
    dut.instr.value = build_s_type_instr(imm_val)
    dut.imm_sel.value = 0b001
    await Timer(1, unit="ns")

    expected = sign_extend(imm_val, 12) & 0xFFFFFFFF  # 0xFFFFFFFF
    assert dut.imm_out.value.integer == expected, (
        f"S-type negative: expected 0x{expected:08X} (sign-extended), got 0x{dut.imm_out.value.integer:08X}"
    )


# ── B-type tests ──────────────────────────────────────────

@cocotb.test()
async def test_btype_positive(dut):
    """B-type: imm_sel=3'b010, positive branch offset"""
    imm_val = 0x400  # +1024
    dut.instr.value = build_b_type_instr(imm_val)
    dut.imm_sel.value = 0b010
    await Timer(1, unit="ns")

    expected = sign_extend(imm_val, 13) & 0xFFFFFFFF
    assert dut.imm_out.value.integer == expected, (
        f"B-type positive: expected 0x{expected:08X}, got 0x{dut.imm_out.value.integer:08X}"
    )


@cocotb.test()
async def test_btype_negative(dut):
    """B-type: imm_sel=3'b010, negative branch offset (sign-extension)"""
    imm_val = 0x1FFC  # -4 in 13-bit
    dut.instr.value = build_b_type_instr(imm_val)
    dut.imm_sel.value = 0b010
    await Timer(1, unit="ns")

    expected = sign_extend(imm_val, 13) & 0xFFFFFFFF  # 0xFFFFFFFC
    assert dut.imm_out.value.integer == expected, (
        f"B-type negative: expected 0x{expected:08X} (sign-extended), got 0x{dut.imm_out.value.integer:08X}"
    )


# ── U-type tests ──────────────────────────────────────────

@cocotb.test()
async def test_utype_small(dut):
    """U-type: imm_sel=3'b011, small immediate (left-shifted by 12)"""
    imm20 = 0x00001
    dut.instr.value = build_u_type_instr(imm20)
    dut.imm_sel.value = 0b011
    await Timer(1, unit="ns")

    expected = imm20 << 12  # 0x00001000
    assert dut.imm_out.value.integer == expected, (
        f"U-type small: expected 0x{expected:08X}, got 0x{dut.imm_out.value.integer:08X}"
    )


@cocotb.test()
async def test_utype_large(dut):
    """U-type: imm_sel=3'b011, large immediate (upper 20 bits)"""
    imm20 = 0xABCDE
    dut.instr.value = build_u_type_instr(imm20)
    dut.imm_sel.value = 0b011
    await Timer(1, unit="ns")

    expected = imm20 << 12  # 0xABCDE000
    assert dut.imm_out.value.integer == expected, (
        f"U-type large: expected 0x{expected:08X}, got 0x{dut.imm_out.value.integer:08X}"
    )


# ── J-type tests ──────────────────────────────────────────

@cocotb.test()
async def test_jtype_positive(dut):
    """J-type: imm_sel=3'b100, positive jump offset"""
    imm_val = 0x4000  # +16384
    dut.instr.value = build_j_type_instr(imm_val)
    dut.imm_sel.value = 0b100
    await Timer(1, unit="ns")

    expected = sign_extend(imm_val, 21) & 0xFFFFFFFF
    assert dut.imm_out.value.integer == expected, (
        f"J-type positive: expected 0x{expected:08X}, got 0x{dut.imm_out.value.integer:08X}"
    )


@cocotb.test()
async def test_jtype_negative(dut):
    """J-type: imm_sel=3'b100, negative jump offset (sign-extension)"""
    # RISC-V J-type: -4 => encoded immediate = 0x8 (shifted left by 1)
    # imm21 = 0x8: bit20=0, bits[10:1]=0x4, bit11=0, bits[19:12]=0x0
    imm_val = 0x8  # -4 in encoded form
    dut.instr.value = build_j_type_instr(imm_val)
    dut.imm_sel.value = 0b100
    await Timer(1, unit="ns")

    # sign_extend(0x8, 21) -> 0xFFFFFFF8 (-8 in 32-bit)
    expected = sign_extend(imm_val, 21) & 0xFFFFFFFF  # 0xFFFFFFF8
    assert dut.imm_out.value.integer == expected, (
        f"J-type negative: expected 0x{expected:08X} (sign-extended), got 0x{dut.imm_out.value.integer:08X}"
    )


# ── Invalid / boundary tests ──────────────────────────────

@cocotb.test()
async def test_invalid_sel_101(dut):
    """Invalid imm_sel=3'b101: output must be 0"""
    dut.instr.value = build_i_type_instr(0x555)
    dut.imm_sel.value = 0b101
    await Timer(1, unit="ns")
    assert dut.imm_out.value.integer == 0, (
        f"imm_sel=101: expected 0, got 0x{dut.imm_out.value.integer:08X}"
    )


@cocotb.test()
async def test_invalid_sel_110(dut):
    """Invalid imm_sel=3'b110: output must be 0"""
    dut.instr.value = build_u_type_instr(0xABCDE)
    dut.imm_sel.value = 0b110
    await Timer(1, unit="ns")
    assert dut.imm_out.value.integer == 0, (
        f"imm_sel=110: expected 0, got 0x{dut.imm_out.value.integer:08X}"
    )


@cocotb.test()
async def test_invalid_sel_111(dut):
    """Invalid imm_sel=3'b111: output must be 0"""
    dut.instr.value = build_j_type_instr(0x100)
    dut.imm_sel.value = 0b111
    await Timer(1, unit="ns")
    assert dut.imm_out.value.integer == 0, (
        f"imm_sel=111: expected 0, got 0x{dut.imm_out.value.integer:08X}"
    )


@cocotb.test()
async def test_zero_instr_all_types(dut):
    """All-zero instruction: verify each type produces 0"""
    dut.instr.value = 0x00000000
    for sel in range(5):
        dut.imm_sel.value = sel
        await Timer(1, unit="ns")
        assert dut.imm_out.value.integer == 0, (
            f"Zero instr, imm_sel={sel}: expected 0, got 0x{dut.imm_out.value.integer:08X}"
        )

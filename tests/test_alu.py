# ALU Cocotb Test Suite
# Test-First: These tests should FAIL before ALU implementation

import cocotb
from cocotb.triggers import Timer


async def reset_dut(dut, cycles=5):
    """Reset the ALU"""
    dut.rst_n.value = 0
    for _ in range(cycles):
        dut.clk.value = 0
        await Timer(1, units="ns")
        dut.clk.value = 1
        await Timer(1, units="ns")
    dut.rst_n.value = 1
    dut.clk.value = 0
    await Timer(1, units="ns")


@cocotb.test()
async def test_and_operation(dut):
    """Test AND operation (op_sel=4'b0000)"""
    await reset_dut(dut)

    dut.op_sel.value = 0b0000
    dut.src1.value = 0xF0F0_F0F0
    dut.src2.value = 0x0F0F_0F0F

    await Timer(1, units="ns")

    expected = 0x0000_0000
    assert dut.result.value.integer == expected, f"AND failed: expected {hex(expected)}, got {hex(dut.result.value.integer)}"
    assert dut.result_valid.value == 1


@cocotb.test()
async def test_and_simple(dut):
    """Test AND with simple values"""
    await reset_dut(dut)

    dut.op_sel.value = 0b0000
    dut.src1.value = 0b1100
    dut.src2.value = 0b1010

    await Timer(1, units="ns")

    expected = 0b1000
    assert dut.result.value.integer == expected, f"AND failed: expected {expected}, got {dut.result.value.integer}"


@cocotb.test()
async def test_sll_operation(dut):
    """Test SLL operation (op_sel=4'b0101)"""
    await reset_dut(dut)

    dut.op_sel.value = 0b0101
    dut.src1.value = 0x0000_0001
    dut.src2.value = 4

    await Timer(1, units="ns")

    expected = 0x0000_0010
    assert dut.result.value.integer == expected, f"SLL failed: expected {hex(expected)}, got {hex(dut.result.value.integer)}"
    assert dut.result_valid.value == 1


@cocotb.test()
async def test_sll_by_0(dut):
    """Test SLL with shift amount 0 (edge case)"""
    await reset_dut(dut)

    dut.op_sel.value = 0b0101
    dut.src1.value = 0xDEAD_BEEF
    dut.src2.value = 0

    await Timer(1, units="ns")

    expected = 0xDEAD_BEEF
    assert dut.result.value.integer == expected, f"SLL by 0 failed: expected {hex(expected)}, got {hex(dut.result.value.integer)}"


@cocotb.test()
async def test_sll_by_31(dut):
    """Test SLL with shift amount 31 (edge case)"""
    await reset_dut(dut)

    dut.op_sel.value = 0b0101
    dut.src1.value = 0x0000_0001
    dut.src2.value = 31

    await Timer(1, units="ns")

    expected = 0x8000_0000
    assert dut.result.value.integer == expected, f"SLL by 31 failed: expected {hex(expected)}, got {hex(dut.result.value.integer)}"


@cocotb.test()
async def test_sra_positive(dut):
    """Test SRA operation with positive number"""
    await reset_dut(dut)

    dut.op_sel.value = 0b0111
    dut.src1.value = 0x8000_0000
    dut.src2.value = 1

    await Timer(1, units="ns")

    expected = 0xC000_0000
    assert dut.result.value.integer == expected, f"SRA positive failed: expected {hex(expected)}, got {hex(dut.result.value.integer)}"
    assert dut.result_valid.value == 1


@cocotb.test()
async def test_sra_negative(dut):
    """Test SRA operation with negative input (sign extension verification)"""
    await reset_dut(dut)

    dut.op_sel.value = 0b0111
    dut.src1.value = 0xF000_0000  # Negative: MSB set
    dut.src2.value = 4

    await Timer(1, units="ns")

    # Arithmetic right shift of 0xF0000000 by 4 = 0xFF000000 (sign-extended)
    expected = 0xFF00_0000
    assert dut.result.value.integer == expected, f"SRA negative failed: expected {hex(expected)}, got {hex(dut.result.value.integer)}"


@cocotb.test()
async def test_sra_by_0(dut):
    """Test SRA with shift amount 0 (edge case)"""
    await reset_dut(dut)

    dut.op_sel.value = 0b0111
    dut.src1.value = 0xDEAD_BEEF
    dut.src2.value = 0

    await Timer(1, units="ns")

    expected = 0xDEAD_BEEF
    assert dut.result.value.integer == expected, f"SRA by 0 failed: expected {hex(expected)}, got {hex(dut.result.value.integer)}"


@cocotb.test()
async def test_invalid_op_sel(dut):
    """Test default case for invalid op_sel (result=0, result_valid=0)"""
    await reset_dut(dut)

    dut.op_sel.value = 0b1111
    dut.src1.value = 0xFFFF_FFFF
    dut.src2.value = 0xFFFF_FFFF

    await Timer(1, units="ns")

    assert dut.result.value.integer == 0, f"Invalid op_sel should give result=0, got {hex(dut.result.value.integer)}"
    assert dut.result_valid.value == 0, f"Invalid op_sel should give result_valid=0, got {dut.result_valid.value}"
# Fibonacci Unit Cocotb Test Suite
# Test-First: These tests should FAIL before fib_unit implementation
# FIB-001: Fibonacci accelerator unit tests

import cocotb
from cocotb.triggers import Timer


async def reset_dut(dut, cycles=5):
    """Reset the Fibonacci unit"""
    dut.run_en.value = 1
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


async def run_fib(dut, n: int, max_cycles: int = 100):
    """Run Fibonacci computation for index n.

    Returns:
        tuple: (result, err) - fib(n) and error flag
    """
    # Deassert all inputs first
    dut.acc_valid.value = 0
    dut.acc_op.value = 0
    dut.acc_src1.value = 0
    dut.acc_src2.value = 0
    dut.run_en.value = 1
    await clock_tick(dut)

    # Set up operation
    dut.acc_op.value = 0b0001  # FIB opcode
    dut.acc_src1.value = n
    dut.acc_valid.value = 1
    await clock_tick(dut)

    # Deassert acc_valid after one cycle
    dut.acc_valid.value = 0

    # Wait for acc_done (with timeout)
    for _ in range(max_cycles):
        await clock_tick(dut)
        if dut.acc_done.value == 1:
            result = int(dut.acc_result.value)
            err = int(dut.acc_err.value)
            return result, err

    # Timeout - test failure
    assert False, f"fib_unit timed out after {max_cycles} cycles for n={n}"


# ============================================================
# T003-T004: Base cases fib(0)=0, fib(1)=1
# ============================================================

@cocotb.test()
async def test_fib_n0(dut):
    """T003: fib(0) = 0"""
    await reset_dut(dut)
    result, err = await run_fib(dut, n=0)
    assert err == 0, f"fib(0): expected err=0, got {err}"
    assert result == 0, f"fib(0): expected 0, got {result}"


@cocotb.test()
async def test_fib_n1(dut):
    """T004: fib(1) = 1"""
    await reset_dut(dut)
    result, err = await run_fib(dut, n=1)
    assert err == 0, f"fib(1): expected err=0, got {err}"
    assert result == 1, f"fib(1): expected 1, got {result}"


# ============================================================
# T005: Directed cases fib(2)=1, fib(3)=2
# ============================================================

@cocotb.test()
async def test_fib_directed(dut):
    """T005: fib(2)=1, fib(3)=2"""
    await reset_dut(dut)
    result, err = await run_fib(dut, n=2)
    assert err == 0, f"fib(2): expected err=0, got {err}"
    assert result == 1, f"fib(2): expected 1, got {result}"

    result, err = await run_fib(dut, n=3)
    assert err == 0, f"fib(3): expected err=0, got {err}"
    assert result == 2, f"fib(3): expected 2, got {result}"


# ============================================================
# T006: fib(10)=55, fib(20)=6765
# ============================================================

@cocotb.test()
async def test_fib_n10(dut):
    """T006a: fib(10) = 55"""
    await reset_dut(dut)
    result, err = await run_fib(dut, n=10)
    assert err == 0, f"fib(10): expected err=0, got {err}"
    assert result == 55, f"fib(10): expected 55, got {result}"


@cocotb.test()
async def test_fib_n20(dut):
    """T006b: fib(20) = 6765"""
    await reset_dut(dut)
    result, err = await run_fib(dut, n=20)
    assert err == 0, f"fib(20): expected err=0, got {err}"
    assert result == 6765, f"fib(20): expected 6765, got {result}"


# ============================================================
# T007: Boundary case fib(47) = 2971215073
# ============================================================

@cocotb.test()
async def test_fib_boundary_n47(dut):
    """T007: fib(47) = 2971215073 (0xB11924E1)"""
    await reset_dut(dut)
    result, err = await run_fib(dut, n=47, max_cycles=100)
    assert err == 0, f"fib(47): expected err=0, got {err}"
    assert result == 2971215073, (
        f"fib(47): expected 2971215073 (0xB11924E1), "
        f"got {result} (0x{result:08X})"
    )


# ============================================================
# T008-T009: Overflow cases fib(48) and fib(100)
# ============================================================

@cocotb.test()
async def test_fib_overflow_n48(dut):
    """T008: fib(48) overflow → result=0xFFFFFFFF, acc_err=1"""
    await reset_dut(dut)
    result, err = await run_fib(dut, n=48, max_cycles=10)
    assert err == 1, f"fib(48): expected err=1 (overflow), got {err}"
    assert result == 0xFFFFFFFF, (
        f"fib(48): expected 0xFFFFFFFF, got 0x{result:08X}"
    )


@cocotb.test()
async def test_fib_overflow_n100(dut):
    """T009: fib(100) overflow → result=0xFFFFFFFF, acc_err=1"""
    await reset_dut(dut)
    result, err = await run_fib(dut, n=100, max_cycles=10)
    assert err == 1, f"fib(100): expected err=1 (overflow), got {err}"
    assert result == 0xFFFFFFFF, (
        f"fib(100): expected 0xFFFFFFFF, got 0x{result:08X}"
    )

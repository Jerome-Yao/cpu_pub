# Fibonacci Unit Quickstart

## Overview

This module implements a Fibonacci accelerator (FIB-001) for the RISC-V CPU project.

## Interface

```verilog
module fib_unit(
    input         clk,
    input         rst_n,
    input         acc_valid,
    input  [3:0]  acc_op,
    input  [31:0] acc_src1,
    input  [31:0] acc_src2,
    output reg    acc_done,
    output reg[31:0] acc_result,
    output reg    acc_err
);
```

## Operation

1. Set `acc_op = 4'b0001` to select Fibonacci operation
2. Set `acc_src1[7:0]` to the index `n` (unsigned)
3. Assert `acc_valid` to start computation
4. Wait for `acc_done` signal
5. Read result from `acc_result`
6. Check `acc_err` for overflow condition

## Fibonacci Values

| n | fib(n) |
|---|--------|
| 0 | 0 |
| 1 | 1 |
| 2 | 1 |
| 3 | 2 |
| 5 | 5 |
| 10 | 55 |
| 20 | 6765 |
| 47 | 2971215073 |

## Overflow Policy

- For `n > 47`: `acc_result = 32'hFFFF_FFFF`, `acc_err = 1`

## Test Commands

```bash
# Run unit tests
make SIM=icarus COCOTB_TEST_MODULES=test_fib_unit TOPLEVEL=fib_unit \
  VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fib_unit.v"

# Run assembly integration test
make test-asm-fib-acc
```

## Implementation Hints

1. Use iterative algorithm with two registers
2. Handle base cases n=0 and n=1 specially
3. Check overflow condition combinatorially at input
4. Drive `acc_done` when result is ready
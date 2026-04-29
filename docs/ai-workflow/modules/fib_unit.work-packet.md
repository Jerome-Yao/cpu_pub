# Fibonacci Unit Work Packet

## Header

- Packet ID: FIB-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: High

## 1. Scope

Implement Fibonacci accelerator behavior:
- input index `n`
- output `fib(n)`
- overflow and range policy aligned with architecture spec

## 2. Non-Scope

- Floating-point Fibonacci
- Arbitrary precision support
- Performance micro-optimizations beyond acceptance targets

## 3. Interface Contract

Inputs:
- clk
- rst_n
- acc_valid
- acc_op[3:0]
- acc_src1[31:0]
- acc_src2[31:0]

Outputs:
- acc_done
- acc_result[31:0]
- acc_err

Rules:
- Accelerator opcode map is frozen as: `4'b0001=fib`, `4'b0010=popcount8`, `4'b0011=fp16_classify`, `4'b0100=fp16_q34`.
- Fibonacci index source: `acc_src1[7:0]` (unsigned).
- For `n <= 47`: exact 32-bit result.
- For `n > 47`: `acc_result = 32'hFFFF_FFFF` and `acc_err = 1`.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fib_unit.v
- tests/test_fib_unit.py
- tests/asm/test_fib_acc.S

## 5. Task Pipeline

1. Create failing cocotb tests for base cases `n=0`, `n=1`.
2. Add directed tests for representative values (`n=2`, `n=10`, `n=20`, `n=47`).
3. Add overflow policy test (`n=48` and random values >47).
4. Implement Fibonacci datapath and done/err signaling.
5. Re-run unit tests and assembly scenario.
6. Submit execution report with boundary-case evidence.

## 6. Acceptance Checklist

- Base and directed Fibonacci values are correct.
- Overflow behavior for `n > 47` matches policy.
- `acc_done` and `acc_err` protocol is deterministic.
- All packet tests pass.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_fib_unit TOPLEVEL=fib_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fib_unit.v"
- make test-asm-fib-acc

## 8. Failure Handling

If official test vectors define a different overflow policy:
- Stop and request ACR update.
- Do not silently modify saturation or error behavior.

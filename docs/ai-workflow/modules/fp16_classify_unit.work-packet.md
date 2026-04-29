# FP16 Classify Unit Work Packet

## Header

- Packet ID: FP16C-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: High

## 1. Scope

Implement IEEE 754 binary16 type classification for 16-bit input:
- zero
- infinity
- NaN
- normalized
- denormalized

## 2. Non-Scope

- Full floating-point arithmetic
- Rounding mode support
- Signaling vs quiet NaN subtype reporting

## 3. Interface Contract

Inputs:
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
- FP16 payload input is `acc_src1[15:0]`.
- Field split: sign[15], exp[14:10], frac[9:0].
- Output type code in `acc_result[2:0]`:
  - `0`: +0 or -0
  - `1`: +inf or -inf
  - `2`: NaN
  - `3`: normalized
  - `4`: denormalized
- `acc_err` remains 0 for valid classify operation.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fp16_classify_unit.v
- tests/test_fp16_classify_unit.py
- tests/asm/test_fp16_classify_acc.S

## 5. Task Pipeline

1. Create failing tests for each output type code.
2. Add directed vectors for signed zeros, infinities, NaNs, subnormals, normals.
3. Add randomized bit-pattern smoke tests with software oracle.
4. Implement combinational classification logic.
5. Re-run packet tests and assembly scenario test.
6. Submit execution report with vector coverage table.

## 6. Acceptance Checklist

- All five classification codes are generated correctly.
- Signed zero and signed infinity classification are sign-insensitive per requirement.
- NaN detection follows exp-all-ones and frac-nonzero rule.
- Unit tests and scenario tests pass.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_fp16_classify_unit TOPLEVEL=fp16_classify_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fp16_classify_unit.v"
- make test-asm-fp16-classify-acc

## 8. Failure Handling

If official vectors define different NaN handling granularity:
- Stop and request ACR update.
- Do not add undocumented subtype encodings.

# FP16 to Q3.4 Unit Work Packet

## Header

- Packet ID: FP16Q-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: High

## 1. Scope

Implement conversion from IEEE 754 binary16 input to signed Q3.4 output:
- sign bit + 3-bit integer + 4-bit fraction
- negative outputs use two's complement
- saturating conversion policy

## 2. Non-Scope

- Generic fixed-point formats beyond Q3.4
- Configurable rounding modes
- Floating-point exception flags beyond packet interface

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
- FP16 input is `acc_src1[15:0]`.
- Q3.4 output is `acc_result[7:0]`; upper bits zero.
- Rounding policy: truncate toward zero.
- Overflow policy: saturate to representable Q3.4 range.
- Special mapping:
  - +inf -> `8'b0111_1111`
  - -inf -> `8'b1000_0000`
  - NaN  -> `8'b0000_0000`
- `acc_err` is 1 for NaN/inf inputs and 0 otherwise.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fp16_q34_unit.v
- tests/test_fp16_q34_unit.py
- tests/asm/test_fp16_q34_acc.S

## 5. Task Pipeline

1. Create failing tests for representative positive and negative normals.
2. Add boundary tests for saturation and underflow.
3. Add tests for NaN and +/-inf special mappings.
4. Add randomized tests against software reference converter.
5. Implement conversion logic and status signaling.
6. Re-run unit tests and assembly scenario test.
7. Submit execution report with mismatch analysis (if any).

## 6. Acceptance Checklist

- Positive and negative conversion values are correct.
- Negative output is two's complement encoded.
- Truncation and saturation policy are correctly implemented.
- NaN/inf mappings match architecture policy.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_fp16_q34_unit TOPLEVEL=fp16_q34_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fp16_q34_unit.v"
- make test-asm-fp16-q34-acc

## 8. Failure Handling

If official vectors conflict with truncate or saturation policy:
- Stop and raise ACR request.
- Do not change quantization policy without architecture update.

# Popcount8 Unit Work Packet

## Header

- Packet ID: POP8-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: High

## 1. Scope

Implement 8-bit population count unit:
- input is low 8 bits of source operand
- output is number of set bits in range 0..8

## 2. Non-Scope

- Wider popcount (16/32/64-bit)
- Prefix-sum style bit counting network optimization
- SIMD/vectorized count variants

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
- Popcount input is `acc_src1[7:0]`.
- `acc_result[3:0]` carries count value; upper bits must be zero.
- `acc_err` must be 0 for valid popcount operation.
- Single-cycle combinational completion is allowed.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/popcount8_unit.v
- tests/test_popcount8_unit.py
- tests/asm/test_popcount8_acc.S

## 5. Task Pipeline

1. Create failing tests for all-zero and all-one 8-bit inputs.
2. Add directed tests for mixed bit patterns.
3. Add randomized tests over 8-bit range.
4. Implement combinational popcount logic.
5. Re-run unit and assembly tests.
6. Submit execution report with coverage summary.

## 6. Acceptance Checklist

- Correct count for boundary inputs `0x00` and `0xFF`.
- Correct count for representative mixed patterns.
- Output width behavior is deterministic (upper bits zero).
- `acc_done` and `acc_err` behavior is valid.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_popcount8_unit TOPLEVEL=popcount8_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/popcount8_unit.v"
- make test-asm-popcount8-acc

## 8. Failure Handling

If accelerator opcode allocation conflicts with decode map:
- Stop and raise ACR request.
- Do not remap operation encoding locally.

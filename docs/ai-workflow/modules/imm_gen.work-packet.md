# Immediate Generator Work Packet

## Header

- Packet ID: IMM-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: High

## 1. Scope

Implement immediate generation for baseline instruction formats:
- I-type
- S-type
- B-type
- U-type
- J-type

## 2. Non-Scope

- Compressed instruction immediate formats
- Non-RISC-V custom immediate encodings
- Instruction legality checks

## 3. Interface Contract

Inputs:
- instr[31:0]
- imm_sel[2:0]

Outputs:
- imm_out[31:0]

Rules:
- Sign-extension and bit concatenation must follow RISC-V base encoding.
- U-type immediate left-shifts by 12 bits.
- Unknown `imm_sel` policy is frozen as `imm_out = 32'h0000_0000` (never hold previous output).

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/imm_gen.v
- tests/test_imm_gen.py

## 5. Task Pipeline

1. Create failing tests for each immediate type using known vectors.
2. Add edge tests for negative values and sign-extension boundaries.
3. Implement combinational immediate generation logic.
4. Re-run unit tests and decode-path smoke test.
5. Submit execution report with vector-to-output table.

## 6. Acceptance Checklist

- All immediate types generate correct 32-bit values.
- Sign-extension behavior is correct for negative immediates.
- Unknown selector handling is deterministic.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_imm_gen TOPLEVEL=imm_gen VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/imm_gen.v"

## 8. Failure Handling

If instruction encoding reference conflicts with course vector format:
- Stop and raise ACR request.
- Do not patch immediate bit layout ad hoc.

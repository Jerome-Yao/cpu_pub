# Decode Unit Work Packet

## Header

- Packet ID: DEC-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: High

## 1. Scope

Implement instruction field extraction and decoded operand metadata:
- opcode, rd, rs1, rs2, funct3, funct7 extraction
- immediate type selection hints
- instruction validity baseline classification

## 2. Non-Scope

- Control-signal truth table generation (owned by `controller`)
- Hazard detection policy
- Illegal instruction trap handling

## 3. Interface Contract

Inputs:
- instr[31:0]
- instr_valid

Outputs:
- dec_valid
- opcode[6:0]
- rd_idx[4:0]
- rs1_idx[4:0]
- rs2_idx[4:0]
- funct3[2:0]
- funct7[6:0]
- imm_sel[2:0]

Rules:
- If `instr_valid=0`, outputs must be deterministic and `dec_valid=0`.
- Immediate select encoding shared with `imm_gen` must follow architecture decode table.
- Unknown opcode handling policy is frozen as: `dec_valid=0`, `imm_sel=3'b000`, and all decoded index or funct outputs forced to zero.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v
- tests/test_decode_unit.py

## 5. Task Pipeline

1. Create failing tests for field extraction on R/I/S/B/U/J representative instructions.
2. Add tests for invalid/empty input behavior.
3. Implement extraction and immediate-select mapping.
4. Re-run unit tests and decode-controller integration smoke test.
5. Submit execution report with decode coverage matrix.

## 6. Acceptance Checklist

- Field extraction is bit-accurate.
- Immediate-type selection matches architecture decode contract.
- Invalid input behavior is deterministic.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_decode_unit TOPLEVEL=decode_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v"

## 8. Failure Handling

If immediate encoding map conflicts with controller assumptions:
- Stop and raise ACR request.
- Do not fork local immediate-select definitions.

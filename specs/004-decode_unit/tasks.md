# Tasks: decode_unit (DEC-001)

**Input**: Design documents from `/specs/004-decode_unit/`
**Prerequisites**: plan.md, spec.md (DEC-001 work packet), quickstart.md
**Tests**: TDD (write tests first per work packet requirement)

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1)
- Include exact file paths in descriptions

---

## Phase 1: Setup (Project Structure)

**Purpose**: Verify project structure matches plan

- [X] T001 Create test directory structure `tests/` if not present
- [X] T002 [P] Verify RTL location `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v` is accessible

---

## Phase 2: Foundational (Pre-requisites)

**Purpose**: No blocking pre-requisites for decode_unit - module is self-contained with standard decode interface already defined.

**Checkpoint**: Can proceed directly to User Story 1 implementation

---

## Phase 3: User Story 1 - Instruction Decode (DEC-001) 🎯 MVP

**Goal**: Implement instruction field extraction for RISC-V instructions (opcode, rd, rs1, rs2, funct3, funct7, imm_sel)

**Independent Test**: Run `test_decode_unit.py` - all tests pass

### Tests for User Story 1 (TDD - Write Tests FIRST) ⚠️

> **NOTE**: Per work packet DEC-001, tests MUST be written and FAIL before implementation

- [X] T003 [P] [US1] Create `tests/test_decode_unit.py` with failing test for R-type add instruction field extraction (opcode=0110011, rd=5, rs1=6, rs2=7, funct3=000, funct7=0000000)
- [X] T004 [P] [US1] Add failing test for R-type and instruction (funct3=111, funct7=0000000)
- [X] T005 [P] [US1] Add failing test for R-type sll instruction (funct3=001, funct7=0000000)
- [X] T006 [P] [US1] Add failing test for R-type sra instruction (funct3=101, funct7=0100000)
- [X] T007 [US1] Add failing test for I-type addi instruction (opcode=0010011, rd=5, rs1=6, funct3=000, imm_sel=000)
- [X] T008 [US1] Add failing test for I-type jalr instruction (opcode=1100111, funct3=000, imm_sel=000)
- [X] T009 [US1] Add failing test for S-type sw instruction (opcode=0100011, funct3=010, imm_sel=001)
- [X] T010 [US1] Add failing test for S-type sb instruction (funct3=000, imm_sel=001)
- [X] T011 [US1] Add failing test for B-type beq instruction (opcode=1100011, funct3=000, imm_sel=010)
- [X] T012 [US1] Add failing test for B-type bne instruction (funct3=001, imm_sel=010)
- [X] T013 [US1] Add failing test for U-type lui instruction (opcode=0110111, imm_sel=011)
- [X] T014 [US1] Add failing test for U-type auipc instruction (opcode=0010111, imm_sel=011)
- [X] T015 [US1] Add failing test for J-type jal instruction (opcode=1101111, imm_sel=100)
- [X] T016 [US1] Add failing test for invalid instruction when instr_valid=0 (expect dec_valid=0, all outputs forced to zero)
- [X] T017 [US1] Add failing test for unknown opcode handling (dec_valid=0, imm_sel=3'b000, all decoded index/funct outputs forced to zero)

### Implementation for User Story 1

- [X] T018 [P] [US1] Create `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v` with decode interface (instr, instr_valid → dec_valid, opcode, rd_idx, rs1_idx, rs2_idx, funct3, funct7, imm_sel)
- [X] T019 [US1] Implement opcode extraction: `opcode = instr[6:0]`
- [X] T020 [US1] Implement register index extraction: rd_idx=instr[11:7], rs1_idx=instr[19:15], rs2_idx=instr[24:20]
- [X] T021 [US1] Implement funct field extraction: funct3=instr[14:12], funct7=instr[31:25]
- [X] T022 [US1] Implement immediate select (imm_sel) encoding based on opcode:
  - 3'b000 = I-type (addi, jalr, lw)
  - 3'b001 = S-type (sb, sh, sw)
  - 3'b010 = B-type (beq, bne, blt, bge)
  - 3'b011 = U-type (lui, auipc)
  - 3'b100 = J-type (jal)
- [X] T023 [US1] Implement invalid input handling: when instr_valid=0, set dec_valid=0 and force all outputs to zero
- [X] T024 [US1] Implement unknown opcode handling: dec_valid=0, imm_sel=3'b000, all decoded indices/funct forced to zero

### Verification for User Story 1

- [X] T025 [US1] Run unit tests: `source .venv/bin/activate && make SIM=icarus COCOTB_TEST_MODULES=test_decode_unit TOPLEVEL=decode_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v"`
- [X] T026 [US1] Verify all cocotb tests pass (test_decode_unit.py)
- [X] T027 [US1] Verify imm_sel encoding matches architecture decode table per plan.md

**Checkpoint**: Decode unit fully functional and testable independently

---

## Phase 4: Polish & Cross-Cutting Concerns

- [X] T028 [P] Code cleanup: ensure industrial Verilog style with big-tech company comments
- [X] T029 Verify all file changes are within whitelist:
  - `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v`
  - `tests/test_decode_unit.py`
- [X] T030 [P] Generate execution report with decode coverage evidence

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies - can start immediately
- **Phase 2 (Foundational)**: None - decode_unit is self-contained
- **Phase 3 (US1)**: Tests T003-T017 MUST be written first and FAIL before implementation T018-T024
- **Phase 4 (Polish)**: After all implementation complete

### Critical Path

```
T003-T017 (write failing tests)
         ↓
T018-T024 (implement to make tests pass)
         ↓
T025-T027 (verify all tests pass)
         ↓
T028-T030 (polish and report)
```

### Parallel Opportunities

- T003, T004, T005, T006 can run in parallel (different R-type tests)
- T018 can start after T003-T006 (R-type tests written)
- T019, T020, T021 can run in parallel (field extraction modules)
- T028 and T030 can run in parallel (cleanup and report)

---

## Summary

| Metric | Value |
|--------|-------|
| Total Tasks | 30 |
| User Story 1 Tasks | 25 (T003-T027) |
| Parallelizable Tasks | 12 (marked [P]) |
| MVP Scope | T003-T017 (tests) + T018-T024 (implementation) + T025-T027 (verification) |

**Suggested MVP**: Complete Phase 3 (T003-T027) - Decode unit fully functional and verified with cocotb tests.
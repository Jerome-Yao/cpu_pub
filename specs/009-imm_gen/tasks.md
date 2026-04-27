# Tasks: imm_gen (IMM-001)

**Input**: Design documents from `/specs/009-imm_gen/`
**Prerequisites**: plan.md, imm_gen.work-packet.md
**Tests**: TDD (write tests first per work packet requirement)

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1)
- Include exact file paths in descriptions

---

## Phase 1: Setup (Project Structure)

**Purpose**: Verify project structure matches plan

- [ ] T001 Create test directory `tests/` if not present
- [ ] T002 [P] Verify RTL location `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/imm_gen.v` is accessible

---

## Phase 2: Foundational (Pre-requisites)

**Purpose**: No blocking pre-requisites for imm_gen - module is self-contained combinational logic.

**Checkpoint**: Can proceed directly to User Story 1 implementation

---

## Phase 3: User Story 1 - Immediate Generator (IMM-001) 🎯 MVP

**Goal**: Implement immediate generation for all 5 RISC-V immediate types (I/S/B/U/J)

**Independent Test**: Run `test_imm_gen.py` - all tests pass

### Tests for User Story 1 (TDD - Write Tests FIRST) ⚠️

> **NOTE**: Per work packet IMM-001, tests MUST be written and FAIL before implementation

- [ ] T003 [P] [US1] Create `tests/test_imm_gen.py` with failing test for I-type immediate (imm_sel=3'b000)
- [ ] T004 [P] [US1] Add failing test for S-type immediate (imm_sel=3'b001)
- [ ] T005 [US1] Add failing test for B-type immediate (imm_sel=3'b010)
- [ ] T006 [US1] Add failing test for U-type immediate (imm_sel=3'b011)
- [ ] T007 [US1] Add failing test for J-type immediate (imm_sel=3'b100)
- [ ] T008 [US1] Add failing test for negative I-type (sign-extension verification)
- [ ] T009 [US1] Add failing test for negative S-type (sign-extension verification)
- [ ] T010 [US1] Add failing test for negative B-type (sign-extension verification)
- [ ] T011 [US1] Add failing test for invalid imm_sel (3'b101+) returns 32'h0000_0000
- [ ] T012 [US1] Add failing test for boundary values (max positive, min negative for each type)

### Implementation for User Story 1

- [ ] T013 [P] [US1] Create `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/imm_gen.v` with interface (instr[31:0], imm_sel[2:0], imm_out[31:0])
- [ ] T014 [US1] Implement I-type: imm_out = {{20{instr[31]}}, instr[31:20]} when imm_sel=3'b000
- [ ] T015 [US1] Implement S-type: imm_out = {{20{instr[31]}}, instr[31:25], instr[11:7]} when imm_sel=3'b001
- [ ] T016 [US1] Implement B-type: imm_out = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0} when imm_sel=3'b010
- [ ] T017 [US1] Implement U-type: imm_out = {instr[31:12], 12'b0} when imm_sel=3'b011
- [ ] T018 [US1] Implement J-type: imm_out = {{11{instr[31]}}, instr[30:21], instr[19:12], instr[20], 1'b0} when imm_sel=3'b100
- [ ] T019 [US1] Implement default case: imm_out = 32'h0000_0000 for invalid imm_sel (3'b101+)
- [ ] T020 [US1] Ensure pure combinational logic (no registers)

### Verification for User Story 1

- [ ] T021 [US1] Run unit tests: `source .venv/bin/activate && make SIM=icarus COCOTB_TEST_MODULES=test_imm_gen TOPLEVEL=imm_gen VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/imm_gen.v"`
- [ ] T022 [US1] Verify all cocotb tests pass (test_imm_gen.py)
- [ ] T023 [US1] Verify sign-extension, all 5 types, and invalid selector cases all pass

**Checkpoint**: imm_gen fully functional and testable independently

---

## Phase 4: Polish & Cross-Cutting Concerns

- [ ] T024 [P] Code cleanup: ensure industrial Verilog style with big-tech company comments
- [ ] T025 Verify all file changes are within whitelist:
  - `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/imm_gen.v`
  - `tests/test_imm_gen.py`
- [ ] T026 Update PROGRESS.md to mark IMM-001 as implemented
- [ ] T027 [P] Generate execution report with vector-to-output evidence

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies - can start immediately
- **Phase 2 (Foundational)**: None - imm_gen is self-contained
- **Phase 3 (US1)**: Tests T003-T012 MUST be written first and FAIL before implementation T013-T020
- **Phase 4 (Polish)**: After all implementation complete

### Critical Path

```
T003-T012 (write failing tests)
         ↓
T013-T020 (implement to make tests pass)
         ↓
T021-T023 (verify all tests pass)
         ↓
T024-T027 (polish and report)
```

### Parallel Opportunities

- T003, T004, T005, T006, T007 can run in parallel (different immediate type tests)
- T008, T009, T010 can be written in parallel (sign-extension tests)
- T013 can run in parallel with T014, T015, T016, T017, T018 (interface before types)
- T024 and T026 can run in parallel (cleanup and progress update)

---

## Summary

| Metric | Value |
|--------|-------|
| Total Tasks | 27 |
| User Story 1 Tasks | 21 (T003-T023) |
| Parallelizable Tasks | 14 (marked [P]) |
| MVP Scope | T003-T012 (tests) + T013-T020 (implementation) + T021-T023 (verification) |

**Suggested MVP**: Complete Phase 3 (T003-T023) - imm_gen fully functional and verified with cocotb tests.

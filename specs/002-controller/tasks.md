# Tasks: controller (CTRL-001)

**Input**: Design documents from `/specs/002-controller/` and work packet from `docs/ai-workflow/modules/controller.work-packet.md`
**Prerequisites**: plan.md (template), work packet (CTRL-001)
**Tests**: TDD per work packet requirement

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to
- Include exact file paths in descriptions

---

## Phase 1: Setup (Project Structure)

**Purpose**: Verify project structure

- [ ] T001 Create test directory structure `tests/` if not present
- [ ] T002 [P] Verify RTL location `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v` is accessible

---

## Phase 2: Foundational (Pre-requisites)

**Purpose**: No blocking pre-requisites - controller is self-contained module with standard interface.

**Checkpoint**: Can proceed directly to User Story 1 implementation

---

## Phase 3: User Story 1 - Controller Decode (CTRL-001) 🎯 MVP

**Goal**: Implement instruction decode mapping to control signals for baseline RISC-V operations

**Independent Test**: Run `test_controller.py` - all tests pass

### Tests for User Story 1 (TDD - Write Tests FIRST) ⚠️

> **NOTE**: Per work packet CTRL-001, tests MUST be written and FAIL before implementation

- [ ] T003 [P] [US1] Create `tests/test_controller.py` with failing test for and instruction decode (alu_op=4'b0000, reg_write_en=1, src2_is_imm=1)
- [ ] T004 [P] [US1] Add failing test for sll instruction decode (alu_op=4'b0001)
- [ ] T005 [US1] Add failing test for sra instruction decode (alu_op=4'b0010)
- [ ] T006 [US1] Add failing test for lui+add combined flow marker
- [ ] T007 [US1] Add failing test for jal+auipc scenario control flow
- [ ] T008 [US1] Add failing test for jalr+auipc scenario control flow
- [ ] T009 [US1] Add failing test for invalid instruction (ctrl_valid=0 expected)

### Implementation for User Story 1

- [ ] T010 [P] [US1] Create `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v` with interface (instr[31:0], alu_op[3:0], reg_write_en, src2_is_imm, ctrl_valid)
- [ ] T011 [US1] Implement combinational decode logic for known instructions (and, sll, sra)
- [ ] T012 [US1] Implement decode for lui+add combined flow marker
- [ ] T013 [US1] Implement decode for jal+auipc combined scenario control flow
- [ ] T014 [US1] Implement decode for jalr+auipc combined scenario control flow
- [ ] T015 [US1] Ensure unsupported instruction sets ctrl_valid=0 without latch inference
- [ ] T016 [US1] Verify no latch inference (use default case in case statement)

### Verification for User Story 1

- [ ] T017 [US1] Run unit tests: `source .venv/bin/activate && make SIM=icarus COCOTB_TEST_MODULES=test_controller TOPLEVEL=controller VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v"`
- [ ] T018 [US1] Verify all controller tests pass (test_controller.py)
- [ ] T019 [US1] Verify instruction coverage summary shows all required instructions covered
- [ ] T020 [US1] Verify auipc+jump combined scenarios match expected control behavior

**Checkpoint**: Controller fully functional and testable independently

---

## Phase 4: Polish & Cross-Cutting Concerns

- [ ] T021 [P] Code cleanup: ensure industrial Verilog style with big-tech company comments
- [ ] T022 Verify all file changes are within whitelist:
  - `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v`
  - `tests/test_controller.py`
- [ ] T023 Update PROGRESS.md to mark CTRL-001 status
- [ ] T024 [P] Generate execution report with instruction coverage summary

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies - can start immediately
- **Phase 2 (Foundational)**: None - controller is self-contained
- **Phase 3 (US1)**: Tests T003-T009 MUST be written first and FAIL before implementation T010-T016
- **Phase 4 (Polish)**: After all implementation complete

### Critical Path

```
T003-T009 (write failing tests)
         ↓
T010-T016 (implement to make tests pass)
         ↓
T017-T020 (verify all tests pass)
         ↓
T021-T024 (polish and report)
```

### Parallel Opportunities

- T003, T004 can run in parallel (different instruction tests)
- T005, T006, T007, T008, T009 can be written in parallel (different instruction tests)
- T010, T011 can run in parallel (interface setup and basic decode)
- T021 and T023 can run in parallel (cleanup and progress update)

---

## Summary

| Metric | Value |
|--------|-------|
| Total Tasks | 24 |
| User Story 1 Tasks | 18 (T003-T020) |
| Parallelizable Tasks | 10 (marked [P]) |
| MVP Scope | T003-T009 (tests) + T010-T016 (implementation) + T017-T020 (verification) |

**Suggested MVP**: Complete Phase 3 (T003-T020) - Controller decode fully functional and verified with cocotb tests.

---

## RISC-V Instruction Decode Reference

### Operation Codes (from work packet)

| Instruction | alu_op | reg_write_en | src2_is_imm | ctrl_valid |
|-------------|--------|--------------|-------------|------------|
| and         | 4'b0000| 1            | 1           | 1          |
| sll         | 4'b0001| 1            | 1           | 1          |
| sra         | 4'b0010| 1            | 1           | 1          |
| lui         | N/A    | 1            | 1           | 1          |
| add         | N/A    | 1            | 1           | 1          |
| jal         | N/A    | 1            | 0           | 1          |
| jalr        | N/A    | 1            | 0           | 1          |
| auipc       | N/A    | 1            | 1           | 1          |
| invalid     | X      | 0            | X           | 0          |

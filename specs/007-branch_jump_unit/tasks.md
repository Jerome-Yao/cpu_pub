# Tasks: branch_jump_unit (BJU-001)

**Input**: Design documents from `/specs/007-branch_jump_unit/`
**Prerequisites**: plan.md, branch_jump_unit.work-packet.md
**Tests**: TDD (write tests first per work packet requirement)

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1)
- Include exact file paths in descriptions

---

## Phase 1: Setup (Project Structure)

**Purpose**: Verify project structure matches plan

- [X] T001 Create test directory `tests/asm/` if not present
- [X] T002 [P] Verify RTL location `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/branch_jump_unit.v` is accessible

---

## Phase 2: Foundational (Pre-requisites)

**Purpose**: No blocking pre-requisites - module is self-contained combinational logic.

**Checkpoint**: Can proceed directly to User Story 1 implementation

---

## Phase 3: User Story 1 - Branch/Jump Target Generation (BJU-001) 🎯 MVP

**Goal**: Implement branch and jump target generation for JAL, JALR, and branch-compare redirect

**Independent Test**: Run `test_branch_jump_unit.py` - all tests pass

### Tests for User Story 1 (TDD - Write Tests FIRST) ⚠️

> **NOTE**: Per work packet BJU-001, tests MUST be written and FAIL before implementation

- [X] T003 [P] [US1] Create `tests/test_branch_jump_unit.py` with failing test for JAL target (pc_curr + imm_j)
- [X] T004 [P] [US1] Add failing test for JAL link_pc = pc_curr + 4
- [X] T005 [US1] Add failing test for JALR target with bit0 masking: (rs1_val + imm_i) & ~1
- [X] T006 [US1] Add failing test for JALR link_pc = pc_curr + 4
- [X] T007 [US1] Add failing test for branch redirect when is_branch=1 && branch_taken=1
- [X] T008 [US1] Add failing test for branch no-redirect when is_branch=1 && branch_taken=0
- [X] T009 [US1] Add failing test for auipc+jal scenario (imm_j with PC-relative offset)

### Implementation for User Story 1

- [X] T010 [P] [US1] Create `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/branch_jump_unit.v` with interface:
  - Inputs: pc_curr[31:0], rs1_val[31:0], imm_i[31:0], imm_b[31:0], imm_j[31:0], is_branch, is_jal, is_jalr, branch_taken
  - Outputs: redirect_valid, redirect_pc[31:0], link_pc[31:0]
- [X] T011 [US1] Implement JAL logic: when is_jal=1, redirect_valid=1, redirect_pc = pc_curr + imm_j
- [X] T012 [US1] Implement JALR logic: when is_jalr=1, redirect_valid=1, redirect_pc = (rs1_val + imm_i) & 32'hFFFF_FFFE
- [X] T013 [US1] Implement branch redirect logic: when is_branch=1 && branch_taken=1, redirect_valid=1, redirect_pc = pc_curr + imm_b
- [X] T014 [US1] Implement link_pc = pc_curr + 32'd4 for both jal and jalr
- [X] T015 [US1] Implement default case: when no operation selected, redirect_valid=0

### Verification for User Story 1

- [X] T016 [US1] Run unit tests: `source .venv/bin/activate && make SIM=icarus COCOTB_TEST_MODULES=test_branch_jump_unit TOPLEVEL=branch_jump_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/branch_jump_unit.v"`
- [X] T017 [US1] Verify all cocotb tests pass (test_branch_jump_unit.py)
- [X] T018 [US1] Verify JALR bit0 masking is enforced per spec

**Checkpoint**: Branch/Jump unit fully functional and testable independently

---

## Phase 4: Assembly Integration Tests (Bonus)

**Purpose**: Optional assembly-level integration tests for auipc+jal and auipc+jalr

- [ ] T019 [P] Create `tests/asm/test_auipc_jal.S` assembly test if not present
- [ ] T020 [P] Create `tests/asm/test_auipc_jalr.S` assembly test if not present
- [ ] T021 Run assembly integration tests: `make test-asm-auipc-jal` and `make test-asm-auipc-jalr`

**Checkpoint**: branch_jump_unit can be called from RISC-V assembly code

---

## Phase 5: Polish & Cross-Cutting Concerns

- [X] T022 [P] Code cleanup: ensure industrial Verilog style with big-tech company comments
- [X] T023 Verify all file changes are within whitelist:
  - `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/branch_jump_unit.v`
  - `tests/test_branch_jump_unit.py`
  - `tests/asm/test_auipc_jal.S`
  - `tests/asm/test_auipc_jalr.S`
- [X] T024 Update PROGRESS.md to mark BJU-001 as implemented
- [X] T025 [P] Generate execution report with redirect coverage table

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies - can start immediately
- **Phase 2 (Foundational)**: None - BJU is self-contained combinational logic
- **Phase 3 (US1)**: Tests T003-T009 MUST be written first and FAIL before implementation T010-T015
- **Phase 4 (Assembly)**: Optional, after US1 complete
- **Phase 5 (Polish)**: After all implementation complete

### Critical Path

```
T003-T009 (write failing tests)
         ↓
T010-T015 (implement to make tests pass)
         ↓
T016-T018 (verify all tests pass)
         ↓
T022-T025 (polish and report)
```

### Parallel Opportunities

- T003, T004, T005, T006 can run in parallel (different operation tests)
- T007, T008, T009 can be written in parallel (branch/auipc edge cases)
- T010 can run in parallel with T011-T015 (interface before logic implementation)
- T019, T020 can run in parallel (assembly tests)
- T022 and T024 can run in parallel (cleanup and progress update)

---

## Summary

| Metric | Value |
|--------|-------|
| Total Tasks | 25 |
| User Story 1 Tasks | 16 (T003-T018) |
| Parallelizable Tasks | 11 (marked [P]) |
| MVP Scope | T003-T009 (tests) + T010-T015 (implementation) + T016-T018 (verification) |

**Suggested MVP**: Complete Phase 3 (T003-T018) - Branch/Jump unit fully functional and verified with cocotb tests.

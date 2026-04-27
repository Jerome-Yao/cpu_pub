# Tasks: fetch_unit (IFU-001)

**Input**: Design documents from `/specs/005-fetch_unit/`
**Prerequisites**: plan.md, fetch_unit.work-packet.md
**Tests**: TDD (write tests first per work packet requirement)

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1)
- Include exact file paths in descriptions

---

## Phase 1: Setup (Project Structure)

**Purpose**: Verify project structure matches plan

- [ ] T001 Create test directory `tests/` if not present
- [ ] T002 [P] Verify RTL location `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fetch_unit.v` is accessible

---

## Phase 2: Foundational (Pre-requisites)

**Purpose**: No blocking pre-requisites for fetch_unit - module is self-contained.

**Checkpoint**: Can proceed directly to User Story 1 implementation

---

## Phase 3: User Story 1 - Fetch Unit PC Control (IFU-001) 🎯 MVP

**Goal**: Implement instruction fetch unit with PC update, redirect, stall, and flush handling

**Independent Test**: Run `test_fetch_unit.py` - all tests pass

### Tests for User Story 1 (TDD - Write Tests FIRST) ⚠️

> **NOTE**: Per work packet IFU-001, tests MUST be written and FAIL before implementation

- [ ] T003 [P] [US1] Create `tests/test_fetch_unit.py` with failing test for reset PC behavior (PC=0x0000_0000 after reset)
- [ ] T004 [P] [US1] Add failing test for sequential fetch (PC increments by 4 each cycle)
- [ ] T005 [US1] Add failing test for redirect handling (redirect_valid=1 sets PC to redirect_pc)
- [ ] T006 [US1] Add failing test for stall behavior (stall_if=1 freezes PC)
- [ ] T007 [US1] Add failing test for flush behavior (flush_if=1 sets instr_valid_if=0)
- [ ] T008 [US1] Add failing test for redirect priority over stall (redirect_valid=1 with stall_if=1 should redirect)
- [ ] T009 [US1] Add failing test for redirect priority over normal (redirect_valid=1 takes priority over pc+4)

### Implementation for User Story 1

- [ ] T010 [P] [US1] Create `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fetch_unit.v` with interface (clk, rst_n, fetch_en, redirect_valid, redirect_pc[31:0], stall_if, flush_if, pc_if[31:0], instr_valid_if, imem_addr[31:0])
- [ ] T011 [US1] Implement PC register with async reset to 32'h0000_0000
- [ ] T012 [US1] Implement sequential increment: pc_if = pc_if + 4 when no redirect/stall
- [ ] T013 [US1] Implement redirect logic: when redirect_valid=1, next PC = redirect_pc (priority over stall and increment)
- [ ] T014 [US1] Implement stall logic: when stall_if=1, PC holds (no change)
- [ ] T015 [US1] Implement flush logic: when flush_if=1, instr_valid_if=0
- [ ] T016 [US1] Drive imem_addr to match active fetch PC
- [ ] T017 [US1] Ensure fetch_en gating behavior is correct

### Verification for User Story 1

- [ ] T018 [US1] Run unit tests: `source .venv/bin/activate && make SIM=icarus COCOTB_TEST_MODULES=test_fetch_unit TOPLEVEL=fetch_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fetch_unit.v"`
- [ ] T019 [US1] Verify all cocotb tests pass (test_fetch_unit.py)
- [ ] T020 [US1] Verify reset, redirect, stall, flush edge cases all pass

**Checkpoint**: Fetch unit fully functional and testable independently

---

## Phase 4: Polish & Cross-Cutting Concerns

- [ ] T021 [P] Code cleanup: ensure industrial Verilog style with big-tech company comments
- [ ] T022 Verify all file changes are within whitelist:
  - `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fetch_unit.v`
  - `tests/test_fetch_unit.py`
- [ ] T023 Update PROGRESS.md to mark IFU-001 as implemented
- [ ] T024 [P] Generate execution report with PC trace evidence

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies - can start immediately
- **Phase 2 (Foundational)**: None - fetch_unit is self-contained
- **Phase 3 (US1)**: Tests T003-T009 MUST be written first and FAIL before implementation T010-T017
- **Phase 4 (Polish)**: After all implementation complete

### Critical Path

```
T003-T009 (write failing tests)
         ↓
T010-T017 (implement to make tests pass)
         ↓
T018-T020 (verify all tests pass)
         ↓
T021-T024 (polish and report)
```

### Parallel Opportunities

- T003, T004 can run in parallel (reset and sequential tests)
- T005, T006, T007 can be written in parallel (redirect, stall, flush tests)
- T008, T009 can be written in parallel (priority tests)
- T010 can run in parallel with T011, T012, T013, T014 (interface before individual logic)
- T021 and T023 can run in parallel (cleanup and progress update)

---

## Summary

| Metric | Value |
|--------|-------|
| Total Tasks | 24 |
| User Story 1 Tasks | 18 (T003-T020) |
| Parallelizable Tasks | 12 (marked [P]) |
| MVP Scope | T003-T009 (tests) + T010-T017 (implementation) + T018-T020 (verification) |

**Suggested MVP**: Complete Phase 3 (T003-T020) - Fetch unit fully functional and verified with cocotb tests.

# Tasks: wb_mux (WBM-001)

**Input**: Design documents from `/specs/006-wb_mux/` and work packet from `docs/ai-workflow/modules/wb_mux.work-packet.md`
**Prerequisites**: plan.md, work packet (WBM-001)
**Tests**: TDD per work packet requirement

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to
- Include exact file paths in descriptions

---

## Phase 1: Setup (Project Structure)

**Purpose**: Verify project structure

- [ ] T001 Create test directory `tests/` if not present
- [ ] T002 [P] Verify RTL location `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/wb_mux.v` is accessible

---

## Phase 2: Foundational (Pre-requisites)

**Purpose**: No blocking pre-requisites - wb_mux is a pure combinational self-contained module.

**Checkpoint**: Can proceed directly to User Story 1 implementation

---

## Phase 3: User Story 1 - Writeback Mux (WBM-001) 🎯 MVP

**Goal**: Implement writeback source selection mux selecting between ALU, LSU, link, and accelerator results

**Independent Test**: Run `test_wb_mux.py` - all tests pass

### Tests for User Story 1 (TDD - Write Tests FIRST) ⚠️

> **NOTE**: Per work packet WBM-001, tests MUST be written and FAIL before implementation

- [ ] T003 [P] [US1] Create `tests/test_wb_mux.py` with failing test for wb_sel=3'b000 (alu_res selected)
- [ ] T004 [P] [US1] Add failing test for wb_sel=3'b001 (lsu_res selected)
- [ ] T005 [US1] Add failing test for wb_sel=3'b010 (link_res selected)
- [ ] T006 [US1] Add failing test for wb_sel=3'b011 (acc_res selected)
- [ ] T007 [US1] Add failing test for invalid wb_sel=3'b100 (wb_data=0, wb_valid=0)
- [ ] T008 [US1] Add failing test for invalid wb_sel=3'b101 (wb_data=0, wb_valid=0)
- [ ] T009 [US1] Add failing test for invalid wb_sel=3'b110 (wb_data=0, wb_valid=0)
- [ ] T010 [US1] Add failing test for invalid wb_sel=3'b111 (wb_data=0, wb_valid=0)

### Implementation for User Story 1

- [ ] T011 [P] [US1] Create `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/wb_mux.v` with interface (wb_sel[2:0], alu_res[31:0], lsu_res[31:0], link_res[31:0], acc_res[31:0], wb_data[31:0], wb_valid)
- [ ] T012 [US1] Implement combinational mux for wb_sel=3'b000 → alu_res
- [ ] T013 [US1] Implement mux case for wb_sel=3'b001 → lsu_res
- [ ] T014 [US1] Implement mux case for wb_sel=3'b010 → link_res
- [ ] T015 [US1] Implement mux case for wb_sel=3'b011 → acc_res
- [ ] T016 [US1] Implement default case for invalid wb_sel (>3'b011) → wb_data=0, wb_valid=0
- [ ] T017 [US1] Verify no latch inference (all outputs assigned in all paths)

### Verification for User Story 1

- [ ] T018 [US1] Run unit tests: `source .venv/bin/activate && make SIM=icarus COCOTB_TEST_MODULES=test_wb_mux TOPLEVEL=wb_mux VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/wb_mux.v"`
- [ ] T019 [US1] Verify all wb_mux tests pass (test_wb_mux.py)
- [ ] T020 [US1] Verify selector truth table: all 4 valid selectors + 4 invalid selectors covered

**Checkpoint**: Writeback mux fully functional and testable independently

---

## Phase 4: Polish & Cross-Cutting Concerns

- [ ] T021 [P] Code cleanup: ensure industrial Verilog style with big-tech company comments
- [ ] T022 Verify all file changes are within whitelist:
  - `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/wb_mux.v`
  - `tests/test_wb_mux.py`
- [ ] T023 Update PROGRESS.md to mark WBM-001 status
- [ ] T024 [P] Generate execution report with selector truth table evidence

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies - can start immediately
- **Phase 2 (Foundational)**: None - wb_mux is self-contained combinational module
- **Phase 3 (US1)**: Tests T003-T010 MUST be written first and FAIL before implementation T011-T017
- **Phase 4 (Polish)**: After all implementation complete

### Critical Path

```
T003-T010 (write failing tests)
         ↓
T011-T017 (implement to make tests pass)
         ↓
T018-T020 (verify all tests pass)
         ↓
T021-T024 (polish and report)
```

### Parallel Opportunities

- T003, T004, T005, T006 can run in parallel (valid selector tests)
- T007, T008, T009, T010 can run in parallel (invalid selector tests)
- T011-T016 can be written in parallel (each case is independent)
- T021 and T023 can run in parallel (cleanup and progress update)

---

## Summary

| Metric | Value |
|--------|-------|
| Total Tasks | 24 |
| User Story 1 Tasks | 18 (T003-T020) |
| Parallelizable Tasks | 14 (marked [P]) |
| MVP Scope | T003-T010 (tests) + T011-T017 (implementation) + T018-T020 (verification) |

**Suggested MVP**: Complete Phase 3 (T003-T020) - Writeback mux fully functional and verified with cocotb tests.

---

## wb_sel Selector Reference

| wb_sel | Source Selected | wb_valid |
|--------|-----------------|----------|
| 3'b000 | alu_res | 1 |
| 3'b001 | lsu_res | 1 |
| 3'b010 | link_res | 1 |
| 3'b011 | acc_res | 1 |
| 3'b100 | (invalid) | 0 |
| 3'b101 | (invalid) | 0 |
| 3'b110 | (invalid) | 0 |
| 3'b111 | (invalid) | 0 |

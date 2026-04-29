# Tasks: regfile (RF-001)

**Input**: Design documents from `/specs/003-regfile/`
**Prerequisites**: plan.md, regfile.work-packet.md
**Tests**: TDD (write tests first per work packet requirement)

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1)
- Include exact file paths in descriptions

---

## Phase 1: Setup (Project Structure)

**Purpose**: Verify project structure matches plan

- [X] T001 Create test directory `tests/` if not present
- [X] T002 [P] Verify RTL location `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v` is accessible

---

## Phase 2: Foundational (Pre-requisites)

**Purpose**: No blocking pre-requisites for regfile - module is self-contained.

**Checkpoint**: Can proceed directly to User Story 1 implementation

---

## Phase 3: User Story 1 - Register File (RF-001) 🎯 MVP

**Goal**: Implement 32x32 register file with 2 read ports, 1 write port, x0 hardwired to zero

**Independent Test**: Run `test_regfile.py` - all tests pass

### Tests for User Story 1 (TDD - Write Tests FIRST) ⚠️

> **NOTE**: Per work packet RF-001, tests MUST be written and FAIL before implementation

- [X] T003 [P] [US1] Create `tests/test_regfile.py` with failing test for reset values (all registers init to 0)
- [X] T004 [P] [US1] Add failing test for write and readback (write to reg, read same reg)
- [X] T005 [US1] Add failing test for x0 write ignore (write to x0, verify still reads 0)
- [X] T006 [US1] Add failing test for dual read ports (write to reg, read via both ports simultaneously)
- [X] T007 [US1] Add failing test for back-to-back writes edge case

### Implementation for User Story 1

- [X] T008 [P] [US1] Create `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v` with interface:
  - Inputs: clk, rst_n, rd_addr1[4:0], rd_addr2[4:0], wr_en, wr_addr[4:0], wr_data[31:0]
  - Outputs: rd_data1[31:0], rd_data2[31:0]
- [X] T009 [US1] Implement 32x32 register array (regs[31:1], regs[0] hardwired to 0)
- [X] T010 [US1] Implement combinational read logic for both ports (rd_data1, rd_data2)
- [X] T011 [US1] Implement sequential write logic on clk edge when wr_en=1
- [X] T012 [US1] Implement x0 ignore: when wr_addr==5'd0, ignore write operation
- [X] T013 [US1] Implement reset behavior per architecture spec (verify with spec if auto-reset or manual)

### Verification for User Story 1

- [X] T014 [US1] Run unit tests: `source .venv/bin/activate && make SIM=icarus COCOTB_TEST_MODULES=test_regfile TOPLEVEL=regfile VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v"` (PYTHONPATH=tests is set in Makefile)
- [X] T015 [US1] Verify all cocotb tests pass (test_regfile.py)
- [X] T016 [US1] Verify x0 always reads zero and write ignore behavior is correct

**Checkpoint**: Register file fully functional and testable independently

---

## Phase 4: Polish & Cross-Cutting Concerns

- [X] T017 [P] Code cleanup: ensure industrial Verilog style with big-tech company comments
- [X] T018 Verify all file changes are within whitelist:
  - `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v`
  - `tests/test_regfile.py`
- [X] T019 Update PROGRESS.md to mark RF-001 as implemented
- [X] T020 [P] Generate execution report with evidence

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies - can start immediately
- **Phase 2 (Foundational)**: None - regfile is self-contained
- **Phase 3 (US1)**: Tests T003-T007 MUST be written first and FAIL before implementation T008-T013
- **Phase 4 (Polish)**: After all implementation complete

### Critical Path

```
T003-T007 (write failing tests)
         ↓
T008-T013 (implement to make tests pass)
         ↓
T014-T016 (verify all tests pass)
         ↓
T017-T020 (polish and report)
```

### Parallel Opportunities

- T003, T004 can run in parallel (different test cases)
- T005, T006, T007 can be written in parallel (different edge case tests)
- T008 can run in parallel with T009-T012 (interface before register implementation)
- T017 and T019 can run in parallel (cleanup and progress update)

---

## Summary

| Metric | Value |
|--------|-------|
| Total Tasks | 20 |
| User Story 1 Tasks | 14 (T003-T016) |
| Parallelizable Tasks | 8 (marked [P]) |
| MVP Scope | T003-T007 (tests) + T008-T013 (implementation) + T014-T016 (verification) |

**Suggested MVP**: Complete Phase 3 (T003-T016) - Register file fully functional and verified with cocotb tests.

# Tasks: alu (ALU-001)

**Input**: Design documents from `/specs/001-alu/`
**Prerequisites**: plan.md, alu.work-packet.md
**Tests**: TDD (write tests first per work packet requirement)

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1)
- Include exact file paths in descriptions

---

## Phase 1: Setup (Project Structure)

**Purpose**: Verify project structure matches plan

- [ ] T001 Create test directory `tests/` if not present
- [ ] T002 [P] Verify RTL location `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v` is accessible

---

## Phase 2: Foundational (Pre-requisites)

**Purpose**: No blocking pre-requisites for ALU - module is self-contained combinational logic.

**Checkpoint**: Can proceed directly to User Story 1 implementation

---

## Phase 3: User Story 1 - ALU Operations (ALU-001) 🎯 MVP

**Goal**: Implement ALU with and, sll, sra operations per ALU-001 work packet

**Independent Test**: Run `test_alu.py` - all tests pass

### Tests for User Story 1 (TDD - Write Tests FIRST) ⚠️

> **NOTE**: Per work packet ALU-001, tests MUST be written and FAIL before implementation

- [ ] T003 [P] [US1] Create `tests/test_alu.py` with failing test for and operation (op_sel=4'b0000)
- [ ] T004 [P] [US1] Add failing test for sll operation (op_sel=4'b0001, shift amount from src2[4:0])
- [ ] T005 [US1] Add failing test for sra operation (op_sel=4'b0010, arithmetic right shift)
- [ ] T006 [US1] Add failing test for shift by 0 edge case
- [ ] T007 [US1] Add failing test for shift by 31 edge case
- [ ] T008 [US1] Add failing test for sra with negative input (sign extension verification)

### Implementation for User Story 1

- [ ] T009 [P] [US1] Create `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v` with interface (clk, rst_n, op_sel[3:0], src1[31:0], src2[31:0], result[31:0], result_valid)
- [ ] T010 [US1] Implement and operation: result = src1 & src2 when op_sel=4'b0000
- [ ] T011 [US1] Implement sll operation: result = src1 << src2[4:0] when op_sel=4'b0001
- [ ] T012 [US1] Implement sra operation: result = $signed(src1) >>> src2[4:0] when op_sel=4'b0010
- [ ] T013 [US1] Drive result_valid combinatorially based on op_sel validity
- [ ] T014 [US1] Add default case for invalid op_sel (result=0, result_valid=0)

### Verification for User Story 1

- [ ] T015 [US1] Run unit tests: `make SIM=icarus COCOTB_TEST_MODULES=test_alu TOPLEVEL=alu VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v"`
- [ ] T016 [US1] Verify all cocotb tests pass (test_alu.py)
- [ ] T017 [US1] Verify shift by 0, shift by 31, and negative sra cases produce correct results

**Checkpoint**: ALU fully functional and testable independently

---

## Phase 4: Polish & Cross-Cutting Concerns

- [ ] T018 [P] Code cleanup: ensure industrial Verilog style with big-tech company comments
- [ ] T019 Verify all file changes are within whitelist:
  - `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v`
  - `tests/test_alu.py`
  - `Makefile` (only if adding ALU test target)
- [ ] T020 Update PROGRESS.md to mark ALU-001 as implemented
- [ ] T021 [P] Generate execution report with evidence

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies - can start immediately
- **Phase 2 (Foundational)**: None - ALU is self-contained
- **Phase 3 (US1)**: Tests T003-T008 MUST be written first and FAIL before implementation T009-T014
- **Phase 4 (Polish)**: After all implementation complete

### Critical Path

```
T003-T008 (write failing tests)
         ↓
T009-T014 (implement to make tests pass)
         ↓
T015-T017 (verify all tests pass)
         ↓
T018-T021 (polish and report)
```

### Parallel Opportunities

- T003, T004, T005 can run in parallel (different operation tests)
- T006, T007, T008 can be written in parallel (different edge case tests)
- T009 can run in parallel with T010, T011, T012 (interface creation before operations)
- T018 and T020 can run in parallel (cleanup and progress update)

---

## Summary

| Metric | Value |
|--------|-------|
| Total Tasks | 21 |
| User Story 1 Tasks | 15 (T003-T017) |
| Parallelizable Tasks | 10 (marked [P]) |
| MVP Scope | T003-T008 (tests) + T009-T014 (implementation) + T015-T017 (verification) |

**Suggested MVP**: Complete Phase 3 (T003-T017) - ALU fully functional and verified with cocotb tests.

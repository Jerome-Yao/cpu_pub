# Tasks: fib_unit (FIB-001)

**Input**: Design documents from `/specs/010-fib_unit/`
**Prerequisites**: plan.md, spec.md (FIB-001 work packet), quickstart.md
**Tests**: TDD (write tests first per work packet requirement)

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1)
- Include exact file paths in descriptions

---

## Phase 1: Setup (Project Structure)

**Purpose**: Verify project structure matches plan

- [ ] T001 Create test directory structure `tests/asm/` if not present
- [ ] T002 [P] Verify RTL location `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fib_unit.v` is accessible

---

## Phase 2: Foundational (Pre-requisites)

**Purpose**: No blocking pre-requisites for fib_unit - module is self-contained with standard accelerator protocol already defined.

**Checkpoint**: Can proceed directly to User Story 1 implementation

---

## Phase 3: User Story 1 - Fibonacci Accelerator (FIB-001) 🎯 MVP

**Goal**: Implement Fibonacci accelerator returning fib(n) for n <= 47, overflow indicator for n > 47

**Independent Test**: Run `test_fib_unit.py` - all tests pass

### Tests for User Story 1 (TDD - Write Tests FIRST) ⚠️

> **NOTE**: Per work packet FIB-001, tests MUST be written and FAIL before implementation

- [ ] T003 [P] [US1] Create `tests/test_fib_unit.py` with failing test for fib(0)=0
- [ ] T004 [P] [US1] Add failing test for fib(1)=1 base case
- [ ] T005 [US1] Add failing test for fib(2)=1, fib(3)=2 directed cases
- [ ] T006 [US1] Add failing test for fib(10)=55 and fib(20)=6765
- [ ] T007 [US1] Add failing test for boundary case fib(47)=2971215073
- [ ] T008 [US1] Add failing test for overflow case fib(48) returns 0xFFFFFFFF with acc_err=1
- [ ] T009 [US1] Add failing test for random n>47 (e.g., n=100) overflow behavior

### Implementation for User Story 1

- [ ] T010 [P] [US1] Create `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fib_unit.v` with accelerator interface (clk, rst_n, acc_valid, acc_op, acc_src1, acc_src2, acc_done, acc_result, acc_err)
- [ ] T011 [US1] Implement overflow check at input: if acc_src1[7:0] > 47, set acc_err=1 and acc_result=32'hFFFF_FFFF combinatorially
- [ ] T012 [US1] Implement iterative Fibonacci algorithm for n <= 47 with two registers (fib_n, fib_nm1)
- [ ] T013 [US1] Implement state machine for multi-cycle execution tracking acc_valid edge
- [ ] T014 [US1] Drive acc_done when result is ready
- [ ] T015 [US1] Handle base cases n=0 and n=1 specially (return 0 and 1 respectively)

### Verification for User Story 1

- [ ] T016 [US1] Run unit tests: `source .venv/bin/activate && make SIM=icarus COCOTB_TEST_MODULES=test_fib_unit TOPLEVEL=fib_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fib_unit.v"`
- [ ] T017 [US1] Verify all cocotb tests pass (test_fib_unit.py)
- [ ] T018 [US1] Verify acc_done and acc_err protocol is deterministic per spec

**Checkpoint**: Fibonacci accelerator fully functional and testable independently

---

## Phase 4: Assembly Integration (Bonus)

**Purpose**: Optional assembly-level integration test

- [ ] T019 [P] Create `tests/asm/test_fib_acc.S` assembly test if not present
- [ ] T020 Run assembly integration test: `make test-asm-fib-acc`

**Checkpoint**: fib_unit can be called from RISC-V assembly code

---

## Phase 5: Polish & Cross-Cutting Concerns

- [ ] T021 [P] Code cleanup: ensure industrial Verilog style with big-tech company comments
- [ ] T022 Verify all file changes are within whitelist:
  - `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fib_unit.v`
  - `tests/test_fib_unit.py`
  - `tests/asm/test_fib_acc.S`
- [ ] T023 Update PROGRESS.md to mark FIB-001 as implemented
- [ ] T024 [P] Generate execution report with boundary-case evidence

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies - can start immediately
- **Phase 2 (Foundational)**: None - fib_unit is self-contained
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
T021-T024 (polish and report)
```

### Parallel Opportunities

- T003, T004 can run in parallel (different test cases)
- T005, T006, T007, T008, T009 can be written in parallel (different test cases)
- T010, T011 can run in parallel (interface and overflow check)
- T021 and T023 can run in parallel (cleanup and progress update)

---

## Summary

| Metric | Value |
|--------|-------|
| Total Tasks | 24 |
| User Story 1 Tasks | 16 (T003-T018) |
| Parallelizable Tasks | 9 (marked [P]) |
| MVP Scope | T003-T009 (tests) + T010-T015 (implementation) + T016-T018 (verification) |

**Suggested MVP**: Complete Phase 3 (T003-T018) - Fibonacci accelerator fully functional and verified with cocotb tests.

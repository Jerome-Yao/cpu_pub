# Tasks: lsu (LSU-001)

**Input**: Design documents from `/specs/008-lsu/`
**Prerequisites**: plan.md, lsu.work-packet.md
**Tests**: TDD (write tests first per work packet requirement)

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1)
- Include exact file paths in descriptions

---

## Phase 1: Setup (Project Structure)

**Purpose**: Verify project structure matches plan

- [ ] T001 Create test directory `tests/` if not present
- [ ] T002 [P] Verify RTL location `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/lsu.v` is accessible

---

## Phase 2: Foundational (Pre-requisites)

**Purpose**: No blocking pre-requisites for LSU - module is self-contained.

**Checkpoint**: Can proceed directly to User Story 1 implementation

---

## Phase 3: User Story 1 - Load/Store Unit (LSU-001) 🎯 MVP

**Goal**: Implement LSU with memory address generation, load/store handshake, and alignment checking

**Independent Test**: Run `test_lsu.py` - all tests pass

### Tests for User Story 1 (TDD - Write Tests FIRST) ⚠️

> **NOTE**: Per work packet LSU-001, tests MUST be written and FAIL before implementation

- [ ] T003 [P] [US1] Create `tests/test_lsu.py` with failing test for load operation (is_load=1, lsu_valid=1)
- [ ] T004 [P] [US1] Add failing test for store operation (is_store=1, lsu_valid=1)
- [ ] T005 [US1] Add failing test for effective address generation (dmem_addr = addr_base + addr_offs)
- [ ] T006 [US1] Add failing test for handshake flow (dmem_ready=1 completes request, lsu_done=1)
- [ ] T007 [US1] Add failing test for ready-late behavior (dmem_ready=0 holds request until ready)
- [ ] T008 [US1] Add failing test for misaligned access blocking (dmem_addr[1:0] != 2'b00 blocks access)
- [ ] T009 [US1] Add failing test for misaligned load result (load_result=0 when misaligned)
- [ ] T010 [US1] Add failing test for aligned access (dmem_addr[1:0] = 2'b00 allows normal access)

### Implementation for User Story 1

- [ ] T011 [P] [US1] Create `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/lsu.v` with interface (clk, rst_n, lsu_valid, is_load, is_store, addr_base[31:0], addr_offs[31:0], store_data[31:0], dmem_rdata[31:0], dmem_ready, lsu_done, load_result[31:0], dmem_valid, dmem_we, dmem_addr[31:0], dmem_wdata[31:0])
- [ ] T012 [US1] Implement effective address generation: dmem_addr = addr_base + addr_offs
- [ ] T013 [US1] Implement load path: when is_load=1, drive dmem_valid=1 and capture dmem_rdata to load_result when dmem_ready=1
- [ ] T014 [US1] Implement store path: when is_store=1, drive dmem_valid=1, dmem_we=1, and dmem_wdata=store_data
- [ ] T015 [US1] Implement handshake logic: lsu_done asserts when dmem_ready=1, completes transaction
- [ ] T016 [US1] Implement misaligned access blocking: when dmem_addr[1:0] != 2'b00, set dmem_valid=0, lsu_done=1, load_result=0
- [ ] T017 [US1] Ensure aligned access (dmem_addr[1:0] = 2'b00) proceeds normally

### Verification for User Story 1

- [ ] T018 [US1] Run unit tests: `source .venv/bin/activate && make SIM=icarus COCOTB_TEST_MODULES=test_lsu TOPLEVEL=lsu VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/lsu.v"`
- [ ] T019 [US1] Verify all cocotb tests pass (test_lsu.py)
- [ ] T020 [US1] Verify load, store, handshake, and alignment edge cases all pass

**Checkpoint**: LSU fully functional and testable independently

---

## Phase 4: Polish & Cross-Cutting Concerns

- [ ] T021 [P] Code cleanup: ensure industrial Verilog style with big-tech company comments
- [ ] T022 Verify all file changes are within whitelist:
  - `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/lsu.v`
  - `tests/test_lsu.py`
- [ ] T023 Update PROGRESS.md to mark LSU-001 as implemented
- [ ] T024 [P] Generate execution report with handshake timing evidence

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies - can start immediately
- **Phase 2 (Foundational)**: None - LSU is self-contained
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

- T003, T004 can run in parallel (load and store tests)
- T005, T006, T007 can be written in parallel (address, handshake, backpressure tests)
- T008, T009, T010 can be written in parallel (alignment tests)
- T011 can run in parallel with T012, T013, T014, T015 (interface before individual logic)
- T021 and T023 can run in parallel (cleanup and progress update)

---

## Summary

| Metric | Value |
|--------|-------|
| Total Tasks | 24 |
| User Story 1 Tasks | 18 (T003-T020) |
| Parallelizable Tasks | 12 (marked [P]) |
| MVP Scope | T003-T010 (tests) + T011-T017 (implementation) + T018-T020 (verification) |

**Suggested MVP**: Complete Phase 3 (T003-T020) - LSU fully functional and verified with cocotb tests.

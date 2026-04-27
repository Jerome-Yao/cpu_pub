# Tasks: cpu_riscv_top

**Input**: Design documents from `/specs/011-cpu_riscv_top/`
**Prerequisites**: plan.md, spec.md

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to
- Include exact file paths in descriptions

---

## Phase 1: Setup (Project Initialization)

**Purpose**: Create cpu_riscv_top module shell and internal signal definitions

- [X] T001 Create cpu_riscv_top.v module shell with external interface (clk, rst_n, mode, imem_*, dmem_*, dbg_*) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T002 [P] Define internal signal bundles (fetch stage, decode stage, control, regfile, alu, bju, lsu, wb) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`

---

## Phase 2: Foundational (Control Signal Logic)

**Purpose**: Core control logic that ALL user stories depend on

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T003 Define opcode-based control signals (is_branch=opcode==7'b1100011, is_jal==7'b1101111, is_jalr==7'b1100111, is_load==7'b0000011, is_store==7'b0100011) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T004 [P] Define branch_taken logic based on funct3 (beq/bne/blt/bge) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T005 Define ALU src2 mux (src2_is_imm ? imm_out : rs2_val) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T006 Define wb_sel logic (3'b001=lsu, 3'b010=link, 3'b000=alu) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T007 Define fetch control (fetch_en=1, stall_if=0, flush_if=redirect_valid) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`

**Checkpoint**: Control logic ready - ALU operations can now be implemented

---

## Phase 3: User Story 1 - Basic ALU Operations (Priority: P1) 🎯 MVP

**Goal**: Implement and_test, sll_test, sra_test, add_test, lui_test

**Independent Test**: Run `uv run make cpu_riscv_top` - CPU executes simple ALU program correctly

### Implementation for User Story 1

- [X] T008 [P] [US1] Instantiate fetch_unit with all port connections in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T009 [P] [US1] Instantiate decode_unit with all port connections in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T010 [P] [US1] Instantiate controller with all port connections in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T011 [P] [US1] Instantiate regfile (read port) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T012 [P] [US1] Instantiate imm_gen with imm_sel from decode_unit in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T013 [US1] Instantiate alu with op_sel from controller, src2 from mux in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T014 [US1] Instantiate wb_mux with wb_sel and connect alu_res in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T015 [US1] Connect regfile writeback (wr_en=reg_write_en && ctrl_valid, wr_data=wb_data) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`

**Checkpoint**: US1 complete - CPU can execute and, sll, sra, add, lui instructions

---

## Phase 4: User Story 2 - Jump Operations (Priority: P2)

**Goal**: Implement jal_test, jalr_test, auipc_test with link_pc writeback

**Independent Test**: CPU correctly handles jumps and stores return address

### Implementation for User Story 2

- [X] T016 [P] [US2] Instantiate branch_jump_unit with pc_curr=pc_if, rs1_val, imm_* in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T017 [US2] Connect redirect_valid and redirect_pc from bju to fetch_unit in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T018 [US2] Connect link_pc as wb_mux link_res input in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T019 [US2] Verify jal/jalr wb_sel=3'b010 (link) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`

**Checkpoint**: US2 complete - CPU can execute jal, jalr, auipc with correct link addresses

---

## Phase 5: User Story 3 - Memory Operations (Priority: P3)

**Goal**: Implement lw_test, sw_test with LSU and memory interface

**Independent Test**: CPU correctly loads from and stores to memory

### Implementation for User Story 3

- [X] T020 [P] [US3] Instantiate lsu with lsu_valid, is_load, is_store, addr_base=rs1_val, addr_offs=imm_out in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T021 [US3] Connect dmem_* interface signals (dmem_addr, dmem_wdata, dmem_we, dmem_valid, dmem_rdata, dmem_ready) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T022 [US3] Connect load_result to wb_mux lsu_res input in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T023 [US3] Verify is_load sets wb_sel=3'b001 (lsu) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`

**Checkpoint**: US3 complete - CPU can execute lw, sw memory operations

---

## Phase 6: User Story 4 - Branch Operations (Priority: P4)

**Goal**: Implement beq_test, bne_test, blt_test, bge_test with taken/not-taken branches

**Independent Test**: CPU correctly branches based on register comparison

### Implementation for User Story 4

- [X] T024 [P] [US4] Implement complete branch_taken logic (beq/bne/blt/bge signed/unsigned) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T025 [US4] Connect branch_taken to branch_jump_unit in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [X] T026 [US4] Verify flush_if logic for taken branches (redirect_valid) in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`

**Checkpoint**: US4 complete - CPU can execute conditional branches

---

## Phase 7: User Story 5 - Integration Test (Priority: P5)

**Goal**: Create integration test that verifies all R2-1 ~ R2-6 instructions

**Independent Test**: All 10 test cases pass (and, sll, sra, lui, add, jal, jalr, lw, sw, beq)

### Tests for User Story 5

- [ ] T027 [P] [US5] Create test_cpu_riscv_top.py with IMEM memory model in `tests/test_cpu_riscv_top.py`
- [ ] T028 [P] [US5] Add and_test case in `tests/test_cpu_riscv_top.py`
- [ ] T029 [P] [US5] Add sll_test and sra_test cases in `tests/test_cpu_riscv_top.py`
- [ ] T030 [P] [US5] Add addi_test case (register + immediate) in `tests/test_cpu_riscv_top.py`
- [ ] T031 [P] [US5] Add lui_test case in `tests/test_cpu_riscv_top.py`
- [ ] T032 [US5] Add jal_test and jalr_test cases in `tests/test_cpu_riscv_top.py`
- [ ] T033 [US5] Add lw_test and sw_test cases in `tests/test_cpu_riscv_top.py`
- [ ] T034 [US5] Add beq_test (branch taken and not taken) in `tests/test_cpu_riscv_top.py`
- [ ] T035 [US5] Run `uv run make cpu_riscv_top` and verify all tests pass

**Checkpoint**: US5 complete - Full CPU integration test passes

---

## Phase 8: Polish & Cross-Cutting Concerns

**Purpose**: Debug interface, documentation, and final verification

- [X] T036 [P] Add debug interface port definitions (dbg_pc, dbg_halted) reserved for future UART debug in `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`
- [ ] T037 [P] Update docs/ai-workflow/PROGRESS.md to mark cpu_riscv_top as "In Progress" then "Test Passed"
- [ ] T038 Verify all 9 baseline module tests still pass independently
- [ ] T039 Create tests/asm/test_r2_1_to_r2_6.S assembly test file (optional, for full regression)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies - can start immediately
- **Phase 2 (Foundational)**: Depends on Phase 1 - BLOCKS all user stories
- **Phase 3-6 (User Stories)**: Depend on Phase 2 completion
  - US1 (ALU) → US2 (Jumps) → US3 (Memory) → US4 (Branches)
  - Sequential order due to signal connections building on each other
- **Phase 7 (Integration Test)**: Depends on Phase 3-6 completion
- **Phase 8 (Polish)**: Depends on Phase 7 completion

### User Story Dependencies

- **US1 (ALU Operations)**: Foundation - all other stories depend on basic data path
- **US2 (Jumps)**: Depends on US1 - adds branch_jump_unit and redirect logic
- **US3 (Memory)**: Depends on US1 - adds lsu and memory interface
- **US4 (Branches)**: Depends on US2 - completes branch_taken logic
- **US5 (Integration)**: Depends on US1-4 - end-to-end verification

### Parallel Opportunities

- Within US1: T008-T012 (instantiations) can run in parallel
- Within US5: T028-T034 (test cases) can run in parallel
- Within Phase 8: T036-T037 can run in parallel

---

## Implementation Strategy

### MVP First (US1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational
3. Complete Phase 3: US1 (ALU Operations)
4. **STOP and VALIDATE**: Test basic ALU instructions work
5. Deploy/demo if ready to show AND/SLL/SRA working

### Incremental Delivery

1. Phase 1-2 → Foundation ready
2. Add US1 → Test ALU ops → Deploy (AND, SLL, SRA, ADD, LUI work!)
3. Add US2 → Test jumps → Deploy (JAL, JALR work!)
4. Add US3 → Test memory → Deploy (LW, SW work!)
5. Add US4 → Test branches → Deploy (BEQ, BNE, BLT, BGE work!)
6. Add US5 → Full integration test → Final delivery

---

## Summary

| Metric | Value |
|--------|-------|
| **Total Tasks** | 39 |
| **Phase 1 (Setup)** | 2 tasks |
| **Phase 2 (Foundational)** | 5 tasks |
| **Phase 3 (US1 - ALU)** | 8 tasks |
| **Phase 4 (US2 - Jumps)** | 4 tasks |
| **Phase 5 (US3 - Memory)** | 4 tasks |
| **Phase 6 (US4 - Branches)** | 3 tasks |
| **Phase 7 (US5 - Integration)** | 9 tasks |
| **Phase 8 (Polish)** | 4 tasks |

### Suggested MVP Scope
**Phase 3 (US1)**: Basic ALU operations - 8 tasks to first working CPU

### Files to Create/Modify

| File | Tasks |
|------|-------|
| `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v` | T001-T027, T036 |
| `tests/test_cpu_riscv_top.py` | T027-T035 |
| `docs/ai-workflow/PROGRESS.md` | T037 |

# cpu-riscv Implementation Progress

**Last Updated**: 2026-04-29  
**Project**: cpu-riscv  
**Status Basis**: repository RTL files + repository test files + recent local verification recorded in `AGENTS.md`

## Summary

This file reflects the current repository state.

The project is no longer at "planning only" status:

- The single-cycle CPU path is implemented.
- ISA accelerator support is implemented for `fib`, `popcount8`, `fp16_classify`, and `fp16_q34`.
- Pipeline support-side control units are implemented:
  - `hazard_detect_unit`
  - `forwarding_unit`
  - `pipeline_ctrl_unit`
- Debug support-side units are implemented:
  - `debug_ctrl`
  - `debug_snapshot`

Important architectural limitation:

- `cpu_riscv_top.v` is still serving as the current runnable single-cycle core body.
- The final spec target of `single_cycle_core + pipeline_core + dual-mode cpu_riscv_top wrapper` is not complete yet.

## Module Status Summary

| Module | Packet | RTL | Tests | Status | Notes |
|--------|--------|-----|-------|--------|-------|
| alu | ALU-001 | Yes | Yes | Implemented | Unit-tested |
| controller | CTRL-001 | Yes | Yes | Implemented | Unit-tested; still decodes raw instruction |
| regfile | RF-001 | Yes | Yes | Implemented | Unit-tested |
| decode_unit | DEC-001 | Yes | Yes | Implemented | Unit-tested |
| fetch_unit | IFU-001 | Yes | Yes | Implemented | Unit-tested |
| wb_mux | WBM-001 | Yes | Yes | Implemented | Unit-tested |
| branch_jump_unit | BJU-001 | Yes | Yes | Implemented | Unit-tested |
| lsu | LSU-001 | Yes | Yes | Implemented | Unit-tested |
| imm_gen | IMM-001 | Yes | Yes | Implemented | Unit-tested |
| fib_unit | FIB-001 | Yes | Yes | Implemented | Unit-tested |
| popcount8_unit | POP8-001 | Yes | Yes | Implemented | Unit-tested; integrated through accelerator path |
| fp16_classify_unit | FP16C-001 | Yes | Yes | Implemented | Unit-tested; integrated through accelerator path |
| fp16_q34_unit | FP16Q-001 | Yes | Yes | Implemented | Unit-tested; integrated through accelerator path |
| hazard_detect_unit | HDU-001 | Yes | Yes | Implemented | Unit-tested; pipeline support only |
| forwarding_unit | FWD-001 | Yes | Yes | Implemented | Unit-tested; pipeline support only |
| pipeline_ctrl_unit | PCTRL-001 | Yes | Yes | Implemented | Unit-tested; pipeline support only |
| debug_ctrl | DBG-CTRL-001 | Yes | Yes | Implemented | Unit-tested; not yet top-integrated |
| debug_snapshot | DBG-SNAP-001 | Yes | Yes | Implemented | Unit-tested; not yet top-integrated |
| cpu_riscv_top | TOP-001 | Yes | Yes | Partial | Current single-cycle integration passes; final dual-mode top not done |

**Total**: 19 modules, 18 implemented + 1 partial integration target

## Repository-Observed RTL Coverage

Current RTL files under `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/`:

- `alu.v`
- `branch_jump_unit.v`
- `controller.v`
- `cpu_riscv_top.v`
- `debug_ctrl.v`
- `debug_snapshot.v`
- `decode_unit.v`
- `fetch_unit.v`
- `fib_unit.v`
- `forwarding_unit.v`
- `fp16_classify_unit.v`
- `fp16_q34_unit.v`
- `hazard_detect_unit.v`
- `imm_gen.v`
- `lsu.v`
- `pipeline_ctrl_unit.v`
- `popcount8_unit.v`
- `regfile.v`
- `wb_mux.v`

Not present in the current repository:

- `pipeline_core.v`
- `single_cycle_core.v`

## Repository-Observed Test Coverage

Current tests under `tests/`:

### Core / integration

- `test_cpu_riscv_top.py`
- `test_cpu_riscv_top_complex.py`
- `test_cpu_accelerators.py`

### Baseline module unit tests

- `test_alu.py`
- `test_branch_jump_unit.py`
- `test_controller.py`
- `test_decode_unit.py`
- `test_fetch_unit.py`
- `test_imm_gen.py`
- `test_lsu.py`
- `test_regfile.py`
- `test_wb_mux.py`

### Accelerator unit tests

- `test_fib_unit.py`
- `test_popcount8_unit.py`
- `test_fp16_classify_unit.py`
- `test_fp16_q34_unit.py`

### Pipeline / debug support unit tests

- `test_hazard_detect_unit.py`
- `test_forwarding_unit.py`
- `test_pipeline_ctrl_unit.py`
- `test_debug_ctrl.py`
- `test_debug_snapshot.py`

## Requirements Coverage Snapshot

### Basic Functions (R2-x)

| Req ID | Requirement | Current Status | Notes |
|--------|-------------|----------------|-------|
| R2-1 | and | Covered | Via `alu` |
| R2-2 | sll | Covered | Via `alu` |
| R2-3 | sra | Covered | Via `alu` |
| R2-4 | lui + add | Covered | Through current single-cycle CPU path |
| R2-5 | jal + auipc | Covered | Through current single-cycle CPU path |
| R2-6 | jalr + auipc | Covered | Through current single-cycle CPU path |
| R2-7 | Fibonacci | Covered | `fib_unit` present and tested |
| R2-8 | popcount8 | Covered | `popcount8_unit` present and tested |
| R2-9 | FP16 classify | Covered | `fp16_classify_unit` present and tested |
| R2-10 | FP16 -> Q3.4 | Covered | `fp16_q34_unit` present and tested |

### Bonus Items (R3-x)

| Req ID | Requirement | Current Status | Notes |
|--------|-------------|----------------|-------|
| R3-1 | Complex peripherals | Optional / not tracked here | No repository evidence reviewed here |
| R3-2 | ISA extension | Partial-to-strong | Accelerator path implemented; exact scoring depends on course rubric |
| R3-3 | Pipeline architecture | Partial | Support units exist; `pipeline_core` and final dual-mode integration absent |
| R3-4 | Debug mode | Partial | `debug_ctrl` and `debug_snapshot` exist; final top-level hookup absent |
| R3-5 | Assembly tests | Partial | Integration tests exist; dedicated hazard-directed assembly coverage still pending |
| R3-6 | HW/SW co-design | Optional / not tracked here | No repository evidence reviewed here |
| R3-7 | Teaching tools | Optional / not tracked here | No repository evidence reviewed here |
| R3-8 | Other ideas | Backlog | Not tracked |

### Delivery Expectations (R4-x)

| Req ID | Requirement | Current Status | Notes |
|--------|-------------|----------------|-------|
| R4-1 | Test cases | Partial | Broad cocotb coverage exists |
| R4-2 | Architecture delta notes | Partial | Architecture/workflow docs exist, but final dual-mode delta not complete |
| R4-3 | Performance reports | Not complete | No final single-cycle vs pipeline report in current repo state |
| R4-4 | Reproducible demos | Partial | Current single-cycle tests are reproducible; cross-mode demo pending |

## Milestones

### M1: Single-Cycle Baseline
**Goal**: Implement basic R2-1 ~ R2-6 instruction support

- [x] alu (ALU-001)
- [x] controller (CTRL-001)
- [x] regfile (RF-001)
- [x] decode_unit (DEC-001)
- [x] fetch_unit (IFU-001)
- [x] branch_jump_unit (BJU-001)
- [x] wb_mux (WBM-001)
- [x] lsu (LSU-001)
- [x] imm_gen (IMM-001)

Status: complete for the current runnable single-cycle implementation.

### M2: Special Units
**Goal**: Implement R2-7 ~ R2-10 accelerators

- [x] fib_unit (FIB-001)
- [x] popcount8_unit (POP8-001)
- [x] fp16_classify_unit (FP16C-001)
- [x] fp16_q34_unit (FP16Q-001)

Status: implemented and unit-tested; integrated through the current accelerator path.

### M3: Pipeline Support
**Goal**: Implement the pipeline support-side control units needed by R3-3

- [x] hazard_detect_unit (HDU-001)
- [x] forwarding_unit (FWD-001)
- [x] pipeline_ctrl_unit (PCTRL-001)
- [ ] pipeline_core integration

Status: support modules complete; actual pipeline datapath/core still missing.

### M4: Debug Support + Top Integration
**Goal**: Implement the debug support side and finish top-level integration

- [x] debug_ctrl (DBG-CTRL-001)
- [x] debug_snapshot (DBG-SNAP-001)
- [ ] final dual-mode cpu_riscv_top (TOP-001)

Status: debug support modules complete; final top integration incomplete.

### M5: Delivery / Benchmark / Dual-Mode Completion
**Goal**: final pipeline-mode integration, benchmarking, and delivery artifacts

- [ ] `pipeline_core.v`
- [ ] `single_cycle_core.v`
- [ ] dual-mode top wrapper
- [ ] pipeline integration cocotb tests
- [ ] cross-mode benchmark / speedup evidence
- [ ] final architecture delta documentation

## Verified State

Based on the current repository knowledge base in `AGENTS.md`, recent local verification has passed for:

- `uv run python test_runner.py --all`

Interpretation:

- Registered unit tests pass.
- Current single-cycle integration tests pass.
- Accelerator-path integration tests pass.

This should not be interpreted as proof that final dual-mode top architecture is complete.

## Known Gaps

1. `pipeline_core.v` is not present.
2. `single_cycle_core.v` is not present.
3. `cpu_riscv_top.v` has not yet been refactored into the final spec-defined dual-mode wrapper.
4. `debug_ctrl` and `debug_snapshot` are unit-tested but not yet shown wired into the final dual-mode top.
5. Pipeline support units exist, but repository evidence does not yet show a fully running pipeline datapath.

## Next Actions

1. Freeze the interface contract for `pipeline_core`.
2. Split the current single-cycle datapath into `single_cycle_core`.
3. Implement `pipeline_core` and connect `hazard_detect_unit`, `forwarding_unit`, and `pipeline_ctrl_unit`.
4. Rebuild `cpu_riscv_top` as the mode-select wrapper required by the architecture spec.
5. Add dual-mode integration tests and benchmark coverage.

## Change Log

| Date | Change | By |
|------|--------|-----|
| 2026-04-24 | Initial creation | Architect AI |
| 2026-04-29 | Rewrote file to reflect current repository RTL/tests and partial top-integration status | Codex |

# cpu-riscv Implementation Progress

**Last Updated**: 2026-04-29  
**Project**: cpu-riscv  
**Status Basis**: repository RTL files + repository test files + local `uv run python test_runner.py --all`

## Summary

This file reflects the current repository state, not the earlier planning state.

Current verified implementation state:

- The single-cycle CPU path is implemented as a dedicated core.
- The 5-stage pipeline CPU path is implemented as a dedicated core.
- `cpu_riscv_top.v` is implemented as a dual-mode wrapper with reset-latched mode select.
- Debug support is top-integrated through `debug_ctrl` and `debug_snapshot`.
- ISA accelerator support is implemented for:
  - `fib`
  - `popcount8`
  - `fp16_classify`
  - `fp16_q34`
- Pipeline-side accelerator support is implemented for:
  - `popcount8`
  - `fp16_classify`
  - `fp16_q34`
- Current full cocotb regression passes.

Important remaining project-level gaps are no longer basic RTL bring-up; they are mainly:

- custom assembly test assets
- benchmark / speedup evidence
- performance counter and delivery/report artifacts

## Module Status Summary

| Module | Packet | RTL | Tests | Status | Notes |
|--------|--------|-----|-------|--------|-------|
| alu | ALU-001 | Yes | Yes | Implemented | Unit-tested |
| controller | CTRL-001 | Yes | Yes | Implemented | Unit-tested; still decodes raw instruction |
| regfile | RF-001 | Yes | Yes | Implemented | Unit-tested; includes gated bypass |
| decode_unit | DEC-001 | Yes | Yes | Implemented | Unit-tested |
| fetch_unit | IFU-001 | Yes | Yes | Implemented | Unit-tested |
| wb_mux | WBM-001 | Yes | Yes | Implemented | Unit-tested |
| branch_jump_unit | BJU-001 | Yes | Yes | Implemented | Unit-tested |
| lsu | LSU-001 | Yes | Yes | Implemented | Unit-tested; includes subword load/store support |
| imm_gen | IMM-001 | Yes | Yes | Implemented | Unit-tested |
| fib_unit | FIB-001 | Yes | Yes | Implemented | Unit-tested; integrated in single-cycle path |
| popcount8_unit | POP8-001 | Yes | Yes | Implemented | Unit-tested; integrated in single-cycle and pipeline paths |
| fp16_classify_unit | FP16C-001 | Yes | Yes | Implemented | Unit-tested; integrated in single-cycle and pipeline paths |
| fp16_q34_unit | FP16Q-001 | Yes | Yes | Implemented | Unit-tested; integrated in single-cycle and pipeline paths |
| hazard_detect_unit | HDU-001 | Yes | Yes | Implemented | Unit-tested; used by pipeline core |
| forwarding_unit | FWD-001 | Yes | Yes | Implemented | Unit-tested; used by pipeline core |
| pipeline_ctrl_unit | PCTRL-001 | Yes | Yes | Implemented | Unit-tested; used by pipeline core |
| debug_ctrl | DBG-CTRL-001 | Yes | Yes | Implemented | Unit-tested; top-integrated |
| debug_snapshot | DBG-SNAP-001 | Yes | Yes | Implemented | Unit-tested; top-integrated |
| single_cycle_core | TOP-001 support | Yes | Yes | Implemented | Extracted dedicated single-cycle core |
| pipeline_core | TOP-001 support | Yes | Yes | Implemented | 5-stage core with hazards, forwarding, debug, and accelerator path |
| cpu_riscv_top | TOP-001 | Yes | Yes | Implemented | Dual-mode wrapper with debug/snapshot muxing |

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
- `pipeline_core.v`
- `pipeline_ctrl_unit.v`
- `popcount8_unit.v`
- `regfile.v`
- `single_cycle_core.v`
- `wb_mux.v`

## Repository-Observed Test Coverage

Current tests under `tests/`:

### Core / integration

- `test_cpu_riscv_top.py`
- `test_cpu_riscv_top_complex.py`
- `test_cpu_accelerators.py`
- `test_cpu_top_modes.py`
- `test_debug_mode.py`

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

### Pipeline / debug unit tests

- `test_hazard_detect_unit.py`
- `test_forwarding_unit.py`
- `test_pipeline_ctrl_unit.py`
- `test_debug_ctrl.py`
- `test_debug_snapshot.py`
- `test_pipeline_core_smoke.py`
- `test_pipeline_hazards.py`
- `test_pipeline_accelerators.py`

## Requirements Coverage Snapshot

### Basic Functions (R2-x)

| Req ID | Requirement | Current Status | Notes |
|--------|-------------|----------------|-------|
| R2-1 | and | Covered | Via `alu` and integrated CPU tests |
| R2-2 | sll | Covered | Via `alu` and integrated CPU tests |
| R2-3 | sra | Covered | Via `alu` and integrated CPU tests |
| R2-4 | lui + add | Covered | Through single-cycle integration tests |
| R2-5 | jal + auipc | Covered | Through single-cycle integration tests |
| R2-6 | jalr + auipc | Covered | Through single-cycle integration tests |
| R2-7 | Fibonacci | Covered | `fib_unit` present and unit-tested |
| R2-8 | popcount8 | Covered | Present and integrated in both core paths |
| R2-9 | FP16 classify | Covered | Present and integrated in both core paths |
| R2-10 | FP16 -> Q3.4 | Covered | Present and integrated in both core paths |

### Bonus Items (R3-x)

| Req ID | Requirement | Current Status | Notes |
|--------|-------------|----------------|-------|
| R3-1 | Complex peripherals | Optional / not implemented | No repository evidence |
| R3-2 | ISA extension | Strong | Custom accelerator instruction path implemented |
| R3-3 | Pipeline architecture | Strong functional status | Single-cycle + pipeline + mode switch + hazard tests are present; benchmark evidence still missing |
| R3-4 | Debug mode | Strong functional status | Pause/step/snapshot integrated and tested |
| R3-5 | Assembly tests | Not complete | Cocotb regression exists, but dedicated `.S` assets and run scripts are still missing |
| R3-6 | HW/SW co-design | Optional / not implemented | No repository evidence |
| R3-7 | Teaching tools | Optional / partial | Regression runner exists; no final dashboard/report tooling |
| R3-8 | Other ideas | Backlog | Not tracked |

### Delivery Expectations (R4-x)

| Req ID | Requirement | Current Status | Notes |
|--------|-------------|----------------|-------|
| R4-1 | Test cases | Strong but not complete | Broad cocotb coverage exists; assembly assets still missing |
| R4-2 | Architecture delta notes | Partial | Architecture docs exist, but final delivery note is still missing |
| R4-3 | Performance reports | Not complete | No final single-cycle vs pipeline benchmark report |
| R4-4 | Reproducible demos | Partial | One-command regression exists; benchmark/demo package still missing |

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
- [x] single-cycle integration

Status: complete.

### M2: Special Units
**Goal**: Implement R2-7 ~ R2-10 accelerators

- [x] fib_unit (FIB-001)
- [x] popcount8_unit (POP8-001)
- [x] fp16_classify_unit (FP16C-001)
- [x] fp16_q34_unit (FP16Q-001)
- [x] accelerator integration in single-cycle core

Status: complete.

### M3: Pipeline Bring-Up
**Goal**: Implement pipeline core and hazard-control path

- [x] hazard_detect_unit (HDU-001)
- [x] forwarding_unit (FWD-001)
- [x] pipeline_ctrl_unit (PCTRL-001)
- [x] pipeline_core datapath
- [x] hazard tests
- [x] pipeline accelerator execution path

Status: functionally complete for current RTL scope.

### M4: Top Integration and Debug
**Goal**: Finish top-level mode switching and debug observability

- [x] debug_ctrl (DBG-CTRL-001)
- [x] debug_snapshot (DBG-SNAP-001)
- [x] dual-mode cpu_riscv_top
- [x] mode tests
- [x] debug mode tests

Status: complete for current RTL scope.

### M5: Delivery / Benchmark / Final Evidence
**Goal**: close delivery artifacts and course-facing evidence

- [ ] assembly regression assets under `tests/asm/`
- [ ] benchmark / speedup evidence
- [ ] performance counter block or equivalent measurement path
- [ ] final architecture delta documentation
- [ ] reproducible demo/report package

## Verified State

Local verification completed with:

```powershell
$env:Path='C:\iverilog\bin;' + $env:Path
$env:UV_CACHE_DIR='.uv-cache'
uv run python test_runner.py --all
```

Interpretation:

- Registered unit tests pass.
- Single-cycle integration tests pass.
- Dual-mode top tests pass.
- Debug mode tests pass.
- Pipeline smoke/hazard tests pass.
- Pipeline accelerator tests pass.

## Known Gaps

1. Dedicated assembly test assets (`tests/asm/*.S`) are still missing.
2. Final benchmark / speedup evidence is still missing.
3. Performance counters (`perf_cycle_cnt`, `perf_inst_cnt`) are still missing from the top-level contract.
4. Final delivery-facing architecture delta / reproducible demo materials are still missing.
5. `fib_unit` is integrated in the single-cycle accelerator path, but there is still no corresponding pipeline accelerator support path.

## Next Actions

1. Add `tests/asm/` assets and assembly-oriented run targets.
2. Add benchmark loop(s) that exercise RAW hazards and control hazards in both modes.
3. Add performance counter outputs or another reproducible measurement mechanism.
4. Produce final architecture delta and benchmark report documents.
5. Decide whether `fib_unit` also needs pipeline-mode accelerator support for full ISA-visible parity.

## Change Log

| Date | Change | By |
|------|--------|-----|
| 2026-04-24 | Initial creation | Architect AI |
| 2026-04-29 | Rewrote file to reflect current repository RTL/tests and local full-regression state | Codex |

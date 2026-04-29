# Implementation Plan: Fetch Unit (IFU-001)

**Branch**: `005-fetch_unit` | **Date**: 2026-04-26 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/005-fetch_unit/spec.md`

## Summary

Implement instruction fetch unit for RISC-V CPU supporting sequential PC increment, redirect-based PC changes, and pipeline stall/flush handling. Reset vector is fixed at 0x0000_0000.

## Technical Context

**Language/Version**: Verilog (IEEE 1364-2005)
**Primary Dependencies**: Icarus Verilog (simulation), Cocotb (test framework)
**Storage**: N/A (sequential logic with PC register only)
**Testing**: Cocotb with test_fetch_unit.py, Makefile targets
**Target Platform**: Xilinx Vivado project (cpu-riscv_vivado)
**Project Type**: RTL module (hardware/fetch stage)
**Performance Goals**: Single-cycle PC update, no combinational loops
**Constraints**: PC is 32-bit, increment by 4; redirect takes priority over stall
**Scale/Scope**: Single module, 32-bit PC width, 3 control inputs (redirect, stall, flush)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Notes |
|-----------|--------|-------|
| Test-First Execution | ✅ PASS | Tests written first via speckit-implement |
| Packet Isolation | ✅ PASS | fetch_unit is standalone, no cross-module edits |
| Signal Naming (clk, rst_n) | ✅ PASS | Will follow constitution conventions |
| RTL Requirements | ✅ PASS | Sequential PC register, deterministic outputs |
| Edge Vector Coverage | ✅ PASS | Reset PC, redirect, stall, flush all in spec |

## Project Structure

### Documentation (this feature)

```text
specs/005-fetch_unit/
├── spec.md              # Feature specification
├── plan.md              # This file
├── research.md           # Phase 0 output (N/A - no unknowns)
├── data-model.md        # Phase 1 output (RTL signal contracts)
├── quickstart.md        # Phase 1 output (test run instructions)
└── tasks.md             # Phase 2 output (from speckit-tasks)
```

### Source Code (repository root)

```text
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/
└── fetch_unit.v         # RTL source file (whitelisted per packet)

tests/
└── test_fetch_unit.py   # Cocotb test module

docs/ai-workflow/modules/
└── fetch_unit.work-packet.md   # Work packet reference
```

**Structure Decision**: Following constitution Section "Project Structure/Directory Layout":
- RTL location: `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fetch_unit.v`
- Test location: `tests/test_fetch_unit.py`
- No external interfaces beyond instruction memory access

## Research Findings

No unknowns requiring research. All technical details resolved in work packet:
- PC increment by 4 is standard RV32I behavior
- Redirect priority over stall is specified
- Reset vector at 0x0000_0000 per RISCV spec
- No branch prediction in baseline implementation

## Phase 1: Design & Contracts

### Signal Contract (fetch_unit.v)

| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| clk | 1 | input | Clock signal |
| rst_n | 1 | input | Active-low reset |
| fetch_en | 1 | input | Fetch enable signal |
| redirect_valid | 1 | input | Branch/jump redirect pending |
| redirect_pc | 32 | input | Target PC for redirect |
| stall_if | 1 | input | Pipeline stall signal |
| flush_if | 1 | input | Pipeline flush signal |
| pc_if | 32 | output | Current fetch PC address |
| instr_valid_if | 1 | output | Fetch validity indicator |
| imem_addr | 32 | output | Instruction memory address |

### PC Update Rules

| Condition | Next PC Value | Priority |
|-----------|---------------|----------|
| rst_n=0 | 32'h0000_0000 | Highest |
| redirect_valid=1 | redirect_pc | High |
| stall_if=1 | hold (no change) | Medium |
| normal | pc_if + 4 | Lowest |

### Edge Vectors (per Constitution)

- Reset: PC initializes to 0x0000_0000
- Redirect: redirect_valid=1 causes PC to take redirect_pc
- Stall: stall_if=1 freezes PC
- Flush: flush_if=1 invalidates current fetch (instr_valid_if=0)

## Complexity Tracking

No violations requiring justification.

## Next Actions

1. Run `/speckit-tasks` to generate task list
2. Run `/speckit-implement` to execute test-first workflow
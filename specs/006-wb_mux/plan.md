# Implementation Plan: Writeback Mux (WBM-001)

**Branch**: `006-wb_mux` | **Date**: 2026-04-26 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/006-wb_mux/spec.md`

## Summary

Implement writeback source selection mux for RISC-V CPU selecting between ALU result, LSU load result, branch/jump link value, and accelerator result based on 3-bit wb_sel control signal.

## Technical Context

**Language/Version**: Verilog (IEEE 1364-2005)
**Primary Dependencies**: Icarus Verilog (simulation), Cocotb (test framework)
**Storage**: N/A (combinational logic only)
**Testing**: Cocotb with test_wb_mux.py, Makefile targets
**Target Platform**: Xilinx Vivado project (cpu-riscv_vivado)
**Project Type**: RTL module (hardware/writeback mux)
**Performance Goals**: Single-cycle combinational selection
**Constraints**: Purely combinational (no registers), wb_sel encoding frozen
**Scale/Scope**: Single module, 3-bit selector, 4 valid sources + invalid fallback

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Notes |
|-----------|--------|-------|
| Test-First Execution | ✅ PASS | Tests written first via speckit-implement |
| Packet Isolation | ✅ PASS | wb_mux is standalone, no cross-module edits |
| Signal Naming | ✅ PASS | Follows constitution conventions |
| RTL Requirements | ✅ PASS | Combinational only, no latches |
| Edge Vector Coverage | ✅ PASS | Valid selectors + invalid fallback tested |

## Project Structure

### Documentation (this feature)

```text
specs/006-wb_mux/
├── spec.md              # Feature specification
├── plan.md              # This file
├── research.md           # Phase 0 output (N/A - no unknowns)
├── quickstart.md        # Phase 1 output (test run instructions)
└── tasks.md             # Phase 2 output (from speckit-tasks)
```

### Source Code (repository root)

```text
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/
└── wb_mux.v            # RTL source file (whitelisted per packet)

tests/
└── test_wb_mux.py      # Cocotb test module

docs/ai-workflow/modules/
└── wb_mux.work-packet.md   # Work packet reference
```

**Structure Decision**: Following constitution Section "Project Structure/Directory Layout":
- RTL location: `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/wb_mux.v`
- Test location: `tests/test_wb_mux.py`
- Combinational mux only (no state)

## Research Findings

No unknowns requiring research. wb_sel encoding is frozen per work packet:
- 3'b000 → alu_res
- 3'b001 → lsu_res
- 3'b010 → link_res
- 3'b011 → acc_res
- Invalid (>011) → wb_data=0, wb_valid=0

## Phase 1: Design & Contracts

### Signal Contract (wb_mux.v)

| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| wb_sel | 3 | input | Writeback source selector |
| alu_res | 32 | input | ALU result |
| lsu_res | 32 | input | Load/Store unit result |
| link_res | 32 | input | Branch/jump link value |
| acc_res | 32 | input | Accelerator result |
| wb_data | 32 | output | Selected writeback data |
| wb_valid | 1 | output | Writeback validity |

### Selector Encoding

| wb_sel | Source | wb_valid |
|--------|--------|----------|
| 3'b000 | alu_res | 1 |
| 3'b001 | lsu_res | 1 |
| 3'b010 | link_res | 1 |
| 3'b011 | acc_res | 1 |
| 3'b100+ | 32'h0000_0000 | 0 |

### Edge Vectors (per Constitution)

- Valid selector 000: ALU result selected
- Valid selector 011: Accelerator result selected
- Invalid selector 100: Zero data, invalid flag

## Complexity Tracking

No violations requiring justification.

## Next Actions

1. Run `/speckit-tasks` to generate task list
2. Run `/speckit-implement` to execute test-first workflow

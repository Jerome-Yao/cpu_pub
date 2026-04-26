# Implementation Plan: Load Store Unit (LSU-001)

**Branch**: `008-lsu` | **Date**: 2026-04-26 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/008-lsu/spec.md`

## Summary

Implement load/store unit for RISC-V CPU performing memory address generation and data transfer. LSU handles valid/ready handshake with data memory and blocks misaligned accesses per frozen policy.

## Technical Context

**Language/Version**: Verilog (IEEE 1364-2005)
**Primary Dependencies**: Icarus Verilog (simulation), Cocotb (test framework)
**Storage**: N/A (combinational address generation + sequential handshake)
**Testing**: Cocotb with test_lsu.py, Makefile targets
**Target Platform**: Xilinx Vivado project (cpu-riscv_vivado)
**Project Type**: RTL module (hardware/memory interface)
**Performance Goals**: Single-cycle handshake completion
**Constraints**: Word-only access, misaligned access blocked
**Scale/Scope**: Single module, 32-bit address/data path

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Notes |
|-----------|--------|-------|
| Test-First Execution | ✅ PASS | Tests written first via speckit-implement |
| Packet Isolation | ✅ PASS | LSU is standalone per whitelist |
| Signal Naming | ✅ PASS | Follows constitution conventions (clk, rst_n) |
| RTL Requirements | ✅ PASS | Sequential handshake, deterministic outputs |

## Project Structure

### Documentation (this feature)

```text
specs/008-lsu/
├── spec.md              # Feature specification
├── plan.md              # This file
├── research.md           # Phase 0 output (N/A - no unknowns)
├── quickstart.md        # Phase 1 output (test run instructions)
└── tasks.md             # Phase 2 output (from speckit-tasks)
```

### Source Code (repository root)

```text
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/
└── lsu.v               # RTL source file (whitelisted per packet)

tests/
└── test_lsu.py          # Cocotb test module

docs/ai-workflow/modules/
└── lsu.work-packet.md  # Work packet reference
```

**Structure Decision**: Following constitution Section "Project Structure/Directory Layout":
- RTL location: `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/lsu.v`
- Test location: `tests/test_lsu.py`
- Sequential handshake with combinational address calculation

## Research Findings

No unknowns requiring research. All technical details resolved in work packet:
- Effective address = addr_base + addr_offs
- Access width frozen to 32-bit word only
- Misaligned behavior: block without side effects

## Phase 1: Design & Contracts

### Signal Contract (lsu.v)

| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| clk | 1 | input | Clock signal |
| rst_n | 1 | input | Active-low reset |
| lsu_valid | 1 | input | LSU request valid |
| is_load | 1 | input | Load operation select |
| is_store | 1 | input | Store operation select |
| addr_base | 32 | input | Base address |
| addr_offs | 32 | input | Offset address |
| store_data | 32 | input | Data to store |
| dmem_rdata | 32 | input | Memory read data |
| dmem_ready | 1 | input | Memory ready |
| lsu_done | 1 | output | Operation complete |
| load_result | 32 | output | Loaded data |
| dmem_valid | 1 | output | Memory request valid |
| dmem_we | 1 | output | Memory write enable |
| dmem_addr | 32 | output | Memory address |
| dmem_wdata | 32 | output | Memory write data |

### Misaligned Access Policy

| Condition | Behavior |
|-----------|----------|
| dmem_addr[1:0] = 2'b00 | Normal access |
| dmem_addr[1:0] != 2'b00 | dmem_valid=0, lsu_done=1, load_result=0 |

## Complexity Tracking

No violations requiring justification.

## Next Actions

1. Run `/speckit-tasks` to generate task list
2. Run `/speckit-implement` to execute test-first workflow

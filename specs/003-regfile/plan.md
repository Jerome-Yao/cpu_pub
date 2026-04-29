# Implementation Plan: regfile

**Branch**: `003-regfile` | **Date**: 2026-04-24 | **Spec**: [RF-001 packet](./spec.md)
**Input**: Register File work packet from `docs/ai-workflow/modules/regfile.work-packet.md`

## Summary

Register File (regfile) for cpu-riscv implementing 32x32 registers with two read ports and one write port. R2-4, R2-5, R2-6 depend on this module. This is the second module in M1 single-cycle baseline after ALU.

## Technical Context

**Language/Version**: Verilog (IEEE 1364-2005)
**Primary Dependencies**: None (self-contained module, foundation for controller)
**Storage**: N/A
**Testing**: Cocotb + Icarus Verilog
**Target Platform**: Xilinx Vivado project (cpu-riscv_vivado)
**Project Type**: RTL hardware module
**Performance Goals**: Single-cycle sequential write, combinational read
**Constraints**: x0 hardwired to zero, write to x0 ignored, reset behavior critical
**Scale/Scope**: Single module, ~100-150 lines RTL

## Constitution Check

| Principle | Status | Notes |
|-----------|--------|-------|
| I. Test-First Execution | ✅ PASS | Must write test_regfile.py before regfile.v |
| II. Work Packet Isolation | ✅ PASS | Whitelist: regfile.v, test_regfile.py |
| III. Packet State Machine | ✅ PASS | RF-001 is Approved |
| IV. Requirement Traceability | ✅ PASS | Covers R2-4, R2-5, R2-6 register requirements |
| V. Integration Quality Gates | ✅ PASS | No blocking dependencies |

**Gate Result**: ALL PASS - Proceed to implementation

## Project Structure

### Documentation (this feature)

```text
specs/003-regfile/
├── plan.md              # This file
├── spec.md              # From RF-001 packet copy
├── quickstart.md        # Test run instructions
└── tasks.md             # Phase 2 output (/speckit.tasks)
```

### Source Code (repository root)

```text
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/
└── regfile.v            # RTL implementation (whitelist)

tests/
└── test_regfile.py      # Cocotb test suite (whitelist)
```

**Structure Decision**: Vivado project structure per constitution. RTL in `cpu-riscv_vivado/`, tests in `tests/`.

## Research Phase

**Skipped**: Register file is standard RISC-V component - no additional research needed. Operations are well-defined by architecture spec.

## Quickstart

```bash
# Run regfile tests
make SIM=icarus COCOTB_TEST_MODULES=test_regfile TOPLEVEL=regfile \
  VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v"
```

## Complexity Tracking

No violations. Simple register file module, no complexity justification needed.

# Implementation Plan: alu

**Branch**: `001-alu` | **Date**: 2026-04-24 | **Spec**: [ALU-001 packet](./spec.md)
**Input**: ALU work packet from `docs/ai-workflow/modules/alu.work-packet.md`

## Summary

ALU (Arithmetic Logic Unit) for cpu-riscv implementing R2-1 (and), R2-2 (sll), R2-3 (sra) operations. Pure combinational logic, no dependencies on other modules. This is the first module to implement in M1 single-cycle baseline.

## Technical Context

**Language/Version**: Verilog (IEEE 1364-2005)  
**Primary Dependencies**: None (self-contained module)  
**Storage**: N/A  
**Testing**: Cocotb + Icarus Verilog  
**Target Platform**: Xilinx Vivado project (cpu-riscv_vivado)  
**Project Type**: RTL hardware module  
**Performance Goals**: Single-cycle combinational output  
**Constraints**: Shift amount uses src2[4:0] only; signed operations require explicit casting  
**Scale/Scope**: Single module, ~100-150 lines RTL

## Constitution Check

| Principle | Status | Notes |
|-----------|--------|-------|
| I. Test-First Execution | ✅ PASS | Must write test_alu.py before alu.v |
| II. Work Packet Isolation | ✅ PASS | Whitelist: alu.v, test_alu.py, Makefile |
| III. Packet State Machine | ✅ PASS | ALU-001 is Approved |
| IV. Requirement Traceability | ✅ PASS | Covers R2-1, R2-2, R2-3 |
| V. Integration Quality Gates | ✅ PASS | No blocking dependencies |

**Gate Result**: ALL PASS - Proceed to implementation

## Project Structure

### Documentation (this feature)

```text
specs/001-alu/
├── plan.md              # This file
├── spec.md              # From ALU-001 packet copy
├── quickstart.md        # Test run instructions
└── tasks.md             # Phase 2 output (/speckit.tasks)
```

### Source Code (repository root)

```text
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/
└── alu.v                # RTL implementation (whitelist)

tests/
└── test_alu.py          # Cocotb test suite (whitelist)
```

**Structure Decision**: Vivado project structure per constitution. RTL in `cpu-riscv_vivado/`, tests in `tests/`.

## Research Phase

**Skipped**: ALU packet (ALU-001) is Approved and frozen. Operations (and, sll, sra) are standard Verilog - no additional research needed.

## Quickstart

```bash
# Run ALU tests
make SIM=icarus COCOTB_TEST_MODULES=test_alu TOPLEVEL=alu \
  VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v"
```

## Complexity Tracking

No violations. Simple combinational module, no complexity justification needed.

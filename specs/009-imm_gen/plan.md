# Implementation Plan: Immediate Generator (IMM-001)

**Branch**: `009-imm_gen` | **Date**: 2026-04-26 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/009-imm_gen/spec.md`

## Summary

Implement immediate generation for RISC-V CPU supporting I/S/B/U/J-type immediate formats. All immediates are sign-extended or positioned according to RISC-V base encoding rules, with U-type left-shifted by 12 bits.

## Technical Context

**Language/Version**: Verilog (IEEE 1364-2005)
**Primary Dependencies**: Icarus Verilog (simulation), Cocotb (test framework)
**Storage**: N/A (combinational logic only)
**Testing**: Cocotb with test_imm_gen.py, Makefile targets
**Target Platform**: Xilinx Vivado project (cpu-riscv_vivado)
**Project Type**: RTL module (hardware/decode)
**Performance Goals**: Single-cycle immediate generation
**Constraints**: Pure combinational, RISC-V encoding rules
**Scale/Scope**: Single module, 32-bit input/output, 5 immediate types

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Notes |
|-----------|--------|-------|
| Test-First Execution | ✅ PASS | Tests written first via speckit-implement |
| Packet Isolation | ✅ PASS | imm_gen is standalone per whitelist |
| Signal Naming | ✅ PASS | Follows constitution conventions |
| RTL Requirements | ✅ PASS | Combinational only, no latches |

## Project Structure

### Documentation (this feature)

```text
specs/009-imm_gen/
├── spec.md              # Feature specification
├── plan.md              # This file
├── research.md          # Phase 0 output (N/A - no unknowns)
├── quickstart.md        # Phase 1 output (test run instructions)
└── tasks.md             # Phase 2 output (from speckit-tasks)
```

### Source Code (repository root)

```text
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/
└── imm_gen.v           # RTL source file (whitelisted per packet)

tests/
└── test_imm_gen.py     # Cocotb test module

docs/ai-workflow/modules/
└── imm_gen.work-packet.md   # Work packet reference
```

**Structure Decision**: Following constitution Section "Project Structure/Directory Layout":
- RTL location: `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/imm_gen.v`
- Test location: `tests/test_imm_gen.py`
- Pure combinational implementation

## Research Findings

No unknowns requiring research. RISC-V immediate encoding is well-defined:
- I-type: sign-extend instr[31:20]
- S-type: sign-extend {instr[31:25], instr[11:7]}
- B-type: sign-extend {instr[31], instr[7], instr[30:25], instr[11:8], 0}
- U-type: {instr[31:12], 12'b0} (left shift by 12)
- J-type: sign-extend {instr[31], instr[19:12], instr[20], instr[30:21], 0}

## Phase 1: Design & Contracts

### Signal Contract (imm_gen.v)

| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| instr | 32 | input | Instruction bits |
| imm_sel | 3 | input | Immediate type selector |
| imm_out | 32 | output | Generated immediate |

### Immediate Type Encoding

| imm_sel | Type | Formula |
|---------|------|---------|
| 3'b000 | I-type | {{20{instr[31]}}, instr[31:20]} |
| 3'b001 | S-type | {{20{instr[31]}}, instr[31:25], instr[11:7]} |
| 3'b010 | B-type | {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0} |
| 3'b011 | U-type | {instr[31:12], 12'b0} |
| 3'b100 | J-type | {{11{instr[31]}}, instr[30:21], instr[19:12], instr[20], 1'b0} |
| 3'b101+ | Invalid | 32'h0000_0000 |

## Complexity Tracking

No violations requiring justification.

## Next Actions

1. Run `/speckit-tasks` to generate task list
2. Run `/speckit-implement` to execute test-first workflow

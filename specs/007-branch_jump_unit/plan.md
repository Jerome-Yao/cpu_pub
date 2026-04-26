# Implementation Plan: Branch and Jump Unit (BJU-001)

**Branch**: `007-branch_jump_unit` | **Date**: 2026-04-26 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/007-branch_jump_unit/spec.md`

## Summary

Implement branch and jump target generation for RISC-V CPU supporting JAL, JALR, and branch-compare redirect. Target calculation is purely combinational with mandatory bit0 masking on JALR targets.

## Technical Context

**Language/Version**: Verilog (IEEE 1364-2005)
**Primary Dependencies**: Icarus Verilog (simulation), Cocotb (test framework)
**Storage**: N/A (combinational logic only)
**Testing**: Cocotb with test_branch_jump_unit.py, assembly tests
**Target Platform**: Xilinx Vivado project (cpu-riscv_vivado)
**Project Type**: RTL module (hardware/control)
**Performance Goals**: Single-cycle combinational target generation
**Constraints**: JALR bit0 masking mandatory per RISCV spec
**Scale/Scope**: Single module, multiple control inputs, 3 outputs

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Notes |
|-----------|--------|-------|
| Test-First Execution | ✅ PASS | Tests written first via speckit-implement |
| Packet Isolation | ✅ PASS | BJU is standalone per whitelist |
| Signal Naming | ✅ PASS | Follows constitution conventions |
| RTL Requirements | ✅ PASS | Combinational only, no latches |

## Project Structure

### Documentation (this feature)

```text
specs/007-branch_jump_unit/
├── spec.md              # Feature specification
├── plan.md              # This file
├── research.md           # Phase 0 output (N/A - no unknowns)
├── quickstart.md        # Phase 1 output (test run instructions)
└── tasks.md             # Phase 2 output (from speckit-tasks)
```

### Source Code (repository root)

```text
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/
└── branch_jump_unit.v  # RTL source file (whitelisted per packet)

tests/
├── test_branch_jump_unit.py   # Cocotb test module
└── asm/
    ├── test_auipc_jal.S       # Assembly test
    └── test_auipc_jalr.S     # Assembly test

docs/ai-workflow/modules/
└── branch_jump_unit.work-packet.md   # Work packet reference
```

**Structure Decision**: Following constitution Section "Project Structure/Directory Layout":
- RTL location: `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/branch_jump_unit.v`
- Test location: `tests/test_branch_jump_unit.py`
- Assembly tests under `tests/asm/`

## Research Findings

No unknowns requiring research. Target calculation rules are standard RISCV:
- JAL: pc_curr + imm_j (signed addition)
- JALR: (rs1_val + imm_i) & 32'hFFFF_FFFE (bit0 forced to 0)
- Branch: redirect only when is_branch && branch_taken
- Link: always pc_curr + 4 for jal/jalr

## Phase 1: Design & Contracts

### Signal Contract (branch_jump_unit.v)

| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| pc_curr | 32 | input | Current program counter |
| rs1_val | 32 | input | Register value for jalr base |
| imm_i | 32 | input | I-type immediate for jalr |
| imm_b | 32 | input | B-type immediate for branch |
| imm_j | 32 | input | J-type immediate for jal |
| is_branch | 1 | input | Branch operation select |
| is_jal | 1 | input | Jump and link select |
| is_jalr | 1 | input | Jump and link register select |
| branch_taken | 1 | input | Branch condition result |
| redirect_valid | 1 | output | Redirect request |
| redirect_pc | 32 | output | Target address |
| link_pc | 32 | output | Return address (pc+4) |

### Operation Truth Table

| is_jal | is_jalr | is_branch | branch_taken | redirect_valid | redirect_pc |
|--------|---------|-----------|--------------|----------------|--------------|
| 0 | 0 | 0 | X | 0 | X |
| 1 | 0 | 0 | X | 1 | pc_curr + imm_j |
| 0 | 1 | 0 | X | 1 | (rs1_val + imm_i) & ~1 |
| 0 | 0 | 1 | 0 | 0 | X |
| 0 | 0 | 1 | 1 | 1 | pc_curr + imm_b |

**Note**: link_pc = pc_curr + 4 for both jal and jalr (not shown in table)

## Complexity Tracking

No violations requiring justification.

## Next Actions

1. Run `/speckit-tasks` to generate task list
2. Run `/speckit-implement` to execute test-first workflow

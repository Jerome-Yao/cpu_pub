# Implementation Plan: decode_unit

**Branch**: `004-decode_unit` | **Date**: 2026-04-24 | **Spec**: [DEC-001 packet](./spec.md)
**Input**: Decode unit work packet from `docs/ai-workflow/modules/decode_unit.work-packet.md`

## Summary

Decode unit (decode_unit) for cpu-riscv implementing instruction field extraction per DEC-001. Pure combinational logic that extracts opcode, register indices, funct fields, and immediate type selector from 32-bit RISC-V instructions. Feeds controller and immediate generator modules.

## Technical Context

**Language/Version**: Verilog (IEEE 1364-2005)
**Primary Dependencies**: None (self-contained module, interfaces with controller and imm_gen)
**Storage**: N/A
**Testing**: Cocotb + Icarus Verilog
**Target Platform**: Xilinx Vivado project (cpu-riscv_vivado)
**Project Type**: RTL hardware module
**Performance Goals**: Single-cycle combinational output
**Scale/Scope**: Single module, ~80-120 lines RTL

## Immediate Select Encoding (imm_sel)

Based on RISC-V base instruction formats:

| imm_sel[2:0] | Type | Instructions |
|-------------|------|--------------|
| 3'b000 | I-type | addi, jalr, lw, etc. |
| 3'b001 | S-type | sb, sh, sw |
| 3'b010 | B-type | beq, bne, blt, bge, etc. |
| 3'b011 | U-type | lui, auipc |
| 3'b100 | J-type | jal |

## RISC-V Instruction Format Reference

| Format | 31:25 | 24:20 | 19:15 | 14:12 | 11:8 | 7 |
|--------|-------|-------|-------|-------|------|---|
| R-type | funct7 | rs2 | rs1 | funct3 | rd | opcode |
| I-type | imm[11:0] | rs1 | funct3 | rd | opcode |
| S-type | imm[11:5] | rs2 | rs1 | funct3 | imm[4:0] | opcode |
| B-type | imm[12:10] | rs2 | rs1 | funct3 | imm[11:8] | imm[7] | opcode |
| U-type | imm[31:12] | rd | opcode |
| J-type | imm[20:10] | imm[11] | imm[19:12] | rd | opcode |

## Decode Field Extraction

| Field | Bits | Notes |
|-------|------|-------|
| opcode | instr[6:0] | Primary instruction class |
| rd_idx | instr[11:7] | Destination register index |
| rs1_idx | instr[19:15] | Source register 1 index |
| rs2_idx | instr[24:20] | Source register 2 index (R/S/B types) |
| funct3 | instr[14:12] | Function select (R/I/S/B types) |
| funct7 | instr[31:25] | Function variant (R types) |

## Constitution Check

| Principle | Status | Notes |
|-----------|--------|-------|
| I. Test-First Execution | ✅ PASS | Must write test_decode_unit.py before decode_unit.v |
| II. Work Packet Isolation | ✅ PASS | Whitelist: decode_unit.v, test_decode_unit.py |
| III. Packet State Machine | ✅ PASS | DEC-001 is Approved |
| IV. Requirement Traceability | ✅ PASS | Covers R2-1, R2-2, R2-3, R2-4, R2-5, R2-6 |
| V. Integration Quality Gates | ✅ PASS | Feeds controller and imm_gen; will smoke-test together |

**Gate Result**: ALL PASS - Proceed to implementation

## Project Structure

### Documentation (this feature)

```
specs/004-decode_unit/
├── plan.md              # This file
├── spec.md              # From DEC-001 packet copy
├── quickstart.md        # Test run instructions
└── tasks.md             # Phase 2 output (/speckit.tasks)
```

### Source Code (repository root)

```
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/
└── decode_unit.v        # RTL implementation (whitelist)

tests/
└── test_decode_unit.py  # Cocotb test suite (whitelist)
```

**Structure Decision**: Vivado project structure per constitution. RTL in `cpu-riscv_vivado/`, tests in `tests/`.

## Research Phase

**Skipped**: DEC-001 packet (DEC-001) is Approved and frozen. Field extraction is standard RISC-V decode - no additional research needed beyond the packet specification.

## Quickstart

```bash
# Run decode_unit tests
make SIM=icarus COCOTB_TEST_MODULES=test_decode_unit TOPLEVEL=decode_unit \
  VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v"
```

## Complexity Tracking

No violations. Simple combinational module, no complexity justification needed.

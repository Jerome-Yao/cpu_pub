# Implementation Plan: fib_unit

**Branch**: `010-fib_unit` | **Date**: 2026-04-26 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/010-fib_unit/spec.md`

## Summary

Implement a Fibonacci accelerator unit (FIB-001) for the RISC-V CPU. The unit takes an index `n` via `acc_src1[7:0]` and returns `fib(n)` via `acc_result`. For `n <= 47`, exact 32-bit results are returned. For `n > 47`, the unit returns `32'hFFFF_FFFF` with `acc_err=1` to indicate overflow. The accelerator uses the standard request/response protocol with `acc_valid`, `acc_op`, `acc_src1`, `acc_src2` inputs and `acc_done`, `acc_result`, `acc_err` outputs.

## Technical Context

**Language/Version**: Verilog (IEEE 1364-2005)
**Primary Dependencies**: Icarus Verilog, Cocotb (Python test framework)
**Storage**: N/A (hardware module)
**Testing**: cocotb test modules (`test_fib_unit.py`)
**Target Platform**: Xilinx Vivado (FPGA), simulation via Icarus
**Project Type**: Hardware accelerator module
**Performance Goals**: Single-cycle execution per accelerator operation
**Constraints**: 32-bit result width, overflow handling for n>47, deterministic reset values
**Scale/Scope**: Single module, ~300-400 lines expected RTL

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Gate | Status | Notes |
|------|--------|-------|
| I. Test-First Execution | ✅ PASS | Work packet mandates tests-first: base cases n=0, n=1 first |
| II. Work Packet Isolation | ✅ PASS | Whitelist enforced: fib_unit.v, test_fib_unit.py, test_fib_acc.S only |
| III. Packet State Machine | ✅ PASS | States: Draft→Approved→In Progress→Test Passed→Closed |
| IV. Requirement Traceability | ✅ PASS | fib_unit maps to R2-7 (Fibonacci), edge vectors defined |
| V. Integration Quality Gates | ✅ PASS | Test pass rate 100% required before submission |

## Project Structure

### Documentation (this feature)

```text
specs/010-fib_unit/
├── plan.md              # This file
├── spec.md              # Feature specification
├── research.md          # Phase 0 output (if needed)
├── data-model.md        # Phase 1 output
├── quickstart.md        # Phase 1 output
├── contracts/           # Phase 1 output (if applicable)
└── tasks.md             # Phase 2 output (via /speckit.tasks)
```

### Source Code (repository root)

```text
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/
└── fib_unit.v           # RTL implementation (whitelisted)

tests/
├── test_fib_unit.py     # Cocotb unit tests
└── asm/
    └── test_fib_acc.S   # Assembly integration test

specs/010-fib_unit/       # Plan artifacts
```

**Structure Decision**: Simple single-module structure following existing ALU/decoder patterns. No additional splitting needed — the module is self-contained with clear input/output contract.

## Complexity Tracking

> No constitution violations requiring justification.

## Design Notes

### Interface Signal Map

| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| clk | 1 | Input | Clock signal |
| rst_n | 1 | Input | Active-low reset |
| acc_valid | 1 | Input | Operation valid strobe |
| acc_op | 4 | Input | Opcode (4'b0001 = fib) |
| acc_src1 | 32 | Input | Primary operand (index n via [7:0]) |
| acc_src2 | 32 | Input | Secondary operand (unused for fib) |
| acc_done | 1 | Output | Operation complete strobe |
| acc_result | 32 | Output | Fibonacci result |
| acc_err | 1 | Output | Error flag (overflow) |

### Fibonacci Algorithm Choice

Iterative approach preferred over recursive for hardware:
- Two registers: `fib_n` (current), `fib_nm1` (previous)
- Loop from 2 to n, compute `fib_i = fib_n + fib_nm1`
- Sequential logic with cycle count matching n

### Overflow Detection

- Compare input index `n` against 47 (5'b101111)
- If `n > 47`, set `acc_err = 1` and `acc_result = 32'hFFFF_FFFF`
- Combinational overflow check, no extra cycle needed

### Edge Cases to Test

| Case | Input n | Expected |
|------|---------|----------|
| Base 0 | 0 | 0 |
| Base 1 | 1 | 1 |
| Small | 10 | 55 |
| Medium | 20 | 6765 |
| Boundary | 47 | 2971215073 (0xB11924E) |
| Overflow | 48 | 0xFFFFFFFF, acc_err=1 |
| Random >47 | 100 | 0xFFFFFFFF, acc_err=1 |

## Phase 1: Design & Contracts

No external contracts — module is self-contained with standard accelerator protocol already defined in constitution.

Quickstart guide for implementation:
1. Create `fib_unit.v` with standard accelerator interface
2. Implement iterative Fibonacci with overflow check at input stage
3. Use state machine for multi-cycle operation if needed
4. Test with cocotb using test_fib_unit.py
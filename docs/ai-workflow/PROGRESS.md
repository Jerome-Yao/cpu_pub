# cpu-riscv Implementation Progress

**Last Updated**: 2026-04-24
**Project**: cpu-riscv
**Constitution**: v0.2.0

## Module Status Summary

| Module | Packet | RTL | Tests | Status | Priority |
|--------|--------|-----|-------|--------|----------|
| alu | ALU-001 | ❌ | ❌ | Planned | P1 |
| controller | CTRL-001 | ❌ | ❌ | Planned | P1 |
| regfile | RF-001 | ❌ | ❌ | Planned | P1 |
| decode_unit | DEC-001 | ❌ | ❌ | Planned | P1 |
| fetch_unit | IFU-001 | ❌ | ❌ | Planned | P1 |
| wb_mux | WBM-001 | ❌ | ❌ | Planned | P1 |
| branch_jump_unit | BJU-001 | ❌ | ❌ | Planned | P1 |
| lsu | LSU-001 | ❌ | ❌ | Planned | P1 |
| imm_gen | IMM-001 | ❌ | ❌ | Planned | P1 |
| fib_unit | FIB-001 | ❌ | ❌ | Not Started | P2 |
| popcount8_unit | POP8-001 | ❌ | ❌ | Not Started | P2 |
| fp16_classify_unit | FP16C-001 | ❌ | ❌ | Not Started | P2 |
| fp16_q34_unit | FP16Q-001 | ❌ | ❌ | Not Started | P2 |
| hazard_detect_unit | HDU-001 | ❌ | ❌ | Not Started | P3 |
| forwarding_unit | FWD-001 | ❌ | ❌ | Not Started | P3 |
| pipeline_ctrl_unit | PCTRL-001 | ❌ | ❌ | Not Started | P3 |
| debug_ctrl | DBG-CTRL-001 | ❌ | ❌ | Not Started | P4 |
| debug_snapshot | DBG-SNAP-001 | ❌ | ❌ | Not Started | P4 |
| cpu_riscv_top | TOP-001 | ❌ | ❌ | Not Started | P5 |

**Total**: 19 modules, 0 implemented (0%)

## Requirements Coverage

### Basic Functions (R2-x)

| Req ID | Requirement | Packet(s) | Module Status |
|--------|-------------|-----------|---------------|
| R2-1 | and | ALU-001 | Not Started |
| R2-2 | sll | ALU-001 | Not Started |
| R2-3 | sra | ALU-001 | Not Started |
| R2-4 | lui + add | CTRL-001, DEC-001, IMM-001, BJU-001, IFU-001, WBM-001, RF-001 | Not Started |
| R2-5 | jal + auipc | CTRL-001, DEC-001, IMM-001, BJU-001, IFU-001, WBM-001, RF-001 | Not Started |
| R2-6 | jalr + auipc | CTRL-001, DEC-001, IMM-001, BJU-001, IFU-001, WBM-001, RF-001 | Not Started |
| R2-7 | Fibonacci | FIB-001 | Not Started |
| R2-8 | popcount8 | POP8-001 | Not Started |
| R2-9 | FP16 classify | FP16C-001 | Not Started |
| R2-10 | FP16 → Q3.4 | FP16Q-001 | Not Started |

**Basic Functions**: 10/10 uncovered

### Bonus Items (R3-x)

| Req ID | Requirement | Packet(s) | Module Status |
|--------|-------------|-----------|---------------|
| R3-1 | Complex peripherals | N/A | Optional |
| R3-2 | ISA extension | N/A | Optional |
| R3-3 | Pipeline architecture | HDU-001, FWD-001, PCTRL-001, TOP-001 | Not Started |
| R3-4 | Debug mode | DBG-CTRL-001, DBG-SNAP-001 | Not Started |
| R3-5 | Assembly tests | N/A | Pending |
| R3-6 | HW/SW co-design | N/A | Optional |
| R3-7 | Teaching tools | N/A | Optional |
| R3-8 | Other ideas | N/A | Backlog |

**Bonus (Required)**: 2/8 packetized

### Delivery Expectations (R4-x)

| Req ID | Requirement | Packet(s) | Module Status |
|--------|-------------|-----------|---------------|
| R4-1 | Test cases | LSU-001, TOP-001 | Not Started |
| R4-2 | Architecture delta notes | TOP-001 | Not Started |
| R4-3 | Performance reports | TOP-001 | Not Started |
| R4-4 | Reproducible demos | LSU-001, TOP-001 | Not Started |

**Delivery**: 4/4 coverage

## Milestones

### M1: Single-Cycle Baseline
**Goal**: Implement basic R2-1 ~ R2-6 instruction support

- [ ] alu (ALU-001)
- [ ] controller (CTRL-001)
- [ ] regfile (RF-001)
- [ ] decode_unit (DEC-001)
- [ ] fetch_unit (IFU-001)
- [ ] branch_jump_unit (BJU-001)
- [ ] wb_mux (WBM-001)
- [ ] lsu (LSU-001)
- [ ] imm_gen (IMM-001)

### M2: Special Units
**Goal**: Implement R2-7 ~ R2-10 accelerators

- [ ] fib_unit (FIB-001)
- [ ] popcount8_unit (POP8-001)
- [ ] fp16_classify_unit (FP16C-001)
- [ ] fp16_q34_unit (FP16Q-001)

### M3: Pipeline
**Goal**: Implement R3-3 pipeline support

- [ ] hazard_detect_unit (HDU-001)
- [ ] forwarding_unit (FWD-001)
- [ ] pipeline_ctrl_unit (PCTRL-001)

### M4: Integration + Debug
**Goal**: Implement R3-4 debug mode

- [ ] debug_ctrl (DBG-CTRL-001)
- [ ] debug_snapshot (DBG-SNAP-001)
- [ ] cpu_riscv_top (TOP-001)

### M5: Bonus & Delivery
**Goal**: R3-5 ~ R3-8, R4-x

- [ ] Custom assembly tests (R3-5)
- [ ] Performance comparison report
- [ ] Architecture delta documentation

## Test Coverage Goals

| Module | Edge Vectors |
|--------|--------------|
| alu | shift by 0, shift by 31, sra negative |
| fib_unit | n=0, n=47, n=48 (overflow) |
| popcount8 | all 0x00, 0xFF, mixed patterns |
| fp16_classify | zero, subnormal, normal, inf, NaN |
| fp16_q34 | underflow, overflow, negative (two's complement) |

## Next Actions

1. **Start M1**: Begin with ALU-001 (simplest, no dependencies)
2. **Follow test-first**: RED → GREEN → IMPROVE cycle
3. **Use speckit-plan + speckit-implement** workflow

## Change Log

| Date | Change | By |
|------|--------|-----|
| 2026-04-24 | Initial creation | Architect AI |
| 2026-04-24 | Plan decode_unit (DEC-001) | Architect AI |
| 2026-04-26 | Plan fetch_unit (IFU-001) | Architect AI |
| 2026-04-26 | Plan wb_mux (WBM-001) | Architect AI |
| 2026-04-26 | Plan branch_jump_unit (BJU-001) | Architect AI |
| 2026-04-26 | Plan lsu (LSU-001) | Architect AI |
| 2026-04-26 | Plan imm_gen (IMM-001) | Architect AI |
# Module Work Packets

Each module packet is the implementation contract for Executor AI.

Execution gate:
- Only packets with `Status: Approved` are executable by Executor AI.
- `Draft` packets are planning artifacts and cannot be implemented yet.

Required sections for every packet:
- Header metadata
- Scope and non-scope
- Interface contract
- File whitelist
- Task pipeline
- Acceptance checklist
- Test commands
- Failure handling

Packet naming convention:
- <module>.work-packet.md

Examples in this folder:
- alu.work-packet.md
- controller.work-packet.md
- regfile.work-packet.md
- branch_jump_unit.work-packet.md
- fib_unit.work-packet.md
- popcount8_unit.work-packet.md
- fp16_classify_unit.work-packet.md
- fp16_q34_unit.work-packet.md
- fetch_unit.work-packet.md
- decode_unit.work-packet.md
- imm_gen.work-packet.md
- lsu.work-packet.md
- wb_mux.work-packet.md
- hazard_detect_unit.work-packet.md
- forwarding_unit.work-packet.md
- pipeline_ctrl_unit.work-packet.md
- debug_ctrl.work-packet.md
- debug_snapshot.work-packet.md
- cpu_riscv_top.work-packet.md

## Packet Index and Requirement Mapping

| Packet ID | File | Module | Status | Primary Requirement IDs |
|---|---|---|---|---|
| ALU-001 | `alu.work-packet.md` | `alu` | Approved | R2-1, R2-2, R2-3 |
| CTRL-001 | `controller.work-packet.md` | `controller` | Approved | R2-1, R2-2, R2-3, R2-4, R2-5, R2-6 |
| RF-001 | `regfile.work-packet.md` | `regfile` | Approved | R2-4, R2-5, R2-6, R3-4 |
| BJU-001 | `branch_jump_unit.work-packet.md` | `branch_jump_unit` | Approved | R2-4, R2-5, R2-6 |
| FIB-001 | `fib_unit.work-packet.md` | `fib_unit` | Approved | R2-7 |
| POP8-001 | `popcount8_unit.work-packet.md` | `popcount8_unit` | Approved | R2-8 |
| FP16C-001 | `fp16_classify_unit.work-packet.md` | `fp16_classify_unit` | Approved | R2-9 |
| FP16Q-001 | `fp16_q34_unit.work-packet.md` | `fp16_q34_unit` | Approved | R2-10 |
| IFU-001 | `fetch_unit.work-packet.md` | `fetch_unit` | Approved | R2-4, R2-5, R2-6, R3-3 |
| DEC-001 | `decode_unit.work-packet.md` | `decode_unit` | Approved | R2-1, R2-2, R2-3, R2-4, R2-5, R2-6 |
| IMM-001 | `imm_gen.work-packet.md` | `imm_gen` | Approved | R2-4, R2-5, R2-6 |
| LSU-001 | `lsu.work-packet.md` | `lsu` | Approved | R4-1, R4-4 |
| WBM-001 | `wb_mux.work-packet.md` | `wb_mux` | Approved | R2-4, R2-5, R2-6 |
| HDU-001 | `hazard_detect_unit.work-packet.md` | `hazard_detect_unit` | Approved | R3-3, R3-4 |
| FWD-001 | `forwarding_unit.work-packet.md` | `forwarding_unit` | Approved | R3-3 |
| PCTRL-001 | `pipeline_ctrl_unit.work-packet.md` | `pipeline_ctrl_unit` | Approved | R3-3, R3-4 |
| DBG-CTRL-001 | `debug_ctrl.work-packet.md` | `debug_ctrl` | Approved | R3-4 |
| DBG-SNAP-001 | `debug_snapshot.work-packet.md` | `debug_snapshot` | Approved | R3-4 |
| TOP-001 | `cpu_riscv_top.work-packet.md` | `cpu_riscv_top` | Approved | R3-3, R3-4, R4-1, R4-4 |

## Architecture Readiness Notes

- All listed packets are now in `Approved` state and executable by Executor AI.
- Packet contracts include frozen policy decisions for all previously open unresolved items.
- Remaining project risk is implementation readiness (RTL/test assets), not packet completeness.

## Decision Register (Frozen)

The following architecture decisions are frozen in packet contracts:

1. Fetch reset vector base address fixed to `0x00000000`.
2. Decode unknown-opcode policy fixed to deterministic invalid outputs.
3. Immediate generator unknown-selector policy fixed to zero output.
4. LSU policy fixed to word-only and deterministic blocked behavior on misaligned address.
5. WB selector encoding table and unknown-selector safe behavior finalized.
6. Pipeline control arbitration priority fixed to redirect flush > debug halt > hazard stall.
7. Forwarding selector encoding fixed with reserved fallback.
8. Debug step semantics fixed to one global cycle pulse while halted.
9. Debug snapshot timing fixed to registered capture on `snapshot_en` rising edge with frozen stage bus order.
10. Top-level mode switch policy fixed to reset-only mode latch.

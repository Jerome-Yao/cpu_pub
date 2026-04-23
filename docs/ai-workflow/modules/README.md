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
| RF-001 | `regfile.work-packet.md` | `regfile` | Draft | R2-4, R2-5, R2-6, R3-4 |
| BJU-001 | `branch_jump_unit.work-packet.md` | `branch_jump_unit` | Draft | R2-4, R2-5, R2-6 |
| FIB-001 | `fib_unit.work-packet.md` | `fib_unit` | Draft | R2-7 |
| POP8-001 | `popcount8_unit.work-packet.md` | `popcount8_unit` | Draft | R2-8 |
| FP16C-001 | `fp16_classify_unit.work-packet.md` | `fp16_classify_unit` | Draft | R2-9 |
| FP16Q-001 | `fp16_q34_unit.work-packet.md` | `fp16_q34_unit` | Draft | R2-10 |
| IFU-001 | `fetch_unit.work-packet.md` | `fetch_unit` | Draft | R2-4, R2-5, R2-6, R3-3 |
| DEC-001 | `decode_unit.work-packet.md` | `decode_unit` | Draft | R2-1, R2-2, R2-3, R2-4, R2-5, R2-6 |
| IMM-001 | `imm_gen.work-packet.md` | `imm_gen` | Draft | R2-4, R2-5, R2-6 |
| LSU-001 | `lsu.work-packet.md` | `lsu` | Draft | R4-1, R4-4 |
| WBM-001 | `wb_mux.work-packet.md` | `wb_mux` | Draft | R2-4, R2-5, R2-6 |
| HDU-001 | `hazard_detect_unit.work-packet.md` | `hazard_detect_unit` | Draft | R3-3, R3-4 |
| FWD-001 | `forwarding_unit.work-packet.md` | `forwarding_unit` | Draft | R3-3 |
| PCTRL-001 | `pipeline_ctrl_unit.work-packet.md` | `pipeline_ctrl_unit` | Draft | R3-3, R3-4 |
| DBG-CTRL-001 | `debug_ctrl.work-packet.md` | `debug_ctrl` | Draft | R3-4 |
| DBG-SNAP-001 | `debug_snapshot.work-packet.md` | `debug_snapshot` | Draft | R3-4 |
| TOP-001 | `cpu_riscv_top.work-packet.md` | `cpu_riscv_top` | Draft | R3-3, R3-4, R4-1, R4-4 |

## Architecture Readiness Notes

- Executor AI can start with `ALU-001` and `CTRL-001`.
- `RF-001` should be promoted to Approved after reset and read-during-write semantics are frozen.
- All Draft packets listed above must be promoted to Approved before claiming full section-2 requirement coverage.

## Open Decision Register (TBD)

The following architecture decisions are intentionally left unresolved and marked inline as `<TBD: ...>` in packet files:

1. Fetch reset vector base address.
2. Decode unknown-opcode invalid policy detail.
3. Immediate generator unknown-selector behavior.
4. LSU access width and misaligned-access policy.
5. WB selector encoding table and unknown-selector safe behavior.
6. Pipeline control arbitration priority (`flush`/`stall`/`debug`).
7. Forwarding selector encoding finalization.
8. Debug step semantics (single cycle vs retired instruction).
9. Debug snapshot capture timing and bus packing contract.
10. Top-level mode switch policy (reset-only or runtime).

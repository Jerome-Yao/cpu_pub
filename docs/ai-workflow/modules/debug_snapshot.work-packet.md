# Debug Snapshot Work Packet

## Header

- Packet ID: DBG-SNAP-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Draft
- Priority: Medium

## 1. Scope

Implement debug observability snapshot outputs:
- register file observation path
- stage PC or instruction observation
- hazard status flags observation

## 2. Non-Scope

- Waveform post-processing automation
- Persistent trace buffer compression
- GUI visualization tools

## 3. Interface Contract

Inputs:
- clk
- rst_n
- snapshot_en
- rf_snapshot_bus[1023:0]
- stage_pc_bus[159:0]
- stage_instr_bus[159:0]
- hazard_flags[7:0]

Outputs:
- snap_valid
- snap_rf[1023:0]
- snap_stage_pc[159:0]
- snap_stage_instr[159:0]
- snap_hazard[7:0]

Rules:
- Snapshot capture timing: `<TBD: combinational mirror or registered on snapshot_en edge>`.
- When debug halted, snapshot must remain coherent for observation.
- Bus packing order for stage fields must be frozen before approval.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/debug_snapshot.v
- tests/test_debug_snapshot.py

## 5. Task Pipeline

1. Create failing tests for snapshot capture and validity behavior.
2. Add directed tests for halted-state observability stability.
3. Implement snapshot capture/mirror logic.
4. Re-run unit tests and debug-mode integration tests.
5. Submit execution report with sample snapshot frames.

## 6. Acceptance Checklist

- Snapshot outputs are coherent and deterministic.
- Hazard flags are observable in debug mode.
- Stage and register snapshot mapping is consistent with frozen bus contract.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_debug_snapshot TOPLEVEL=debug_snapshot VERILOG_SOURCES=<debug_snapshot file>

## 8. Failure Handling

If snapshot packing order or capture timing is unresolved:
- Keep packet in Draft and raise architecture clarification.
- Do not finalize local packing conventions.

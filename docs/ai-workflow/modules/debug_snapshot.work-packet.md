# Debug Snapshot Work Packet

## Header

- Packet ID: DBG-SNAP-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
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
- Snapshot capture timing is frozen as registered capture on `snapshot_en` rising edge; outputs hold last captured frame until next capture.
- When debug halted, snapshot must remain coherent for observation.
- Bus packing order is frozen as IF, ID, EX, MEM, WB from low slice to high slice, each stage using 32-bit lanes.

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

- make SIM=icarus COCOTB_TEST_MODULES=test_debug_snapshot TOPLEVEL=debug_snapshot VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/debug_snapshot.v"

## 8. Failure Handling

If snapshot packing order or capture timing is unresolved:
- Keep packet in Draft and raise architecture clarification.
- Do not finalize local packing conventions.

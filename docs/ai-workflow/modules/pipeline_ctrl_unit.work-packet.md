# Pipeline Control Unit Work Packet

## Header

- Packet ID: PCTRL-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: Medium

## 1. Scope

Implement centralized pipeline control arbitration:
- stall arbitration
- flush arbitration
- valid/kill propagation gating

## 2. Non-Scope

- Branch prediction policy generation
- Debug UI/protocol layer
- Core mode switching logic at top module

## 3. Interface Contract

Inputs:
- hazard_stall_if
- hazard_stall_id
- hazard_bubble_ex
- redirect_valid
- debug_halt
- debug_step

Outputs:
- stall_if
- stall_id
- bubble_ex
- flush_ifid
- flush_idex
- pipe_run_en

Rules:
- Control arbitration priority is frozen as: redirect-driven flush highest, then debug halt, then hazard stall.
- `debug_step` behavior granularity is frozen as one global clock cycle pulse while in debug-halt state.
- All outputs must be deterministic for every control combination.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/pipeline_ctrl_unit.v
- tests/test_pipeline_ctrl_unit.py

## 5. Task Pipeline

1. Create failing arbitration tests for independent control sources.
2. Add conflict tests for simultaneous flush/stall/debug signals.
3. Implement control priority and output gating.
4. Re-run unit tests and pipeline integration tests.
5. Submit execution report with conflict-resolution truth table.

## 6. Acceptance Checklist

- Arbitration behavior matches frozen priority policy.
- Debug halt and step interactions are deterministic.
- Flush and stall outputs correctly drive pipeline boundaries.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_pipeline_ctrl_unit TOPLEVEL=pipeline_ctrl_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/pipeline_ctrl_unit.v"

## 8. Failure Handling

If control priority is unresolved in architecture doc:
- Keep packet in Draft and raise architecture clarification.
- Do not freeze local arbitration precedence.

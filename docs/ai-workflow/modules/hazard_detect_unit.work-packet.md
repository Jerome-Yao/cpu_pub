# Hazard Detect Unit Work Packet

## Header

- Packet ID: HDU-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: Medium

## 1. Scope

Implement baseline hazard detection for 5-stage pipeline:
- load-use data hazard detection
- decode-stage stall request generation
- bubble insertion request generation

## 2. Non-Scope

- Scoreboard-based dynamic scheduling
- Structural hazard arbitration beyond current pipeline model
- Out-of-order hazard mechanisms

## 3. Interface Contract

Inputs:
- id_valid
- id_rs1[4:0]
- id_rs2[4:0]
- ex_valid
- ex_rd[4:0]
- ex_is_load
- redirect_valid

Outputs:
- stall_if
- stall_id
- bubble_ex

Rules:
- Detect RAW hazard when EX load destination matches ID source (excluding x0).
- On hazard, request one-cycle stall of IF and ID and bubble insertion to EX.
- Multiple simultaneous hazard policy is frozen as: when `redirect_valid=1`, this unit suppresses hazard outputs (`stall_if=0`, `stall_id=0`, `bubble_ex=0`) and lets redirect-driven flush dominate.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/hazard_detect_unit.v
- tests/test_hazard_detect_unit.py

## 5. Task Pipeline

1. Create failing tests for canonical load-use hazard case.
2. Add tests for no-hazard and x0 destination cases.
3. Add tests for interaction with control flush once policy is frozen.
4. Implement combinational hazard detection outputs.
5. Re-run unit tests and pipeline hazard smoke tests.
6. Submit execution report with hazard matrix.

## 6. Acceptance Checklist

- Load-use hazard detection is correct.
- x0 destination does not trigger false hazard.
- Stall and bubble outputs are deterministic.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_hazard_detect_unit TOPLEVEL=hazard_detect_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/hazard_detect_unit.v"

## 8. Failure Handling

If pipeline control priority with flush is undefined:
- Keep packet in Draft and raise architecture clarification.
- Do not freeze local priority assumptions.

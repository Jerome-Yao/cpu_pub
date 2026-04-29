# Forwarding Unit Work Packet

## Header

- Packet ID: FWD-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: Medium

## 1. Scope

Implement RAW forwarding control selection for pipeline execute operands:
- EX/MEM to EX forwarding
- MEM/WB to EX forwarding
- source operand A and operand B independent select controls

## 2. Non-Scope

- Data value mux implementation inside datapath modules
- Load-use stall policy (owned by `hazard_detect_unit`)
- Multi-cycle forwarding for variable-latency units

## 3. Interface Contract

Inputs:
- idex_rs1[4:0]
- idex_rs2[4:0]
- exmem_regwrite
- exmem_rd[4:0]
- memwb_regwrite
- memwb_rd[4:0]

Outputs:
- fwd_a_sel[1:0]
- fwd_b_sel[1:0]

Rules:
- Selector encoding is frozen as `2'b00=regfile`, `2'b01=MEM/WB`, `2'b10=EX/MEM`, `2'b11` reserved and treated as `2'b00`.
- EX/MEM has higher priority than MEM/WB when both match.
- Register x0 must never trigger forwarding.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/forwarding_unit.v
- tests/test_forwarding_unit.py

## 5. Task Pipeline

1. Create failing tests for rs1/rs2 forwarding from EX/MEM and MEM/WB.
2. Add tests for dual-match priority and x0 exclusion.
3. Implement forwarding selector logic.
4. Re-run unit tests and pipeline directed tests.
5. Submit execution report with selector decision table.

## 6. Acceptance Checklist

- Forwarding selection is correct for both operands.
- Priority and x0 exclusion rules are satisfied.
- Selectors are deterministic with no undefined state.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_forwarding_unit TOPLEVEL=forwarding_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/forwarding_unit.v"

## 8. Failure Handling

If forwarding selector encoding is not frozen across pipeline datapath:
- Keep packet in Draft and raise architecture clarification.
- Do not enforce local selector map.

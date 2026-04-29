# CPU Top Integration Work Packet

## Header

- Packet ID: TOP-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: High

## 1. Scope

Integrate system top module with switchable core modes:
- mode `0`: single-cycle
- mode `1`: pipeline
- shared instruction/data memory wrappers
- debug control and snapshot hookup

## 2. Non-Scope

- Physical FPGA pin planning
- External peripheral implementation details
- Timing closure constraints file authoring

## 3. Interface Contract

Inputs:
- clk
- rst_n
- mode_sel
- dbg_pause_req
- dbg_step_req
- dbg_continue_req

Outputs:
- dbg_status[7:0]
- perf_cycle_cnt[63:0]
- perf_inst_cnt[63:0]

Rules:
- Core mode switch policy is frozen as reset-only: latch `mode_sel` at reset release and disallow runtime switching until next reset.
- Both modes must run the same program binary under shared memory wrappers.
- Debug interfaces must be functional in both modes.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v
- tests/test_cpu_top_modes.py
- tests/test_debug_mode.py

## 5. Task Pipeline

1. Create failing tests for mode selection and mode-isolation behavior.
2. Add tests ensuring identical directed program behavior in both modes.
3. Add debug-mode pause/step tests in both modes.
4. Implement top-level integration muxing and shared-wrapper binding.
5. Re-run top-level and mode-equivalence tests.
6. Submit execution report with mode comparison summary.

## 6. Acceptance Checklist

- Both core modes are integrated through one top module.
- Shared memory wrappers are used consistently.
- Debug controls work in both modes.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_cpu_top_modes TOPLEVEL=cpu_riscv_top VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fetch_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/imm_gen.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/branch_jump_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/lsu.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/wb_mux.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fib_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/popcount8_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fp16_classify_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fp16_q34_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/hazard_detect_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/forwarding_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/pipeline_ctrl_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/debug_ctrl.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/debug_snapshot.v"
- make SIM=icarus COCOTB_TEST_MODULES=test_debug_mode TOPLEVEL=cpu_riscv_top VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fetch_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/imm_gen.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/branch_jump_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/lsu.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/wb_mux.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fib_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/popcount8_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fp16_classify_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fp16_q34_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/hazard_detect_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/forwarding_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/pipeline_ctrl_unit.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/debug_ctrl.v $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/debug_snapshot.v"

## 8. Failure Handling

If mode switch semantics are unresolved:
- Keep packet in Draft and raise architecture clarification.
- Do not hardcode runtime mode-switch behavior.

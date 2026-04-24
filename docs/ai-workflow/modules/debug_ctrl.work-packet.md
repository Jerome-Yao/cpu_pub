# Debug Control Work Packet

## Header

- Packet ID: DBG-CTRL-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: Medium

## 1. Scope

Implement debug execution controls required by course bonus/debug expectations:
- pause/halt core execution
- single-step execution trigger
- continue/resume execution

## 2. Non-Scope

- External debug transport protocol implementation (JTAG/UART specifics)
- Full debug exception architecture
- Software debugger integration tooling

## 3. Interface Contract

Inputs:
- clk
- rst_n
- dbg_pause_req
- dbg_step_req
- dbg_continue_req
- core_busy

Outputs:
- debug_halt
- debug_step
- debug_mode

Rules:
- Pause request must force core halt deterministically.
- Step request behavior while halted is frozen as: generate a one-cycle `debug_step` pulse on each accepted `dbg_step_req` rising edge while `debug_halt=1`; ignore step requests while not halted.
- Continue request clears halt and resumes normal execution.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/debug_ctrl.v
- tests/test_debug_ctrl.py

## 5. Task Pipeline

1. Create failing tests for pause, step, and continue sequences.
2. Add tests for repeated step requests and invalid-state requests.
3. Implement state machine for debug control outputs.
4. Re-run unit tests and debug integration smoke tests.
5. Submit execution report with state transition evidence.

## 6. Acceptance Checklist

- Pause reliably halts execution.
- Step behavior is deterministic under frozen policy.
- Continue resumes execution without stale halt signal.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_debug_ctrl TOPLEVEL=debug_ctrl VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/debug_ctrl.v"

## 8. Failure Handling

If step semantics are not frozen (cycle-step vs retire-step):
- Keep packet in Draft and raise architecture clarification.
- Do not choose step semantics locally.

# cpu-riscv System Design Document

## 1. Design Intent

This document converts requirements into implementable architecture slices for AI-assisted execution.
It is architecture-owned and focused on:
- complete requirement coverage
- low-coupling module boundaries
- test-first implementation readiness

## 2. Requirement-to-Architecture Decomposition

### 2.1 Basic Function Path

- R2-1, R2-2, R2-3:
  - execution datapath: `alu`
  - decode path: `controller`
  - register source and writeback path: `regfile`, `wb_mux`
- R2-4, R2-5, R2-6:
  - control and decode intent: `controller`
  - target and redirect path: `branch_jump_unit`, `fetch_unit`
  - link register writeback: `wb_mux`, `regfile`
- R2-7:
  - accelerator path: `fib_unit` with `acc_*` contract
- R2-8:
  - combinational accelerator path: `popcount8_unit`
- R2-9:
  - classification accelerator path: `fp16_classify_unit`
- R2-10:
  - quantization accelerator path: `fp16_q34_unit`

### 2.2 Bonus and Delivery Path

- R3-3 architecture optimization:
  - switchable single-cycle and pipeline cores in `cpu_riscv_top`
- R3-4 debug mode:
  - `debug_ctrl` + `debug_snapshot`
- R3-5 and R4-* delivery:
  - reproducible assembly tests, logs, and performance reports

## 3. Interface Contracts

### 3.1 Global Contracts

- `clk`: global clock
- `rst_n`: active-low reset
- deterministic reset values required on sequential outputs
- no latch inference in combinational logic

### 3.2 Accelerator Contracts

Request side:
- `acc_valid`
- `acc_op`
- `acc_src1`
- `acc_src2`

Response side:
- `acc_done`
- `acc_result`
- `acc_err`

Contract notes:
- single-cycle core may execute single-cycle accelerators in EX without extra stall
- multicycle accelerators must back-pressure the core until `acc_done`
- pipeline mode issues accelerator requests in EX and resolves dependencies via stall/forward policy

## 4. Data and Control Flow Design

### 4.1 Datapath

1. `fetch_unit` provides instruction and PC.
2. `decode_unit` extracts fields and immediate form.
3. `controller` emits control bundle.
4. `regfile` provides operands.
5. `alu` or accelerator executes operation.
6. `wb_mux` selects final writeback source.
7. `regfile` commits result.

### 4.2 Redirect and Jump Flow

- `branch_jump_unit` calculates next PC for branch, jal, jalr.
- control redirect signal flushes wrong-path instructions in pipeline mode.
- predict-not-taken policy is baseline.

## 5. Verification Design

Test layers:
- module-level cocotb tests for each packet
- directed assembly tests for control-flow and arithmetic path
- cross-mode equivalence tests for single-cycle vs pipeline
- debug pause/step behavior tests with observable hazard flags

Mandatory edge vectors:
- shift amount 0 and 31
- signed SRA with negative numbers
- FP16: zero, subnormal, normal, inf, NaN
- Q3.4: underflow and overflow saturation
- Fibonacci overflow boundary (`n > 47`)

## 6. Packetization Plan

Approved now (all module packets):
- Baseline path: `ALU-001`, `CTRL-001`, `RF-001`, `DEC-001`, `IMM-001`, `BJU-001`, `IFU-001`, `WBM-001`, `LSU-001`
- Special units: `FIB-001`, `POP8-001`, `FP16C-001`, `FP16Q-001`
- Pipeline/debug integration: `HDU-001`, `FWD-001`, `PCTRL-001`, `DBG-CTRL-001`, `DBG-SNAP-001`, `TOP-001`

Packet readiness summary:
- Packet contracts are architecture-frozen and executable by Executor AI.
- Packetization closure for section-2 basic functions is complete at documentation level.

## 7. Risks and Open Questions

- official instruction encoding details for combined scenarios may change decode tables
- repository currently lacks executable RTL and tests, so packet acceptance is architecture-ready but implementation-not-ready
- FP16 quantization policy is provisional until official vectors are released
- reproducible regression entrypoint and delivery evidence templates are still pending for `R3-5` and `R4-*`

## 8. Next Architecture Actions

1. Generate executable RTL and cocotb test skeletons for approved packets by priority (`ALU-001` -> `CTRL-001` -> control-flow and special units).
2. Create a requirement-traceable regression entrypoint (`R2-*`, `R3-5`, `R4-*`) with reproducible logs and artifact paths.
3. Add assembly test assets and Make targets referenced by packet test commands.
4. Define delivery evidence templates for architecture delta notes and performance comparison materials.
5. Run integration-readiness review after first end-to-end green regression.

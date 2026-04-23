# cpu-riscv Architecture Spec (Source of Truth)

## 1. Scope and Goals

Project name: cpu-riscv.

This document defines the macro architecture and status mapping for all items in Requirements.md.

Primary goals:
- Cover all Basic Functions (and, sll, sra, lui+add scenario, jal+auipc scenario, jalr+auipc scenario, fibonacci, popcount8, fp16 classification, fp16->Q3.4 quantization).
- Keep module coupling low so AI executors can implement one module at a time.
- Support both single-cycle and 5-stage pipeline cores in one switchable top module.
- Support debug halt and single-step for hazard observation.

## 2. Top-Level Architecture

### 2.1 Top Integration

- `cpu_riscv_top`
	- mode `0`: single-cycle core
	- mode `1`: pipeline core
- Shared components:
	- instruction memory wrapper
	- data memory wrapper
	- debug control block
	- performance counter block
	- optional MMIO/peripheral bridge (bonus)

### 2.2 Core Variants

- Single-cycle core:
	- fetch, decode, execute, memory, writeback in one cycle path
- Pipeline core (5-stage):
	- IF, ID, EX, MEM, WB
	- forwarding, stall, flush, valid/kill logic

Both cores share ISA-visible behavior and pass the same assembly tests.

## 3. Module Decomposition (Low Coupling)

Baseline modules:
- `fetch_unit`
- `decode_unit`
- `controller`
- `regfile`
- `imm_gen`
- `alu`
- `branch_jump_unit`
- `lsu`
- `wb_mux`

Special-task units:
- `fib_unit`
- `popcount8_unit`
- `fp16_classify_unit`
- `fp16_q34_unit`

Pipeline-only control modules:
- `hazard_detect_unit`
- `forwarding_unit`
- `pipeline_ctrl_unit`

Debug modules:
- `debug_ctrl`
- `debug_snapshot`

## 4. Requirement Coverage and Traceability Map

### 4.1 Basic Functions (Required)

Requirement ID convention:
- `R2-x`: Requirements.md section 2 item x
- `R3-x`: Requirements.md section 3 (bonus) item x
- `R4-x`: Requirements.md section 4 (delivery expectations) item x

| Req ID | Requirement | Coverage in cpu-riscv | Packet ID(s) | Status |
|---|---|---|---|---|
| R2-1 | and | `alu` op decode + execute | ALU-001, CTRL-001 | Packetized |
| R2-2 | sll | `alu` logical left shift, shamt=`rs2[4:0]` | ALU-001, CTRL-001 | Packetized |
| R2-3 | sra | `alu` arithmetic right shift, shamt=`rs2[4:0]`, sign extension | ALU-001, CTRL-001 | Packetized |
| R2-4 | lui+add | decoder + immediate path + register write dependency validation | CTRL-001, BJU-001 (Draft) | Partially Packetized |
| R2-5 | jal+auipc | PC-relative jump and link path | CTRL-001, BJU-001 (Draft) | Partially Packetized |
| R2-6 | jalr+auipc | indirect jump target + link writeback path | CTRL-001, BJU-001 (Draft) | Partially Packetized |
| R2-7 | Fibonacci | `fib_unit` accelerator plus software reference test | FIB-001 (Draft) | Packetized (Draft) |
| R2-8 | 8-bit popcount | `popcount8_unit` combinational count of low 8 bits | POP8-001 (Draft) | Packetized (Draft) |
| R2-9 | FP16 type classify | `fp16_classify_unit` output codes 0/1/2/3/4 | FP16C-001 (Draft) | Packetized (Draft) |
| R2-10 | FP16 -> Q3.4 | `fp16_q34_unit` with two's complement output for negatives | FP16Q-001 (Draft) | Packetized (Draft) |

### 4.2 Bonus and Delivery Items (Tracked)

| Req ID | Requirement | Coverage in cpu-riscv | Status |
|---|---|---|---|
| R3-1 | Complex peripherals (VGA/keyboard) | MMIO bridge and peripheral slots in top-level bus map | Optional Planned |
| R3-2 | ISA extension | custom opcode space for accelerator and optional `ecall` route | Planned |
| R3-3 | Architecture optimization (pipeline) | integrated single-cycle + pipeline in one top with mode switch | Planned |
| R3-4 | Debug mode | halt/step and real-time register or hazard visibility | Planned |
| R3-5 | Custom assembly tests | dedicated assembly regression suite and run scripts | Planned |
| R3-6 | HW/SW co-design app | demo app binary on accelerator/MMIO stack | Optional Planned |
| R3-7 | Teaching efficiency tools | waveform presets, test dashboard, auto report generation | Optional Planned |
| R3-8 | Other creative ideas | reserved extension section in milestone M5 | Optional Backlog |
| R4-1/R4-2/R4-3/R4-4 | General delivery expectations | architecture delta notes, reproducible tests, and performance reports | Planned |

### 4.3 Coverage Gaps (Current)

- `R2-4`, `R2-5`, `R2-6`: control intent exists in `CTRL-001`, but branch/jump datapath packet is not approved yet.
- `R2-7`, `R2-8`, `R2-9`, `R2-10`: packets exist in Draft state; no approved execution contract yet.
- `R3-3`, `R3-4`: pipeline and debug packet decomposition not finalized.
- `R3-5`, `R4-1..4`: repository lacks executable regression harness and reproducible report templates.

## 5. Interface and Contract Rules

Global naming:
- clock: `clk`
- reset: `rst_n` (active-low)
- valid: `*_valid`
- ready: `*_ready`

Rules:
- Sequential outputs must define deterministic reset values.
- Combinational blocks must avoid latch inference.
- Signed operations must use explicit signed casting.
- Shift amount for shift ops uses low 5 bits only.

## 6. Accelerator Interface Strategy

Use a small uniform interface for special-task units:
- request: `acc_valid`, `acc_op`, `acc_src1`, `acc_src2`
- response: `acc_done`, `acc_result`, `acc_err`

Single-cycle core policy:
- allow single-cycle units directly in execute path
- multicycle units can stall core until `acc_done`

Pipeline core policy:
- issue in EX
- stall dependent instructions until result is available

## 7. Single-Cycle and Pipeline Co-Integration

Top module requirements:
- single top module instantiates both core variants
- runtime or synthesis-time mode select
- shared imem and dmem wrappers (size option 16 KB or 32 KB)
- same program binary can run on both modes for comparison

Performance demonstration:
- same loop benchmark on both modes
- report cycle count and throughput comparison

## 8. Hazard and Debug Strategy

Data hazards:
- EX or MEM forwarding paths for RAW dependencies
- load-use one-cycle stall insertion

Control hazards:
- baseline predict-not-taken
- branch and jump resolution with flush of wrong-path instructions

Debug mode:
- required controls: pause, step, continue
- required observability:
	- register file snapshot
	- pipeline stage PC or instruction
	- hazard flags: forward, stall, flush

## 9. Verification Architecture

Test layers:
- module-level cocotb tests
- core-level directed assembly tests
- cross-mode equivalence tests (single-cycle vs pipeline)
- debug feature tests (pause and step behavior)

Mandatory edge tests:
- shift amount boundaries: 0 and 31
- negative number arithmetic right shift
- FP16 boundaries: zero, subnormal, normal, inf, NaN
- Q3.4 conversion boundaries: underflow and overflow behavior
- Fibonacci boundary and overflow policy test

Deliverables for reproducibility:
- one-command regression entry
- test logs
- waveform snapshots for hazard cases

## 10. Policy Decisions and Compliance Priority

Compliance priority:
1. Official course test vectors and instructor-provided scenarios
2. Requirements.md literal definitions
3. This architecture policy section

Provisional policies (used until official scenarios are provided):
- FP16->Q3.4 rounding mode: round toward zero (truncate fractional remainder).
- FP16->Q3.4 overflow policy: saturate to representable Q3.4 range.
- FP16->Q3.4 NaN and inf mapping:
	- +inf maps to max positive (`0b01111111`)
	- -inf maps to max negative (`0b10000000`)
	- NaN maps to zero (`0b00000000`)
- Fibonacci policy:
	- input index is treated as unsigned 8-bit
	- supported exact range is `n <= 47` for 32-bit result
	- `n > 47` saturates to `0xFFFFFFFF` and raises accelerator error flag

Finalization gate:
- All provisional policies must be revalidated once official hidden or directed scenarios are released.
- custom instruction encoding namespace is reserved in decode table and must be finalized before M2 coding starts.

## 11. Milestone Plan

M0: spec freeze
- finalize this architecture document and open policy decisions

M1: single-cycle baseline
- pass `and/sll/sra/lui+add/auipc+jump` directed tests

M2: special-task units
- pass fibonacci, popcount8, fp16 classify, fp16->Q3.4 tests

M3: pipeline bring-up
- pass hazard and control redirect tests

M4: top integration and debug
- switchable mode, pause or step debug, common benchmark pass

M5: bonus and final report
- performance comparison, extension notes, reproducible demo package

## 12. File and Folder Contract

- RTL root (planned): `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new`
- tests root: `tests`
- workflow docs root: `docs/ai-workflow`

## 13. Architecture Versioning

- MAJOR: incompatible interface changes
- MINOR: backward-compatible module additions
- PATCH: documentation clarifications

Current version: v0.3.0

# PROJECT KNOWLEDGE BASE

**Updated:** 2026-04-29  
**Branch:** `001-integration-testing`

## OVERVIEW
RISC-V RV32I project in Verilog with cocotb-based verification.

Current repository state is no longer "baseline only":

- Single-cycle CPU path is implemented and passing integration tests.
- ISA accelerator path is implemented for:
  - `fib_unit`
  - `popcount8_unit`
  - `fp16_classify_unit`
  - `fp16_q34_unit`
- Pipeline control-side units are implemented and unit-tested:
  - `hazard_detect_unit`
  - `forwarding_unit`
  - `pipeline_ctrl_unit`
- Debug-side units are implemented and unit-tested:
  - `debug_ctrl`
  - `debug_snapshot`

Important architectural fact:

- `cpu_riscv_top.v` is still the **single-cycle core body**, not the final dual-mode top required by the architecture spec.
- Final `single_cycle_core / pipeline_core / cpu_riscv_top(mode-switch wrapper)` split is **not done yet**.

## CURRENT STATUS

### Implemented RTL modules

Under `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/`:

- `alu.v`
- `branch_jump_unit.v`
- `controller.v`
- `cpu_riscv_top.v`
- `decode_unit.v`
- `debug_ctrl.v`
- `debug_snapshot.v`
- `fetch_unit.v`
- `fib_unit.v`
- `forwarding_unit.v`
- `fp16_classify_unit.v`
- `fp16_q34_unit.v`
- `hazard_detect_unit.v`
- `imm_gen.v`
- `lsu.v`
- `pipeline_ctrl_unit.v`
- `popcount8_unit.v`
- `regfile.v`
- `wb_mux.v`

### Implemented tests

Under `tests/`:

- Integration/core:
  - `test_cpu_riscv_top.py`
  - `test_cpu_riscv_top_complex.py`
  - `test_cpu_accelerators.py`
- Baseline units:
  - `test_alu.py`
  - `test_branch_jump_unit.py`
  - `test_controller.py`
  - `test_decode_unit.py`
  - `test_fetch_unit.py`
  - `test_imm_gen.py`
  - `test_lsu.py`
  - `test_regfile.py`
  - `test_wb_mux.py`
- Accelerator units:
  - `test_fib_unit.py`
  - `test_popcount8_unit.py`
  - `test_fp16_classify_unit.py`
  - `test_fp16_q34_unit.py`
- Pipeline/debug units:
  - `test_hazard_detect_unit.py`
  - `test_forwarding_unit.py`
  - `test_pipeline_ctrl_unit.py`
  - `test_debug_ctrl.py`
  - `test_debug_snapshot.py`

### Verified state

Recent local verification has passed for:

- `uv run python test_runner.py --all`

Interpretation:

- Existing integration tests for the current single-cycle CPU pass.
- All currently registered unit tests pass.
- This does **not** mean TOP-001 final architecture is complete.

## STRUCTURE

```text
./
├── cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/   # Flat RTL directory
├── tests/                                            # cocotb testbenches
├── specs/                                            # speckit outputs
├── docs/ai-workflow/                                 # packets + architecture spec
├── test_runner.py                                    # cocotb_tools-based runner
├── Makefile                                          # convenience targets
└── pyproject.toml                                    # uv-managed Python env
```

## WHERE TO LOOK

| Task | Location | Notes |
|------|----------|-------|
| RTL source | `cpu-riscv_vivado/.../new/*.v` | Flat Vivado-style source layout |
| Test runner | `test_runner.py` | Register new unit tests in `UNIT_TESTS`; full-core tests in `INTEGRATION_TESTS` |
| Shared integration helpers | `tests/cpu_riscv_top_utils.py` | IMEM/DMEM models, encoders, register-read helpers |
| Architecture source of truth | `docs/ai-workflow/10-architecture-spec.md` | Use this for top-level structure decisions |
| Work packets | `docs/ai-workflow/modules/*.work-packet.md` | Packet contracts for each module |
| Static integration risks | `docs/implementation-risk-breakpoints.md` | Useful, but partially outdated; verify against RTL before trusting |
| Bootstrap instructions | `01-agent-bootstrap-prompts.md` | Read first on each new chat |

## CODE MAP

### Current effective architecture

Today the runnable CPU path is:

```text
imem_rdata
  -> decode_unit
  -> controller
  -> imm_gen
  -> regfile
  -> alu / branch_jump_unit / lsu / accelerator path
  -> wb_mux
  -> regfile writeback
```

Accelerator path currently works through a uniform interface:

```text
acc_valid / acc_op / acc_src1 / acc_src2
  -> popcount8_unit / fp16_classify_unit / fp16_q34_unit / fib_unit
  -> acc_done / acc_result / acc_err
  -> wb_mux
```

### Important architectural boundary

Current `cpu_riscv_top.v`:

- **does instantiate baseline modules**
- **does include accelerator hookup**
- **does not yet implement final top-level dual-mode integration**

Target architecture from spec:

```text
cpu_riscv_top
  -> single_cycle_core
  -> pipeline_core
  -> shared imem/dmem/debug/perf boundary
```

That split is still pending.

## CONVENTIONS

### Verilog

- `timescale 1ns / 1ps` on all RTL
- Flat source directory under Vivado project tree
- Instance prefix style: `u_<name>`
- Use explicit reset values on sequential state
- Avoid latch inference in combinational blocks

### Python / cocotb

- Test filenames: `test_<module>.py`
- Async tests with `@cocotb.test()`
- Most tests use manual 1 ns clock stepping
- Add new unit tests to `UNIT_TESTS` in `test_runner.py`
- Add new full-core tests to `INTEGRATION_TESTS` in `test_runner.py`

## IMPORTANT FACTS FOR FUTURE AGENTS

### 1. `PROGRESS.md` is outdated

`docs/ai-workflow/PROGRESS.md` still claims most modules are unimplemented.
Do **not** use it as the current implementation truth.
Use RTL + tests + runtime results instead.

### 2. `Structure.md` is not present in this repository

Some documents reference `Structure.md`, but the file itself is not currently in the workspace.
When discussing structure, rely on:

- `docs/ai-workflow/10-architecture-spec.md`
- `docs/ai-workflow/modules/cpu_riscv_top.work-packet.md`
- `docs/implementation-risk-breakpoints.md`

### 3. Pipeline/debug units exist, but top integration is incomplete

Implemented:

- `hazard_detect_unit`
- `forwarding_unit`
- `pipeline_ctrl_unit`
- `debug_ctrl`
- `debug_snapshot`

Not yet completed:

- `pipeline_core`
- final dual-mode `cpu_riscv_top`
- shared wrapper integration
- debug hookup across both core modes

### 4. Current custom ISA assumption

The current accelerator entry uses:

- `custom-0` opcode: `7'b0001011`
- `acc_op = instr[31:28]`

This is a local implementation decision consistent with the current code and tests.
It is compatible with the frozen accelerator op map, but the full 32-bit instruction encoding is not explicitly frozen elsewhere in the repo.

## KNOWN RISKS

These are the important current risks, based on current code and recent work:

1. `cpu_riscv_top.v` still plays the role of single-cycle core body, not final mode-switch wrapper.
2. `controller.v` still decodes from raw `instr[31:0]` instead of consuming fully decoded fields.
3. `decode_unit.v` still owns `imm_sel`, which does not match the target boundary described in architecture/risk docs.
4. Dual-mode top integration, inactive-core isolation, and shared wrapper binding are not implemented yet.
5. Debug modules are unit-tested, but not yet wired into a final top-level dual-mode system.

## COMMANDS

```bash
# Default integration tests
uv run python test_runner.py

# All registered tests
uv run python test_runner.py --all

# Specific test
uv run python test_runner.py <test_name>

# List tests
uv run python test_runner.py --list

# Traditional make targets
make test TEST=test_cpu_riscv_top SIM=icarus
make list_tests
```

Windows note for local simulation:

- `iverilog` may need `C:\iverilog\bin` added to `Path` before running cocotb tests.

## ANSWER STYLE

- 默认使用中文回答。
- 基于代码、日志和运行结果下结论。
- 如果某个判断没有直接证据，必须明确标为假设。

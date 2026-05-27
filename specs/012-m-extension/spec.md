# Specification: RV32M Multiply/Divide Extension

**Feature**: RV32M standard integer multiply/divide ISA extension
**Packet**: MEXT-001
**Status**: Implemented
**Last Updated**: 2026-05-23

## 1. Scope

Add the standard RISC-V RV32M integer multiply/divide instructions to the existing RV32I CPU:

- `mul`
- `mulh`
- `mulhsu`
- `mulhu`
- `div`
- `divu`
- `rem`
- `remu`

The extension must work in both implemented core modes:

- `single_cycle_core`
- `pipeline_core`

The final `cpu_riscv_top` mode wrapper must expose identical ISA-visible behavior in mode `0` and mode `1`.

## 2. Non-Scope

- RV64M instructions.
- Compressed instructions.
- Floating-point multiply/divide.
- Changing existing `custom-0` accelerator instruction encodings.
- Adding architectural traps for divide-by-zero.
- Replacing the existing `fib_unit`, `popcount8_unit`, `fp16_classify_unit`, or `fp16_q34_unit`.

## 3. Design Decision

### 3.1 Standard ISA Encoding

M extension instructions must use the standard RISC-V R-type OP encoding:

```text
opcode = 7'b0110011
funct7 = 7'b0000001
```

Instruction map:

| Instruction | funct7 | funct3 | opcode | Result |
|---|---:|---:|---:|---|
| `mul` | `0000001` | `000` | `0110011` | low 32 bits of signed x signed product |
| `mulh` | `0000001` | `001` | `0110011` | high 32 bits of signed x signed product |
| `mulhsu` | `0000001` | `010` | `0110011` | high 32 bits of signed rs1 x unsigned rs2 product |
| `mulhu` | `0000001` | `011` | `0110011` | high 32 bits of unsigned x unsigned product |
| `div` | `0000001` | `100` | `0110011` | signed quotient |
| `divu` | `0000001` | `101` | `0110011` | unsigned quotient |
| `rem` | `0000001` | `110` | `0110011` | signed remainder |
| `remu` | `0000001` | `111` | `0110011` | unsigned remainder |

### 3.2 Do Not Use Existing Accelerator Opcode Space

The current project already uses `custom-0`:

```text
opcode = 7'b0001011
acc_op = instr[31:28]
```

That space remains reserved for the existing accelerator path:

| `acc_op` | Function |
|---:|---|
| `0x1` | Fibonacci |
| `0x2` | popcount8 |
| `0x3` | FP16 classify |
| `0x4` | FP16 -> Q3.4 |

RV32M must be decoded as standard OP instructions, not as `acc_valid`.

## 4. Architectural Semantics

All results are 32-bit and write to `rd`. Writes to `x0` are ignored by the existing register file rule.

### 4.1 Multiplication

Let operands be 32-bit values `rs1` and `rs2`.

| Instruction | Operation |
|---|---|
| `mul` | Return bits `[31:0]` of the 64-bit product. Signedness does not affect the low 32 bits. |
| `mulh` | Return bits `[63:32]` of signed 32-bit `rs1` multiplied by signed 32-bit `rs2`. |
| `mulhsu` | Return bits `[63:32]` of signed 32-bit `rs1` multiplied by unsigned 32-bit `rs2`. |
| `mulhu` | Return bits `[63:32]` of unsigned 32-bit `rs1` multiplied by unsigned 32-bit `rs2`. |

### 4.2 Division and Remainder

Division must follow RISC-V M extension edge-case behavior:

| Case | `div` result | `divu` result | `rem` result | `remu` result |
|---|---:|---:|---:|---:|
| divisor is zero | `32'hFFFF_FFFF` | `32'hFFFF_FFFF` | dividend `rs1` | dividend `rs1` |
| signed overflow `0x80000000 / 0xFFFFFFFF` | `32'h80000000` | normal unsigned division | `32'h00000000` | normal unsigned remainder |
| normal operation | signed quotient truncated toward zero | unsigned quotient | signed remainder | unsigned remainder |

No architectural exception or trap is raised for divide-by-zero.

## 5. Module Contract

Add a dedicated multiply/divide execution unit:

```text
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/mdu_unit.v
```

Recommended interface:

```verilog
module mdu_unit (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        run_en,
    input  wire        mdu_valid,
    input  wire [2:0]  mdu_op,
    input  wire [31:0] src1,
    input  wire [31:0] src2,
    output wire        mdu_ready,
    output wire        mdu_done,
    output wire        mdu_busy,
    output wire [31:0] mdu_result
);
```

`mdu_op` must directly mirror `funct3`:

| `mdu_op` | Instruction |
|---:|---|
| `3'b000` | `mul` |
| `3'b001` | `mulh` |
| `3'b010` | `mulhsu` |
| `3'b011` | `mulhu` |
| `3'b100` | `div` |
| `3'b101` | `divu` |
| `3'b110` | `rem` |
| `3'b111` | `remu` |

### 5.1 Latency Policy

MUL-family instructions may complete in one execute cycle.

DIV/REM-family instructions should be allowed to complete over multiple cycles. The exact divider implementation is not frozen by this spec, but the core integration must treat all MDU operations through `mdu_done` so a future iterative divider does not change ISA-visible behavior.

Implemented latency policy:

| Operation family | Allowed first implementation |
|---|---|
| `mul`, `mulh`, `mulhsu`, `mulhu` | combinational result behind `mdu_valid` / `mdu_done` |
| `div`, `divu`, `rem`, `remu` | 32-step iterative restoring divider |

The divider must respect `run_en`: when `run_en=0`, an in-flight DIV/REM operation holds its current state and does not assert `mdu_done`.

## 6. Control Decode Contract

Update `controller.v` to distinguish normal RV32I R-type instructions from RV32M R-type instructions:

```text
is_mdu = instr[6:0] == 7'b0110011 && instr[31:25] == 7'b0000001
mdu_op = instr[14:12]
```

Recommended controller output additions:

```verilog
output reg       mdu_valid,
output reg [2:0] mdu_op
```

For M extension instructions:

- `mdu_valid = 1`
- `mdu_op = instr[14:12]`
- `reg_write_en = 1`
- `src2_is_imm = 0`
- `ctrl_valid = 1`
- `acc_valid = 0`

`alu_op` may be set to any safe default for M instructions because the MDU result, not the ALU result, is selected for writeback.

## 7. Core Integration Contract

### 7.1 Writeback Selection

Do not add a new architectural writeback source unless needed.

Preferred implementation:

```text
exec_result = mdu_valid ? mdu_result : alu_res
wb_mux.alu_res = exec_result
wb_sel remains 3'b000 for M instructions
```

This keeps `wb_mux` unchanged:

| `wb_sel` | Source |
|---:|---|
| `000` | ALU/execution result |
| `001` | LSU result |
| `010` | link PC |
| `011` | accelerator result |

### 7.2 Single-Cycle Core

`single_cycle_core.v` must:

- Instantiate `mdu_unit`.
- Route `rs1_val` and `rs2_val` to the MDU.
- Stall fetch/retire while an issued MDU operation is not done.
- Write back the MDU result to `rd` only when `mdu_done=1`.
- Keep existing LSU and accelerator stall policies intact.

Recommended combined stall:

```text
stall_if = acc_stall || lsu_stall || mdu_stall
wr_en requires (!mdu_valid || mdu_done)
retire_valid requires (!mdu_valid || mdu_done)
```

### 7.3 Pipeline Core

`pipeline_core.v` must:

- Carry `mdu_valid` and `mdu_op` through ID/EX.
- Instantiate `mdu_unit` in EX.
- Use forwarded operands as MDU operands, same as ALU operands.
- Hold EX and younger stages while the MDU operation is busy.
- Move `mdu_result` into `exmem_alu_res` when complete.
- Preserve existing forwarding behavior by forwarding MDU results through the existing EX/MEM and MEM/WB execution-result paths.

Recommended combined EX stall:

```text
exec_stall_ex = acc_stall_ex || mdu_stall_ex
```

If `pipeline_ctrl_unit` remains named around `acc_stall_ex`, either:

- rename or extend that input to `exec_stall_ex`, or
- feed `acc_stall_ex || mdu_stall_ex` into the existing input and document the widened meaning.

### 7.4 Debug and Performance

Debug halt and step must not corrupt an in-flight MDU operation.

Rules:

- `run_en=0` freezes a multi-cycle divider in place.
- Single-step advances at most one cycle of the divider.
- `hazard_flags` should expose MDU busy if a spare bit is available.
- `perf_stall_cnt` in pipeline mode should count MDU stalls.
- `perf_inst_cnt` must count each M instruction exactly once at retirement.

## 8. Verification Requirements

### 8.1 Unit Tests

Add:

```text
tests/test_mdu_unit.py
```

Required unit cases:

| Instruction | Required cases |
|---|---|
| `mul` | `0`, `1`, `-1`, overflow low-word behavior, mixed signs |
| `mulh` | positive x positive, negative x positive, negative x negative |
| `mulhsu` | negative signed rs1 x large unsigned rs2 |
| `mulhu` | high-half unsigned product, all-ones x all-ones |
| `div` | normal positive, normal negative, truncate toward zero, divide by zero, signed overflow |
| `divu` | normal unsigned, divide by zero, large unsigned dividend |
| `rem` | positive, negative dividend, divide by zero, signed overflow |
| `remu` | normal unsigned, divide by zero |

### 8.2 Controller Decode Tests

Extend:

```text
tests/test_controller.py
```

Required decode checks:

- `funct7=0000001` and `opcode=0110011` asserts `mdu_valid`.
- All eight `funct3` values map to `mdu_op`.
- M extension instructions do not assert `acc_valid`.
- Existing RV32I R-type instructions with `funct7=0000000` and `0100000` still decode as before.
- Unsupported `funct7` values remain invalid.

### 8.3 Integration Tests

Add:

```text
tests/test_cpu_m_extension.py
```

Required programs:

1. Single independent instruction for each M instruction.
2. Back-to-back M instructions writing and reading dependent registers.
3. Load operands from memory, execute M instruction, store result.
4. Branch decision consuming an M result.
5. `rd=x0` write suppression.
6. Cross-mode equivalence: same binary produces same register/memory results in single-cycle and pipeline modes.

### 8.4 Pipeline Hazard Tests

Extend or add pipeline tests for:

- M result forwarded from EX/MEM to next ALU instruction.
- M result forwarded from MEM/WB to next ALU instruction.
- Store data consumes M result.
- Branch/JALR consumes M result.
- Multi-cycle DIV/REM holds EX without duplicating retirement.
- Debug halt/step while DIV/REM is in flight.

## 9. File Whitelist

Expected RTL edits:

- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/mdu_unit.v`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/single_cycle_core.v`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/pipeline_core.v`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v` if source lists or wrapper wiring require it
- `test_runner.py`

Expected test edits:

- `tests/test_mdu_unit.py`
- `tests/test_controller.py`
- `tests/test_cpu_m_extension.py`
- `tests/cpu_riscv_top_utils.py`
- pipeline/debug tests if MDU stall or debug behavior is separately covered there

Avoid editing:

- existing accelerator units unless their shared integration path is intentionally refactored
- `wb_mux.v` unless the implementation explicitly chooses a new writeback selector

## 10. Implementation Plan

1. Add M instruction encoders to `tests/cpu_riscv_top_utils.py`.
2. Add failing `mdu_unit` unit tests.
3. Implement `mdu_unit` with exact RV32M edge-case semantics.
4. Extend `controller.v` with `mdu_valid` and `mdu_op`.
5. Add controller decode tests for all eight M instructions.
6. Integrate MDU into `single_cycle_core.v`.
7. Add single-cycle integration tests.
8. Integrate MDU into `pipeline_core.v` with EX hold/stall behavior.
9. Add pipeline dependency and cross-mode equivalence tests.
10. Register new tests in `test_runner.py`.
11. Run `uv run python test_runner.py --all`.

## 11. Acceptance Checklist

- All eight RV32M instructions decode from standard RISC-V encoding.
- Existing `custom-0` accelerator instructions still pass.
- Divide-by-zero and signed overflow match RISC-V M semantics.
- M instructions write exactly once and never write `x0`.
- Single-cycle and pipeline modes produce identical architectural results.
- Pipeline forwarding and stalls handle M results without stale operands.
- Debug halt/step does not lose or duplicate an in-flight MDU instruction.
- `uv run python test_runner.py --all` passes.

## 12. Review Decisions

1. First implementation uses an iterative multi-cycle divider.
2. `hazard_flags[7:0]` is not expanded; MDU stall/busy reuses an existing spare/debug stall bit path.
3. No dedicated `perf_mdu_stall_cnt` is added in this implementation; MDU stalls feed the existing stall path.
4. The implemented feature is full RV32M because all eight multiply/divide/remainder instructions are supported.

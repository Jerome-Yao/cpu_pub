# Implementation Risk Breakpoints

**Date**: 2026-04-27  
**Scope**: Static review of current RTL/tests against `Structure.md` and workflow packets.  
**Verification status**: Runtime simulation not executed in this review. Claims below are based on code, project documents, and static data-flow inspection. Runtime behavior should be confirmed with cocotb after fixes.

## Current State

Current implemented RTL exists under:

- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/imm_gen.v`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fetch_unit.v`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/branch_jump_unit.v`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/lsu.v`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/wb_mux.v`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`

Current top-level data flow is:

```text
imem_rdata
  -> decode_unit
  -> controller
  -> imm_gen
  -> regfile
  -> alu / branch_jump_unit / lsu
  -> wb_mux
  -> regfile writeback
```

Current state-holding modules:

- `fetch_unit`: PC state.
- `regfile`: architectural register state.
- `lsu`: internal request state.

## Target From Structure.md

The target architecture freezes these boundaries:

- `decode_unit` is a syntax field extractor only.
- `controller` consumes decoded fields, not raw `instr[31:0]`.
- `controller` owns semantic control generation, including `imm_sel`.
- `imm_gen` consumes raw instruction bits plus `imm_sel`.
- `cpu_riscv_top` selects between physically separate `single_cycle_core` and `pipeline_core`.
- Shared memory access should go through `imem_wrapper` and `dmem_wrapper`.
- Top-level mode switching is reset-only.
- Inactive core must not drive memory.
- Debug/perf/status are selected at the core boundary, not inside normal datapath modules.

## Breakpoint 1: Controller/Decode Ownership Split

**Current first break point**

- `decode_unit.v` outputs `imm_sel`.
- `controller.v` directly parses raw `instr[31:0]`.

**Expected flow**

```text
instr[31:0] -> decode_unit -> dec_valid/opcode/funct3/funct7/rd/rs1/rs2
decoded fields -> controller -> ctrl bundle + imm_sel
instr[31:0] + imm_sel -> imm_gen -> imm_out
```

**Current risk**

The same instruction semantics are split between two modules. `decode_unit` determines immediate type while `controller` separately re-parses opcode/funct fields. This can create mismatched behavior when one module accepts an instruction and the other rejects or classifies it differently.

**Upstream impact**

- Tests that target old interfaces can keep passing while the architecture contract is already broken.
- Future packets that follow `Structure.md` will not plug into the current RTL without rewiring.

**Downstream impact**

- Branch/load/store/immediate behavior may diverge.
- Debugging becomes harder because control semantics have two sources.

**Smallest valid fix**

Update `controller` to take `dec_valid`, `opcode`, `funct3`, and `funct7`; update `decode_unit` to remove `imm_sel`; route `controller.imm_sel` to `imm_gen`.

## Breakpoint 2: R-Type Source Operand Selection

**Current first break point**

`controller.v` sets `src2_is_imm=1` for R-type `and`, `sll`, `sra`, and `add`.

**Expected behavior**

R-type instructions must use `rs2_val` as ALU source 2. Shift amount still comes from `src2[4:0]`, but for R-type shifts that source is register `rs2`.

**Current risk**

`cpu_riscv_top.v` selects:

```text
alu_src2 = src2_is_imm ? imm_out : rs2_val
```

Therefore R-type operations currently use `imm_out` instead of `rs2_val`.

**Visible behavior**

R-type `and`, `sll`, `sra`, and `add` can compute incorrect results in integrated CPU tests even if standalone `alu.v` tests pass.

**Smallest valid fix**

For R-type operations, drive `alu_src2_imm=0`. Keep I-type immediate operations at `alu_src2_imm=1`.

## Breakpoint 3: ALU Operation Map Is Too Small For Current Top

**Current first break point**

`alu.v` implements only:

```text
0000 -> and
0001 -> sll
0010 -> sra
```

`controller.v` also maps `add`, `lui`, and `auipc` to `alu_op=0000`.

**Expected behavior**

According to current requirements and `Structure.md`, instruction sequences involving `lui + add`, `jal + auipc`, and `jalr + auipc` must execute as normal instructions. That requires:

- add operation support.
- LUI writeback of U-immediate.
- AUIPC behavior as `pc + imm`.

**Current risk**

Because `0000` is AND, `add/lui/auipc` are not implemented by the current ALU/control path.

**Downstream impact**

- R2-4, R2-5, and R2-6 scenarios can fail.
- Any top-level tests using `addi/add/lui/auipc` are not reliable evidence unless the RTL actually supports those operations.

**Smallest valid fix**

Freeze a larger ALU/control encoding before modifying RTL. Add explicit operation or writeback path for ADD/LUI/AUIPC. Add `alu_src1_pc` or equivalent PC source selection for AUIPC.

## Breakpoint 4: Top Mode Input Is Not Implemented

**Current first break point**

`cpu_riscv_top.v` has a `mode` input, but the signal is not used to select a latched mode, instantiate separate cores, or gate inactive memory requests.

**Expected behavior**

`Structure.md` expects:

```text
cpu_riscv_top
  -> reset-only mode latch
  -> mode=0 single_cycle_core
  -> mode=1 pipeline_core
  -> shared imem_wrapper/dmem_wrapper/debug/perf boundary
```

**Current risk**

The current top is a single integrated baseline datapath, not the final dual-core top architecture.

**Visible behavior**

Changing `mode` will not change CPU behavior.

**Smallest valid fix**

Either:

- Rename/split current integration into `single_cycle_core.v`, then build a true `cpu_riscv_top.v`; or
- Document current top as a temporary single-cycle prototype and defer TOP-001 acceptance.

## Breakpoint 5: Memory Interface Naming And Direction

**Current first break point**

Current LSU/top use `dmem_valid`. `Structure.md` and updated `lsu.work-packet.md` freeze the architecture-side name as `dmem_req`.

**Expected behavior**

```text
dmem_req    CPU request
dmem_ready  memory response/acceptance
```

**Current risk**

The name `dmem_valid` is old packet language. Mixing `valid/ready` and `req/ready` can lead to incorrect assumptions about which side owns the signal.

**Downstream impact**

- `dmem_wrapper` integration can be wired incorrectly.
- UART/debug memory arbitration can inherit ambiguous request semantics.

**Smallest valid fix**

Rename LSU output to `dmem_req` or add an explicit wrapper-boundary alias. Do not mix both names inside new module interfaces.

## Breakpoint 6: LSU Request And Result State

**Current first break point**

`lsu.v` drives `load_result` from both a combinational block and a sequential block.

**Current risk**

Multiple procedural drivers on the same `reg` are unsafe for synthesis and can also make simulation behavior depend on scheduling.

**Second break point**

The request output is gated by `dmem_ready`:

```text
dmem_valid = request & dmem_ready
```

This means the request disappears when memory is not ready instead of staying asserted until accepted.

**Expected behavior**

For a request/ready protocol, LSU should hold request, address, write enable, and write data stable until memory accepts the transaction.

**Visible behavior**

With backpressure or a real wrapper, LSU may fail to issue a request or may sample changed upstream operands.

**Smallest valid fix**

Use a single sequential owner for captured load result/state. Register or hold request fields while waiting for `dmem_ready`.

## Breakpoint 7: Register File Multi-Driver Risk

**Current first break point**

`regfile.v` resets `regs` in one clocked block and writes `regs` in a second clocked block.

**Current risk**

Two always blocks drive the same register array. Some simulators may tolerate it, but synthesis can reject it or infer unintended hardware.

**Downstream impact**

During reset, if `wr_en` is high, write logic is not explicitly suppressed by reset in the write block.

**Smallest valid fix**

Merge reset and write behavior into one `always @(posedge clk or negedge rst_n)` block.

## Breakpoint 8: J-Type Immediate Sign Extension

**Current first break point**

`imm_gen.v` J-type logic builds bits `[20:1]` but does not sign-extend bit 20 into bits `[31:21]`.

**Expected behavior**

J-type immediate is a signed 21-bit value. If `instr[31]` is 1, high bits must be filled with 1.

**Visible behavior**

Backward `jal` offsets can produce wrong target addresses.

**Test gap**

Existing J-type negative test appears not to encode a real negative J immediate. This should be corrected before relying on the test.

**Smallest valid fix**

Construct J immediate as:

```text
{{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0}
```

## Breakpoint 9: Writeback Does Not Wait For Producer Validity

**Current first break point**

`cpu_riscv_top.v` drives register write enable from:

```text
reg_write_en && ctrl_valid && dec_valid
```

It does not gate writeback with `wb_valid`, `alu_valid`, or `lsu_done`.

**Current risk**

Loads, future multi-cycle LSU behavior, and future accelerators can write stale or zero data before the producer is complete.

**Smallest valid fix**

Gate architectural writeback by selected producer validity:

- ALU path: `alu_valid`.
- LSU path: `lsu_done`.
- Link path: jump/link valid.
- Accelerator path: `acc_done`.

## Breakpoint 10: Progress Documentation Is Stale

**Current first break point**

`docs/ai-workflow/PROGRESS.md` says 0 modules are implemented, but RTL and tests exist for the baseline modules and top integration.

**Current risk**

The AI workflow can assign or regenerate already implemented work based on stale progress data.

**Smallest valid fix**

Update `PROGRESS.md` after deciding whether the current RTL is accepted, temporary, or requires rework against `Structure.md`.

## Recommended Fix Order

1. Freeze and update `decode_unit/controller/imm_gen` interfaces.
2. Fix ALU/control operation map for R-type, ADD, LUI, AUIPC, and source selection.
3. Fix `regfile` and `lsu` multi-driver/state issues.
4. Rename or alias `dmem_valid` to `dmem_req` at a clear boundary.
5. Correct J-type immediate sign extension and tests.
6. Split current integrated top into `single_cycle_core` if keeping it as the baseline.
7. Build final `cpu_riscv_top` with reset-only mode latch, core boundary muxes, memory wrappers, debug/perf path.
8. Update `PROGRESS.md` only after the target state is chosen.

## Option B

If the immediate goal is a short-term single-cycle demo rather than final `Structure.md` compliance:

- Keep current `cpu_riscv_top.v` as a temporary prototype.
- Fix only correctness hazards in the current datapath: R-type source selection, ADD/LUI/AUIPC behavior, LSU/regfile multi-driver, J immediate, and writeback-valid gating.
- Add a note that this top is not the final dual-core top.

Tradeoff:

- Faster to get M1 instruction correctness running.
- Still does not satisfy the final architecture requirements for pipeline mode, reset-only mode switching, shared wrappers, debug, and performance reporting.

## Impact Summary

- controller/decode ownership mismatch -> `controller`, `decode_unit`, `imm_gen` -> immediate/control classification may diverge -> signal: conflicting `imm_sel` ownership.
- R-type `src2_is_imm=1` -> `controller`, `cpu_riscv_top`, `alu` -> R-type instructions can compute wrong data -> signal: ALU receives `imm_out` instead of `rs2_val`.
- ADD/LUI/AUIPC missing execution path -> `controller`, `alu`, `cpu_riscv_top` -> R2-4 to R2-6 scenarios can fail -> signal: `alu_op=0000` means AND.
- unused `mode` -> `cpu_riscv_top` -> pipeline/single-cycle mode switching absent -> signal: no references to `mode` beyond port declaration.
- LSU protocol ambiguity -> `lsu`, memory wrapper boundary -> backpressure or wrapper integration can fail -> signal: request gated by `dmem_ready`.
- regfile/LSU multi-driver risks -> `regfile`, `lsu` -> synthesis/simulation mismatch risk -> signal: same storage assigned in multiple procedural blocks.

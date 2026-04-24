# Writeback Mux Work Packet

## Header

- Packet ID: WBM-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: Medium

## 1. Scope

Implement writeback source selection logic:
- ALU result
- LSU load result
- branch/jump link value
- accelerator result

## 2. Non-Scope

- Register write enable generation (controller responsibility)
- Hazard forwarding network policy
- Multi-issue writeback arbitration

## 3. Interface Contract

Inputs:
- wb_sel[2:0]
- alu_res[31:0]
- lsu_res[31:0]
- link_res[31:0]
- acc_res[31:0]

Outputs:
- wb_data[31:0]
- wb_valid

Rules:
- `wb_sel` encoding map is frozen as:
	- `3'b000`: `alu_res`
	- `3'b001`: `lsu_res`
	- `3'b010`: `link_res`
	- `3'b011`: `acc_res`
- Unknown selector policy: `wb_data = 32'h0000_0000` and `wb_valid = 1'b0`.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/wb_mux.v
- tests/test_wb_mux.py

## 5. Task Pipeline

1. Create failing selector tests for all valid source choices.
2. Add tests for unknown selector handling policy.
3. Implement combinational mux and valid logic.
4. Re-run unit tests and datapath smoke test.
5. Submit execution report with selector truth table evidence.

## 6. Acceptance Checklist

- Source selection is correct for all valid selectors.
- Unknown selector handling is deterministic.
- No latch inference.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_wb_mux TOPLEVEL=wb_mux VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/wb_mux.v"

## 8. Failure Handling

If selector encoding conflicts with controller output:
- Stop and raise ACR request.
- Do not remap selector values locally.

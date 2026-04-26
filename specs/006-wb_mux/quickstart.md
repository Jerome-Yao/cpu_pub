# Quickstart: Writeback Mux (WBM-001)

## Build & Test Commands

```bash
# Run Writeback Mux tests
make SIM=icarus COCOTB_TEST_MODULES=test_wb_mux TOPLEVEL=wb_mux VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/wb_mux.v"
```

## Prerequisites

- Icarus Verilog installed (`brew install icarus-verilog` or equivalent)
- Cocotb installed (`pip install cocotb`)
- Project root is current working directory

## Test Structure

| Test | Description | Edge Vector |
|------|-------------|-------------|
| test_alu_sel | Verify wb_sel=000 selects alu_res | Selector 000 |
| test_lsu_sel | Verify wb_sel=001 selects lsu_res | Selector 001 |
| test_link_sel | Verify wb_sel=010 selects link_res | Selector 010 |
| test_acc_sel | Verify wb_sel=011 selects acc_res | Selector 011 |
| test_invalid_sel | Verify invalid selector produces zero | Invalid 100+ |

## Debug Tips

- Use `$display` in Verilog to trace selector and output values
- Check wave traces with `gtkwave` for waveform analysis
- Verify purely combinational behavior (no clock dependency)

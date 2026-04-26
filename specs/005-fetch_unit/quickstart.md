# Quickstart: Fetch Unit (IFU-001)

## Build & Test Commands

```bash
# Run Fetch Unit tests
make SIM=icarus COCOTB_TEST_MODULES=test_fetch_unit TOPLEVEL=fetch_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fetch_unit.v"
```

## Prerequisites

- Icarus Verilog installed (`brew install icarus-verilog` or equivalent)
- Cocotb installed (`pip install cocotb`)
- Project root is current working directory

## Test Structure

| Test | Description | Edge Vector |
|------|-------------|-------------|
| test_reset_pc | Verify PC starts at 0x0000_0000 after reset | Reset |
| test_sequential_fetch | Verify PC increments by 4 each cycle | Normal |
| test_redirect | Verify redirect_valid sets PC to redirect_pc | Redirect |
| test_stall | Verify stall_if freezes PC | Stall |
| test_flush | Verify flush_if deasserts instr_valid_if | Flush |

## Debug Tips

- Use `$display` in Verilog to trace PC values
- Check wave traces with `gtkwave` for waveform analysis
- Verify reset takes priority: rst_n=0 should force PC to 0x0000_0000 regardless of other signals

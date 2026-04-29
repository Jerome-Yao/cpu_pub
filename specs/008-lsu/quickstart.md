# Quickstart: Load Store Unit (LSU-001)

## Build & Test Commands

```bash
# Run LSU tests
make SIM=icarus COCOTB_TEST_MODULES=test_lsu TOPLEVEL=lsu VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/lsu.v"
```

## Prerequisites

- Icarus Verilog installed (`brew install icarus-verilog` or equivalent)
- Cocotb installed (`pip install cocotb`)
- Project root is current working directory

## Test Structure

| Test | Description | Edge Vector |
|------|-------------|-------------|
| test_load | Verify load address and data path | Load operation |
| test_store | Verify store address and write enable | Store operation |
| test_handshake | Verify ready/valid handshake | Backpressure |
| test_misaligned | Verify misaligned blocked | Misaligned addr |

## Debug Tips

- Use `$display` in Verilog to trace handshake signals
- Check wave traces with `gtkwave` for waveform analysis
- Verify misaligned access produces deterministic zero

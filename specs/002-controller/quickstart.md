# Controller Quickstart

## Running Tests

```bash
make SIM=icarus COCOTB_TEST_MODULES=test_controller TOPLEVEL=controller \
  VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v"
```

## Test Structure

- `test_controller.py` - Cocotb test suite for controller module
- Tests cover: and, sll, sra, lui+add combined, jal+auipc, jalr+auipc
- Edge cases: invalid instruction → ctrl_valid=0

## Debug

```bash
# Run with waveform dump
make SIM=icarus COCOTB_TEST_MODULES=test_controller TOPLEVEL=controller \
  VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v" \
  EXTRA_FLAGS="+define+COCOTB_REDUCED_LOG_FORMAT=0"
```

# Quickstart: Immediate Generator (IMM-001)

## Build & Test Commands

```bash
# Run Immediate Generator tests
make SIM=icarus COCOTB_TEST_MODULES=test_imm_gen TOPLEVEL=imm_gen VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/imm_gen.v"
```

## Prerequisites

- Icarus Verilog installed (`brew install icarus-verilog` or equivalent)
- Cocotb installed (`pip install cocotb`)
- Project root is current working directory

## Test Structure

| Test | Description | Edge Vector |
|------|-------------|-------------|
| test_itype | Verify I-type immediate | I-type |
| test_stype | Verify S-type immediate | S-type |
| test_btype | Verify B-type immediate | B-type |
| test_jtype | Verify J-type immediate | J-type |
| test_utype | Verify U-type immediate | U-type |
| test_invalid | Verify invalid selector -> zero | Invalid sel |

## Debug Tips

- Use `$display` in Verilog to trace immediate bit fields
- Check wave traces with `gtkwave` for waveform analysis
- Verify sign-extension on negative immediates

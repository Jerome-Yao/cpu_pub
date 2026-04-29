# Quickstart: Branch and Jump Unit (BJU-001)

## Build & Test Commands

```bash
# Run Branch/Jump Unit tests
make SIM=icarus COCOTB_TEST_MODULES=test_branch_jump_unit TOPLEVEL=branch_jump_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/branch_jump_unit.v"

# Run assembly tests
make test-asm-auipc-jal
make test-asm-auipc-jalr
```

## Prerequisites

- Icarus Verilog installed (`brew install icarus-verilog` or equivalent)
- Cocotb installed (`pip install cocotb`)
- RISC-V toolchain for assembly tests (if available)
- Project root is current working directory

## Test Structure

| Test | Description | Edge Vector |
|------|-------------|-------------|
| test_jal_target | Verify JAL target = pc + imm_j | JAL redirect |
| test_jal_link | Verify link_pc = pc + 4 | JAL link |
| test_jalr_target | Verify JALR target with bit0 masked | JALR redirect |
| test_jalr_link | Verify link_pc = pc + 4 | JALR link |
| test_branch_taken | Verify redirect when branch_taken=1 | Branch redirect |
| test_branch_not_taken | Verify no redirect when branch_taken=0 | No redirect |

## Debug Tips

- Use `$display` in Verilog to trace target calculation
- Check wave traces with `gtkwave` for waveform analysis
- Verify JALR bit0 masking is enforced

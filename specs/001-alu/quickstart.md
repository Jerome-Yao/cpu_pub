# ALU Quickstart

## Run Tests

```bash
cd /path/to/cpu-project-deepsleep

make SIM=icarus COCOTB_TEST_MODULES=test_alu TOPLEVEL=alu \
  VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v"
```

## Test Coverage

| Operation | Test Cases |
|-----------|------------|
| and | basic AND, all zeros, all ones, mixed patterns |
| sll | shift by 0, shift by 31, normal shifts |
| sra | shift by 0, shift by 31, negative input (arithmetic) |

## File Locations

- RTL: `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v`
- Tests: `tests/test_alu.py`
- Packet: `docs/ai-workflow/modules/alu.work-packet.md`

## Expected Output

```
ALU tests
AND test (0000):    32'd0 & 32'd0 = 32'd0 ... OK
AND test (0001):    32'd1 & 32'd1 = 32'd1 ... OK
...
```

## Troubleshooting

If tests fail:
1. Check Icarus Verilog is installed: `iverilog -v`
2. Check Cocotb is installed: `pip show cocotb`
3. Verify VERILOG_SOURCES path is correct

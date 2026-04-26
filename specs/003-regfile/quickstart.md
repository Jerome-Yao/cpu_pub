# Register File Quickstart

## Test Commands

```bash
# Run regfile tests
make SIM=icarus COCOTB_TEST_MODULES=test_regfile TOPLEVEL=regfile \
  VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v"
```

## Expected Test Coverage

- Reset value verification (all 32 registers)
- Write and readback (ports 1 and 2)
- x0 write-ignore behavior
- Back-to-back write cycles
- Concurrent read during write

## Module Interface

| Signal | Direction | Width | Description |
|--------|-----------|-------|-------------|
| clk | input | 1 | Clock |
| rst_n | input | 1 | Active-low reset |
| rd_addr1 | input | [4:0] | Read address 1 |
| rd_addr2 | input | [4:0] | Read address 2 |
| wr_en | input | 1 | Write enable |
| wr_addr | input | [4:0] | Write address |
| wr_data | input | [31:0] | Write data |
| rd_data1 | output | [31:0] | Read data 1 |
| rd_data2 | output | [31:0] | Read data 2 |

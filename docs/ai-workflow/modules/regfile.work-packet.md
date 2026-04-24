# Register File Work Packet

## Header

- Packet ID: RF-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: High

## 1. Scope

Implement 32x32 register file with:
- two read ports
- one write port
- reset behavior per architecture rule

## 2. Non-Scope

- Multi-write arbitration
- CSR registers
- Banked register file optimization

## 3. Interface Contract

Inputs:
- clk
- rst_n
- rd_addr1[4:0]
- rd_addr2[4:0]
- wr_en
- wr_addr[4:0]
- wr_data[31:0]

Outputs:
- rd_data1[31:0]
- rd_data2[31:0]

Rules:
- Register x0 is hard-wired to zero.
- Write to x0 must be ignored.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v
- tests/test_regfile.py

## 5. Task Pipeline

1. Write failing tests:
   - reset values
   - write and readback
   - x0 write ignore behavior
2. Implement sequential write and combinational read logic.
3. Add edge tests for back-to-back writes.
4. Re-run full test suite.
5. Submit execution report.

## 6. Acceptance Checklist

- x0 always reads zero.
- write to non-zero register works.
- write to x0 has no effect.
- reset behavior deterministic.
- all regfile tests pass.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_regfile TOPLEVEL=regfile VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v"

## 8. Failure Handling

If architecture changes reset semantics:
- stop and request ACR update before coding.

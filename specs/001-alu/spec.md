# ALU Work Packet

## Header

- Packet ID: ALU-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: High

## 1. Scope

Implement ALU operations required by current course requirements:
- and
- sll (shift amount from operand2[4:0])
- sra (shift amount from operand2[4:0])

## 2. Non-Scope

- Multiplication and division
- Floating-point arithmetic
- Pipeline hazard logic

## 3. Interface Contract

Inputs:
- clk
- rst_n
- op_sel[3:0]
- src1[31:0]
- src2[31:0]

Outputs:
- result[31:0]
- result_valid

Operation codes:
- 4'b0000: and
- 4'b0001: sll
- 4'b0010: sra

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v
- tests/test_alu.py
- Makefile (only if adding ALU test target)

## 5. Task Pipeline

1. Create failing cocotb tests for and, sll, sra.
2. Implement minimal RTL to pass tests.
3. Add boundary tests:
   - shift by 0
   - shift by 31
   - signed negative for sra
4. Re-run all ALU tests.
5. Submit execution report.

## 6. Acceptance Checklist

- and operation returns bitwise AND.
- sll uses src2[4:0] as shift amount.
- sra performs arithmetic right shift with sign extension.
- All tests in test_alu.py pass.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_alu TOPLEVEL=alu VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v"

## 8. Failure Handling

If op_sel encoding conflicts with architecture spec:
- Stop and raise ACR request.
- Do not redefine opcode locally.

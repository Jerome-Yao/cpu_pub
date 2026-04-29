# Controller Work Packet

## Header

- Packet ID: CTRL-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: High

## 1. Scope

Implement decode-to-control mapping for baseline operations:
- and
- sll
- sra
- lui+add combined flow marker
- jal+auipc combined scenario control flow
- jalr+auipc combined scenario control flow

## 2. Non-Scope

- Branch prediction
- Pipeline stall and forwarding policy
- Exception and ecall handling

## 3. Interface Contract

Inputs:
- instr[31:0]

Outputs:
- alu_op[3:0]
- reg_write_en
- src2_is_imm
- ctrl_valid

Behavior:
- Decode known instruction forms into control signals.
- Unsupported instruction must set ctrl_valid=0.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v
- tests/test_controller.py

## 5. Task Pipeline

1. Build failing decode tests for required instructions.
2. Implement decode table or combinational decode logic.
3. Add directed tests for:
	- auipc followed by jal
	- auipc followed by jalr
4. Add invalid instruction test case.
5. Re-run full controller test suite.
6. Produce execution report with instruction coverage summary.

## 6. Acceptance Checklist

- Known instructions decode into expected control outputs.
- auipc+jump combined scenarios match expected control behavior.
- Unsupported instruction returns ctrl_valid=0.
- No latch inference in combinational decode.
- All controller tests pass.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_controller TOPLEVEL=controller VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v"

## 8. Failure Handling

If required instruction encoding is unclear:
- Block task and request encoding clarification.
- Do not guess opcodes from external assumptions.

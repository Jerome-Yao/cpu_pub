# Branch and Jump Unit Work Packet

## Header

- Packet ID: BJU-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: High

## 1. Scope

Implement branch and jump target generation and redirect control for:
- jal
- jalr
- branch compare redirect (baseline predict-not-taken correction)
- auipc-related PC-relative address path dependency for combined scenarios

## 2. Non-Scope

- Branch prediction optimization
- Global history or BTB design
- Exception or interrupt redirect

## 3. Interface Contract

Inputs:
- pc_curr[31:0]
- rs1_val[31:0]
- imm_i[31:0]
- imm_b[31:0]
- imm_j[31:0]
- is_branch
- is_jal
- is_jalr
- branch_taken

Outputs:
- redirect_valid
- redirect_pc[31:0]
- link_pc[31:0]

Rules:
- `link_pc = pc_curr + 32'd4` for `jal` and `jalr`.
- `jal` target: `pc_curr + imm_j`.
- `jalr` target: `(rs1_val + imm_i) & 32'hFFFF_FFFE`.
- Branch redirect when `is_branch && branch_taken`.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/branch_jump_unit.v
- tests/test_branch_jump_unit.py
- tests/asm/test_auipc_jal.S
- tests/asm/test_auipc_jalr.S

## 5. Task Pipeline

1. Build failing unit tests for jal and jalr target/link behavior.
2. Add directed tests for branch redirect taken vs not-taken.
3. Add scenario tests for auipc+jal and auipc+jalr flow.
4. Implement combinational target and redirect logic.
5. Re-run packet tests and scenario assembly tests.
6. Submit execution report with redirect coverage table.

## 6. Acceptance Checklist

- jal target and link address are correct.
- jalr target masking for bit0 is enforced.
- Branch redirect behavior matches predict-not-taken correction flow.
- auipc+jump scenarios pass directed tests.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_branch_jump_unit TOPLEVEL=branch_jump_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/branch_jump_unit.v"
- make test-asm-auipc-jal
- make test-asm-auipc-jalr

## 8. Failure Handling

If immediate form wiring or jalr target policy conflicts with architecture spec:
- Stop and raise ACR request.
- Do not redefine redirect semantics locally.

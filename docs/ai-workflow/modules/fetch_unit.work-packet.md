# Fetch Unit Work Packet

## Header

- Packet ID: IFU-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: High

## 1. Scope

Implement instruction fetch and PC update baseline behavior:
- sequential fetch (`pc + 4`)
- redirect handling from branch/jump path
- fetch valid gating for stall and flush scenarios

## 2. Non-Scope

- Branch prediction structures (BTB/BHT/RAS)
- Instruction cache design
- Virtual memory and MMU translation

## 3. Interface Contract

Inputs:
- clk
- rst_n
- fetch_en
- redirect_valid
- redirect_pc[31:0]
- stall_if
- flush_if

Outputs:
- pc_if[31:0]
- instr_valid_if
- imem_addr[31:0]

Rules:
- Reset PC base address is fixed to `32'h0000_0000`.
- When `redirect_valid=1`, next fetch PC must be `redirect_pc`.
- When stalled, PC and fetch-valid must hold deterministic state.
- `imem_addr` mirrors active fetch PC.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fetch_unit.v
- tests/test_fetch_unit.py

## 5. Task Pipeline

1. Create failing tests for reset PC behavior and sequential fetch.
2. Add directed tests for redirect, stall, and flush interactions.
3. Implement PC update and valid gating logic.
4. Re-run unit tests and integration smoke tests.
5. Submit execution report with cycle-by-cycle PC traces.

## 6. Acceptance Checklist

- Reset PC behavior matches frozen reset vector policy.
- Redirect takes priority over sequential increment.
- Stall and flush interactions are deterministic.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_fetch_unit TOPLEVEL=fetch_unit VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fetch_unit.v"

## 8. Failure Handling

If reset vector or redirect priority policy changes:
- Stop and raise ACR request.
- Do not hardcode alternate boot address locally.

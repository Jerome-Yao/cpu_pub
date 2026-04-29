# Load Store Unit Work Packet

## Header

- Packet ID: LSU-001
- Owner: Architect AI
- Executor: Executor AI
- Status: Approved
- Priority: Medium

## 1. Scope

Implement baseline memory access path for data operations:
- effective address generation hookup (`base + offset`)
- load data path to writeback
- store data path to memory interface
- request-valid/ready handshake baseline

## 2. Non-Scope

- Cache hierarchy
- Misaligned access emulation
- Memory-mapped peripheral protocol extensions

## 3. Interface Contract

Inputs:
- clk
- rst_n
- lsu_valid
- is_load
- is_store
- addr_base[31:0]
- addr_offs[31:0]
- store_data[31:0]
- dmem_rdata[31:0]
- dmem_ready

Outputs:
- lsu_done
- load_result[31:0]
- dmem_valid
- dmem_we
- dmem_addr[31:0]
- dmem_wdata[31:0]

Rules:
- Effective address is `addr_base + addr_offs`.
- Access width policy is frozen to word-only baseline (`32-bit`).
- Misaligned behavior policy is frozen to block access without side effects: when `dmem_addr[1:0] != 2'b00`, LSU must not assert `dmem_valid`, must return `lsu_done=1`, and must drive `load_result=32'h0000_0000` deterministically.

## 4. File Whitelist

Allowed to edit only:
- cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/lsu.v
- tests/test_lsu.py

## 5. Task Pipeline

1. Create failing tests for load and store handshake flow.
2. Add tests for ready-late and backpressure behavior.
3. Implement LSU request and completion logic.
4. Add policy tests for access width and alignment once frozen.
5. Re-run unit tests and memory-path integration smoke test.
6. Submit execution report with handshake timing traces.

## 6. Acceptance Checklist

- Load/store address and data path are correct.
- Handshake behavior is deterministic under backpressure.
- Access width and alignment behavior match frozen policy.
- No edits outside whitelist.

## 7. Test Commands

- make SIM=icarus COCOTB_TEST_MODULES=test_lsu TOPLEVEL=lsu VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/lsu.v"

## 8. Failure Handling

If memory wrapper protocol is updated:
- Stop and raise ACR request.
- Do not locally redefine ready/valid semantics.

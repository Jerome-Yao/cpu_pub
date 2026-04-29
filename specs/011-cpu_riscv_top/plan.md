# Implementation Plan: cpu_riscv_top

**Branch**: `011-cpu_riscv_top` | **Date**: 2026-04-27 | **Spec**: [spec.md](./spec.md)
**Input**: Architecture specification from `docs/ai-workflow/10-architecture-spec.md`

## Summary

Implement the CPU top module that integrates all 9 baseline modules (fetch_unit, decode_unit, controller, regfile, imm_gen, alu, branch_jump_unit, lsu, wb_mux) into a coherent single-cycle RISC-V core. Debug interface signals are reserved for future UART debug module integration.

## Technical Context

**Language/Version**: Verilog (IEEE 1364-2005)
**Primary Dependencies**: All 9 baseline modules (RTL complete, tests passing)
**Storage**: N/A (hardware module)
**Testing**: Integration test (`test_cpu_riscv_top.py`) + assembly program tests
**Target Platform**: Xilinx Vivado (FPGA), simulation via Icarus
**Project Type**: Top-level integration module
**Performance Goals**: Single-cycle execution for baseline R2-1 ~ R2-6 instructions
**Constraints**: Must support both single-cycle (mode=0) and pipeline (mode=1) cores; mode switch on reset-only

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Gate | Status | Notes |
|------|--------|-------|
| I. Test-First Execution | ✅ PASS | Integration tests must verify all 9 modules work together |
| II. Work Packet Isolation | ⚠️ NEEDS CLARIFICATION | cpu_riscv_top integrates many modules - whitelist scope TBD |
| III. Packet State Machine | ✅ PASS | Follows: Draft→Approved→In Progress→Test Passed→Closed |
| IV. Requirement Traceability | ✅ PASS | cpu_riscv_top maps to TOP-001, R4-1 delivery tests |
| V. Integration Quality Gates | ⚠️ NEEDS CLARIFICATION | What constitutes "pass" for integration tests? |

## Module Interface Summary

### fetch_unit
| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| clk | 1 | Input | Clock |
| rst_n | 1 | Input | Active-low reset |
| fetch_en | 1 | Input | Enable fetching |
| redirect_valid | 1 | Input | Redirect PC to redirect_pc |
| redirect_pc | 32 | Input | Redirect target address |
| stall_if | 1 | Input | Freeze PC |
| flush_if | 1 | Input | Invalidate current fetch |
| pc_if | 32 | Output | Current PC value |
| instr_valid_if | 1 | Output | Fetch output valid |
| imem_addr | 32 | Output | Memory address request |

### decode_unit
| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| instr | 32 | Input | Instruction to decode |
| instr_valid | 1 | Input | Instruction valid |
| dec_valid | 1 | Output | Decode output valid |
| opcode | 7 | Output | Opcode field |
| rd_idx | 5 | Output | Destination register |
| rs1_idx | 5 | Output | Source register 1 |
| rs2_idx | 5 | Output | Source register 2 |
| funct3 | 3 | Output | Function field 3 |
| funct7 | 7 | Output | Function field 7 |
| imm_sel | 3 | Output | Immediate select |

### controller
| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| instr | 32 | Input | Full instruction |
| alu_op | 4 | Output | ALU operation select |
| reg_write_en | 1 | Output | Register write enable |
| src2_is_imm | 1 | Output | Select imm vs rs2 |
| ctrl_valid | 1 | Output | Control signal valid |

### regfile
| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| clk | 1 | Input | Clock |
| rst_n | 1 | Input | Active-low reset |
| rd_addr1 | 5 | Input | Read address 1 |
| rd_data1 | 32 | Output | Read data 1 |
| rd_addr2 | 5 | Input | Read address 2 |
| rd_data2 | 32 | Output | Read data 2 |
| wr_en | 1 | Input | Write enable |
| wr_addr | 5 | Input | Write address |
| wr_data | 32 | Input | Write data |

### imm_gen
| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| instr | 32 | Input | Full instruction |
| imm_sel | 3 | Input | Immediate format select |
| imm_out | 32 | Output | Sign-extended immediate |

### alu
| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| clk | 1 | Input | Clock |
| rst_n | 1 | Input | Active-low reset |
| op_sel | 4 | Input | Operation select |
| src1 | 32 | Input | Operand 1 |
| src2 | 32 | Input | Operand 2 |
| result | 32 | Output | ALU result |
| result_valid | 1 | Output | Result valid |

### branch_jump_unit
| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| pc_curr | 32 | Input | Current PC |
| rs1_val | 32 | Input | Register value |
| imm_i | 32 | Input | I-type immediate |
| imm_b | 32 | Input | B-type immediate |
| imm_j | 32 | Input | J-type immediate |
| is_branch | 1 | Input | Branch operation |
| is_jal | 1 | Input | JAL operation |
| is_jalr | 1 | Input | JALR operation |
| branch_taken | 1 | Input | Branch condition result |
| redirect_pc | 32 | Output | Redirect address |
| redirect_valid | 1 | Output | Redirect valid |
| link_pc | 32 | Output | Link address (pc+4) |

### lsu
| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| clk | 1 | Input | Clock |
| rst_n | 1 | Input | Active-low reset |
| lsu_valid | 1 | Input | LSU request valid |
| is_load | 1 | Input | Load operation |
| is_store | 1 | Input | Store operation |
| addr_base | 32 | Input | Base address |
| addr_offs | 32 | Input | Offset address |
| store_data | 32 | Input | Data to store |
| dmem_rdata | 32 | Input | Memory read data |
| dmem_ready | 1 | Input | Memory ready |
| lsu_done | 1 | Output | Operation complete |
| load_result | 32 | Output | Loaded data |
| dmem_valid | 1 | Output | Memory request valid |
| dmem_we | 1 | Output | Memory write enable |
| dmem_addr | 32 | Output | Memory address |
| dmem_wdata | 32 | Output | Memory write data |

### wb_mux
| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| wb_sel | 3 | Input | Writeback source select |
| alu_res | 32 | Input | ALU result |
| lsu_res | 32 | Input | LSU result |
| link_res | 32 | Input | Link result |
| acc_res | 32 | Input | Accelerator result |
| wb_data | 32 | Output | Writeback data |
| wb_valid | 1 | Output | Writeback valid |

## Data Flow (Single-Cycle)

```
                    +------------------+
                    |   fetch_unit     |
                    |  (PC update)     |
                    +--------+---------+
                             |
                    pc_if, instr_valid_if
                             |
                             v
+----------------+    +------+------+    +-----------+
|  inst_mem      |--->|decode_unit |--->|controller |
|  (imem)        |    +-------------+    +-----+----+
+----------------+                             |
                                               | ctrl_*
                                               v
+----------------+    +------+------+    +-----+----+    +------------+
| regfile        |<---|imm_gen      |    |alu         |--->|wb_mux      |
| (read)         |    +-------------+    |            |    +-----+------+
+--------+-------+         |             +------------+          |
         |                 | imm_out                                   |
         v                 v                                     +---+---+
  rs1_val, rs2_val   src2_imm?                                 |regfile|
                                                              |(write)|
                                                              +-------+
```

## Control Signal Summary

| Instruction | alu_op | reg_write_en | src2_is_imm | wb_sel | is_branch/jal/jalr | lsu_valid |
|-------------|--------|--------------|-------------|--------|-------------------|-----------|
| and         | 0000   | 1            | 1           | 000    | 0/0/0             | 0         |
| sll         | 0001   | 1            | 1           | 000    | 0/0/0             | 0         |
| sra         | 0010   | 1            | 1           | 000    | 0/0/0             | 0         |
| add         | 0000   | 1            | 1           | 000    | 0/0/0             | 0         |
| lui         | 0000   | 1            | 1           | 000    | 0/0/0             | 0         |
| auipc       | 0000   | 1            | 1           | 000    | 0/0/0             | 0         |
| jal         | 0000   | 1            | 0           | 010    | 0/1/0             | 0         |
| jalr        | 0000   | 1            | 0           | 010    | 0/0/1             | 0         |
| beq/bne/etc | 0000   | 0            | 0           | 000    | 1/0/0             | 0         |
| lw          | 0000   | 1            | 1           | 001    | 0/0/0             | 1         |
| sw          | 0000   | 0            | 1           | 000    | 0/0/0             | 1         |

## Debug Interface (Reserved)

```verilog
// Debug signals - reserved for future UART debug module
output [31:0] dbg_pc,           // Current PC for debugging
output [31:0] dbg_regfile_data, // Debug readback data
input  [4:0]  dbg_regfile_addr, // Debug register address
input         dbg_halt,         // Halt CPU
input         dbg_step,         // Single step
output        dbg_halted        // CPU halted status
```

## Open Questions (NEEDS CLARIFICATION)

1. **Immediate Generator Issue**: `controller` does not output `imm_sel` - the `decode_unit` outputs `imm_sel` but the controller doesn't seem to use it. Need to verify if `imm_sel` routes directly from `decode_unit` to `imm_gen`.

2. **ALU Src2 Selection**: The `src2_is_imm` from controller should select between `rs2_val` and `imm_out` for ALU src2 input.

3. **branch_taken Signal**: Where does `branch_taken` come from? The controller doesn't generate it - likely from ALU comparison or separate comparison logic.

4. **Memory Model**: What memory interface should be used? Simple synchronous RAM or external memory model?

5. **Integration Test Definition**: What constitutes a "passing" integration test?

## Phase 1: Design & Contracts

### cpu_riscv_top Interface

```verilog
module cpu_riscv_top (
    // Clock and reset
    input wire clk,
    input wire rst_n,

    // Mode selection (reset-only switch)
    input wire mode,  // 0=single-cycle, 1=pipeline

    // Instruction memory interface
    output wire [31:0] imem_addr,
    input  wire [31:0] imem_rdata,
    output wire        imem_valid,

    // Data memory interface
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    input  wire [31:0] dmem_rdata,
    output wire        dmem_we,
    output wire        dmem_valid,
    input  wire        dmem_ready,

    // Debug interface (reserved)
    output [31:0] dbg_pc,
    output        dbg_halted
);
```

### Instantiation Template

```verilog
// Fetch stage
fetch_unit u_fetch (
    .clk            (clk),
    .rst_n          (rst_n),
    .fetch_en       (fetch_en),
    .redirect_valid (redirect_valid),
    .redirect_pc    (redirect_pc),
    .stall_if       (stall_if),
    .flush_if       (flush_if),
    .pc_if          (pc_if),
    .instr_valid_if (instr_valid_if),
    .imem_addr      (imem_addr)
);

// Decode stage
decode_unit u_decode (
    .instr      (imem_rdata),
    .instr_valid(instr_valid_if),
    // ... outputs
);

// Control
controller u_ctrl (
    .instr (imem_rdata),
    // ... outputs
);

// Register file
regfile u_regfile (
    .clk       (clk),
    .rst_n     (rst_n),
    // ... ports
);

// Immediate generation
imm_gen u_imm (
    .instr   (imem_rdata),
    .imm_sel (decoded_imm_sel),
    .imm_out (imm_out)
);

// Execute
alu u_alu (
    .clk     (clk),
    .rst_n   (rst_n),
    .op_sel  (alu_op),
    .src1    (rs1_val),
    .src2    (alu_src2),
    .result  (alu_res),
    .result_valid (alu_valid)
);

// Branch/Jump
branch_jump_unit u_bju (
    .pc_curr     (pc_if),
    .rs1_val     (rs1_val),
    .imm_i       (imm_out),
    .imm_b       (imm_out),
    .imm_j       (imm_out),
    .is_branch   (is_branch),
    .is_jal      (is_jal),
    .is_jalr     (is_jalr),
    .branch_taken(branch_taken),
    .redirect_pc (redirect_pc),
    .redirect_valid (redirect_valid),
    .link_pc     (link_pc)
);

// Load/Store
lsu u_lsu (
    .clk         (clk),
    .rst_n       (rst_n),
    // ... ports
);

// Writeback
wb_mux u_wb (
    .wb_sel   (wb_sel),
    .alu_res  (alu_res),
    .lsu_res  (load_result),
    .link_res (link_pc),
    .acc_res  (32'b0),  // Not used in M1
    .wb_data  (wb_data),
    .wb_valid (wb_valid)
);
```

## Next Steps

1. **Resolve Open Questions** - Clarify imm_sel routing, branch_taken source, memory model
2. **Create spec.md** - Document detailed interface contracts
3. **Design cpu_riscv_top.v** - Top-level integration
4. **Create integration test** - Verify all modules work together
5. **Run assembly program test** - R2-1 ~ R2-6 instructions

## Files to Create/Modify

| File | Action | Description |
|------|--------|-------------|
| `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v` | CREATE | Top-level integration |
| `tests/test_cpu_riscv_top.py` | CREATE | Integration test |
| `tests/asm/test_r2_1_to_r2_6.S` | CREATE | Assembly test for basic instructions |
| `specs/011-cpu_riscv_top/spec.md` | CREATE | Detailed specification |
| `specs/011-cpu_riscv_top/quickstart.md` | CREATE | Implementation quickstart |
| `docs/ai-workflow/PROGRESS.md` | UPDATE | Mark cpu_riscv_top as In Progress |

# Quickstart: cpu_riscv_top Implementation

## Step 1: Create cpu_riscv_top.v

Create the top-level integration module at:
`cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v`

### Core Signal Definitions

```verilog
module cpu_riscv_top (
    input wire clk,
    input wire rst_n,
    input wire mode,

    // IMEM interface
    output [31:0] imem_addr,
    input  [31:0] imem_rdata,
    output        imem_valid,

    // DMEM interface
    output [31:0] dmem_addr,
    output [31:0] dmem_wdata,
    input  [31:0] dmem_rdata,
    output        dmem_we,
    output        dmem_valid,
    input        dmem_ready,

    // Debug (reserved)
    output [31:0] dbg_pc,
    output        dbg_halted
);
```

### Internal Signal Bundle

```verilog
// Fetch stage
wire [31:0] pc_if;
wire        instr_valid_if;
wire        fetch_en;
wire        redirect_valid;
wire [31:0] redirect_pc;
wire        stall_if;
wire        flush_if;

// Decode stage
wire [6:0]  opcode;
wire [4:0]  rd_idx, rs1_idx, rs2_idx;
wire [2:0]  funct3;
wire [6:0]  funct7;
wire [2:0]  imm_sel;
wire        dec_valid;

// Control
wire [3:0]  alu_op;
wire        reg_write_en;
wire        src2_is_imm;
wire        ctrl_valid;
wire        is_branch, is_jal, is_jalr;
wire        lsu_valid, is_load, is_store;
wire [2:0]  wb_sel;

// Register file
wire [4:0]  rd_addr1 = rs1_idx;
wire [4:0]  rd_addr2 = rs2_idx;
wire [31:0] rs1_val, rs2_val;
wire        wr_en;
wire [4:0]  wr_addr = rd_idx;
wire [31:0] wr_data;

// Immediate
wire [31:0] imm_out;

// ALU
wire [31:0] alu_src2 = src2_is_imm ? imm_out : rs2_val;
wire [31:0] alu_res;
wire        alu_valid;

// Branch/Jump
wire        branch_taken;
wire [31:0] link_pc;

// LSU
wire [31:0] load_result;
wire        lsu_done;

// Writeback
wire [31:0] wb_data;
wire         wb_valid;
```

## Step 2: Instantiate All Modules

```verilog
// Fetch Unit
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

// Decode Unit
decode_unit u_decode (
    .instr      (imem_rdata),
    .instr_valid(instr_valid_if),
    .dec_valid  (dec_valid),
    .opcode     (opcode),
    .rd_idx     (rd_idx),
    .rs1_idx    (rs1_idx),
    .rs2_idx    (rs2_idx),
    .funct3     (funct3),
    .funct7     (funct7),
    .imm_sel    (imm_sel)
);

// Controller
controller u_ctrl (
    .instr        (imem_rdata),
    .alu_op       (alu_op),
    .reg_write_en (reg_write_en),
    .src2_is_imm  (src2_is_imm),
    .ctrl_valid   (ctrl_valid)
);

// Register File
regfile u_regfile (
    .clk       (clk),
    .rst_n     (rst_n),
    .rd_addr1  (rd_addr1),
    .rd_data1  (rs1_val),
    .rd_addr2  (rd_addr2),
    .rd_data2  (rs2_val),
    .wr_en     (wr_en),
    .wr_addr   (wr_addr),
    .wr_data   (wr_data)
);

// Immediate Generator
imm_gen u_imm (
    .instr   (imem_rdata),
    .imm_sel (imm_sel),
    .imm_out (imm_out)
);

// ALU
alu u_alu (
    .clk           (clk),
    .rst_n         (rst_n),
    .op_sel        (alu_op),
    .src1          (rs1_val),
    .src2          (alu_src2),
    .result        (alu_res),
    .result_valid  (alu_valid)
);

// Branch/Jump Unit
branch_jump_unit u_bju (
    .pc_curr      (pc_if),
    .rs1_val      (rs1_val),
    .imm_i        (imm_out),
    .imm_b        (imm_out),
    .imm_j        (imm_out),
    .is_branch    (is_branch),
    .is_jal       (is_jal),
    .is_jalr      (is_jalr),
    .branch_taken (branch_taken),
    .redirect_pc   (redirect_pc),
    .redirect_valid(redirect_valid),
    .link_pc      (link_pc)
);

// LSU
lsu u_lsu (
    .clk         (clk),
    .rst_n       (rst_n),
    .lsu_valid   (lsu_valid),
    .is_load     (is_load),
    .is_store    (is_store),
    .addr_base   (rs1_val),
    .addr_offs   (imm_out),
    .store_data  (rs2_val),
    .dmem_rdata  (dmem_rdata),
    .dmem_ready  (dmem_ready),
    .lsu_done    (lsu_done),
    .load_result (load_result),
    .dmem_valid  (dmem_valid),
    .dmem_we     (dmem_we),
    .dmem_addr   (dmem_addr),
    .dmem_wdata  (dmem_wdata)
);

// Writeback Mux
wb_mux u_wb (
    .wb_sel   (wb_sel),
    .alu_res  (alu_res),
    .lsu_res  (load_result),
    .link_res (link_pc),
    .acc_res  (32'b0),
    .wb_data  (wb_data),
    .wb_valid (wb_valid)
);
```

## Step 3: Add Control Signal Logic

```verilog
// Branch condition evaluation (funct3[2:0])
// 000: beq  (branch_taken = (rs1 == rs2))
// 001: bne  (branch_taken = (rs1 != rs2))
// 100: blt  (branch_taken = ($signed(rs1) < $signed(rs2)))
// 101: bge  (branch_taken = ($signed(rs1) >= $signed(rs2)))

assign branch_taken = is_branch & (
    (funct3 == 3'b000 && rs1_val == rs2_val) ||  // beq
    (funct3 == 3'b001 && rs1_val != rs2_val) ||  // bne
    (funct3 == 3'b100 && $signed(rs1_val) < $signed(rs2_val)) ||  // blt
    (funct3 == 3'b101 && $signed(rs1_val) >= $signed(rs2_val))    // bge
);

// Controller outputs from decode
assign is_branch = dec_valid && (opcode == 7'b1100011);
assign is_jal    = dec_valid && (opcode == 7'b1101111);
assign is_jalr   = dec_valid && (opcode == 7'b1100111);
assign is_load   = dec_valid && (opcode == 7'b0000011);
assign is_store  = dec_valid && (opcode == 7'b0100011);
assign lsu_valid = is_load || is_store;

// WB sel: 000=alu, 001=lsu, 010=link
assign wb_sel = is_load ? 3'b001 :
                (is_jal || is_jalr) ? 3'b010 :
                3'b000;

// Register write enable
assign wr_en = reg_write_en && ctrl_valid && dec_valid;

// Writeback data
assign wr_data = wb_data;

// Fetch control
assign fetch_en = 1'b1;  // Always fetch in single-cycle
assign flush_if = redirect_valid || (dec_valid && (is_branch || is_jal || is_jalr) && !(is_branch && !branch_taken));
assign stall_if = 1'b0;  // No stalls in single-cycle

// imem_valid
assign imem_valid = fetch_en;
```

## Step 4: Create Integration Test

Create `tests/test_cpu_riscv_top.py`:

```python
import cocotb
from cocotb.triggers import Timer, RisingEdge
from cocotb.runner import get_runner

@cocotb.test
async def test_cpu_and_instruction(dut):
    """Test AND instruction"""
    clk = dut.clk
    rst_n = dut.rst_n

    # Reset
    rst_n.value = 0
    await RisingEdge(clk)
    await Timer(1, unit='ns')
    rst_n.value = 1
    await RisingEdge(clk)

    # Load instruction: and x3, x1, x2 (and r3 = r1 & r2)
    # lui x1, 0x12345; lui x2, 0xDEADB; and x3, x1, x2
    # ... (need instruction memory model)

    await Timer(100, unit='ns')
```

## Step 5: Run Integration Test

```bash
uv run make cpu_riscv_top
```

## Common Issues

1. **branch_taken not defined**: Add comparison logic based on funct3
2. **imem_valid feedback loop**: Make sure imem_valid is registered, not combinational
3. **flush timing**: Flush should happen when redirect is taken, not when redirect is issued

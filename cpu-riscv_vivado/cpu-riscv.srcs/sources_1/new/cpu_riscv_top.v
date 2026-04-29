// cpu_riscv_top.v
// RISC-V CPU Top-Level Integration Module
// Single-cycle core integrating all 9 baseline modules

`timescale 1ns / 1ps

module cpu_riscv_top (
    // Clock and reset
    input wire clk,
    input wire rst_n,

    // Mode selection (reset-only switch)
    input wire mode,  // 0=single-cycle, 1=pipeline

    // Instruction memory interface
    output wire [31:0] imem_addr,
    input wire [31:0] imem_rdata,
    output wire imem_valid,

    // Data memory interface
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    input wire [31:0] dmem_rdata,
    output wire dmem_we,
    output wire dmem_valid,
    input wire dmem_ready,

    // Debug interface (reserved for future UART debug module)
    output wire [31:0] dbg_pc,
    output wire dbg_halted,

    // Debug register read interface
    input wire [4:0] dbg_reg_addr,
    output wire [31:0] dbg_reg_data
);

`ifdef WAVES
    initial begin
        $dumpfile("sim_build/dump.vcd");
        $dumpvars(0, cpu_riscv_top);
    end
`endif

    // ============================================================
    // FETCH STAGE SIGNALS
    // ============================================================
    wire [31:0] pc_if;
    wire instr_valid_if;
    wire fetch_en;
    wire redirect_valid;
    wire [31:0] redirect_pc;
    wire stall_if;
    wire flush_if;

    // ============================================================
    // DECODE STAGE SIGNALS
    // ============================================================
    wire [6:0] opcode;
    wire [4:0] rd_idx;
    wire [4:0] rs1_idx;
    wire [4:0] rs2_idx;
    wire [2:0] funct3;
    wire [6:0] funct7;
    wire [2:0] imm_sel;
    wire dec_valid;

    // ============================================================
    // CONTROL SIGNALS
    // ============================================================
    wire [3:0] alu_op;
    wire reg_write_en;
    wire src2_is_imm;
    wire ctrl_valid;
    wire acc_ctrl_valid;
    wire [3:0] acc_op;
    wire is_branch;
    wire is_jal;
    wire is_jalr;
    wire is_load;
    wire is_store;
    wire is_auipc;
    wire lsu_valid;
    wire [2:0] wb_sel;

    // ============================================================
    // REGISTER FILE SIGNALS
    // ============================================================
    wire [4:0] rd_addr1;
    wire [4:0] rd_addr2;
    wire [31:0] rs1_val;
    wire [31:0] rs2_val;
    wire wr_en;
    wire [4:0] wr_addr;
    wire [31:0] wr_data;

    assign rd_addr1 = rs1_idx;
    assign rd_addr2 = rs2_idx;
    assign wr_addr = rd_idx;

    // ============================================================
    // IMMEDIATE GENERATOR
    // ============================================================
    wire [31:0] imm_out;

    // ============================================================
    // ALU SIGNALS
    // ============================================================
    wire [31:0] alu_src2;
    wire [31:0] alu_src1;
    wire [31:0] alu_res;
    wire alu_valid;

    assign alu_src2 = src2_is_imm ? imm_out : rs2_val;
    assign alu_src1 = is_auipc ? pc_if : rs1_val;

    // ============================================================
    // BRANCH/JUMP UNIT SIGNALS
    // ============================================================
    wire branch_taken;
    wire [31:0] link_pc;

    // ============================================================
    // LSU SIGNALS
    // ============================================================
    wire [31:0] load_result;
    wire lsu_done;

    // ============================================================
    // ACCELERATOR SIGNALS
    // ============================================================
    wire [31:0] acc_result;
    wire acc_done;
    wire acc_err_unused;
    wire [31:0] popcount_result;
    wire popcount_done;
    wire popcount_err;
    wire [31:0] fp16_classify_result;
    wire fp16_classify_done;
    wire fp16_classify_err;
    wire [31:0] fp16_q34_result;
    wire fp16_q34_done;
    wire fp16_q34_err;

    // ============================================================
    // WRITEBACK SIGNALS
    // ============================================================
    wire [31:0] wb_data;
    wire wb_valid;

    // ============================================================
    // DEBUG SIGNALS (Reserved for future UART debug module)
    // ============================================================
    assign dbg_pc = pc_if;
    assign dbg_halted = 1'b0;  // Reserved for future use
    // dbg_reg_data is connected directly to regfile debug port

    // ============================================================
    // CONTROL SIGNAL LOGIC
    // ============================================================

    // Branch condition evaluation based on funct3
    // 000: beq  (branch_taken = (rs1 == rs2))
    // 001: bne  (branch_taken = (rs1 != rs2))
    // 100: blt  (branch_taken = ($signed(rs1) < $signed(rs2)))
    // 101: bge  (branch_taken = ($signed(rs1) >= $signed(rs2)))
    wire branch_cond_met;
    assign branch_cond_met =
        (funct3 == 3'b000 && rs1_val == rs2_val) ||   // beq
        (funct3 == 3'b001 && rs1_val != rs2_val) ||   // bne
        (funct3 == 3'b100 && $signed(rs1_val) < $signed(rs2_val)) ||   // blt (signed)
        (funct3 == 3'b101 && $signed(rs1_val) >= $signed(rs2_val));    // bge (signed)

    assign branch_taken = is_branch && branch_cond_met;

    // Instruction type detection
    assign is_branch = dec_valid && (opcode == 7'b1100011);
    assign is_jal    = dec_valid && (opcode == 7'b1101111);
    assign is_jalr   = dec_valid && (opcode == 7'b1100111);
    assign is_load   = dec_valid && (opcode == 7'b0000011);
    assign is_store  = dec_valid && (opcode == 7'b0100011);
    assign is_auipc  = dec_valid && (opcode == 7'b0010111);
    assign lsu_valid = is_load || is_store;

    // Writeback select: 000=alu, 001=lsu, 010=link
    assign wb_sel = acc_ctrl_valid ? 3'b011 :
                    is_load ? 3'b001 :
                    (is_jal || is_jalr) ? 3'b010 :
                    3'b000;

    // Register write enable
    assign wr_en = reg_write_en && ctrl_valid && dec_valid &&
                   (!acc_ctrl_valid || acc_done);

    // Writeback data
    assign wr_data = wb_data;

    // Fetch control signals
    assign fetch_en = 1'b1;  // Always fetch in single-cycle
    assign stall_if = 1'b0;  // No stalls in single-cycle
    assign flush_if = redirect_valid;  // Flush when redirect is valid

    // imem_valid indicates fetch is active
    assign imem_valid = fetch_en;

    // ============================================================
    // FETCH UNIT
    // ============================================================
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

    // ============================================================
    // DECODE UNIT
    // ============================================================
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

    // ============================================================
    // CONTROLLER
    // ============================================================
    controller u_ctrl (
        .instr        (imem_rdata),
        .alu_op       (alu_op),
        .reg_write_en (reg_write_en),
        .src2_is_imm  (src2_is_imm),
        .ctrl_valid   (ctrl_valid),
        .acc_valid    (acc_ctrl_valid),
        .acc_op       (acc_op)
    );

    // ============================================================
    // REGISTER FILE
    // ============================================================
    regfile u_regfile (
        .clk       (clk),
        .rst_n     (rst_n),
        .rd_addr1  (rd_addr1),
        .rd_data1  (rs1_val),
        .rd_addr2   (rd_addr2),
        .rd_data2  (rs2_val),
        .wr_en     (wr_en),
        .wr_addr   (wr_addr),
        .wr_data   (wr_data),
        .dbg_addr  (dbg_reg_addr),
        .dbg_data  (dbg_reg_data)
    );

    // ============================================================
    // IMMEDIATE GENERATOR
    // ============================================================
    imm_gen u_imm (
        .instr   (imem_rdata),
        .imm_sel (imm_sel),
        .imm_out (imm_out)
    );

    // ============================================================
    // ALU
    // ============================================================
    alu u_alu (
        .clk          (clk),
        .rst_n        (rst_n),
        .op_sel       (alu_op),
        .src1         (alu_src1),
        .src2         (alu_src2),
        .result       (alu_res),
        .result_valid (alu_valid)
    );

    // ============================================================
    // BRANCH/JUMP UNIT
    // ============================================================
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
        .redirect_pc  (redirect_pc),
        .redirect_valid (redirect_valid),
        .link_pc      (link_pc)
    );

    // ============================================================
    // LSU (Load/Store Unit)
    // ============================================================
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

    // ============================================================
    // ACCELERATOR: POPCOUNT8
    // ============================================================
    popcount8_unit u_popcount8 (
        .acc_valid  (acc_ctrl_valid),
        .acc_op     (acc_op),
        .acc_src1   (rs1_val),
        .acc_src2   (rs2_val),
        .acc_done   (popcount_done),
        .acc_result (popcount_result),
        .acc_err    (popcount_err)
    );

    fp16_classify_unit u_fp16_classify (
        .acc_valid  (acc_ctrl_valid),
        .acc_op     (acc_op),
        .acc_src1   (rs1_val),
        .acc_src2   (rs2_val),
        .acc_done   (fp16_classify_done),
        .acc_result (fp16_classify_result),
        .acc_err    (fp16_classify_err)
    );

    fp16_q34_unit u_fp16_q34 (
        .acc_valid  (acc_ctrl_valid),
        .acc_op     (acc_op),
        .acc_src1   (rs1_val),
        .acc_src2   (rs2_val),
        .acc_done   (fp16_q34_done),
        .acc_result (fp16_q34_result),
        .acc_err    (fp16_q34_err)
    );

    assign acc_done = popcount_done || fp16_classify_done || fp16_q34_done;
    assign acc_result = popcount_done ? popcount_result :
                        fp16_classify_done ? fp16_classify_result :
                        fp16_q34_result;
    assign acc_err_unused = popcount_err || fp16_classify_err || fp16_q34_err;

    // ============================================================
    // WRITEBACK MUX
    // ============================================================
    wb_mux u_wb (
        .wb_sel   (wb_sel),
        .alu_res  (alu_res),
        .lsu_res  (load_result),
        .link_res (link_pc),
        .acc_res  (acc_result),
        .wb_data  (wb_data),
        .wb_valid (wb_valid)
    );

endmodule

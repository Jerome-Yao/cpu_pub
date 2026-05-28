// single_cycle_core.v
// RISC-V Single-Cycle Core
// Extracted from the original cpu_riscv_top datapath

`timescale 1ns / 1ps

module single_cycle_core (
    // Clock and reset
    input wire clk,
    input wire rst_n,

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

    // Debug execution control
    input wire debug_halt,
    input wire debug_step,

    // Debug interface
    output wire [31:0] dbg_pc,
    output wire dbg_halted,

    // Debug register read interface
    input wire [4:0] dbg_reg_addr,
    output wire [31:0] dbg_reg_data,

    // Snapshot buses
    output wire [1023:0] rf_snapshot_bus,
    output wire [159:0] stage_pc_bus,
    output wire [159:0] stage_instr_bus,
    output wire [7:0] hazard_flags,

    // Performance counters (32-bit; sized so the carry chain does not
    // dominate the synthesis WNS reports for a small RV32I CPU).
    output wire [31:0] perf_cycle_cnt,
    output wire [31:0] perf_inst_cnt
);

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
    wire mdu_ctrl_valid;
    wire [2:0] mdu_op;
    // SYSTEM / CSR / trap
    wire        csr_ctrl_valid;
    wire [1:0]  csr_op_w;
    wire        is_ecall;
    wire        is_mret;
    wire [31:0] csr_rdata;
    wire [31:0] mtvec_q;
    wire [31:0] mepc_q;
    wire        trap_pulse;
    wire        mret_pulse;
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
    wire [31:0] exec_res;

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
    wire lsu_stall;

    // ============================================================
    // ACCELERATOR SIGNALS
    // ============================================================
    // (acc_result is now a reg — see case mux below)
    wire acc_done;
    wire acc_err_unused;
    wire [31:0] fib_result;
    wire fib_done;
    wire fib_err;
    wire fib_acc_pending;
    wire acc_stall;
    wire [31:0] popcount_result;
    wire popcount_done;
    wire popcount_err;
    wire [31:0] fp16_classify_result;
    wire fp16_classify_done;
    wire fp16_classify_err;
    wire [31:0] fp16_q34_result;
    wire fp16_q34_done;
    wire fp16_q34_err;
    wire [31:0] fp16_add_result;
    wire        fp16_add_done;
    wire        fp16_add_err;
    wire [31:0] fp16_mul_result;
    wire        fp16_mul_done;
    wire        fp16_mul_err;

    // ============================================================
    // MULTIPLY/DIVIDE UNIT SIGNALS
    // ============================================================
    wire [31:0] mdu_result;
    wire mdu_ready_unused;
    wire mdu_done;
    wire mdu_busy_unused;
    wire mdu_stall;

    // ============================================================
    // WRITEBACK SIGNALS
    // ============================================================
    wire [31:0] wb_data;
    wire wb_valid;
    wire retire_valid;

    reg [31:0] perf_cycle_cnt_r;
    reg [31:0] perf_inst_cnt_r;

    // ============================================================
    // DEBUG SIGNALS
    // ============================================================
    assign dbg_pc = pc_if;
    assign dbg_halted = debug_halt;

    // ============================================================
    // CONTROL SIGNAL LOGIC
    // ============================================================
    assign branch_taken =
        is_branch &&
        (
            (funct3 == 3'b000 && rs1_val == rs2_val) ||
            (funct3 == 3'b001 && rs1_val != rs2_val) ||
            (funct3 == 3'b100 && $signed(rs1_val) < $signed(rs2_val)) ||
            (funct3 == 3'b101 && $signed(rs1_val) >= $signed(rs2_val))
        );

    assign is_branch = dec_valid && (opcode == 7'b1100011);
    assign is_jal    = dec_valid && (opcode == 7'b1101111);
    assign is_jalr   = dec_valid && (opcode == 7'b1100111);
    assign is_load   = dec_valid && (opcode == 7'b0000011);
    assign is_store  = dec_valid && (opcode == 7'b0100011);
    assign is_auipc  = dec_valid && (opcode == 7'b0010111);
    assign lsu_valid = is_load || is_store;

    assign wb_sel = csr_ctrl_valid ? 3'b100 :
                    acc_ctrl_valid ? 3'b011 :
                    is_load ? 3'b001 :
                    (is_jal || is_jalr) ? 3'b010 :
                    3'b000;

    assign wr_en = reg_write_en && ctrl_valid && dec_valid &&
                   (!is_load || lsu_done) &&
                   (!acc_ctrl_valid || acc_done) &&
                   (!mdu_ctrl_valid || mdu_done);
    assign retire_valid = instr_valid_if && dec_valid && (ctrl_valid || acc_ctrl_valid) &&
                          (!lsu_valid || lsu_done) &&
                          (!acc_ctrl_valid || acc_done) &&
                          (!mdu_ctrl_valid || mdu_done) &&
                          fetch_en;

    assign wr_data = wb_data;

    assign fib_acc_pending = acc_ctrl_valid && (acc_op == 4'b0001);
    assign acc_stall = fib_acc_pending && !fib_done;
    assign mdu_stall = mdu_ctrl_valid && !mdu_done;

    assign fetch_en = ~debug_halt | debug_step;
    assign stall_if = acc_stall || lsu_stall || mdu_stall;
    assign flush_if = redirect_valid;

    assign imem_valid = fetch_en;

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

    decode_unit u_decode (
        .instr       (imem_rdata),
        .instr_valid (instr_valid_if),
        .dec_valid   (dec_valid),
        .opcode      (opcode),
        .rd_idx      (rd_idx),
        .rs1_idx     (rs1_idx),
        .rs2_idx     (rs2_idx),
        .funct3      (funct3),
        .funct7      (funct7),
        .imm_sel     (imm_sel)
    );

    controller u_ctrl (
        .instr        (imem_rdata),
        .alu_op       (alu_op),
        .reg_write_en (reg_write_en),
        .src2_is_imm  (src2_is_imm),
        .ctrl_valid   (ctrl_valid),
        .acc_valid    (acc_ctrl_valid),
        .acc_op       (acc_op),
        .mdu_valid    (mdu_ctrl_valid),
        .mdu_op       (mdu_op),
        .csr_valid    (csr_ctrl_valid),
        .csr_op       (csr_op_w),
        .is_ecall     (is_ecall),
        .is_mret      (is_mret)
    );

    // ----- CSR file integration -----
    // CSRRW/S/C: csr_addr = instr[31:20], wdata = rs1. CSR commit happens only
    // on retire to avoid spurious writes while the core is stalled.
    csr_file u_csr (
        .clk        (clk),
        .rst_n      (rst_n),
        .csr_addr   (imem_rdata[31:20]),
        .csr_op     (csr_op_w),
        .csr_wdata  (rs1_val),
        .commit_en  (csr_ctrl_valid && retire_valid),
        .csr_rdata  (csr_rdata),
        .trap_valid (trap_pulse),
        .trap_epc   (pc_if),
        .trap_cause (32'h0000_000B),  // ecall from M-mode
        .trap_tval  (32'h0000_0000),
        .mret_valid (mret_pulse),
        .mtvec_q    (mtvec_q),
        .mepc_q     (mepc_q)
    );

    // ECALL and MRET fire when the SYSTEM instruction retires.
    assign trap_pulse = is_ecall && retire_valid;
    assign mret_pulse = is_mret  && retire_valid;

    regfile u_regfile (
        .clk       (clk),
        .rst_n     (rst_n),
        .rd_addr1  (rd_addr1),
        .rd_data1  (rs1_val),
        .rd_addr2  (rd_addr2),
        .rd_data2  (rs2_val),
        .wr_en     (wr_en),
        .wr_addr   (wr_addr),
        .wr_data   (wr_data),
        .bypass_en (1'b0),
        .dbg_addr  (dbg_reg_addr),
        .dbg_data  (dbg_reg_data),
        .snapshot_bus (rf_snapshot_bus)
    );

    imm_gen u_imm (
        .instr   (imem_rdata),
        .imm_sel (imm_sel),
        .imm_out (imm_out)
    );

    alu u_alu (
        .clk          (clk),
        .rst_n        (rst_n),
        .op_sel       (alu_op),
        .src1         (alu_src1),
        .src2         (alu_src2),
        .result       (alu_res),
        .result_valid (alu_valid)
    );

    mdu_unit u_mdu (
        .clk        (clk),
        .rst_n      (rst_n),
        .run_en     (fetch_en),
        .mdu_valid  (mdu_ctrl_valid),
        .mdu_op     (mdu_op),
        .src1       (rs1_val),
        .src2       (rs2_val),
        .mdu_ready  (mdu_ready_unused),
        .mdu_done   (mdu_done),
        .mdu_busy   (mdu_busy_unused),
        .mdu_result (mdu_result)
    );

    // Branch/jump unit produces its own redirect; trap/mret have priority above it.
    wire        bju_redirect_valid;
    wire [31:0] bju_redirect_pc;
    branch_jump_unit u_bju (
        .pc_curr        (pc_if),
        .rs1_val        (rs1_val),
        .imm_i          (imm_out),
        .imm_b          (imm_out),
        .imm_j          (imm_out),
        .is_branch      (is_branch),
        .is_jal         (is_jal),
        .is_jalr        (is_jalr),
        .branch_taken   (branch_taken),
        .redirect_pc    (bju_redirect_pc),
        .redirect_valid (bju_redirect_valid),
        .link_pc        (link_pc)
    );

    // Final fetch redirect priority: trap (ecall) > mret > branch/jump
    assign redirect_valid = trap_pulse || mret_pulse || bju_redirect_valid;
    assign redirect_pc    = trap_pulse ? mtvec_q :
                            mret_pulse ? mepc_q  :
                                         bju_redirect_pc;

    lsu u_lsu (
        .clk         (clk),
        .rst_n       (rst_n),
        .lsu_valid   (lsu_valid),
        .is_load     (is_load),
        .is_store    (is_store),
        .funct3      (funct3),
        .addr_base   (rs1_val),
        .addr_offs   (imm_out),
        .store_data  (rs2_val),
        .dmem_rdata  (dmem_rdata),
        .dmem_ready  (dmem_ready),
        .lsu_done    (lsu_done),
        .lsu_stall   (lsu_stall),
        .load_result (load_result),
        .dmem_valid  (dmem_valid),
        .dmem_we     (dmem_we),
        .dmem_addr   (dmem_addr),
        .dmem_wdata  (dmem_wdata)
    );

    fib_unit u_fib (
        .clk        (clk),
        .rst_n      (rst_n),
        .run_en     (fetch_en),
        .acc_valid  (acc_ctrl_valid),
        .acc_op     (acc_op),
        .acc_src1   (rs1_val),
        .acc_src2   (rs2_val),
        .acc_done   (fib_done),
        .acc_result (fib_result),
        .acc_err    (fib_err)
    );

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

    fp16_add_unit u_fp16_add (
        .acc_valid  (acc_ctrl_valid),
        .acc_op     (acc_op),
        .acc_src1   (rs1_val),
        .acc_src2   (rs2_val),
        .acc_done   (fp16_add_done),
        .acc_result (fp16_add_result),
        .acc_err    (fp16_add_err)
    );

    fp16_mul_unit u_fp16_mul (
        .acc_valid  (acc_ctrl_valid),
        .acc_op     (acc_op),
        .acc_src1   (rs1_val),
        .acc_src2   (rs2_val),
        .acc_done   (fp16_mul_done),
        .acc_result (fp16_mul_result),
        .acc_err    (fp16_mul_err)
    );

    assign acc_done = fib_done || popcount_done || fp16_classify_done ||
                      fp16_q34_done || fp16_add_done || fp16_mul_done;
    // Single-level case mux (not priority chain — see pipeline_core for rationale)
    reg [31:0] acc_result;
    always @(*) begin
        case (acc_op)
            4'b0001: acc_result = fib_result;
            4'b0010: acc_result = popcount_result;
            4'b0011: acc_result = fp16_classify_result;
            4'b0100: acc_result = fp16_q34_result;
            4'b0101: acc_result = fp16_add_result;
            4'b0110: acc_result = fp16_mul_result;
            default:  acc_result = 32'b0;
        endcase
    end
    assign acc_err_unused = fib_err || popcount_err || fp16_classify_err ||
                            fp16_q34_err || fp16_add_err || fp16_mul_err;

    assign exec_res = mdu_ctrl_valid ? mdu_result : alu_res;

    wb_mux u_wb (
        .wb_sel   (wb_sel),
        .alu_res  (exec_res),
        .lsu_res  (load_result),
        .link_res (link_pc),
        .acc_res  (acc_result),
        .csr_res  (csr_rdata),
        .wb_data  (wb_data),
        .wb_valid (wb_valid)
    );

    assign stage_pc_bus = {
        32'h0000_0000, 32'h0000_0000, 32'h0000_0000, 32'h0000_0000, pc_if
    };
    assign stage_instr_bus = {
        32'h0000_0000, 32'h0000_0000, 32'h0000_0000, 32'h0000_0000, imem_rdata
    };
    // Single-cycle core has no pipeline hazards, but it can still surface
    // observable execution holds and control redirects for debug snapshots.
    assign hazard_flags = {3'b000, mdu_stall, debug_halt, redirect_valid, lsu_stall, acc_stall};
    assign perf_cycle_cnt = perf_cycle_cnt_r;
    assign perf_inst_cnt = perf_inst_cnt_r;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            perf_cycle_cnt_r <= 32'd0;
            perf_inst_cnt_r <= 32'd0;
        end else begin
            if (fetch_en) begin
                perf_cycle_cnt_r <= perf_cycle_cnt_r + 32'd1;
            end
            if (retire_valid) begin
                perf_inst_cnt_r <= perf_inst_cnt_r + 32'd1;
            end
        end
    end

endmodule

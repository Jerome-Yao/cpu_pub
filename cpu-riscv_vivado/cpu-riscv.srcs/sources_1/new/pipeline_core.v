`timescale 1ns / 1ps
// pipeline_core.v
// 5-stage RV32I pipeline with forwarding, load-use hazard stall,
// redirect flush, debug halt/step control, and accelerator support.
// popcount8/fp16 accelerators complete in a single EX cycle.
// fib uses a multicycle EX hold policy that freezes the front-end until done.

module pipeline_core (
    input  wire        clk,
    input  wire        rst_n,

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

    // Debug control
    input  wire        debug_halt,
    input  wire        debug_step,

    // Debug interface
    output wire [31:0] dbg_pc,
    output wire        dbg_halted,
    input  wire [4:0]  dbg_reg_addr,
    output wire [31:0] dbg_reg_data,

    // Snapshot buses
    output wire [1023:0] rf_snapshot_bus,
    output wire [159:0]  stage_pc_bus,
    output wire [159:0]  stage_instr_bus,
    output wire [7:0]    hazard_flags,

    // Performance counters (32-bit; sized so the carry chain does not
    // dominate the synthesis WNS reports for a small RV32I pipeline).
    output wire [31:0]   perf_cycle_cnt,
    output wire [31:0]   perf_inst_cnt,
    output wire [31:0]   perf_stall_cnt,
    output wire [31:0]   perf_load_use_stall_cnt,
    output wire [31:0]   perf_branch_flush_cnt,
    output wire [31:0]   perf_mispredict_cnt,
    output wire [31:0]   perf_forward_exmem_cnt,
    output wire [31:0]   perf_forward_memwb_cnt
);

    // ============================================================
    // FETCH STAGE
    // ============================================================
    wire [31:0] pc_if;
    wire [31:0] fetch_imem_addr_seq;
    wire        instr_valid_if;
    wire        redirect_valid_id;
    wire [31:0] redirect_pc_id;
    wire [31:0] redirect_next_pc_id;
    wire        redirect_valid_ex;
    wire [31:0] redirect_pc_ex;
    wire [31:0] redirect_next_pc_ex;
    wire        redirect_valid_ex_raw;
    wire [31:0] redirect_pc_ex_raw;
    wire [31:0] redirect_next_pc_ex_raw;
    wire        fetch_redirect_valid;
    wire [31:0] fetch_redirect_pc;
    wire [31:0] fetch_redirect_next_pc;
    wire        ctrl_stall_if;
    wire        ctrl_stall_id;
    wire        ctrl_bubble_ex;
    wire        ctrl_hold_ex;
    wire        ctrl_hold_ifid;
    wire        ctrl_hold_idex;
    wire        ctrl_hold_exmem;
    wire        ctrl_hold_memwb;
    wire        ctrl_flush_ifid;
    wire        ctrl_flush_idex;
    wire        flush_ifid_local;
    wire        flush_idex_local;
    wire        pipe_run_en;
    wire        debug_exec_en;
    wire        fib_busy_ex;
    wire        acc_stall_ex;
    wire        mem_stall_mem;

    assign imem_valid = 1'b1;
    assign imem_addr = fetch_redirect_valid ? fetch_redirect_pc : fetch_imem_addr_seq;
    assign dbg_pc = pc_if;
    assign debug_exec_en = ~debug_halt || debug_step;
    assign dbg_halted = ~debug_exec_en;

    fetch_unit u_fetch (
        .clk            (clk),
        .rst_n          (rst_n),
        .fetch_en       (1'b1),
        .redirect_valid (fetch_redirect_valid),
        .redirect_pc    (fetch_redirect_next_pc),
        .stall_if       (ctrl_stall_if),
        .flush_if       (ctrl_flush_ifid),
        .pc_if          (pc_if),
        .instr_valid_if (instr_valid_if),
        .imem_addr      (fetch_imem_addr_seq)
    );

    // ============================================================
    // IF/ID PIPELINE REGISTER
    // ============================================================
    reg        ifid_valid;
    reg [31:0] ifid_pc;
    reg [31:0] ifid_instr;

    // ============================================================
    // ID STAGE
    // ============================================================
    wire        dec_valid_id;
    wire [6:0]  opcode_id;
    wire [4:0]  rd_idx_id;
    wire [4:0]  rs1_idx_id;
    wire [4:0]  rs2_idx_id;
    wire [2:0]  funct3_id;
    wire [6:0]  funct7_id;
    wire [2:0]  imm_sel_id;
    wire [31:0] imm_out_id;
    wire [3:0]  alu_op_id;
    wire        reg_write_en_id;
    wire        src2_is_imm_id;
    wire        ctrl_valid_id;
    wire        acc_valid_id;
    wire [3:0]  acc_op_id;
    wire        mdu_valid_id;
    wire [2:0]  mdu_op_id;
    wire [31:0] rs1_val_id;
    wire [31:0] rs2_val_id;
    wire        is_branch_id;
    wire        is_jal_id;
    wire        is_jalr_id;
    wire        is_load_id;
    wire        is_store_id;
    wire        is_auipc_id;
    wire        id_uses_rs1_ex;
    wire        id_uses_rs2_ex;
    wire        branch_pred_taken_id;
    wire        early_redirect_id;
    wire [2:0]  wb_sel_id;

    assign is_branch_id = dec_valid_id && (opcode_id == 7'b1100011);
    assign is_jal_id    = dec_valid_id && (opcode_id == 7'b1101111);
    assign is_jalr_id   = dec_valid_id && (opcode_id == 7'b1100111);
    assign is_load_id   = dec_valid_id && (opcode_id == 7'b0000011);
    assign is_store_id  = dec_valid_id && (opcode_id == 7'b0100011);
    assign is_auipc_id  = dec_valid_id && (opcode_id == 7'b0010111);
    assign id_uses_rs1_ex = dec_valid_id &&
                            ((opcode_id == 7'b0110011) || // R-type ALU
                             (opcode_id == 7'b0010011) || // I-type ALU
                             is_load_id ||
                             is_store_id ||               // address base
                             is_branch_id ||
                             is_jalr_id ||
                             acc_valid_id);
    assign id_uses_rs2_ex = dec_valid_id &&
                            ((opcode_id == 7'b0110011) || // R-type ALU
                             is_branch_id ||
                             acc_valid_id);
    assign branch_pred_taken_id = ifid_valid &&
                                  dec_valid_id &&
                                  is_branch_id &&
                                  imm_out_id[31];
    assign early_redirect_id = branch_pred_taken_id || is_jal_id;

    assign wb_sel_id = acc_valid_id ? 3'b011 :
                       is_load_id ? 3'b001 :
                       (is_jal_id || is_jalr_id) ? 3'b010 :
                       3'b000;

    decode_unit u_decode (
        .instr       (ifid_instr),
        .instr_valid (ifid_valid),
        .dec_valid   (dec_valid_id),
        .opcode      (opcode_id),
        .rd_idx      (rd_idx_id),
        .rs1_idx     (rs1_idx_id),
        .rs2_idx     (rs2_idx_id),
        .funct3      (funct3_id),
        .funct7      (funct7_id),
        .imm_sel     (imm_sel_id)
    );

    // Pipeline mode does not yet implement the SYSTEM/CSR/ECALL fast-path.
    // Outputs are wired to local wires that are ignored by the rest of the
    // pipeline (any CSR encoding decodes as a no-op writeback). The SYSTEM
    // instruction support is functionally delivered through single-cycle mode;
    // pipeline-side trap handling is a future task.
    wire        csr_valid_id_unused;
    wire [1:0]  csr_op_id_unused;
    wire        is_ecall_id_unused;
    wire        is_mret_id_unused;
    controller u_ctrl (
        .instr        (ifid_instr),
        .alu_op       (alu_op_id),
        .reg_write_en (reg_write_en_id),
        .src2_is_imm  (src2_is_imm_id),
        .ctrl_valid   (ctrl_valid_id),
        .acc_valid    (acc_valid_id),
        .acc_op       (acc_op_id),
        .mdu_valid    (mdu_valid_id),
        .mdu_op       (mdu_op_id),
        .csr_valid    (csr_valid_id_unused),
        .csr_op       (csr_op_id_unused),
        .is_ecall     (is_ecall_id_unused),
        .is_mret      (is_mret_id_unused)
    );

    imm_gen u_imm (
        .instr   (ifid_instr),
        .imm_sel (imm_sel_id),
        .imm_out (imm_out_id)
    );

    // ============================================================
    // WRITEBACK / REGFILE
    // ============================================================
    reg        memwb_valid;
    reg [31:0] memwb_pc;
    reg [31:0] memwb_instr;
    reg [4:0]  memwb_rd_idx;
    reg        memwb_reg_write_en;
    reg [2:0]  memwb_wb_sel;
    reg [31:0] memwb_alu_res;
    reg [31:0] memwb_load_result;
    reg [31:0] memwb_link_pc;
    reg [31:0] memwb_acc_result;

    wire [31:0] wb_data;
    wire        wb_valid;
    wire        regfile_wr_en;

    assign regfile_wr_en = memwb_valid && memwb_reg_write_en && wb_valid;

    regfile u_regfile (
        .clk       (clk),
        .rst_n     (rst_n),
        .rd_addr1  (rs1_idx_id),
        .rd_data1  (rs1_val_id),
        .rd_addr2  (rs2_idx_id),
        .rd_data2  (rs2_val_id),
        .wr_en     (regfile_wr_en),
        .wr_addr   (memwb_rd_idx),
        .wr_data   (wb_data),
        .bypass_en (1'b1),
        .dbg_addr  (dbg_reg_addr),
        .dbg_data  (dbg_reg_data),
        .snapshot_bus (rf_snapshot_bus)
    );

    wb_mux u_wb (
        .wb_sel   (memwb_wb_sel),
        .alu_res  (memwb_alu_res),
        .lsu_res  (memwb_load_result),
        .link_res (memwb_link_pc),
        .acc_res  (memwb_acc_result),
        .csr_res  (32'h0000_0000),   // pipeline: CSR fast-path not yet wired
        .wb_data  (wb_data),
        .wb_valid (wb_valid)
    );

    // ============================================================
    // ID/EX PIPELINE REGISTER
    // ============================================================
    reg        idex_valid;
    reg [31:0] idex_pc;
    reg [31:0] idex_instr;
    reg [4:0]  idex_rs1_idx;
    reg [4:0]  idex_rs2_idx;
    reg [4:0]  idex_rd_idx;
    reg [2:0]  idex_funct3;
    reg [31:0] idex_rs1_val;
    reg [31:0] idex_rs2_val;
    reg [31:0] idex_imm_out;
    reg [3:0]  idex_alu_op;
    reg        idex_acc_valid;
    reg [3:0]  idex_acc_op;
    reg        idex_mdu_valid;
    reg [2:0]  idex_mdu_op;
    reg        idex_reg_write_en;
    reg        idex_src2_is_imm;
    reg        idex_is_branch;
    reg        idex_is_jal;
    reg        idex_is_jalr;
    reg        idex_is_load;
    reg        idex_is_store;
    reg        idex_is_auipc;
    reg        idex_pred_taken;
    reg [2:0]  idex_wb_sel;

    // ============================================================
    // HAZARD / CONTROL
    // ============================================================
    wire hazard_stall_if;
    wire hazard_stall_id;
    wire hazard_bubble_ex;

    hazard_detect_unit u_hdu (
        .id_valid       (ifid_valid && dec_valid_id),
        .id_rs1         (rs1_idx_id),
        .id_rs2         (rs2_idx_id),
        .id_uses_rs1_ex (id_uses_rs1_ex),
        .id_uses_rs2_ex (id_uses_rs2_ex),
        .ex_valid       (idex_valid),
        .ex_rd          (idex_rd_idx),
        .ex_is_load     (idex_is_load),
        .redirect_valid (1'b0),
        .stall_if       (hazard_stall_if),
        .stall_id       (hazard_stall_id),
        .bubble_ex      (hazard_bubble_ex)
    );

    pipeline_ctrl_unit u_pctrl (
        .hazard_stall_if (hazard_stall_if),
        .hazard_stall_id (hazard_stall_id),
        .hazard_bubble_ex(hazard_bubble_ex),
        .acc_stall_ex    (acc_stall_ex),
        .mem_stall_mem   (mem_stall_mem),
        .redirect_valid  (1'b0),
        .debug_halt      (debug_halt),
        .debug_step      (debug_step),
        .stall_if        (ctrl_stall_if),
        .stall_id        (ctrl_stall_id),
        .bubble_ex       (ctrl_bubble_ex),
        .hold_ex         (ctrl_hold_ex),
        .hold_ifid       (ctrl_hold_ifid),
        .hold_idex       (ctrl_hold_idex),
        .hold_exmem      (ctrl_hold_exmem),
        .hold_memwb      (ctrl_hold_memwb),
        .flush_ifid      (ctrl_flush_ifid),
        .flush_idex      (ctrl_flush_idex),
        .pipe_run_en     (pipe_run_en)
    );

    assign redirect_valid_id = ifid_valid &&
                               dec_valid_id &&
                               early_redirect_id &&
                               !hazard_stall_id &&
                               !acc_stall_ex &&
                               !mem_stall_mem &&
                               debug_exec_en;
    assign redirect_pc_id = ifid_pc + imm_out_id;
    assign redirect_next_pc_id = redirect_pc_id + 32'd4;

    reg        redirect_valid_ex_r;
    reg [31:0] redirect_pc_ex_r;
    reg [31:0] redirect_next_pc_ex_r;

    assign redirect_valid_ex = redirect_valid_ex_r;
    assign redirect_pc_ex = redirect_pc_ex_r;
    assign redirect_next_pc_ex = redirect_next_pc_ex_r;
    assign fetch_redirect_valid = redirect_valid_ex || redirect_valid_id;
    assign fetch_redirect_pc = redirect_valid_ex ? redirect_pc_ex : redirect_pc_id;
    assign fetch_redirect_next_pc = redirect_valid_ex ? redirect_next_pc_ex : redirect_next_pc_id;
    assign flush_ifid_local = ctrl_flush_ifid || redirect_valid_ex_raw;
    assign flush_idex_local = ctrl_flush_idex || redirect_valid_ex_raw || redirect_valid_ex;

    // ============================================================
    // FORWARDING / EX STAGE
    // ============================================================
    // Forwarding is replicated into two copies so the fanout of each
    // fwd_*_sel bus stays low.  Without this split, a single fwd_a_sel
    // net fans out to 66+ loads (ALU+MD+6 accelerators × 2 operands),
    // which creates ~12 ns of routing delay and makes the pipeline
    // slower than the single-cycle core at P&R.
    wire [1:0] fwd_a_sel_alu;
    wire [1:0] fwd_b_sel_alu;
    wire [1:0] fwd_a_sel_mdu;
    wire [1:0] fwd_b_sel_mdu;
    wire       exmem_fwd_regwrite;
    wire [31:0] exmem_forward_data;
    wire [31:0] memwb_forward_data;
    wire [31:0] ex_rs1_val_fwd_alu;
    wire [31:0] ex_rs2_val_fwd_alu;
    wire [31:0] ex_rs1_val_fwd_mdu;
    wire [31:0] ex_rs2_val_fwd_mdu;
    wire        branch_fwd_active_ex;
    wire        branch_rs1_exmem_hit;
    wire        branch_rs1_memwb_hit;
    wire        branch_rs2_exmem_hit;
    wire        branch_rs2_memwb_hit;
    wire [31:0] branch_rs1_val_fwd;
    wire [31:0] branch_rs2_val_fwd;
    wire [31:0] alu_src1_ex;
    wire [31:0] alu_src2_ex;
    wire [31:0] alu_res_ex;
    wire        alu_valid_ex;
    wire [31:0] exec_res_ex;
    wire [31:0] mdu_result_ex;
    wire        mdu_ready_unused_ex;
    wire        mdu_done_ex;
    wire        mdu_busy_unused_ex;
    wire        mdu_stall_ex;
    wire [31:0] fib_result_ex;
    wire        fib_done_ex;
    wire        fib_err_ex;
    wire        acc_done_ex;
    // (acc_result_ex is now a reg — see case mux below)
    wire        acc_err_ex;
    wire [31:0] popcount_result_ex;
    wire        popcount_done_ex;
    wire        popcount_err_ex;
    wire [31:0] fp16_classify_result_ex;
    wire        fp16_classify_done_ex;
    wire        fp16_classify_err_ex;
    wire [31:0] fp16_q34_result_ex;
    wire        fp16_q34_done_ex;
    wire        fp16_q34_err_ex;
    wire [31:0] fp16_add_result_ex;
    wire        fp16_add_done_ex;
    wire        fp16_add_err_ex;
    wire [31:0] fp16_mul_result_ex;
    wire        fp16_mul_done_ex;
    wire        fp16_mul_err_ex;
    wire        branch_taken_ex;
    wire        bju_redirect_valid_ex;
    wire [31:0] bju_redirect_pc_ex;
    wire        branch_recover_valid_ex;
    wire [31:0] branch_recover_pc_ex;
    wire [31:0] link_pc_ex;
    wire [31:0] if_instr_now;
    wire        retire_valid;
    wire [7:0]  hazard_flags_comb;

    // ============================================================
    // EX/MEM PIPELINE REGISTER
    // ============================================================
    reg        exmem_valid;
    reg [31:0] exmem_pc;
    reg [31:0] exmem_instr;
    reg [4:0]  exmem_rd_idx;
    reg        exmem_reg_write_en;
    reg [2:0]  exmem_wb_sel;
    reg [31:0] exmem_alu_res;
    reg [31:0] exmem_acc_result;
    reg [31:0] exmem_store_data;
    reg [4:0]  exmem_store_rs2_idx;
    reg [31:0] exmem_link_pc;
    reg [2:0]  exmem_funct3;
    reg        exmem_is_load;
    reg        exmem_is_store;

    reg [31:0] perf_cycle_cnt_r;
    reg [31:0] perf_inst_cnt_r;
    reg [31:0] perf_stall_cnt_r;
    reg [31:0] perf_load_use_stall_cnt_r;
    reg [31:0] perf_branch_flush_cnt_r;
    reg [31:0] perf_mispredict_cnt_r;
    reg [31:0] perf_forward_exmem_cnt_r;
    reg [31:0] perf_forward_memwb_cnt_r;
    reg [7:0]  hazard_flags_r;

    assign exmem_fwd_regwrite = exmem_valid && exmem_reg_write_en && !exmem_is_load;
    assign exmem_forward_data = (exmem_wb_sel == 3'b010) ? exmem_link_pc :
                                (exmem_wb_sel == 3'b011) ? exmem_acc_result :
                                exmem_alu_res;
    assign memwb_forward_data = wb_data;
    assign if_instr_now = imem_rdata;
    assign retire_valid = debug_exec_en && !ctrl_hold_memwb && memwb_valid;

    // Replicated forwarding: one copy drives ALU+branch, the other drives
    // MDU + accelerators.  Each copy's outputs fan out to ≤ 15 loads
    // instead of the original 66, cutting routing delay roughly in half.
    forwarding_unit u_fwd_alu (
        .idex_rs1       (idex_rs1_idx),
        .idex_rs2       (idex_rs2_idx),
        .exmem_regwrite (exmem_fwd_regwrite),
        .exmem_rd       (exmem_rd_idx),
        .memwb_regwrite (regfile_wr_en),
        .memwb_rd       (memwb_rd_idx),
        .fwd_a_sel      (fwd_a_sel_alu),
        .fwd_b_sel      (fwd_b_sel_alu)
    );

    forwarding_unit u_fwd_mdu (
        .idex_rs1       (idex_rs1_idx),
        .idex_rs2       (idex_rs2_idx),
        .exmem_regwrite (exmem_fwd_regwrite),
        .exmem_rd       (exmem_rd_idx),
        .memwb_regwrite (regfile_wr_en),
        .memwb_rd       (memwb_rd_idx),
        .fwd_a_sel      (fwd_a_sel_mdu),
        .fwd_b_sel      (fwd_b_sel_mdu)
    );

    // Per-consumer forward muxes — also replicated so the forwarded 32-bit
    // data buses don't create high-fanout routing congestion.
    assign ex_rs1_val_fwd_alu =
        (fwd_a_sel_alu == 2'b10) ? exmem_forward_data :
        (fwd_a_sel_alu == 2'b01) ? memwb_forward_data :
        idex_rs1_val;

    assign ex_rs2_val_fwd_alu =
        (fwd_b_sel_alu == 2'b10) ? exmem_forward_data :
        (fwd_b_sel_alu == 2'b01) ? memwb_forward_data :
        idex_rs2_val;

    assign ex_rs1_val_fwd_mdu =
        (fwd_a_sel_mdu == 2'b10) ? exmem_forward_data :
        (fwd_a_sel_mdu == 2'b01) ? memwb_forward_data :
        idex_rs1_val;

    assign ex_rs2_val_fwd_mdu =
        (fwd_b_sel_mdu == 2'b10) ? exmem_forward_data :
        (fwd_b_sel_mdu == 2'b01) ? memwb_forward_data :
        idex_rs2_val;

    assign branch_fwd_active_ex = idex_valid && (idex_is_branch || idex_is_jalr);
    assign branch_rs1_exmem_hit = branch_fwd_active_ex &&
                                  exmem_fwd_regwrite &&
                                  (exmem_rd_idx != 5'd0) &&
                                  (exmem_rd_idx == idex_rs1_idx);
    assign branch_rs1_memwb_hit = branch_fwd_active_ex &&
                                  regfile_wr_en &&
                                  (memwb_rd_idx != 5'd0) &&
                                  (memwb_rd_idx == idex_rs1_idx);
    assign branch_rs2_exmem_hit = branch_fwd_active_ex &&
                                  idex_is_branch &&
                                  exmem_fwd_regwrite &&
                                  (exmem_rd_idx != 5'd0) &&
                                  (exmem_rd_idx == idex_rs2_idx);
    assign branch_rs2_memwb_hit = branch_fwd_active_ex &&
                                  idex_is_branch &&
                                  regfile_wr_en &&
                                  (memwb_rd_idx != 5'd0) &&
                                  (memwb_rd_idx == idex_rs2_idx);
    assign branch_rs1_val_fwd = branch_rs1_exmem_hit ? exmem_forward_data :
                                branch_rs1_memwb_hit ? memwb_forward_data :
                                idex_rs1_val;
    assign branch_rs2_val_fwd = branch_rs2_exmem_hit ? exmem_forward_data :
                                branch_rs2_memwb_hit ? memwb_forward_data :
                                idex_rs2_val;

    assign alu_src1_ex = idex_is_auipc ? idex_pc : ex_rs1_val_fwd_alu;
    assign alu_src2_ex = idex_src2_is_imm ? idex_imm_out : ex_rs2_val_fwd_alu;

    assign branch_taken_ex =
        idex_valid &&
        idex_is_branch &&
        (
            (idex_funct3 == 3'b000 && branch_rs1_val_fwd == branch_rs2_val_fwd) ||
            (idex_funct3 == 3'b001 && branch_rs1_val_fwd != branch_rs2_val_fwd) ||
            (idex_funct3 == 3'b100 && $signed(branch_rs1_val_fwd) < $signed(branch_rs2_val_fwd)) ||
            (idex_funct3 == 3'b101 && $signed(branch_rs1_val_fwd) >= $signed(branch_rs2_val_fwd)) ||
            (idex_funct3 == 3'b110 && branch_rs1_val_fwd < branch_rs2_val_fwd) ||
            (idex_funct3 == 3'b111 && branch_rs1_val_fwd >= branch_rs2_val_fwd)
        );
    assign branch_recover_valid_ex = idex_valid &&
                                     idex_is_branch &&
                                     idex_pred_taken &&
                                     !branch_taken_ex;
    assign branch_recover_pc_ex = idex_pc + 32'd4;
    assign redirect_valid_ex_raw = branch_recover_valid_ex ||
                                   (bju_redirect_valid_ex && !idex_pred_taken);
    assign redirect_pc_ex_raw = branch_recover_valid_ex ?
                                branch_recover_pc_ex :
                                bju_redirect_pc_ex;
    assign redirect_next_pc_ex_raw = redirect_pc_ex_raw + 32'd4;

    alu u_alu (
        .clk          (clk),
        .rst_n        (rst_n),
        .op_sel       (idex_alu_op),
        .src1         (alu_src1_ex),
        .src2         (alu_src2_ex),
        .result       (alu_res_ex),
        .result_valid (alu_valid_ex)
    );

    mdu_unit u_mdu (
        .clk        (clk),
        .rst_n      (rst_n),
        .run_en     (debug_exec_en),
        .mdu_valid  (idex_valid && idex_mdu_valid),
        .mdu_op     (idex_mdu_op),
        .src1       (ex_rs1_val_fwd_mdu),
        .src2       (ex_rs2_val_fwd_mdu),
        .mdu_ready  (mdu_ready_unused_ex),
        .mdu_done   (mdu_done_ex),
        .mdu_busy   (mdu_busy_unused_ex),
        .mdu_result (mdu_result_ex)
    );

    assign exec_res_ex = (idex_valid && idex_mdu_valid) ? mdu_result_ex : alu_res_ex;

    branch_jump_unit u_bju (
        .pc_curr        (idex_pc),
        .rs1_val        (branch_rs1_val_fwd),
        .imm_i          (idex_imm_out),
        .imm_b          (idex_imm_out),
        .imm_j          (idex_imm_out),
        .is_branch      (idex_valid && idex_is_branch),
        .is_jal         (idex_valid && idex_is_jal),
        .is_jalr        (idex_valid && idex_is_jalr),
        .branch_taken   (branch_taken_ex),
        .redirect_pc    (bju_redirect_pc_ex),
        .redirect_valid (bju_redirect_valid_ex),
        .link_pc        (link_pc_ex)
    );

    popcount8_unit u_popcount8 (
        .acc_valid  (idex_valid && idex_acc_valid),
        .acc_op     (idex_acc_op),
        .acc_src1   (ex_rs1_val_fwd_mdu),
        .acc_src2   (ex_rs2_val_fwd_mdu),
        .acc_done   (popcount_done_ex),
        .acc_result (popcount_result_ex),
        .acc_err    (popcount_err_ex)
    );

    fp16_classify_unit u_fp16_classify (
        .acc_valid  (idex_valid && idex_acc_valid),
        .acc_op     (idex_acc_op),
        .acc_src1   (ex_rs1_val_fwd_mdu),
        .acc_src2   (ex_rs2_val_fwd_mdu),
        .acc_done   (fp16_classify_done_ex),
        .acc_result (fp16_classify_result_ex),
        .acc_err    (fp16_classify_err_ex)
    );

    fp16_q34_unit u_fp16_q34 (
        .acc_valid  (idex_valid && idex_acc_valid),
        .acc_op     (idex_acc_op),
        .acc_src1   (ex_rs1_val_fwd_mdu),
        .acc_src2   (ex_rs2_val_fwd_mdu),
        .acc_done   (fp16_q34_done_ex),
        .acc_result (fp16_q34_result_ex),
        .acc_err    (fp16_q34_err_ex)
    );

    fp16_add_unit u_fp16_add (
        .acc_valid  (idex_valid && idex_acc_valid),
        .acc_op     (idex_acc_op),
        .acc_src1   (ex_rs1_val_fwd_mdu),
        .acc_src2   (ex_rs2_val_fwd_mdu),
        .acc_done   (fp16_add_done_ex),
        .acc_result (fp16_add_result_ex),
        .acc_err    (fp16_add_err_ex)
    );

    fp16_mul_unit u_fp16_mul (
        .acc_valid  (idex_valid && idex_acc_valid),
        .acc_op     (idex_acc_op),
        .acc_src1   (ex_rs1_val_fwd_mdu),
        .acc_src2   (ex_rs2_val_fwd_mdu),
        .acc_done   (fp16_mul_done_ex),
        .acc_result (fp16_mul_result_ex),
        .acc_err    (fp16_mul_err_ex)
    );

    fib_unit u_fib (
        .clk        (clk),
        .rst_n      (rst_n),
        .run_en     (debug_exec_en),
        .acc_valid  (idex_valid && idex_acc_valid),
        .acc_op     (idex_acc_op),
        .acc_src1   (ex_rs1_val_fwd_mdu),
        .acc_src2   (ex_rs2_val_fwd_mdu),
        .acc_done   (fib_done_ex),
        .acc_result (fib_result_ex),
        .acc_err    (fib_err_ex)
    );

    assign fib_busy_ex = idex_valid && idex_acc_valid && (idex_acc_op == 4'b0001) && !fib_done_ex;
    assign mdu_stall_ex = idex_valid && idex_mdu_valid && !mdu_done_ex;
    assign acc_stall_ex = fib_busy_ex || mdu_stall_ex;

    assign acc_done_ex = fib_done_ex || popcount_done_ex || fp16_classify_done_ex ||
                         fp16_q34_done_ex || fp16_add_done_ex || fp16_mul_done_ex;
    // Single-level case mux driven by idex_acc_op, NOT a priority chain.
    // The ternary ?: chain was synthesizing as 6 cascaded 32-bit MUX levels
    // → 14 LUT6 in series + 12 ns routing → dominated the pipeline WNS.
    // The case statement tells Vivado the branches are mutually exclusive,
    // so it can build a flat 6:1 LUT-based mux (≤ 2 LUT levels).
    reg [31:0] acc_result_ex;
    always @(*) begin
        case (idex_acc_op)
            4'b0001: acc_result_ex = fib_result_ex;
            4'b0010: acc_result_ex = popcount_result_ex;
            4'b0011: acc_result_ex = fp16_classify_result_ex;
            4'b0100: acc_result_ex = fp16_q34_result_ex;
            4'b0101: acc_result_ex = fp16_add_result_ex;
            4'b0110: acc_result_ex = fp16_mul_result_ex;
            default:  acc_result_ex = 32'b0;
        endcase
    end
    assign acc_err_ex = fib_err_ex || popcount_err_ex || fp16_classify_err_ex ||
                        fp16_q34_err_ex || fp16_add_err_ex || fp16_mul_err_ex;

    // ============================================================
    // MEM STAGE
    // ============================================================
    wire [31:0] load_result_mem;
    wire [31:0] store_data_mem;
    wire        lsu_done_mem;
    wire        lsu_stall_mem;

    lsu u_lsu (
        .clk         (clk),
        .rst_n       (rst_n),
        .lsu_valid   (exmem_valid && (exmem_is_load || exmem_is_store)),
        .is_load     (exmem_is_load),
        .is_store    (exmem_is_store),
        .funct3      (exmem_funct3),
        .addr_base   (exmem_alu_res),
        .addr_offs   (32'h0000_0000),
        .store_data  (store_data_mem),
        .dmem_rdata  (dmem_rdata),
        .dmem_ready  (dmem_ready),
        .lsu_done    (lsu_done_mem),
        .lsu_stall   (lsu_stall_mem),
        .load_result (load_result_mem),
        .dmem_valid  (dmem_valid),
        .dmem_we     (dmem_we),
        .dmem_addr   (dmem_addr),
        .dmem_wdata  (dmem_wdata)
    );

    assign mem_stall_mem = exmem_valid && (exmem_is_load || exmem_is_store) && lsu_stall_mem;
    assign store_data_mem = (exmem_is_store &&
                             regfile_wr_en &&
                             (memwb_rd_idx != 5'd0) &&
                             (memwb_rd_idx == exmem_store_rs2_idx)) ?
                            wb_data :
                            exmem_store_data;

    // ============================================================
    // PIPELINE REGISTERS
    // ============================================================
    wire hold_ifid_local;
    wire hold_idex_local;
    wire hold_exmem_local;
    wire hold_memwb_local;

    assign hold_ifid_local = !debug_exec_en || ctrl_hold_ifid;
    assign hold_idex_local = !debug_exec_en || ctrl_hold_idex;
    assign hold_exmem_local = !debug_exec_en || ctrl_hold_exmem;
    assign hold_memwb_local = !debug_exec_en || ctrl_hold_memwb;

    wire load_use_stall_event = debug_exec_en && hazard_stall_id;
    wire stall_event = debug_exec_en && (hazard_stall_id || acc_stall_ex || mem_stall_mem);
    wire branch_flush_event = debug_exec_en && idex_valid && idex_is_branch && redirect_valid_ex_raw;
    wire mispredict_event = branch_flush_event;
    wire exmem_forward_event = debug_exec_en &&
                               idex_valid &&
                               !hold_exmem_local &&
                               ((fwd_a_sel_alu == 2'b10) || (fwd_b_sel_alu == 2'b10));
    wire memwb_forward_event = debug_exec_en &&
                               (
                                   (idex_valid &&
                                    !hold_exmem_local &&
                                    ((fwd_a_sel_alu == 2'b01) || (fwd_b_sel_alu == 2'b01))) ||
                                   (exmem_is_store &&
                                    regfile_wr_en &&
                                    (memwb_rd_idx != 5'd0) &&
                                    (memwb_rd_idx == exmem_store_rs2_idx))
                               );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            redirect_valid_ex_r <= 1'b0;
            redirect_pc_ex_r <= 32'h0000_0000;
            redirect_next_pc_ex_r <= 32'h0000_0000;
        end else begin
            redirect_valid_ex_r <= redirect_valid_ex_raw;
            redirect_pc_ex_r <= redirect_pc_ex_raw;
            redirect_next_pc_ex_r <= redirect_next_pc_ex_raw;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ifid_valid <= 1'b0;
            ifid_pc <= 32'h0000_0000;
            ifid_instr <= 32'h0000_0013;
        end else if (fetch_redirect_valid) begin
            ifid_valid <= instr_valid_if;
            ifid_pc <= fetch_redirect_pc;
            ifid_instr <= imem_rdata;
        end else if (flush_ifid_local) begin
            ifid_valid <= 1'b0;
            ifid_pc <= 32'h0000_0000;
            ifid_instr <= 32'h0000_0013;
        end else if (!hold_ifid_local) begin
            if (!ctrl_stall_id) begin
                ifid_valid <= instr_valid_if;
                ifid_pc <= pc_if;
                ifid_instr <= imem_rdata;
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            idex_valid <= 1'b0;
        end else if (flush_idex_local) begin
            idex_valid <= 1'b0;
        end else if (!hold_idex_local) begin
            if (ctrl_bubble_ex) begin
                idex_valid <= 1'b0;
            end else if (!ctrl_stall_id) begin
                idex_valid <= ifid_valid && dec_valid_id && (ctrl_valid_id || acc_valid_id);
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            idex_pc <= 32'h0000_0000;
            idex_instr <= 32'h0000_0013;
            idex_rs1_idx <= 5'd0;
            idex_rs2_idx <= 5'd0;
            idex_rd_idx <= 5'd0;
            idex_funct3 <= 3'b000;
            idex_rs1_val <= 32'h0000_0000;
            idex_rs2_val <= 32'h0000_0000;
            idex_imm_out <= 32'h0000_0000;
            idex_alu_op <= 4'b0000;
            idex_acc_valid <= 1'b0;
            idex_acc_op <= 4'b0000;
            idex_mdu_valid <= 1'b0;
            idex_mdu_op <= 3'b000;
            idex_reg_write_en <= 1'b0;
            idex_src2_is_imm <= 1'b0;
            idex_is_branch <= 1'b0;
            idex_is_jal <= 1'b0;
            idex_is_jalr <= 1'b0;
            idex_is_load <= 1'b0;
            idex_is_store <= 1'b0;
            idex_is_auipc <= 1'b0;
            idex_pred_taken <= 1'b0;
            idex_wb_sel <= 3'b000;
        end else if (!hold_idex_local) begin
            if (!ctrl_stall_id) begin
                idex_pc <= ifid_pc;
                idex_instr <= ifid_instr;
                idex_rs1_idx <= rs1_idx_id;
                idex_rs2_idx <= rs2_idx_id;
                idex_rd_idx <= rd_idx_id;
                idex_funct3 <= funct3_id;
                idex_rs1_val <= rs1_val_id;
                idex_rs2_val <= rs2_val_id;
                idex_imm_out <= imm_out_id;
                idex_alu_op <= alu_op_id;
                idex_acc_valid <= acc_valid_id;
                idex_acc_op <= acc_op_id;
                idex_mdu_valid <= mdu_valid_id;
                idex_mdu_op <= mdu_op_id;
                idex_reg_write_en <= reg_write_en_id;
                idex_src2_is_imm <= src2_is_imm_id;
                idex_is_branch <= is_branch_id;
                idex_is_jal <= is_jal_id;
                idex_is_jalr <= is_jalr_id;
                idex_is_load <= is_load_id;
                idex_is_store <= is_store_id;
                idex_is_auipc <= is_auipc_id;
                idex_pred_taken <= redirect_valid_id;
                idex_wb_sel <= wb_sel_id;
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            exmem_valid <= 1'b0;
            exmem_pc <= 32'h0000_0000;
            exmem_instr <= 32'h0000_0013;
            exmem_rd_idx <= 5'd0;
            exmem_reg_write_en <= 1'b0;
            exmem_wb_sel <= 3'b000;
            exmem_alu_res <= 32'h0000_0000;
            exmem_acc_result <= 32'h0000_0000;
            exmem_store_data <= 32'h0000_0000;
            exmem_store_rs2_idx <= 5'd0;
            exmem_link_pc <= 32'h0000_0000;
            exmem_funct3 <= 3'b000;
            exmem_is_load <= 1'b0;
            exmem_is_store <= 1'b0;
        end else if (!hold_exmem_local) begin
            exmem_valid <= idex_valid;
            exmem_pc <= idex_pc;
            exmem_instr <= idex_instr;
            exmem_rd_idx <= idex_rd_idx;
            exmem_reg_write_en <= idex_reg_write_en;
            exmem_wb_sel <= idex_wb_sel;
            exmem_alu_res <= exec_res_ex;
            exmem_acc_result <= acc_result_ex;
            exmem_store_data <= ex_rs2_val_fwd_alu;
            exmem_store_rs2_idx <= idex_rs2_idx;
            exmem_link_pc <= link_pc_ex;
            exmem_funct3 <= idex_funct3;
            exmem_is_load <= idex_is_load;
            exmem_is_store <= idex_is_store;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            memwb_valid <= 1'b0;
            memwb_pc <= 32'h0000_0000;
            memwb_instr <= 32'h0000_0013;
            memwb_rd_idx <= 5'd0;
            memwb_reg_write_en <= 1'b0;
            memwb_wb_sel <= 3'b000;
            memwb_alu_res <= 32'h0000_0000;
            memwb_load_result <= 32'h0000_0000;
            memwb_link_pc <= 32'h0000_0000;
            memwb_acc_result <= 32'h0000_0000;
        end else if (!hold_memwb_local) begin
            memwb_valid <= exmem_valid && (!(exmem_is_load || exmem_is_store) || lsu_done_mem);
            memwb_pc <= exmem_pc;
            memwb_instr <= exmem_instr;
            memwb_rd_idx <= exmem_rd_idx;
            memwb_reg_write_en <= exmem_reg_write_en;
            memwb_wb_sel <= exmem_wb_sel;
            memwb_alu_res <= exmem_alu_res;
            memwb_load_result <= load_result_mem;
            memwb_link_pc <= exmem_link_pc;
            memwb_acc_result <= exmem_acc_result;
        end
    end

    assign stage_pc_bus = {
        memwb_pc, exmem_pc, idex_pc, ifid_pc, pc_if
    };
    assign stage_instr_bus = {
        memwb_instr, exmem_instr, idex_instr, ifid_instr, if_instr_now
    };
    assign hazard_flags_comb = {
        (fib_busy_ex || mdu_stall_ex),
        debug_halt,
        flush_idex_local,
        flush_ifid_local,
        ctrl_bubble_ex,
        mem_stall_mem,
        ctrl_stall_id,
        (ctrl_stall_if || ((fwd_a_sel_alu != 2'b00) || (fwd_b_sel_alu != 2'b00)))
    };
    assign hazard_flags = hazard_flags_r;
    assign perf_cycle_cnt = perf_cycle_cnt_r;
    assign perf_inst_cnt = perf_inst_cnt_r;
    assign perf_stall_cnt = perf_stall_cnt_r;
    assign perf_load_use_stall_cnt = perf_load_use_stall_cnt_r;
    assign perf_branch_flush_cnt = perf_branch_flush_cnt_r;
    assign perf_mispredict_cnt = perf_mispredict_cnt_r;
    assign perf_forward_exmem_cnt = perf_forward_exmem_cnt_r;
    assign perf_forward_memwb_cnt = perf_forward_memwb_cnt_r;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            perf_cycle_cnt_r <= 32'd0;
            perf_inst_cnt_r <= 32'd0;
            perf_stall_cnt_r <= 32'd0;
            perf_load_use_stall_cnt_r <= 32'd0;
            perf_branch_flush_cnt_r <= 32'd0;
            perf_mispredict_cnt_r <= 32'd0;
            perf_forward_exmem_cnt_r <= 32'd0;
            perf_forward_memwb_cnt_r <= 32'd0;
            hazard_flags_r <= 8'd0;
        end else begin
            hazard_flags_r <= hazard_flags_comb;
            if (debug_exec_en) begin
                perf_cycle_cnt_r <= perf_cycle_cnt_r + 32'd1;
            end
            if (retire_valid) begin
                perf_inst_cnt_r <= perf_inst_cnt_r + 32'd1;
            end
            if (stall_event) begin
                perf_stall_cnt_r <= perf_stall_cnt_r + 32'd1;
            end
            if (load_use_stall_event) begin
                perf_load_use_stall_cnt_r <= perf_load_use_stall_cnt_r + 32'd1;
            end
            if (branch_flush_event) begin
                perf_branch_flush_cnt_r <= perf_branch_flush_cnt_r + 32'd1;
            end
            if (mispredict_event) begin
                perf_mispredict_cnt_r <= perf_mispredict_cnt_r + 32'd1;
            end
            if (exmem_forward_event) begin
                perf_forward_exmem_cnt_r <= perf_forward_exmem_cnt_r + 32'd1;
            end
            if (memwb_forward_event) begin
                perf_forward_memwb_cnt_r <= perf_forward_memwb_cnt_r + 32'd1;
            end
        end
    end

endmodule

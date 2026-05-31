// ============================================================================
// single_cycle_core.v — RISC-V 单周期核心 (Datapath Assembly)
// ============================================================================
// 【语义合同 / Semantic Contract】
//   这是整个 CPU 数据通路的拼装层 — 所有子模块在这里实例化并互联。
//   datapath 流: IMEM → decode → controller → regfile → ALU → wb_mux → regfile
//
//   ★ 核心数据通路 (必须背下来):
//
//        imem_rdata (32-bit 指令)
//              │
//              ▼
//       ┌──────────────┐
//       │ decode_unit  │ ← 切指令位 → opcode, rd_idx, rs1_idx, rs2_idx, funct3, funct7, imm_sel
//       └──────────────┘
//              │
//              ▼
//       ┌──────────────┐     ┌──────────┐
//       │  controller  │     │ regfile  │ ← rs1_val, rs2_val
//       └──────────────┘     └──────────┘
//         │ alu_op,               │
//         │ src2_is_imm,          │
//         │ reg_write_en, ...     │
//         │                       │
//         ▼                       ▼
//   alu_src1 mux          alu_src2 mux
//   (is_auipc ? pc      (src2_is_imm ?
//    : rs1_val)           imm_out : rs2_val)
//         │                       │
//         └───────────┬───────────┘
//                     ▼
//              ┌─────────────┐
//              │     ALU     │ ← op_sel 选运算 → alu_res
//              └─────────────┘
//                     │
//      ┌──────┬───────┼───────┬──────┐
//      │ LSU  │  ACC  │  MDU  │ CSR  │
//      │load  │ acc   │ mdu   │ csr  │
//      │_res  │ _res  │ _res  │ _res │
//      └──────┴───────┼───────┴──────┘
//                     ▼
//              ┌─────────────┐
//              │   wb_mux    │ ← wb_sel 选数据源 → wb_data
//              └─────────────┘
//                     │
//                     ▼
//              regfile.wr_data → 写回 rd
//
// 【关键决策点 — 考试最常改的地方】
//
//   1. alu_src1 mux (第 132 行):
//      assign alu_src1 = is_auipc ? pc_if : rs1_val;
//      → 如果新指令需要 ALU src1 来自 PC (像 AUIPC) 或其他源 → 这里加 mux 选项
//
//   2. alu_src2 mux (第 131 行):
//      assign alu_src2 = src2_is_imm ? imm_out : rs2_val;
//      → controller 的 src2_is_imm 控制选 imm 还是 rs2
//
//   3. wb_sel 计算 (第 219-223 行) — ★ 不在 controller 里！:
//      assign wb_sel = csr_ctrl_valid ? 3'b100 :
//                      acc_ctrl_valid ? 3'b011 :
//                      is_load        ? 3'b001 :
//                      (is_jal||is_jalr) ? 3'b010 :
//                                          3'b000;   // default = ALU
//      → 如果新指令的回写值来源是这 5 类之外的东西 → 这里加分支
//
//   4. LSU 地址 (第 390-391 行):
//      .addr_base (rs1_val), .addr_offs (imm_out)
//      → LSU 用 rs1 + imm 算地址
//      → 如果新 load/store 指令用 rs2 算地址 → 这里要加 mux
//
//   5. opcode 识别 (第 211-216 行):
//      assign is_branch = dec_valid && (opcode == 7'b1100011);
//      assign is_jal    = dec_valid && (opcode == 7'b1101111);
//      assign is_jalr   = dec_valid && (opcode == 7'b1100111);
//      assign is_load   = dec_valid && (opcode == 7'b0000011);
//      assign is_store  = dec_valid && (opcode == 7'b0100011);
//      assign is_auipc  = dec_valid && (opcode == 7'b0010111);
//      → 新指令需要类似判断 → 在这里加 wire
//
// 【什么时候改 / When to modify】
//   - 例 A/B 难度: 不改 single_cycle_core, 只改 decode_unit/controller/alu/imm_gen
//   - 例 C 难度: 新 load/store 格式 / 新回写源 → 改这里 (添加 mux 分支)
//   - 如果时间紧, 例 C 级别复杂度可以跟老师说放弃
// ============================================================================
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
    // FETCH STAGE SIGNALS — 取指
    // ============================================================
    wire [31:0] pc_if;             // 当前 PC (指令地址)
    wire instr_valid_if;           // 取指有效标志
    wire fetch_en;                 // 取指使能 (受 debug_halt / debug_step 控制)
    wire redirect_valid;           // 跳转/分支/trap 重定向有效
    wire [31:0] redirect_pc;       // 重定向目标地址
    wire stall_if;                 // 暂停取指 (LSU/ACC/MDU 未完成)
    wire flush_if;                 // 冲刷取指

    // ============================================================
    // DECODE STAGE SIGNALS — 译码
    // 从 imem_rdata[31:0] 切出的指令字段
    // ============================================================
    wire [6:0] opcode;             // 操作码 → controller / opcode 识别
    wire [4:0] rd_idx;             // 目的寄存器号 → wr_addr
    wire [4:0] rs1_idx;            // 源寄存器1号 → rd_addr1
    wire [4:0] rs2_idx;            // 源寄存器2号 → rd_addr2
    wire [2:0] funct3;             // 功能码低3位 → controller sub-decode
    wire [6:0] funct7;             // 功能码高7位 → controller sub-decode
    wire [2:0] imm_sel;            // 立即数类型选择 → imm_gen
    wire dec_valid;                // 解码有效标志

    // ============================================================
    // CONTROL SIGNALS — controller 输出，控制整个 datapath
    // ============================================================
    wire [3:0] alu_op;             // ALU 操作码 (见 alu.v op_sel 表)
    wire reg_write_en;             // 写回使能
    wire src2_is_imm;              // ALU src2 选 imm(=1) 还是 rs2(=0)
    wire ctrl_valid;               // 指令合法 (=0 即 NOP)
    wire acc_ctrl_valid;           // 加速器使能
    wire [3:0] acc_op;             // 加速器操作码 (instr[31:28])
    wire mdu_ctrl_valid;           // 乘除法单元使能
    wire [2:0] mdu_op;             // 乘除法操作码
    // SYSTEM / CSR / trap
    wire        csr_ctrl_valid;    // CSR 指令使能
    wire [1:0]  csr_op_w;          // CSR 操作类型
    wire        is_ecall;          // ECALL 指令标志
    wire        is_mret;           // MRET 指令标志
    wire [31:0] csr_rdata;         // CSR 读出数据
    wire [31:0] mtvec_q;           // trap 向量基址
    wire [31:0] mepc_q;            // trap 返回地址
    wire        trap_pulse;        // trap 触发脉冲
    wire        mret_pulse;        // mret 触发脉冲
    wire is_branch;                // 是否分支指令 (B-type)
    wire is_jal;                   // 是否 JAL
    wire is_jalr;                  // 是否 JALR
    wire is_load;                  // 是否 load 指令
    wire is_store;                 // 是否 store 指令
    wire is_auipc;                 // 是否 AUIPC
    wire lsu_valid;                // LSU 请求有效
    wire [2:0] wb_sel;             // 写回源选择 → wb_mux

    // ============================================================
    // REGISTER FILE SIGNALS — 32x32 寄存器堆
    // ============================================================
    wire [4:0] rd_addr1;           // 读端口1地址
    wire [4:0] rd_addr2;           // 读端口2地址
    wire [31:0] rs1_val;           // 读端口1数据 (源操作数1)
    wire [31:0] rs2_val;           // 读端口2数据 (源操作数2)
    wire wr_en;                    // 写使能
    wire [4:0] wr_addr;            // 写地址
    wire [31:0] wr_data;           // 写数据 (来自 wb_mux)

    // decode → regfile 直连: 读地址 = 解码出的寄存器索引
    assign rd_addr1 = rs1_idx;
    assign rd_addr2 = rs2_idx;
    assign wr_addr = rd_idx;

    // ============================================================
    // IMMEDIATE GENERATOR — 立即数生成
    // ============================================================
    wire [31:0] imm_out;           // 32-bit 符号扩展立即数

    // ============================================================
    // ALU SIGNALS — 算术逻辑单元
    // ============================================================
    wire [31:0] alu_src2;          // ALU 第二操作数 (经 mux 选择)
    wire [31:0] alu_src1;          // ALU 第一操作数 (经 mux 选择)
    wire [31:0] alu_res;           // ALU 运算结果
    wire alu_valid;                // ALU 结果有效
    wire [31:0] exec_res;          // 执行结果 (MDU 或 ALU)

    // ★ ALU src2 mux: controller 的 src2_is_imm 决定用立即数还是寄存器
    assign alu_src2 = src2_is_imm ? imm_out : rs2_val;
    // ★ ALU src1 mux: AUIPC 特殊 — 用 PC 而非 rs1
    //   如果新指令也需要 src1 来自 PC (或其他源) → 在这里加 mux 选项
    assign alu_src1 = is_auipc ? pc_if : rs1_val;

    // ============================================================
    // BRANCH/JUMP UNIT SIGNALS — 分支跳转
    // ============================================================
    wire branch_taken;             // 分支条件满足
    wire [31:0] link_pc;           // 链接地址 (PC+4)

    // ============================================================
    // LSU SIGNALS — Load/Store 单元
    // ============================================================
    wire [31:0] load_result;       // load 数据
    wire lsu_done;                 // LSU 操作完成
    wire lsu_stall;                // LSU 忙停

    // ============================================================
    // ACCELERATOR SIGNALS — 加速器
    // ============================================================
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
    // MULTIPLY/DIVIDE UNIT SIGNALS — 乘除法单元
    // ============================================================
    wire [31:0] mdu_result;
    wire mdu_ready_unused;
    wire mdu_done;
    wire mdu_busy_unused;
    wire mdu_stall;

    // ============================================================
    // WRITEBACK SIGNALS — 写回阶段
    // ============================================================
    wire [31:0] wb_data;           // 最终写回数据
    wire wb_valid;                 // 写回有效
    wire retire_valid;             // 指令退休 (完成) 标志

    reg [31:0] perf_cycle_cnt_r;
    reg [31:0] perf_inst_cnt_r;

    // ============================================================
    // DEBUG SIGNALS
    // ============================================================
    assign dbg_pc = pc_if;
    assign dbg_halted = debug_halt;

    // ============================================================
    // ★ CONTROL SIGNAL LOGIC — 数据通路关键控制信号生成
    // ============================================================

    // 分支条件判断 (组合逻辑)
    // funct3 选择比较类型: 000=BEQ, 001=BNE, 100=BLT, 101=BGE
    assign branch_taken =
        is_branch &&
        (
            (funct3 == 3'b000 && rs1_val == rs2_val) ||
            (funct3 == 3'b001 && rs1_val != rs2_val) ||
            (funct3 == 3'b100 && $signed(rs1_val) < $signed(rs2_val)) ||
            (funct3 == 3'b101 && $signed(rs1_val) >= $signed(rs2_val))
        );

    // opcode 识别 — 用于 dataflow 控制 (不在 controller 里，在 core 层)
    assign is_branch = dec_valid && (opcode == 7'b1100011);
    assign is_jal    = dec_valid && (opcode == 7'b1101111);
    assign is_jalr   = dec_valid && (opcode == 7'b1100111);
    assign is_load   = dec_valid && (opcode == 7'b0000011);
    assign is_store  = dec_valid && (opcode == 7'b0100011);
    assign is_auipc  = dec_valid && (opcode == 7'b0010111);
    // LSU 仅在 load/store 时有效
    assign lsu_valid = is_load || is_store;

    // ★ wb_sel 优先级链 — 写回源选择 (不在 controller 里!)
    //   000=ALU, 001=load(LSU), 010=link(PC+4), 011=accelerator, 100=CSR
    //   如果新指令的回写来源不是这 5 类 → 在这里加分支
    assign wb_sel = csr_ctrl_valid ? 3'b100 :
                    acc_ctrl_valid ? 3'b011 :
                    is_load ? 3'b001 :
                    (is_jal || is_jalr) ? 3'b010 :
                    3'b000;  // default = ALU

    // ★ 写回条件: 所有相关模块都完成 + 指令有效 才写入 regfile
    assign wr_en = reg_write_en && ctrl_valid && dec_valid &&
                   (!is_load || lsu_done) &&
                   (!acc_ctrl_valid || acc_done) &&
                   (!mdu_ctrl_valid || mdu_done);
    // 指令退休: 取指有效 + 解码有效 + 所有依赖单元都完成
    assign retire_valid = instr_valid_if && dec_valid && (ctrl_valid || acc_ctrl_valid) &&
                           (!lsu_valid || lsu_done) &&
                           (!acc_ctrl_valid || acc_done) &&
                           (!mdu_ctrl_valid || mdu_done) &&
                           fetch_en;

    assign wr_data = wb_data;

    // 加速器 / MDU 停等信号
    assign fib_acc_pending = acc_ctrl_valid && (acc_op == 4'b0001);
    assign acc_stall = fib_acc_pending && !fib_done;
    assign mdu_stall = mdu_ctrl_valid && !mdu_done;

    // 取指控制: debug 暂停 / 单步 / stall 条件
    assign fetch_en = ~debug_halt | debug_step;
    assign stall_if = acc_stall || lsu_stall || mdu_stall;
    assign flush_if = redirect_valid;

    assign imem_valid = fetch_en;

    // ============================================================
    // ★ MODULE INSTANCES — 模块实例化 (数据通路连线)
    // ============================================================

    // fetch_unit: 取指 → PC 管理
    // 语义: 每拍 PC += 4，除非 redirect/stall
    // redirect 优先级: trap(ecall) > mret > branch/jump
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

    // decode_unit: 位切片 → 指令字段
    // ★ 老师给非 RV32I 字段位置时必改此模块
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

    // controller: 指令 → 控制信号
    // ★ 每条新指令必改: 4 个信号 (alu_op, reg_write_en, src2_is_imm, ctrl_valid) 必须全赋值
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

    // ECALL / MRET 在指令退休时触发
    assign trap_pulse = is_ecall && retire_valid;
    assign mret_pulse = is_mret  && retire_valid;

    // regfile: 2 读 1 写, x0 永远为 0
    // 语义: rd_data1/2 = regs[rd_addr1/2]; 写使能时 regs[wr_addr] ← wr_data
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
        .bypass_en (1'b0),       // 单周期核不需要内部转发
        .dbg_addr  (dbg_reg_addr),
        .dbg_data  (dbg_reg_data),
        .snapshot_bus (rf_snapshot_bus)
    );

    // imm_gen: 立即数生成 — 根据 imm_sel 从 instr 拼出 32-bit 立即数
    // 当前支持 5 种: I(000), S(001), B(010), U(011), J(100)
    // 新立即数布局 → 加新 imm_sel case (101/110/111 可用)
    imm_gen u_imm (
        .instr   (imem_rdata),
        .imm_sel (imm_sel),
        .imm_out (imm_out)
    );

    // alu: 算术逻辑单元 — 根据 op_sel 执行运算
    // src1 = alu_src1 (经 mux), src2 = alu_src2 (经 mux)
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

    // branch_jump_unit: 跳转/分支目标计算
    // 产生 redirect_valid 和 redirect_pc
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

    // ★ redirect 优先级: trap(ecall) > mret > branch/jump
    assign redirect_valid = trap_pulse || mret_pulse || bju_redirect_valid;
    assign redirect_pc    = trap_pulse ? mtvec_q :
                            mret_pulse ? mepc_q  :
                                         bju_redirect_pc;

    // LSU: load/store 单元
    // 地址计算: dmem_addr = addr_base(rs1_val) + addr_offs(imm_out)
    // ★ 如果新指令用 rs2 算地址 → 这里 addr_base/addr_offs 要加 mux
    lsu u_lsu (
        .clk         (clk),
        .rst_n       (rst_n),
        .lsu_valid   (lsu_valid),
        .is_load     (is_load),
        .is_store    (is_store),
        .funct3      (funct3),
        .addr_base   (rs1_val),       // ★ 基址 = rs1
        .addr_offs   (imm_out),       // ★ 偏移 = 立即数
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

    // ============================================================
    // ACCELERATOR INSTANCES — 加速器 (custom-0 空间)
    // ============================================================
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

    // 加速器 done 信号 OR 归并
    assign acc_done = fib_done || popcount_done || fp16_classify_done ||
                      fp16_q34_done || fp16_add_done || fp16_mul_done;
    // 加速器结果选择 (case mux, 非优先级链)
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

    // ★ 执行结果选择: MDU 有效时用 mdu_result, 否则用 alu_res
    assign exec_res = mdu_ctrl_valid ? mdu_result : alu_res;

    // wb_mux: 写回源多路选择器
    // ★ wb_sel 选择: 000=ALU(MDU), 001=LSU, 010=link, 011=acc, 100=CSR
    wb_mux u_wb (
        .wb_sel   (wb_sel),
        .alu_res  (exec_res),        // 注意: exec_res 已包含 MDU 结果
        .lsu_res  (load_result),
        .link_res (link_pc),
        .acc_res  (acc_result),
        .csr_res  (csr_rdata),
        .wb_data  (wb_data),
        .wb_valid (wb_valid)
    );

    // 快照总线 (单周期核只有 IF 阶段有效)
    assign stage_pc_bus = {
        32'h0000_0000, 32'h0000_0000, 32'h0000_0000, 32'h0000_0000, pc_if
    };
    assign stage_instr_bus = {
        32'h0000_0000, 32'h0000_0000, 32'h0000_0000, 32'h0000_0000, imem_rdata
    };
    // 单周期核无流水线 hazard, 但仍暴露执行状态供 debug snapshot 观测
    assign hazard_flags = {3'b000, mdu_stall, debug_halt, redirect_valid, lsu_stall, acc_stall};
    assign perf_cycle_cnt = perf_cycle_cnt_r;
    assign perf_inst_cnt = perf_inst_cnt_r;

    // 性能计数器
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

`timescale 1ns / 1ps
// ============================================================================
// wb_mux.v — 写回多路选择器 (Writeback Multiplexer)
// ============================================================================
// 【语义合同 / Semantic Contract】
//   输入 : wb_sel[2:0]       — 写回源选择 (★ 在 single_cycle_core 里计算, 不在 controller 里!)
//          alu_res[31:0]     — ALU 结果 (含 MDU 结果, 见 single_cycle_core exec_res)
//          lsu_res[31:0]     — Load 数据
//          link_res[31:0]    — 链接地址 (PC+4, 用于 JAL/JALR)
//          acc_res[31:0]     — 加速器结果
//          csr_res[31:0]     — CSR 读出值
//   输出 : wb_data[31:0]     — 最终写回 regfile 的数据
//          wb_valid          — 写回有效
//   语义 : 根据 wb_sel 从 5 个数据源中选一个作为写回值。
//
// 【wb_sel 编码】
//   wb_sel   数据源       用途
//   ───────  ───────────  ──────────────────────────
//   3'b000   ALU/MDU      大部分 R/I/U-type 指令、store 地址计算
//   3'b001   LSU (load)   LW/LH/LB/LHU/LBU → 从 dmem 读回数据
//   3'b010   Link (PC+4)  JAL/JALR → 写回返回地址
//   3'b011   Accelerator  custom-0 加速器指令 (fib, popcount, fp16)
//   3'b100   CSR          CSRRW/CSRRS/CSRRC → 写回 csr 旧值
//
// 【★ wb_sel 在哪里算? — 不在 controller 里!】
//   wb_sel 是在 single_cycle_core 里计算的优先级链:
//     assign wb_sel = csr_ctrl_valid ? 3'b100 :
//                     acc_ctrl_valid ? 3'b011 :
//                     is_load        ? 3'b001 :
//                     (is_jal||is_jalr) ? 3'b010 :
//                                         3'b000;   // default: ALU
//   如果新指令的回写值来源不是这 5 类 (例如需要从别的地方回写):
//   ① 在 single_cycle_core 的 wb_sel 优先级链里加分支
//   ② 如果数据源不在 5 种之内 → 在 wb_mux 这边加新端口和新 case
//
// 【什么时候改 / When to modify】
//   基本不动。只有新指令的回写值来源是这 5 类之外的新东西时才改。
//   绝大多数情况下只改 single_cycle_core 里的 wb_sel 计算即可。
// ============================================================================
// Implements WBM-001
// Selects writeback data source based on wb_sel control signal

module wb_mux (
    input  wire [2:0] wb_sel,    // Writeback source selector (computed in core)
    input  wire [31:0] alu_res,   // ALU result (includes MDU result)
    input  wire [31:0] lsu_res,   // Load/Store unit result (memory read data)
    input  wire [31:0] link_res,  // Branch/jump link value (PC+4)
    input  wire [31:0] acc_res,   // Accelerator result
    input  wire [31:0] csr_res,   // CSR pre-update read value
    output reg  [31:0] wb_data,   // Selected writeback data → regfile.wr_data
    output reg         wb_valid   // Writeback validity
);

    always @(*) begin
        case (wb_sel)
            3'b000: begin
                // ALU / MDU 结果 (default path for most R/I/U-type instructions)
                wb_data  = alu_res;
                wb_valid = 1'b1;
            end
            3'b001: begin
                // Load 数据 (LW, LH, LB, LHU, LBU)
                wb_data  = lsu_res;
                wb_valid = 1'b1;
            end
            3'b010: begin
                // 链接地址 (JAL/JALR → rd = PC+4)
                wb_data  = link_res;
                wb_valid = 1'b1;
            end
            3'b011: begin
                // 加速器结果 (custom-0: fib, popcount, fp16 等)
                wb_data  = acc_res;
                wb_valid = 1'b1;
            end
            3'b100: begin
                // CSR 读出值 (CSRRW/CSRRS/CSRRC → rd = csr_old)
                wb_data  = csr_res;
                wb_valid = 1'b1;
            end
            default: begin
                // 无效 wb_sel → 输出 0, 无效标志
                wb_data  = 32'h0000_0000;
                wb_valid = 1'b0;
            end
        endcase
    end

endmodule

`timescale 1ns / 1ps
// ============================================================================
// alu.v — 算术逻辑单元 (Arithmetic Logic Unit)
// ============================================================================
// 【语义合同 / Semantic Contract】
//   输入 : op_sel[3:0]      — 运算选择码
//          src1[31:0]       — 第一操作数
//          src2[31:0]       — 第二操作数
//   输出 : result[31:0]     — 运算结果
//          result_valid     — 结果有效 (=1 正常, =0 无效 op_sel)
//   语义 : 根据 op_sel 对 src1 和 src2 执行指定运算，输出 result。
//          纯组合逻辑，无内部状态。
//
// 【op_sel 编码表 — 14 种运算】
//   op_sel  名称    运算描述                      Controller 来源
//   ──────  ──────  ───────────────────────────  ─────────────
//   4'b0000  AND     result = src1 & src2         AND / ANDI
//   4'b0001  OR      result = src1 | src2         OR / ORI
//   4'b0010  XOR     result = src1 ^ src2         XOR / XORI
//   4'b0011  ADD     result = src1 + src2         ADD / ADDI / load/store 地址
//   4'b0100  SUB     result = src1 - src2         SUB
//   4'b0101  SLL     result = src1 << src2[4:0]   SLL / SLLI
//   4'b0110  SRL     result = src1 >> src2[4:0]   SRL / SRLI (逻辑右移)
//   4'b0111  SRA     result = $signed(src1) >>>   SRA / SRAI (算术右移)
//   4'b1000  SLT     result = (signed compare)    SLT / SLTI
//   4'b1001  SLTU    result = (unsigned compare)  SLTU / SLTIU
//   4'b1010  ─       (空闲 — 可用于扩展)          【考试扩展点】
//   4'b1011  ─       (空闲 — 可用于扩展)          【考试扩展点】
//   4'b1100  LUI     result = src2 (直通)         LUI
//   4'b1101  AUIPC   result = src1 + src2 (PC+imm) AUIPC
//   4'b1110  LINK    result = src1 (链接地址)      JAL / JALR
//   4'b1111  ─       (空闲 — 可用于扩展)          【考试扩展点】
//
// 【什么时候改 / When to modify】
//   新指令的运算不能用现有 14 种 op 表达 → 加新 case。
//   可用的空闲编码: 4'b1010, 4'b1011, 4'b1111
//   示例 (XADD: src1 + src2 + 1):
//     4'b1010: begin
//         result = src1 + src2 + 32'd1;
//         result_valid = 1'b1;
//     end
//   对应在 controller 里设 alu_op = 4'b1010。
//
//   ⚠ 新增 case 必须同时:
//     1. 在 controller 对应指令分支设 alu_op = 新编码
//     2. 确保 result_valid = 1'b1
//     3. default 分支保持 result_valid = 0
// ============================================================================
// Implements RV32I ALU operations
// ★ 可用扩展编码: 4'b1010, 4'b1011, 4'b1111

module alu(
    input         clk,
    input         rst_n,
    input  [3:0]  op_sel,
    input  [31:0] src1,
    input  [31:0] src2,
    output reg[31:0] result,
    output reg    result_valid
);

    // Combinational logic for ALU operations
    always @(*) begin
        case (op_sel)
            // ── 逻辑运算 ──
            4'b0000: begin
                // AND: 按位与
                result = src1 & src2;
                result_valid = 1'b1;
            end

            4'b0001: begin
                // OR: 按位或
                result = src1 | src2;
                result_valid = 1'b1;
            end

            4'b0010: begin
                // XOR: 按位异或
                result = src1 ^ src2;
                result_valid = 1'b1;
            end

            // ── 算术运算 ──
            4'b0011: begin
                // ADD: 加法 (也用于 load/store 地址计算、分支比较)
                result = src1 + src2;
                result_valid = 1'b1;
            end

            4'b0100: begin
                // SUB: 减法
                result = src1 - src2;
                result_valid = 1'b1;
            end

            // ── 移位运算 ──
            4'b0101: begin
                // SLL: 逻辑左移 (移位量 = src2[4:0], 最大 31)
                result = src1 << src2[4:0];
                result_valid = 1'b1;
            end

            4'b0110: begin
                // SRL: 逻辑右移 (高位填 0)
                result = src1 >> src2[4:0];
                result_valid = 1'b1;
            end

            4'b0111: begin
                // SRA: 算术右移 (高位填符号位)
                result = $signed(src1) >>> src2[4:0];
                result_valid = 1'b1;
            end

            // ── 比较运算 ──
            4'b1000: begin
                // SLT: 有符号比较, src1 < src2 → 1, else → 0
                result = ($signed(src1) < $signed(src2)) ? 32'b1 : 32'b0;
                result_valid = 1'b1;
            end

            4'b1001: begin
                // SLTU: 无符号比较, src1 < src2 → 1, else → 0
                result = (src1 < src2) ? 32'b1 : 32'b0;
                result_valid = 1'b1;
            end

            // 【考试扩展点】4'b1010 — 空闲编码, 可用于新指令运算

            // 【考试扩展点】4'b1011 — 空闲编码, 可用于新指令运算

            // ── 特殊运算 ──
            4'b1100: begin
                // LUI: src2 已包含 upper immediate (imm << 12), 直通即可
                result = src2;
                result_valid = 1'b1;
            end

            4'b1101: begin
                // AUIPC: src1=PC, src2=upper_imm<<12 → PC + upper_imm
                // 注意: src1 在 single_cycle_core 里已通过 mux 选为 pc_if
                result = src1 + src2;
                result_valid = 1'b1;
            end

            4'b1110: begin
                // JAL/JALR: src1 是链接地址 (PC+4 或 jalr 目标)
                // 在 single_cycle_core 里 link_pc 由 branch_jump_unit 产生
                result = src1;
                result_valid = 1'b1;
            end

            // 【考试扩展点】4'b1111 — 空闲编码, 可用于新指令运算

            default: begin
                // 无效 opcode → result=0, result_valid=0
                result = 32'h0000_0000;
                result_valid = 1'b0;
            end
        endcase
    end

endmodule

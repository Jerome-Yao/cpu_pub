`timescale 1ns / 1ps
// ============================================================================
// Immediate Generator - 立即数生成（纯组合逻辑）
// ============================================================================
//
// 【模块作用】
//   按 imm_sel 从 32-bit 指令里抠出立即数，符号扩展成 32 bit。
//   送给 ALU 的 src2（当 src2_is_imm=1 时）和 branch_jump_unit 的偏移。
//
// 【输入】
//   instr    — 整条 32-bit 指令
//   imm_sel  — 由 decode_unit.v 给，告诉这里用哪种格式
//
// 【输出】
//   imm_out  — 32-bit 符号扩展后的立即数
//
// 【RV32I 5 种立即数格式】
//   I-type: 12-bit 在 [31:20]，最简单的格式
//   S-type: 12-bit 拼接 [31:25]|[11:7]
//   B-type: 13-bit 拼接（bit 0 强制 0），用于条件分支
//   U-type: 20-bit 在 [31:12]，左移 12 位 → 32-bit
//   J-type: 21-bit 拼接（bit 0 强制 0），用于 jal
//
// 【现场考试如果老师立即数布局非标准】
//   1. 这里加一个新 imm_sel case，例如 3'b101
//   2. decode_unit.v 同步发新的 imm_sel 值
//   3. 立即数布局完全自由，你想从哪几位抠都行，最后符号扩展到 32 位
// ============================================================================
//
// Encoding must match decode_unit imm_sel:
//   3'b000: I-type  (addi, jalr, lw)
//   3'b001: S-type  (sb, sh, sw)
//   3'b010: B-type  (beq, bne, blt, bge)
//   3'b011: U-type  (lui, auipc)
//   3'b100: J-type  (jal)
//   3'b101+: invalid -> 32'h00000000

module imm_gen(
    input  [31:0] instr,
    input  [ 2:0] imm_sel,
    output reg [31:0] imm_out
);

    reg [31:0] j_imm;

    always @(*) begin
        j_imm = 32'b0;
        case (imm_sel)
            // I-type: 12-bit imm 在 [31:20]，符号扩展高 20 位
            // 用法：addi/andi/lw/jalr 等
            3'b000: imm_out = {{20{instr[31]}}, instr[31:20]};

            // S-type: 12-bit imm 拼接 = [31:25] || [11:7]，符号扩展
            // 用法：sw/sh/sb（imm 被拆开是因为 rs2 占了 [24:20]）
            3'b001: imm_out = {{20{instr[31]}}, instr[31:25], instr[11:7]};

            // B-type: 13-bit imm（bit 0 强制 0），位被打散在多处
            // imm[12]=bit31, imm[10:5]=bits[30:25], imm[4:1]=bits[11:8], imm[11]=bit7
            // 用法：beq/bne/blt/bge
            3'b010: imm_out = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0};

            // U-type: 20-bit imm 在 [31:12]，左移 12 位 → 高 20 位
            // 用法：lui (rd = imm << 12)、auipc (rd = PC + imm << 12)
            3'b011: imm_out = {instr[31:12], 12'b0};

            // J-type: 21-bit imm（bit 0 强制 0），位也被打散
            // imm[20]=bit31, imm[19:12]=bits[19:12], imm[11]=bit20, imm[10:1]=bits[30:21]
            // 用法：jal（无条件跳转 + 链接 PC+4 到 rd）
            // 位拼接零散是因为 ISA 设计让 imm bit 排列方便硬件并行解码
            3'b100: begin
                // Non-contiguous positions require OR of masked explicit shifts
                j_imm[20]    = instr[31];           // bit[20] = instr[31]
                j_imm[10:1]  = instr[30:21];       // bits[10:1] = instr[30:21]
                j_imm[11]    = instr[20];           // bit[11] = instr[20]
                j_imm[19:12] = instr[19:12];       // bits[19:12] = instr[19:12]
                j_imm[31:21] = {11{j_imm[20]}};    // sign-extend bit[20]
                imm_out = j_imm;
            end

            // Invalid: default to zero
            default: imm_out = 32'h00000000;
        endcase
    end

endmodule

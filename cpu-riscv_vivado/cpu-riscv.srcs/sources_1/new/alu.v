`timescale 1ns / 1ps
// ============================================================================
// ALU - 算术逻辑单元（纯组合逻辑）
// ============================================================================
//
// 【模块作用】
//   根据 op_sel 用 src1 和 src2 算出 result。
//   是 datapath 的核心运算单元，所有寄存器 - 寄存器算术 / 寄存器 - 立即数算术都走这里。
//
// 【输入】
//   op_sel — 4-bit 运算选择码（来自 controller.v 的 alu_op）
//   src1   — 第一个操作数（来自 regfile.rd_data1，AUIPC 时来自 PC）
//   src2   — 第二个操作数（来自 regfile.rd_data2 或 imm_gen.imm_out）
//
// 【输出】
//   result — 32-bit 运算结果（送到 wb_mux）
//
// 【现场考试加新运算时这样做】
//   1. 在下面 case 里加新 op_sel 编号（用空闲值，如 4'b1010、1011、1111）
//   2. 写组合逻辑算 result，记得 result_valid = 1'b1
//   3. 在 controller.v 里让对应新指令的 alu_op = 你新加的编号
//
// 【已有 op_sel 编号】
// ============================================================================
// ALU - Arithmetic Logic Unit
// Implements RV32I ALU operations
// Operation codes:
//   4'b0000: and
//   4'b0001: or
//   4'b0010: xor
//   4'b0011: add
//   4'b0100: sub
//   4'b0101: sll
//   4'b0110: srl
//   4'b0111: sra
//   4'b1000: slt (signed)
//   4'b1001: sltu (unsigned)
//   4'b1100: lui (upper immediate)
//   4'b1101: auipc (pc + upper immediate)
//   4'b1110: jal/jalr (link address)

module alu(
    input         clk,
    input         rst_n,
    input  [3:0]  op_sel,
    input  [31:0] src1,
    input  [31:0] src2,
    output reg[31:0] result,
    output reg    result_valid
);

    // 所有运算都是组合逻辑（一拍内出结果）
    // result_valid 几乎永远是 1，留出来以备扩展多周期运算
    always @(*) begin
        case (op_sel)
            // ─ 位运算（AND/OR/XOR）─ Verilog 内建操作符
            4'b0000: begin
                result = src1 & src2;
                result_valid = 1'b1;
            end

            4'b0001: begin
                result = src1 | src2;
                result_valid = 1'b1;
            end

            4'b0010: begin
                result = src1 ^ src2;
                result_valid = 1'b1;
            end

            // ─ 加减法（ADD/SUB）─ 也用于 lw/sw/branch 算地址 / 比较
            4'b0011: begin
                result = src1 + src2;
                result_valid = 1'b1;
            end

            4'b0100: begin
                result = src1 - src2;
                result_valid = 1'b1;
            end

            // ─ 移位（SLL/SRL/SRA）─ 移位量取 src2 低 5 位（最多移 31 位）
            // SLL: 左移补 0
            4'b0101: begin
                result = src1 << src2[4:0];
                result_valid = 1'b1;
            end

            // SRL: 逻辑右移，高位补 0
            4'b0110: begin
                result = src1 >> src2[4:0];
                result_valid = 1'b1;
            end

            // SRA: 算术右移，高位补符号位（>>> 配 $signed 自动符号扩展）
            4'b0111: begin
                result = $signed(src1) >>> src2[4:0];
                result_valid = 1'b1;
            end

            // ─ 比较（SLT/SLTU）─ 小于则结果 = 1，否则 0
            // SLT 用有符号比较，SLTU 用无符号比较
            4'b1000: begin
                result = ($signed(src1) < $signed(src2)) ? 32'b1 : 32'b0;
                result_valid = 1'b1;
            end

            4'b1001: begin
                result = (src1 < src2) ? 32'b1 : 32'b0;
                result_valid = 1'b1;
            end

            // ─ LUI: 直接 pass 立即数（src2 已经 << 12 过了，src1 被忽略）
            4'b1100: begin
                result = src2;
                result_valid = 1'b1;
            end

            // ─ AUIPC: PC + (imm << 12)
            // 重要：src1 在 single_cycle_core.v 里被 mux 成 pc_if（不是 rs1）
            4'b1101: begin
                result = src1 + src2;
                result_valid = 1'b1;
            end

            // ─ JAL/JALR 链接地址：result = PC+4
            // single_cycle_core.v 把 link_pc（来自 branch_jump_unit）接到这条路径
            4'b1110: begin
                result = src1;  // src1 是 link_pc = PC+4
                result_valid = 1'b1;
            end

            // ─ 未定义的 op_sel → 输出 0
            // 现场加新运算的话，用 4'b1010 / 1011 / 1111 这些空闲码
            default: begin
                result = 32'h0000_0000;
                result_valid = 1'b0;
            end
        endcase
    end

endmodule
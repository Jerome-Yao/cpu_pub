`timescale 1ns / 1ps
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

    // Combinational logic for ALU operations
    always @(*) begin
        case (op_sel)
            4'b0000: begin
                // AND operation
                result = src1 & src2;
                result_valid = 1'b1;
            end

            4'b0001: begin
                // OR operation
                result = src1 | src2;
                result_valid = 1'b1;
            end

            4'b0010: begin
                // XOR operation
                result = src1 ^ src2;
                result_valid = 1'b1;
            end

            4'b0011: begin
                // ADD operation
                result = src1 + src2;
                result_valid = 1'b1;
            end

            4'b0100: begin
                // SUB operation
                result = src1 - src2;
                result_valid = 1'b1;
            end

            4'b0101: begin
                // Shift left logical (shift amount from src2[4:0])
                result = src1 << src2[4:0];
                result_valid = 1'b1;
            end

            4'b0110: begin
                // Shift right logical (zero-extended)
                result = src1 >> src2[4:0];
                result_valid = 1'b1;
            end

            4'b0111: begin
                // Shift right arithmetic (sign-extended)
                result = $signed(src1) >>> src2[4:0];
                result_valid = 1'b1;
            end

            4'b1000: begin
                // SLT: set less than (signed)
                result = ($signed(src1) < $signed(src2)) ? 32'b1 : 32'b0;
                result_valid = 1'b1;
            end

            4'b1001: begin
                // SLTU: set less than unsigned
                result = (src1 < src2) ? 32'b1 : 32'b0;
                result_valid = 1'b1;
            end

            4'b1100: begin
                // LUI: upper immediate (src2 contains upper 20 bits already in position)
                result = src2;
                result_valid = 1'b1;
            end

            4'b1101: begin
                // AUIPC: PC + upper immediate (src1=PC, src2=upper_imm << 12)
                result = src1 + src2;
                result_valid = 1'b1;
            end

            4'b1110: begin
                // JAL/JALR: link address (PC+4 or target)
                result = src1;  // src1 is already PC+4 for jal, or target for jalr
                result_valid = 1'b1;
            end

            default: begin
                // Invalid opcode - default to 0
                result = 32'h0000_0000;
                result_valid = 1'b0;
            end
        endcase
    end

endmodule
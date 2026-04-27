// ALU - Arithmetic Logic Unit
// Implements: and (R2-1), sll (R2-2), sra (R2-3)
// Operation codes:
//   4'b0000: and
//   4'b0001: sll
//   4'b0010: sra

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
                // Shift left logical (shift amount from src2[4:0])
                result = src1 << src2[4:0];
                result_valid = 1'b1;
            end

            4'b0010: begin
                // Shift right arithmetic (sign-extended)
                result = $signed(src1) >>> src2[4:0];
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
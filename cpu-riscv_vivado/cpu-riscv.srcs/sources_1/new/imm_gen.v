`timescale 1ns / 1ps
// Immediate Generator (IMM-001)
// Generates sign-extended immediates for RISC-V instruction formats
// Pure combinational logic - no internal state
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
            // I-type: sign-extend instr[31:20]
            3'b000: imm_out = {{20{instr[31]}}, instr[31:20]};

            // S-type: sign-extend {instr[31:25], instr[11:7]}
            3'b001: imm_out = {{20{instr[31]}}, instr[31:25], instr[11:7]};

            // B-type: sign-extend {instr[31], instr[7], instr[30:25], instr[11:8], 1'b0}
            3'b010: imm_out = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0};

            // U-type: {instr[31:12], 12'b0}  (left-shifted by 12)
            3'b011: imm_out = {instr[31:12], 12'b0};

            // J-type: sign-extend {instr[31], instr[19:12], instr[30:21], instr[20], 1'b0}
            // imm[20]=instr[31], imm[19:12]=instr[19:12], imm[10:1]=instr[30:21], imm[11]=instr[20], imm[0]=0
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

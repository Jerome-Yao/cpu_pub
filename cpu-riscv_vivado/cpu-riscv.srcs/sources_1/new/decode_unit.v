`timescale 1ns / 1ps
// Decode Unit - Instruction Field Extraction
// Implements DEC-001: opcode, register indices, funct fields, immediate type select
// Pure combinational logic, single-cycle output
// Feeds controller and imm_gen modules
//
// Imm select encoding:
//   3'b000: I-type (addi, jalr, lw, etc.)
//   3'b001: S-type (sb, sh, sw)
//   3'b010: B-type (beq, bne, blt, bge)
//   3'b011: U-type (lui, auipc)
//   3'b100: J-type (jal)

module decode_unit(
    input  [31:0] instr,
    input         instr_valid,
    output reg    dec_valid,
    output reg [6:0] opcode,
    output reg [4:0] rd_idx,
    output reg [4:0] rs1_idx,
    output reg [4:0] rs2_idx,
    output reg [2:0] funct3,
    output reg [6:0] funct7,
    output reg [2:0] imm_sel
);

    always @(*) begin
        if (!instr_valid) begin
            dec_valid = 1'b0;
            opcode   = 7'b0;
            rd_idx   = 5'b0;
            rs1_idx  = 5'b0;
            rs2_idx  = 5'b0;
            funct3   = 3'b0;
            funct7   = 7'b0;
            imm_sel  = 3'b000;
        end
        else begin
            case (instr[6:0])
                // R-type and accelerator custom-0 using R-type register fields
                7'b0110011, 7'b0001011: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b000;
                end

                // I-type: arithmetic, load, jalr, fence, system
                7'b0010011, 7'b0000011, 7'b1100111, 7'b0001111, 7'b1110011: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b000;
                end

                // S-type
                7'b0100011: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b001;
                end

                // B-type
                7'b1100011: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b010;
                end

                // U-type: lui, auipc
                7'b0110111, 7'b0010111: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b011;
                end

                // J-type: jal
                7'b1101111: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b100;
                end

                default: begin
                    // Unknown opcode
                    dec_valid = 1'b0;
                    opcode   = 7'b0;
                    rd_idx   = 5'b0;
                    rs1_idx  = 5'b0;
                    rs2_idx  = 5'b0;
                    funct3   = 3'b0;
                    funct7   = 7'b0;
                    imm_sel  = 3'b000;
                end
            endcase
        end
    end

endmodule

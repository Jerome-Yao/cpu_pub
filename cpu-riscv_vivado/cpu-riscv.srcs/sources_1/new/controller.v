// Controller - Instruction Decode to Control Signal Mapping
// Implements CTRL-001: decode known instructions into control outputs
// Pure combinational logic, no latch inference (full case coverage)
//
// Decode table:
//   and:     alu_op=4'b0000  reg_write_en=1  src2_is_imm=1
//   sll:     alu_op=4'b0001  reg_write_en=1  src2_is_imm=1
//   sra:     alu_op=4'b0010  reg_write_en=1  src2_is_imm=1
//   lui:     alu_op=4'b0000  reg_write_en=1  src2_is_imm=1
//   add:     alu_op=4'b0000  reg_write_en=1  src2_is_imm=1
//   jal:     alu_op=4'b0000  reg_write_en=1  src2_is_imm=0
//   jalr:    alu_op=4'b0000  reg_write_en=1  src2_is_imm=0
//   auipc:   alu_op=4'b0000  reg_write_en=1  src2_is_imm=1
//   invalid: ctrl_valid=0

module controller(
    input  [31:0] instr,
    output reg [3:0] alu_op,
    output reg       reg_write_en,
    output reg       src2_is_imm,
    output reg       ctrl_valid
);

    always @(*) begin
        case (instr[6:0])
            // R-type
            7'b0110011: begin
                case (instr[14:12])  // funct3
                    3'b000: begin  // add
                        if (instr[31:25] == 7'b0000000) begin
                            alu_op = 4'b0000;
                            reg_write_en = 1'b1;
                            src2_is_imm = 1'b1;
                            ctrl_valid = 1'b1;
                        end
                        else begin
                            {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                        end
                    end

                    3'b001: begin  // sll
                        if (instr[31:25] == 7'b0000000) begin
                            alu_op = 4'b0001;
                            reg_write_en = 1'b1;
                            src2_is_imm = 1'b1;
                            ctrl_valid = 1'b1;
                        end
                        else begin
                            {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                        end
                    end

                    3'b101: begin  // sra
                        if (instr[31:25] == 7'b0100000) begin
                            alu_op = 4'b0010;
                            reg_write_en = 1'b1;
                            src2_is_imm = 1'b1;
                            ctrl_valid = 1'b1;
                        end
                        else begin
                            {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                        end
                    end

                    3'b111: begin  // and
                        if (instr[31:25] == 7'b0000000) begin
                            alu_op = 4'b0000;
                            reg_write_en = 1'b1;
                            src2_is_imm = 1'b1;
                            ctrl_valid = 1'b1;
                        end
                        else begin
                            {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                        end
                    end

                    default: begin
                        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                    end
                endcase
            end

            // U-type lui
            7'b0110111: begin
                alu_op = 4'b0000;
                reg_write_en = 1'b1;
                src2_is_imm = 1'b1;
                ctrl_valid = 1'b1;
            end

            // U-type auipc
            7'b0010111: begin
                alu_op = 4'b0000;
                reg_write_en = 1'b1;
                src2_is_imm = 1'b1;
                ctrl_valid = 1'b1;
            end

            // J-type jal
            7'b1101111: begin
                alu_op = 4'b0000;
                reg_write_en = 1'b1;
                src2_is_imm = 1'b0;
                ctrl_valid = 1'b1;
            end

            // I-type jalr
            7'b1100111: begin
                if (instr[14:12] == 3'b000) begin
                    alu_op = 4'b0000;
                    reg_write_en = 1'b1;
                    src2_is_imm = 1'b0;
                    ctrl_valid = 1'b1;
                end
                else begin
                    {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                end
            end

            default: begin
                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
            end
        endcase
    end

endmodule

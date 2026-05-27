`timescale 1ns / 1ps
// Controller - Instruction Decode to Control Signal Mapping
// Implements CTRL-001: decode known instructions into control outputs
// Pure combinational logic, no latch inference (full case coverage)
//
// Decode table:
//   add:     alu_op=4'b0011  reg_write_en=1  src2_is_imm=1
//   sub:     alu_op=4'b0100  reg_write_en=1  src2_is_imm=1
//   and:     alu_op=4'b0000  reg_write_en=1  src2_is_imm=1
//   or:      alu_op=4'b0001  reg_write_en=1  src2_is_imm=1
//   xor:     alu_op=4'b0010  reg_write_en=1  src2_is_imm=1
//   sll:     alu_op=4'b0101  reg_write_en=1  src2_is_imm=1
//   srl:     alu_op=4'b0110  reg_write_en=1  src2_is_imm=1
//   sra:     alu_op=4'b0111  reg_write_en=1  src2_is_imm=1
//   slt:     alu_op=4'b1000  reg_write_en=1  src2_is_imm=1
//   sltu:    alu_op=4'b1001  reg_write_en=1  src2_is_imm=1
//   addi:    alu_op=4'b0011  reg_write_en=1  src2_is_imm=1
//   andi:    alu_op=4'b0000  reg_write_en=1  src2_is_imm=1
//   ori:     alu_op=4'b0001  reg_write_en=1  src2_is_imm=1
//   xori:    alu_op=4'b0010  reg_write_en=1  src2_is_imm=1
//   slti:    alu_op=4'b1000  reg_write_en=1  src2_is_imm=1
//   sltiu:   alu_op=4'b1001  reg_write_en=1  src2_is_imm=1
//   slli:    alu_op=4'b0101  reg_write_en=1  src2_is_imm=1
//   srli:    alu_op=4'b0110  reg_write_en=1  src2_is_imm=1
//   srai:    alu_op=4'b0111  reg_write_en=1  src2_is_imm=1
//   lui:     alu_op=4'b1100  reg_write_en=1  src2_is_imm=1
//   auipc:   alu_op=4'b1101  reg_write_en=1  src2_is_imm=1
//   jal:     alu_op=4'b1110  reg_write_en=1  src2_is_imm=0
//   jalr:    alu_op=4'b1110  reg_write_en=1  src2_is_imm=0
//   invalid: ctrl_valid=0

module controller(
    input  [31:0] instr,
    output reg [3:0] alu_op,
    output reg       reg_write_en,
    output reg       src2_is_imm,
    output reg       ctrl_valid,
    output reg       acc_valid,
    output reg [3:0] acc_op,
    output reg       mdu_valid,
    output reg [2:0] mdu_op,
    // SYSTEM / CSR / trap decode (added for ecall + CSR support)
    output reg       csr_valid,    // 1 = CSR instruction (rd write uses csr_old)
    output reg [1:0] csr_op,       // 01=CSRRW, 10=CSRRS, 11=CSRRC, 00=read-only
    output reg       is_ecall,
    output reg       is_mret
);

    always @(*) begin
        acc_valid = 1'b0;
        acc_op = 4'b0000;
        mdu_valid = 1'b0;
        mdu_op = 3'b000;
        csr_valid = 1'b0;
        csr_op    = 2'b00;
        is_ecall  = 1'b0;
        is_mret   = 1'b0;
        case (instr[6:0])
            // R-type
            7'b0110011: begin
                if (instr[31:25] == 7'b0000001) begin
                    alu_op = 4'b0011;
                    reg_write_en = 1'b1;
                    src2_is_imm = 1'b0;
                    ctrl_valid = 1'b1;
                    mdu_valid = 1'b1;
                    mdu_op = instr[14:12];
                end else begin
                    case (instr[14:12])  // funct3
                        3'b000: begin  // add/sub
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0011;  // ADD
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else if (instr[31:25] == 7'b0100000) begin
                                alu_op = 4'b0100;  // SUB
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b001: begin  // sll
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0101;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b010: begin  // slt
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b1000;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b011: begin  // sltu
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b1001;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b100: begin  // xor
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0010;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b101: begin  // srl/sra
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0110;  // SRL
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else if (instr[31:25] == 7'b0100000) begin
                                alu_op = 4'b0111;  // SRA
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b110: begin  // or
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0001;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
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
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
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
            end

            // I-type (ADDI, ANDI, ORI, XORI, SLTI, SLTIU, SLLI, SRLI, SRAI)
            7'b0010011: begin
                case (instr[14:12])  // funct3
                    3'b000: begin  // addi
                        alu_op = 4'b0011;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b001: begin  // slli
                        if (instr[31:25] == 7'b0000000) begin
                            alu_op = 4'b0101;
                            reg_write_en = 1'b1;
                            src2_is_imm = 1'b1;
                            ctrl_valid = 1'b1;
                        end
                        else begin
                            {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                        end
                    end

                    3'b010: begin  // slti
                        alu_op = 4'b1000;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b011: begin  // sltiu
                        alu_op = 4'b1001;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b100: begin  // xori
                        alu_op = 4'b0010;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b101: begin  // srli/srai
                        if (instr[31:25] == 7'b0000000) begin
                            alu_op = 4'b0110;  // srli
                            reg_write_en = 1'b1;
                            src2_is_imm = 1'b1;
                            ctrl_valid = 1'b1;
                        end
                        else if (instr[31:25] == 7'b0100000) begin
                            alu_op = 4'b0111;  // srai
                            reg_write_en = 1'b1;
                            src2_is_imm = 1'b1;
                            ctrl_valid = 1'b1;
                        end
                        else begin
                            {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                        end
                    end

                    3'b110: begin  // ori
                        alu_op = 4'b0001;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b111: begin  // andi
                        alu_op = 4'b0000;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    default: begin
                        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                    end
                endcase
            end

            // I-type load (LW, LB, LH, LBU, LHU)
            7'b0000011: begin
                case (instr[14:12])
                    3'b000: begin  // lb
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    3'b001: begin  // lh
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    3'b010: begin  // lw
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    3'b100: begin  // lbu
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    3'b101: begin  // lhu
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    default: begin
                        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                    end
                endcase
            end

            // S-type store (SW, SB, SH)
            7'b0100011: begin
                case (instr[14:12])
                    3'b010: begin  // sw
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b0;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    default: begin
                        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                    end
                endcase
            end

            // B-type branch (BEQ, BNE, BLT, BGE)
            7'b1100011: begin
                case (instr[14:12])
                    3'b000: begin  // beq
                        alu_op = 4'b0011;  // comparator
                        reg_write_en = 1'b0;
                        src2_is_imm = 1'b0;
                        ctrl_valid = 1'b1;
                    end
                    3'b001: begin  // bne
                        alu_op = 4'b0011;
                        reg_write_en = 1'b0;
                        src2_is_imm = 1'b0;
                        ctrl_valid = 1'b1;
                    end
                    3'b100: begin  // blt
                        alu_op = 4'b0011;
                        reg_write_en = 1'b0;
                        src2_is_imm = 1'b0;
                        ctrl_valid = 1'b1;
                    end
                    3'b101: begin  // bge
                        alu_op = 4'b0011;
                        reg_write_en = 1'b0;
                        src2_is_imm = 1'b0;
                        ctrl_valid = 1'b1;
                    end
                    default: begin
                        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                    end
                endcase
            end

            // U-type lui
            7'b0110111: begin
                alu_op = 4'b1100;  // LUI: pass upper imm directly
                reg_write_en = 1'b1;
                src2_is_imm = 1'b1;
                ctrl_valid = 1'b1;
            end

            // U-type auipc
            7'b0010111: begin
                alu_op = 4'b1101;  // AUIPC: pc + upper_imm
                reg_write_en = 1'b1;
                src2_is_imm = 1'b1;
                ctrl_valid = 1'b1;
            end

            // J-type jal
            7'b1101111: begin
                alu_op = 4'b1110;
                reg_write_en = 1'b1;
                src2_is_imm = 1'b0;
                ctrl_valid = 1'b1;
            end

            // I-type jalr
            7'b1100111: begin
                if (instr[14:12] == 3'b000) begin
                    alu_op = 4'b1110;
                    reg_write_en = 1'b1;
                    src2_is_imm = 1'b0;
                    ctrl_valid = 1'b1;
                end
                else begin
                    {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                end
            end

            // Accelerator custom-0 instruction space
            7'b0001011: begin
                alu_op = 4'b0000;
                reg_write_en = 1'b1;
                src2_is_imm = 1'b0;
                ctrl_valid = 1'b1;
                acc_valid = 1'b1;
                acc_op = instr[31:28];
            end

            // SYSTEM: ecall / mret / CSRRW / CSRRS / CSRRC
            // (Immediate-form CSR ops not implemented; minimum ecall subset only.)
            7'b1110011: begin
                case (instr[14:12])
                    3'b000: begin  // PRIV: ecall / mret
                        // Differentiate by imm12 (instr[31:20])
                        // 0x000 = ECALL, 0x302 = MRET
                        alu_op       = 4'b0000;
                        reg_write_en = 1'b0;
                        src2_is_imm  = 1'b0;
                        ctrl_valid   = 1'b1;
                        if (instr[31:20] == 12'h000)
                            is_ecall = 1'b1;
                        else if (instr[31:20] == 12'h302)
                            is_mret = 1'b1;
                    end
                    3'b001: begin  // CSRRW
                        alu_op       = 4'b0000;
                        reg_write_en = 1'b1;       // rd <= csr_old
                        src2_is_imm  = 1'b0;
                        ctrl_valid   = 1'b1;
                        csr_valid    = 1'b1;
                        csr_op       = 2'b01;
                    end
                    3'b010: begin  // CSRRS
                        alu_op       = 4'b0000;
                        reg_write_en = 1'b1;
                        src2_is_imm  = 1'b0;
                        ctrl_valid   = 1'b1;
                        csr_valid    = 1'b1;
                        csr_op       = 2'b10;
                    end
                    3'b011: begin  // CSRRC
                        alu_op       = 4'b0000;
                        reg_write_en = 1'b1;
                        src2_is_imm  = 1'b0;
                        ctrl_valid   = 1'b1;
                        csr_valid    = 1'b1;
                        csr_op       = 2'b11;
                    end
                    default: begin
                        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                    end
                endcase
            end

            default: begin
                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
            end
        endcase
    end

endmodule

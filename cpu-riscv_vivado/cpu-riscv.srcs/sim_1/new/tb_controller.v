`timescale 1ns / 1ps

module tb_controller;
    reg [31:0] instr;
    wire [3:0] alu_op;
    wire reg_write_en;
    wire src2_is_imm;
    wire ctrl_valid;
    wire acc_valid;
    wire [3:0] acc_op;
    integer errors;

    controller dut (
        .instr(instr),
        .alu_op(alu_op),
        .reg_write_en(reg_write_en),
        .src2_is_imm(src2_is_imm),
        .ctrl_valid(ctrl_valid),
        .acc_valid(acc_valid),
        .acc_op(acc_op)
    );

    function [31:0] rtype;
        input [6:0] funct7;
        input [2:0] funct3;
        begin
            rtype = {funct7, 5'd2, 5'd1, funct3, 5'd3, 7'b0110011};
        end
    endfunction

    function [31:0] itype;
        input [11:0] imm;
        input [2:0] funct3;
        input [6:0] opcode;
        begin
            itype = {imm, 5'd1, funct3, 5'd3, opcode};
        end
    endfunction

    function [31:0] utype;
        input [19:0] imm20;
        input [6:0] opcode;
        begin
            utype = {imm20, 5'd3, opcode};
        end
    endfunction

    task check_ctrl;
        input [1023:0] name;
        input [31:0] test_instr;
        input [3:0] exp_alu;
        input exp_wr;
        input exp_imm;
        input exp_valid;
        begin
            instr = test_instr;
            #1;
            if (alu_op !== exp_alu || reg_write_en !== exp_wr ||
                src2_is_imm !== exp_imm || ctrl_valid !== exp_valid) begin
                $display("FAIL %0s: alu=%b wr=%b imm=%b valid=%b",
                         name, alu_op, reg_write_en, src2_is_imm, ctrl_valid);
                errors = errors + 1;
            end else begin
                $display("PASS %0s", name);
            end
        end
    endtask

    initial begin
        errors = 0;

        check_ctrl("case0_and_decode", rtype(7'b0000000, 3'b111), 4'b0000, 1'b1, 1'b0, 1'b1);
        check_ctrl("case1_sll_decode", rtype(7'b0000000, 3'b001), 4'b0101, 1'b1, 1'b0, 1'b1);
        check_ctrl("case2_sra_decode", rtype(7'b0100000, 3'b101), 4'b0111, 1'b1, 1'b0, 1'b1);
        check_ctrl("case3_lui_decode", utype(20'h12345, 7'b0110111), 4'b1100, 1'b1, 1'b1, 1'b1);
        check_ctrl("case4_auipc_decode", utype(20'h00010, 7'b0010111), 4'b1101, 1'b1, 1'b1, 1'b1);
        check_ctrl("case4_jal_decode", {20'h00004, 5'd1, 7'b1101111}, 4'b1110, 1'b1, 1'b0, 1'b1);
        check_ctrl("case5_jalr_decode", itype(12'h010, 3'b000, 7'b1100111), 4'b1110, 1'b1, 1'b0, 1'b1);
        check_ctrl("lw_decode", itype(12'h004, 3'b010, 7'b0000011), 4'b0011, 1'b1, 1'b1, 1'b1);
        check_ctrl("sw_decode", {7'h00, 5'd2, 5'd1, 3'b010, 5'h04, 7'b0100011}, 4'b0011, 1'b0, 1'b1, 1'b1);
        check_ctrl("beq_decode", {7'h00, 5'd2, 5'd1, 3'b000, 5'h04, 7'b1100011}, 4'b0011, 1'b0, 1'b0, 1'b1);

        instr = {4'b0010, 21'b0, 7'b0001011};
        #1;
        if (acc_valid !== 1'b1 || acc_op !== 4'b0010) begin
            $display("FAIL accelerator_decode");
            errors = errors + 1;
        end else $display("PASS accelerator_decode");

        if (errors == 0) $display("tb_controller PASS");
        else $display("tb_controller FAIL errors=%0d", errors);
        $finish;
    end
endmodule

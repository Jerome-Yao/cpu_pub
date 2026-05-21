`timescale 1ns / 1ps

module tb_imm_gen;
    reg [31:0] instr;
    reg [2:0] imm_sel;
    wire [31:0] imm_out;
    integer errors;

    imm_gen dut (
        .instr(instr),
        .imm_sel(imm_sel),
        .imm_out(imm_out)
    );

    task check32;
        input [1023:0] name;
        input [31:0] exp;
        begin
            #1;
            if (imm_out !== exp) begin
                $display("FAIL %0s: got=0x%08h expected=0x%08h", name, imm_out, exp);
                errors = errors + 1;
            end else $display("PASS %0s", name);
        end
    endtask

    initial begin
        errors = 0;

        instr = {12'hffc, 5'd1, 3'b000, 5'd2, 7'b0010011};
        imm_sel = 3'b000;
        check32("i_type_negative_imm", 32'hffff_fffc);

        instr = {7'h00, 5'd2, 5'd1, 3'b010, 5'h08, 7'b0100011};
        imm_sel = 3'b001;
        check32("s_type_imm", 32'h0000_0008);

        instr = {1'b0, 6'b000000, 5'd2, 5'd1, 3'b000, 4'b1000, 1'b0, 7'b1100011};
        imm_sel = 3'b010;
        check32("b_type_imm_16", 32'h0000_0010);

        instr = {20'h12345, 5'd3, 7'b0110111};
        imm_sel = 3'b011;
        check32("case3_u_type_lui_imm", 32'h1234_5000);

        instr = {1'b0, 10'b0000001000, 1'b0, 8'h00, 5'd1, 7'b1101111};
        imm_sel = 3'b100;
        check32("case4_j_type_jal_imm", 32'h0000_0010);

        if (errors == 0) $display("tb_imm_gen PASS");
        else $display("tb_imm_gen FAIL errors=%0d", errors);
        $finish;
    end
endmodule

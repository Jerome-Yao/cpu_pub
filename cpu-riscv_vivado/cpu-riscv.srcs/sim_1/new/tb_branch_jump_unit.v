`timescale 1ns / 1ps

module tb_branch_jump_unit;
    reg [31:0] pc_curr;
    reg [31:0] rs1_val;
    reg [31:0] imm_i;
    reg [31:0] imm_b;
    reg [31:0] imm_j;
    reg is_branch;
    reg is_jal;
    reg is_jalr;
    reg branch_taken;
    wire [31:0] redirect_pc;
    wire redirect_valid;
    wire [31:0] link_pc;
    integer errors;

    branch_jump_unit dut (
        .pc_curr(pc_curr),
        .rs1_val(rs1_val),
        .imm_i(imm_i),
        .imm_b(imm_b),
        .imm_j(imm_j),
        .is_branch(is_branch),
        .is_jal(is_jal),
        .is_jalr(is_jalr),
        .branch_taken(branch_taken),
        .redirect_pc(redirect_pc),
        .redirect_valid(redirect_valid),
        .link_pc(link_pc)
    );

    task check32;
        input [1023:0] name;
        input [31:0] got;
        input [31:0] exp;
        begin
            if (got !== exp) begin
                $display("FAIL %0s: got=0x%08h expected=0x%08h", name, got, exp);
                errors = errors + 1;
            end else $display("PASS %0s", name);
        end
    endtask

    task check1;
        input [1023:0] name;
        input got;
        input exp;
        begin
            if (got !== exp) begin
                $display("FAIL %0s: got=%0b expected=%0b", name, got, exp);
                errors = errors + 1;
            end else $display("PASS %0s", name);
        end
    endtask

    initial begin
        errors = 0;
        pc_curr = 32'h0000_0100;
        rs1_val = 32'h0000_0201;
        imm_i = 32'h0000_0010;
        imm_b = 32'h0000_0020;
        imm_j = 32'h0000_0040;
        is_branch = 1'b0;
        is_jal = 1'b0;
        is_jalr = 1'b0;
        branch_taken = 1'b0;

        // case 4: JAL redirect and AUIPC-style PC relative address scenario.
        is_jal = 1'b1;
        #1;
        check1("case4_jal_redirect_valid", redirect_valid, 1'b1);
        check32("case4_jal_target", redirect_pc, 32'h0000_0140);
        check32("case4_jal_link", link_pc, 32'h0000_0104);

        is_jal = 1'b0;
        is_branch = 1'b1;
        branch_taken = 1'b1;
        #1;
        check32("branch_taken_target", redirect_pc, 32'h0000_0120);

        // case 5: JALR masks bit 0 and also provides link PC.
        is_branch = 1'b0;
        branch_taken = 1'b0;
        is_jalr = 1'b1;
        #1;
        check1("case5_jalr_redirect_valid", redirect_valid, 1'b1);
        check32("case5_jalr_target_masked", redirect_pc, 32'h0000_0210);
        check32("case5_jalr_link", link_pc, 32'h0000_0104);

        if (errors == 0) $display("tb_branch_jump_unit PASS");
        else $display("tb_branch_jump_unit FAIL errors=%0d", errors);
        $finish;
    end
endmodule

`timescale 1ns / 1ps

module tb_hazard_forwarding;
    reg id_valid;
    reg [4:0] id_rs1;
    reg [4:0] id_rs2;
    reg id_uses_rs1_ex;
    reg id_uses_rs2_ex;
    reg ex_valid;
    reg [4:0] ex_rd;
    reg ex_is_load;
    reg redirect_valid;
    wire stall_if;
    wire stall_id;
    wire bubble_ex;

    reg [4:0] idex_rs1;
    reg [4:0] idex_rs2;
    reg exmem_regwrite;
    reg [4:0] exmem_rd;
    reg memwb_regwrite;
    reg [4:0] memwb_rd;
    wire [1:0] fwd_a_sel;
    wire [1:0] fwd_b_sel;
    integer errors;

    hazard_detect_unit u_hdu (
        .id_valid(id_valid),
        .id_rs1(id_rs1),
        .id_rs2(id_rs2),
        .id_uses_rs1_ex(id_uses_rs1_ex),
        .id_uses_rs2_ex(id_uses_rs2_ex),
        .ex_valid(ex_valid),
        .ex_rd(ex_rd),
        .ex_is_load(ex_is_load),
        .redirect_valid(redirect_valid),
        .stall_if(stall_if),
        .stall_id(stall_id),
        .bubble_ex(bubble_ex)
    );

    forwarding_unit u_fwd (
        .idex_rs1(idex_rs1),
        .idex_rs2(idex_rs2),
        .exmem_regwrite(exmem_regwrite),
        .exmem_rd(exmem_rd),
        .memwb_regwrite(memwb_regwrite),
        .memwb_rd(memwb_rd),
        .fwd_a_sel(fwd_a_sel),
        .fwd_b_sel(fwd_b_sel)
    );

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

    task check2;
        input [1023:0] name;
        input [1:0] got;
        input [1:0] exp;
        begin
            if (got !== exp) begin
                $display("FAIL %0s: got=%0b expected=%0b", name, got, exp);
                errors = errors + 1;
            end else $display("PASS %0s", name);
        end
    endtask

    initial begin
        errors = 0;

        id_valid = 1'b1;
        id_rs1 = 5'd3;
        id_rs2 = 5'd4;
        id_uses_rs1_ex = 1'b1;
        id_uses_rs2_ex = 1'b1;
        ex_valid = 1'b1;
        ex_rd = 5'd3;
        ex_is_load = 1'b1;
        redirect_valid = 1'b0;
        #1;
        check1("load_use_stall_if", stall_if, 1'b1);
        check1("load_use_stall_id", stall_id, 1'b1);
        check1("load_use_bubble_ex", bubble_ex, 1'b1);

        redirect_valid = 1'b1;
        #1;
        check1("redirect_clears_hazard_stall", stall_if, 1'b0);

        idex_rs1 = 5'd5;
        idex_rs2 = 5'd6;
        exmem_regwrite = 1'b1;
        exmem_rd = 5'd5;
        memwb_regwrite = 1'b1;
        memwb_rd = 5'd6;
        #1;
        check2("forward_a_from_exmem", fwd_a_sel, 2'b10);
        check2("forward_b_from_memwb", fwd_b_sel, 2'b01);

        exmem_rd = 5'd0;
        memwb_rd = 5'd5;
        #1;
        check2("forward_a_from_memwb_when_no_exmem", fwd_a_sel, 2'b01);

        if (errors == 0) $display("tb_hazard_forwarding PASS");
        else $display("tb_hazard_forwarding FAIL errors=%0d", errors);
        $finish;
    end
endmodule

`timescale 1ns / 1ps

module tb_popcount8_unit;
    reg acc_valid;
    reg [3:0] acc_op;
    reg [31:0] acc_src1;
    reg [31:0] acc_src2;
    wire acc_done;
    wire [31:0] acc_result;
    wire acc_err;
    integer errors;

    popcount8_unit dut (
        .acc_valid(acc_valid),
        .acc_op(acc_op),
        .acc_src1(acc_src1),
        .acc_src2(acc_src2),
        .acc_done(acc_done),
        .acc_result(acc_result),
        .acc_err(acc_err)
    );

    task check_pop;
        input [7:0] value;
        input [31:0] exp;
        begin
            acc_valid = 1'b1;
            acc_op = 4'b0010;
            acc_src1 = {24'b0, value};
            acc_src2 = 32'h0;
            #1;
            if (acc_done !== 1'b1 || acc_result !== exp || acc_err !== 1'b0) begin
                $display("FAIL case7_popcount_%02h: got=%0d expected=%0d", value, acc_result, exp);
                errors = errors + 1;
            end else begin
                $display("PASS case7_popcount_%02h", value);
            end
        end
    endtask

    initial begin
        errors = 0;
        acc_valid = 1'b0;
        acc_op = 4'b0000;
        acc_src1 = 32'h0;
        acc_src2 = 32'h0;

        check_pop(8'b1010_1010, 32'd4);
        check_pop(8'b1111_0001, 32'd5);
        check_pop(8'b0000_0000, 32'd0);

        if (errors == 0) $display("tb_popcount8_unit PASS");
        else $display("tb_popcount8_unit FAIL errors=%0d", errors);
        $finish;
    end
endmodule

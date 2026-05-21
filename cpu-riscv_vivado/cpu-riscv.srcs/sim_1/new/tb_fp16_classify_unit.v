`timescale 1ns / 1ps

module tb_fp16_classify_unit;
    reg acc_valid;
    reg [3:0] acc_op;
    reg [31:0] acc_src1;
    reg [31:0] acc_src2;
    wire acc_done;
    wire [31:0] acc_result;
    wire acc_err;
    integer errors;

    fp16_classify_unit dut (
        .acc_valid(acc_valid),
        .acc_op(acc_op),
        .acc_src1(acc_src1),
        .acc_src2(acc_src2),
        .acc_done(acc_done),
        .acc_result(acc_result),
        .acc_err(acc_err)
    );

    task check_class;
        input [15:0] value;
        input [31:0] exp;
        begin
            acc_valid = 1'b1;
            acc_op = 4'b0011;
            acc_src1 = {16'b0, value};
            acc_src2 = 32'h0;
            #1;
            if (acc_done !== 1'b1 || acc_result !== exp || acc_err !== 1'b0) begin
                $display("FAIL case8_fp16_class_%04h: got=%0d expected=%0d", value, acc_result, exp);
                errors = errors + 1;
            end else begin
                $display("PASS case8_fp16_class_%04h", value);
            end
        end
    endtask

    initial begin
        errors = 0;
        acc_valid = 1'b0;
        acc_op = 4'b0000;
        acc_src1 = 32'h0;
        acc_src2 = 32'h0;

        check_class(16'h0000, 32'd0); // +/- zero
        check_class(16'h7c00, 32'd1); // infinity
        check_class(16'h7e00, 32'd2); // NaN
        check_class(16'h3c00, 32'd3); // normalized 1.0
        check_class(16'h0001, 32'd4); // subnormal

        if (errors == 0) $display("tb_fp16_classify_unit PASS");
        else $display("tb_fp16_classify_unit FAIL errors=%0d", errors);
        $finish;
    end
endmodule

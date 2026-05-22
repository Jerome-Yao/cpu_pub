`timescale 1ns / 1ps

module tb_fp16_q34_unit;
    reg acc_valid;
    reg [3:0] acc_op;
    reg [31:0] acc_src1;
    reg [31:0] acc_src2;
    wire acc_done;
    wire [31:0] acc_result;
    wire acc_err;
    integer errors;

    fp16_q34_unit dut (
        .acc_valid(acc_valid),
        .acc_op(acc_op),
        .acc_src1(acc_src1),
        .acc_src2(acc_src2),
        .acc_done(acc_done),
        .acc_result(acc_result),
        .acc_err(acc_err)
    );

    task check_q34;
        input [15:0] value;
        input [7:0] exp;
        begin
            acc_valid = 1'b1;
            acc_op = 4'b0100;
            acc_src1 = {16'b0, value};
            acc_src2 = 32'h0;
            #1;
            if (acc_done !== 1'b1 || acc_result[7:0] !== exp || acc_err !== 1'b0) begin
                $display("FAIL case9_fp16_q34_%04h: got=0x%02h err=%0b expected=0x%02h",
                         value, acc_result[7:0], acc_err, exp);
                errors = errors + 1;
            end else begin
                $display("PASS case9_fp16_q34_%04h", value);
            end
        end
    endtask

    initial begin
        errors = 0;
        acc_valid = 1'b0;
        acc_op = 4'b0000;
        acc_src1 = 32'h0;
        acc_src2 = 32'h0;

        check_q34(16'h3c00, 8'h10); // +1.0 -> 0001.0000
        check_q34(16'h3e00, 8'h18); // +1.5 -> 0001.1000
        check_q34(16'hc080, 8'hdc); // -2.25 -> two's complement of 36
        check_q34(16'h0000, 8'h00); // zero

        if (errors == 0) $display("tb_fp16_q34_unit PASS");
        else $display("tb_fp16_q34_unit FAIL errors=%0d", errors);
        $finish;
    end
endmodule

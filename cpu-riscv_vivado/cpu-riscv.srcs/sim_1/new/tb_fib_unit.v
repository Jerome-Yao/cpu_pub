`timescale 1ns / 1ps

module tb_fib_unit;
    reg clk;
    reg rst_n;
    reg run_en;
    reg acc_valid;
    reg [3:0] acc_op;
    reg [31:0] acc_src1;
    reg [31:0] acc_src2;
    wire acc_done;
    wire [31:0] acc_result;
    wire acc_err;
    integer errors;
    integer wait_count;

    fib_unit dut (
        .clk(clk),
        .rst_n(rst_n),
        .run_en(run_en),
        .acc_valid(acc_valid),
        .acc_op(acc_op),
        .acc_src1(acc_src1),
        .acc_src2(acc_src2),
        .acc_done(acc_done),
        .acc_result(acc_result),
        .acc_err(acc_err)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task check_fib;
        input [7:0] n;
        input [31:0] exp;
        begin
            acc_src1 = {24'b0, n};
            acc_src2 = 32'h0;
            acc_op = 4'b0001;
            acc_valid = 1'b1;
            wait_count = 0;
            while (acc_done !== 1'b1 && wait_count < 80) begin
                @(posedge clk);
                wait_count = wait_count + 1;
            end
            #1;
            if (acc_result !== exp || acc_err !== 1'b0) begin
                $display("FAIL case6_fib_%0d: got=%0d err=%0b expected=%0d", n, acc_result, acc_err, exp);
                errors = errors + 1;
            end else begin
                $display("PASS case6_fib_%0d", n);
            end
            acc_valid = 1'b0;
            repeat (3) @(posedge clk);
        end
    endtask

    initial begin
        errors = 0;
        rst_n = 1'b0;
        run_en = 1'b1;
        acc_valid = 1'b0;
        acc_op = 4'b0000;
        acc_src1 = 32'h0;
        acc_src2 = 32'h0;
        repeat (2) @(posedge clk);
        rst_n = 1'b1;

        check_fib(8'd0, 32'd0);
        check_fib(8'd1, 32'd1);
        check_fib(8'd7, 32'd13);

        if (errors == 0) $display("tb_fib_unit PASS");
        else $display("tb_fib_unit FAIL errors=%0d", errors);
        $finish;
    end
endmodule

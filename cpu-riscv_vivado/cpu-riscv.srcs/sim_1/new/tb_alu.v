`timescale 1ns / 1ps

module tb_alu;
    reg clk;
    reg rst_n;
    reg [3:0] op_sel;
    reg [31:0] src1;
    reg [31:0] src2;
    wire [31:0] result;
    wire result_valid;
    integer errors;

    alu dut (
        .clk(clk),
        .rst_n(rst_n),
        .op_sel(op_sel),
        .src1(src1),
        .src2(src2),
        .result(result),
        .result_valid(result_valid)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task check32;
        input [1023:0] name;
        input [31:0] got;
        input [31:0] exp;
        begin
            if (got !== exp) begin
                $display("FAIL %0s: got=0x%08h expected=0x%08h", name, got, exp);
                errors = errors + 1;
            end else begin
                $display("PASS %0s", name);
            end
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
            end else begin
                $display("PASS %0s", name);
            end
        end
    endtask

    initial begin
        errors = 0;
        rst_n = 1'b0;
        op_sel = 4'h0;
        src1 = 32'h0;
        src2 = 32'h0;
        repeat (2) @(posedge clk);
        rst_n = 1'b1;

        // case 0: AND logical calculation
        op_sel = 4'b0000;
        src1 = 32'hf0f0_f0f0;
        src2 = 32'h0ff0_00ff;
        #1;
        check32("case0_and", result, 32'h00f0_00f0);
        check1("case0_and_valid", result_valid, 1'b1);

        // case 1: SLL uses src2[4:0] as shift amount.
        op_sel = 4'b0101;
        src1 = 32'h0000_0003;
        src2 = 32'h0000_0022;
        #1;
        check32("case1_sll_low5", result, 32'h0000_000c);

        // case 2: SRA keeps the sign bit.
        op_sel = 4'b0111;
        src1 = 32'hf000_0000;
        src2 = 32'h0000_0004;
        #1;
        check32("case2_sra", result, 32'hff00_0000);

        // case 3: LUI first, then ADD.
        op_sel = 4'b1100;
        src1 = 32'h0000_0000;
        src2 = 32'h1234_5000;
        #1;
        check32("case3_lui", result, 32'h1234_5000);

        op_sel = 4'b0011;
        src1 = result;
        src2 = 32'h0000_0020;
        #1;
        check32("case3_lui_add", result, 32'h1234_5020);

        if (errors == 0) $display("tb_alu PASS");
        else $display("tb_alu FAIL errors=%0d", errors);
        $finish;
    end
endmodule

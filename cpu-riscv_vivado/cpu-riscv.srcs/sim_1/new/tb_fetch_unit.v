`timescale 1ns / 1ps

module tb_fetch_unit;
    reg clk;
    reg rst_n;
    reg fetch_en;
    reg redirect_valid;
    reg [31:0] redirect_pc;
    reg stall_if;
    reg flush_if;
    wire [31:0] pc_if;
    wire instr_valid_if;
    wire [31:0] imem_addr;
    integer errors;

    fetch_unit dut (
        .clk(clk),
        .rst_n(rst_n),
        .fetch_en(fetch_en),
        .redirect_valid(redirect_valid),
        .redirect_pc(redirect_pc),
        .stall_if(stall_if),
        .flush_if(flush_if),
        .pc_if(pc_if),
        .instr_valid_if(instr_valid_if),
        .imem_addr(imem_addr)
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
            end else $display("PASS %0s", name);
        end
    endtask

    initial begin
        errors = 0;
        rst_n = 1'b0;
        fetch_en = 1'b0;
        redirect_valid = 1'b0;
        redirect_pc = 32'h0;
        stall_if = 1'b0;
        flush_if = 1'b0;
        repeat (2) @(posedge clk);
        rst_n = 1'b1;
        #1;
        check32("reset_pc", pc_if, 32'h0000_0000);

        fetch_en = 1'b1;
        @(posedge clk); #1;
        check32("sequential_fetch_pc4", pc_if, 32'h0000_0004);
        @(posedge clk); #1;
        check32("sequential_fetch_pc8", imem_addr, 32'h0000_0008);

        stall_if = 1'b1;
        @(posedge clk); #1;
        check32("stall_holds_pc", pc_if, 32'h0000_0008);

        redirect_valid = 1'b1;
        redirect_pc = 32'h0000_0040;
        @(posedge clk); #1;
        check32("redirect_over_stall", pc_if, 32'h0000_0040);

        redirect_valid = 1'b0;
        stall_if = 1'b0;
        flush_if = 1'b1;
        @(posedge clk); #1;
        check32("fetch_after_flush_signal", pc_if, 32'h0000_0044);

        if (errors == 0) $display("tb_fetch_unit PASS");
        else $display("tb_fetch_unit FAIL errors=%0d", errors);
        $finish;
    end
endmodule

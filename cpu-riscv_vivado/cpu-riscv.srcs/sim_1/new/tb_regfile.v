`timescale 1ns / 1ps

module tb_regfile;
    reg clk;
    reg rst_n;
    reg [4:0] rd_addr1;
    reg [4:0] rd_addr2;
    wire [31:0] rd_data1;
    wire [31:0] rd_data2;
    reg wr_en;
    reg [4:0] wr_addr;
    reg [31:0] wr_data;
    reg bypass_en;
    reg [4:0] dbg_addr;
    wire [31:0] dbg_data;
    wire [1023:0] snapshot_bus;
    integer errors;

    regfile dut (
        .clk(clk),
        .rst_n(rst_n),
        .rd_addr1(rd_addr1),
        .rd_data1(rd_data1),
        .rd_addr2(rd_addr2),
        .rd_data2(rd_data2),
        .wr_en(wr_en),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .bypass_en(bypass_en),
        .dbg_addr(dbg_addr),
        .dbg_data(dbg_data),
        .snapshot_bus(snapshot_bus)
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
        rd_addr1 = 5'd0;
        rd_addr2 = 5'd0;
        wr_en = 1'b0;
        wr_addr = 5'd0;
        wr_data = 32'h0;
        bypass_en = 1'b0;
        dbg_addr = 5'd0;
        repeat (2) @(posedge clk);
        rst_n = 1'b1;
        #1;
        check32("x0_after_reset", rd_data1, 32'h0000_0000);

        wr_en = 1'b1;
        wr_addr = 5'd5;
        wr_data = 32'haaaa_5555;
        @(posedge clk); #1;
        wr_en = 1'b0;
        rd_addr1 = 5'd5;
        dbg_addr = 5'd5;
        #1;
        check32("write_read_x5", rd_data1, 32'haaaa_5555);
        check32("debug_read_x5", dbg_data, 32'haaaa_5555);

        wr_en = 1'b1;
        wr_addr = 5'd0;
        wr_data = 32'hffff_ffff;
        @(posedge clk); #1;
        wr_en = 1'b0;
        rd_addr1 = 5'd0;
        #1;
        check32("x0_always_zero", rd_data1, 32'h0000_0000);

        bypass_en = 1'b1;
        wr_en = 1'b1;
        wr_addr = 5'd7;
        wr_data = 32'h1234_5678;
        rd_addr1 = 5'd7;
        #1;
        check32("same_cycle_bypass", rd_data1, 32'h1234_5678);

        if (errors == 0) $display("tb_regfile PASS");
        else $display("tb_regfile FAIL errors=%0d", errors);
        $finish;
    end
endmodule

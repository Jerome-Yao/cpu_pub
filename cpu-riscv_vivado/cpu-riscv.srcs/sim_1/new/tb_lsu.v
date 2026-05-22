`timescale 1ns / 1ps

module tb_lsu;
    reg clk;
    reg rst_n;
    reg lsu_valid;
    reg is_load;
    reg is_store;
    reg [2:0] funct3;
    reg [31:0] addr_base;
    reg [31:0] addr_offs;
    reg [31:0] store_data;
    reg [31:0] dmem_rdata;
    reg dmem_ready;
    wire lsu_done;
    wire lsu_stall;
    wire [31:0] load_result;
    wire dmem_valid;
    wire dmem_we;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    integer errors;

    lsu dut (
        .clk(clk),
        .rst_n(rst_n),
        .lsu_valid(lsu_valid),
        .is_load(is_load),
        .is_store(is_store),
        .funct3(funct3),
        .addr_base(addr_base),
        .addr_offs(addr_offs),
        .store_data(store_data),
        .dmem_rdata(dmem_rdata),
        .dmem_ready(dmem_ready),
        .lsu_done(lsu_done),
        .lsu_stall(lsu_stall),
        .load_result(load_result),
        .dmem_valid(dmem_valid),
        .dmem_we(dmem_we),
        .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata)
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
        rst_n = 1'b0;
        lsu_valid = 1'b0;
        is_load = 1'b0;
        is_store = 1'b0;
        funct3 = 3'b010;
        addr_base = 32'h0;
        addr_offs = 32'h0;
        store_data = 32'h0;
        dmem_rdata = 32'h0;
        dmem_ready = 1'b1;
        repeat (2) @(posedge clk);
        rst_n = 1'b1;

        // lw
        lsu_valid = 1'b1;
        is_load = 1'b1;
        is_store = 1'b0;
        funct3 = 3'b010;
        addr_base = 32'h0000_1000;
        addr_offs = 32'h0000_0004;
        dmem_rdata = 32'hdead_beef;
        #1;
        check1("lw_done", lsu_done, 1'b1);
        check32("lw_addr", dmem_addr, 32'h0000_1004);
        check32("lw_result", load_result, 32'hdead_beef);

        // lb sign extend from byte lane 1.
        funct3 = 3'b000;
        addr_offs = 32'h0000_0001;
        dmem_rdata = 32'h0012_8034;
        #1;
        check32("lb_sign_extend", load_result, 32'hffff_ff80);

        // lbu zero extend from byte lane 2.
        funct3 = 3'b100;
        addr_offs = 32'h0000_0002;
        dmem_rdata = 32'h00ab_8034;
        #1;
        check32("lbu_zero_extend", load_result, 32'h0000_00ab);

        // sh store merge upper half.
        is_load = 1'b0;
        is_store = 1'b1;
        funct3 = 3'b001;
        addr_offs = 32'h0000_0002;
        store_data = 32'h0000_cafe;
        dmem_rdata = 32'h1122_3344;
        #1;
        check1("sh_we", dmem_we, 1'b1);
        check32("sh_wdata_merge", dmem_wdata, 32'hcafe_3344);

        // sw
        funct3 = 3'b010;
        addr_offs = 32'h0000_0008;
        store_data = 32'h1234_5678;
        #1;
        check32("sw_wdata", dmem_wdata, 32'h1234_5678);

        if (errors == 0) $display("tb_lsu PASS");
        else $display("tb_lsu FAIL errors=%0d", errors);
        $finish;
    end
endmodule

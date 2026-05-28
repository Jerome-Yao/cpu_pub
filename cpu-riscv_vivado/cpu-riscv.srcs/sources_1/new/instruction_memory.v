`timescale 1ns / 1ps

module instruction_memory #(
    parameter ADDR_WIDTH = 8,
    parameter HEX_FILE = "C:/Users/lenovo/Desktop/cpu/batch_test.mem"
) (
    input wire clk,

    input wire [31:0] cpu_addr,
    output wire [31:0] cpu_rdata,

    input wire host_we,
    input wire [31:0] host_addr,
    input wire [31:0] host_wdata,
    output wire [31:0] host_rdata
);

    localparam WORD_COUNT = 1 << ADDR_WIDTH;
    (* ram_style = "block" *) reg [31:0] mem [0:WORD_COUNT-1];
    reg [31:0] host_rdata_r;
    integer idx;

    initial begin
        host_rdata_r = 32'h0000_0013;
        for (idx = 0; idx < WORD_COUNT; idx = idx + 1) begin
            mem[idx] = 32'h0000_0013;
        end
        $readmemh(HEX_FILE, mem);
    end

    assign cpu_rdata = mem[cpu_addr[ADDR_WIDTH+1:2]];
    assign host_rdata = host_rdata_r;

    always @(posedge clk) begin
        host_rdata_r <= host_we ? host_wdata : mem[host_addr[ADDR_WIDTH+1:2]];
        if (host_we) begin
            mem[host_addr[ADDR_WIDTH+1:2]] <= host_wdata;
        end
    end

endmodule

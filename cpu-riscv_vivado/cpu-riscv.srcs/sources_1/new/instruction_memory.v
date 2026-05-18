`timescale 1ns / 1ps

module instruction_memory #(
    parameter ADDR_WIDTH = 12,
    parameter HEX_FILE = "batch_test.hex"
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
    integer idx;

    initial begin
        for (idx = 0; idx < WORD_COUNT; idx = idx + 1) begin
            mem[idx] = 32'h0000_0013;
        end
        $readmemh(HEX_FILE, mem);
    end

    assign cpu_rdata = mem[cpu_addr[ADDR_WIDTH+1:2]];
    assign host_rdata = mem[host_addr[ADDR_WIDTH+1:2]];

    always @(posedge clk) begin
        if (host_we) begin
            mem[host_addr[ADDR_WIDTH+1:2]] <= host_wdata;
        end
    end

endmodule

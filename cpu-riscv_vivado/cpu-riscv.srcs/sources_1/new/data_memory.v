`timescale 1ns / 1ps

module data_memory #(
    parameter ADDR_WIDTH = 13
) (
    input wire clk,

    input wire cpu_valid,
    input wire cpu_we,
    input wire [31:0] cpu_addr,
    input wire [31:0] cpu_wdata,
    output wire [31:0] cpu_rdata,
    output wire cpu_ready,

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
        host_rdata_r = 32'b0;
        for (idx = 0; idx < WORD_COUNT; idx = idx + 1) begin
            mem[idx] = 32'b0;
        end
    end

    assign cpu_ready = 1'b1;
    assign cpu_rdata = mem[cpu_addr[ADDR_WIDTH+1:2]];
    assign host_rdata = host_rdata_r;

    always @(posedge clk) begin
        host_rdata_r <= host_we ? host_wdata : mem[host_addr[ADDR_WIDTH+1:2]];
        if (host_we) begin
            mem[host_addr[ADDR_WIDTH+1:2]] <= host_wdata;
        end else if (cpu_valid && cpu_we) begin
            mem[cpu_addr[ADDR_WIDTH+1:2]] <= cpu_wdata;
        end
    end

endmodule

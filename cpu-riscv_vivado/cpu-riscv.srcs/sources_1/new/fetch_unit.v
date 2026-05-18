`timescale 1ns / 1ps
// Fetch Unit (IFU) - Instruction Fetch Stage
// Handles PC updates, redirects, stalls, and flushes for RISC-V CPU
//
// PC Update Priority (high to low):
//   1. Reset (rst_n=0) -> PC = 0x0000_0000
//   2. Redirect (redirect_valid=1) -> PC = redirect_pc
//   3. Stall (stall_if=1) -> PC holds
//   4. Normal -> PC = PC + 4

module fetch_unit (
    input wire clk,
    input wire rst_n,

    // Control signals
    input wire fetch_en,
    input wire redirect_valid,
    input wire [31:0] redirect_pc,
    input wire stall_if,
    input wire flush_if,

    // Outputs
    output reg [31:0] pc_if,
    output wire instr_valid_if,
    output wire [31:0] imem_addr
);

    // PC update logic
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc_if <= 32'h0000_0000;
        end else if (redirect_valid) begin
            pc_if <= redirect_pc;
        end else if (!stall_if && fetch_en) begin
            pc_if <= pc_if + 32'd4;
        end
    end

    assign imem_addr = pc_if;

    // Combinational: valid whenever fetching (no pipeline, no startup delay)
    assign instr_valid_if = fetch_en;

endmodule

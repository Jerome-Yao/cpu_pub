// ============================================================================
// regfile.v - 32x32 Register File
// ============================================================================
// RISC-V CPU Register File with 2 read ports and 1 write port
//
// Features:
// - 32 registers (x0-x31), x0 hardwired to zero
// - 2 concurrent read ports (combinational)
// - 1 write port (sequential, clocked)
// - Writes to x0 are ignored
//
// Packet: RF-001
// ============================================================================

`timescale 1ns / 1ps

module regfile (
    // Clock and reset
    input  wire        clk,
    input  wire        rst_n,

    // Read port 1
    input  wire [4:0]  rd_addr1,
    output reg  [31:0] rd_data1,

    // Read port 2
    input  wire [4:0]  rd_addr2,
    output reg  [31:0] rd_data2,

    // Write port
    input  wire        wr_en,
    input  wire [4:0]  wr_addr,
    input  wire [31:0] wr_data,

    // Debug read port (combinational, for testing)
    input  wire [4:0]  dbg_addr,
    output wire [31:0] dbg_data
);

    // =========================================================================
    // Register Array
    // =========================================================================
    // regs[0] is hardwired to 0 - reads always return 0
    // regs[1:31] are general purpose registers
    reg [31:0] regs [1:31];

    // =========================================================================
    // Reset Behavior
    // =========================================================================
    // On active-low reset, all registers (except x0) are initialized to 0
    // x0 is always 0 regardless of reset
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            integer i;
            for (i = 1; i < 32; i = i + 1) begin
                regs[i] <= 32'h00000000;
            end
        end
    end

    // =========================================================================
    // Write Logic
    // =========================================================================
    // Write occurs on positive clock edge when wr_en is high
    // Writes to x0 (address 0) are ignored - x0 stays 0
    always @(posedge clk) begin
        if (wr_en && (wr_addr != 5'd0)) begin
            regs[wr_addr] <= wr_data;
        end
    end

    // =========================================================================
    // Read Logic (Combinational)
    // =========================================================================
    // Read operations are combinational - no waiting for clock edge
    // x0 always reads as 0 regardless of what was "written" to it
    always @(*) begin
        // Read port 1
        if (rd_addr1 == 5'd0) begin
            rd_data1 = 32'h00000000;  // x0 hardwired to zero
        end else begin
            rd_data1 = regs[rd_addr1];
        end

        // Read port 2
        if (rd_addr2 == 5'd0) begin
            rd_data2 = 32'h00000000;  // x0 hardwired to zero
        end else begin
            rd_data2 = regs[rd_addr2];
        end
    end

    // =========================================================================
    // Debug Read Port (Combinational)
    // =========================================================================
    // Separate combinational read for testing - doesn't affect normal reads
    assign dbg_data = (dbg_addr == 5'd0) ? 32'h00000000 : regs[dbg_addr];

    // =========================================================================
    // Assertions
    // =========================================================================
    // x0 should never contain non-zero value
    // This is a formal property that should never fire
    // synthesis translate_off
    always @(*) begin
        // x0 is always 0 by definition
        // If we see non-zero in read data for addr 0, something is wrong
        if (rd_addr1 == 5'd0 && rd_data1 != 32'h00000000) begin
            $display("WARNING: x0 read returned non-zero value!");
        end
        if (rd_addr2 == 5'd0 && rd_data2 != 32'h00000000) begin
            $display("WARNING: x0 read returned non-zero value!");
        end
    end
    // synthesis translate_on

endmodule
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
    output reg instr_valid_if,
    output wire [31:0] imem_addr
);

    // PC update logic
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // Reset: initialize PC to reset vector
            pc_if <= 32'h0000_0000;
        end else if (redirect_valid) begin
            // Redirect takes priority over stall and increment
            pc_if <= redirect_pc;
        end else if (!stall_if && fetch_en) begin
            // Normal increment: PC = PC + 4
            pc_if <= pc_if + 32'd4;
        end
        // else: stall_if=1, PC holds (no change)
    end

    // imem_addr mirrors the current PC
    assign imem_addr = pc_if;

    // instr_valid_if logic
    // Deasserted during flush or when fetch is disabled
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            instr_valid_if <= 1'b0;
        end else if (flush_if) begin
            // Flush takes priority - invalidate current fetch
            instr_valid_if <= 1'b0;
        end else begin
            // Valid when fetch is enabled
            instr_valid_if <= fetch_en;
        end
    end

endmodule
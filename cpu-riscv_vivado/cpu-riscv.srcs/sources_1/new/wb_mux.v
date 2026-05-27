`timescale 1ns / 1ps
// Writeback Mux (WBM-001)
// Selects writeback data source based on wb_sel control signal
// wb_sel: 3'b000=alu, 3'b001=lsu, 3'b010=link, 3'b011=acc, 3'b100=csr, invalid=>0

module wb_mux (
    input  wire [2:0] wb_sel,    // Writeback source selector
    input  wire [31:0] alu_res,   // ALU result
    input  wire [31:0] lsu_res,   // Load/Store unit result
    input  wire [31:0] link_res,  // Branch/jump link value
    input  wire [31:0] acc_res,   // Accelerator result
    input  wire [31:0] csr_res,   // CSR pre-update read value
    output reg  [31:0] wb_data,   // Selected writeback data
    output reg         wb_valid   // Writeback validity
);

    always @(*) begin
        case (wb_sel)
            3'b000: begin
                wb_data  = alu_res;
                wb_valid = 1'b1;
            end
            3'b001: begin
                wb_data  = lsu_res;
                wb_valid = 1'b1;
            end
            3'b010: begin
                wb_data  = link_res;
                wb_valid = 1'b1;
            end
            3'b011: begin
                wb_data  = acc_res;
                wb_valid = 1'b1;
            end
            3'b100: begin
                wb_data  = csr_res;
                wb_valid = 1'b1;
            end
            default: begin
                wb_data  = 32'h0000_0000;
                wb_valid = 1'b0;
            end
        endcase
    end

endmodule

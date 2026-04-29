`timescale 1ns / 1ps
// forwarding_unit.v
// FWD-001: generate forwarding selectors for EX stage operands

module forwarding_unit (
    input  wire [4:0] idex_rs1,
    input  wire [4:0] idex_rs2,
    input  wire       exmem_regwrite,
    input  wire [4:0] exmem_rd,
    input  wire       memwb_regwrite,
    input  wire [4:0] memwb_rd,
    output reg  [1:0] fwd_a_sel,
    output reg  [1:0] fwd_b_sel
);

    always @(*) begin
        fwd_a_sel = 2'b00;
        fwd_b_sel = 2'b00;

        if (exmem_regwrite && (exmem_rd != 5'd0) && (exmem_rd == idex_rs1)) begin
            fwd_a_sel = 2'b10;
        end else if (memwb_regwrite && (memwb_rd != 5'd0) && (memwb_rd == idex_rs1)) begin
            fwd_a_sel = 2'b01;
        end

        if (exmem_regwrite && (exmem_rd != 5'd0) && (exmem_rd == idex_rs2)) begin
            fwd_b_sel = 2'b10;
        end else if (memwb_regwrite && (memwb_rd != 5'd0) && (memwb_rd == idex_rs2)) begin
            fwd_b_sel = 2'b01;
        end
    end

endmodule

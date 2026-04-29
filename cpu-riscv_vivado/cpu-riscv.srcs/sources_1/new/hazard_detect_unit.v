`timescale 1ns / 1ps
// hazard_detect_unit.v
// HDU-001: detect baseline load-use hazard in a 5-stage pipeline

module hazard_detect_unit (
    input  wire       id_valid,
    input  wire [4:0] id_rs1,
    input  wire [4:0] id_rs2,
    input  wire       ex_valid,
    input  wire [4:0] ex_rd,
    input  wire       ex_is_load,
    input  wire       redirect_valid,
    output wire       stall_if,
    output wire       stall_id,
    output wire       bubble_ex
);

    wire hazard_hit;

    assign hazard_hit = id_valid &&
                        ex_valid &&
                        ex_is_load &&
                        (ex_rd != 5'd0) &&
                        ((ex_rd == id_rs1) || (ex_rd == id_rs2));

    assign stall_if = redirect_valid ? 1'b0 : hazard_hit;
    assign stall_id = redirect_valid ? 1'b0 : hazard_hit;
    assign bubble_ex = redirect_valid ? 1'b0 : hazard_hit;

endmodule

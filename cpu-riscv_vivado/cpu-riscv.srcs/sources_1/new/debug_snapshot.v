`timescale 1ns / 1ps
// debug_snapshot.v
// DBG-SNAP-001: registered capture of debug observability buses

module debug_snapshot (
    input  wire         clk,
    input  wire         rst_n,
    input  wire         snapshot_en,
    input  wire [1023:0] rf_snapshot_bus,
    input  wire [159:0] stage_pc_bus,
    input  wire [159:0] stage_instr_bus,
    input  wire [7:0]   hazard_flags,
    output reg          snap_valid,
    output reg [1023:0] snap_rf,
    output reg [159:0]  snap_stage_pc,
    output reg [159:0]  snap_stage_instr,
    output reg [7:0]    snap_hazard
);

    reg prev_snapshot_en;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            snap_valid <= 1'b0;
            snap_rf <= 1024'b0;
            snap_stage_pc <= 160'b0;
            snap_stage_instr <= 160'b0;
            snap_hazard <= 8'b0;
            prev_snapshot_en <= 1'b0;
        end else begin
            if (snapshot_en && !prev_snapshot_en) begin
                snap_valid <= 1'b1;
                snap_rf <= rf_snapshot_bus;
                snap_stage_pc <= stage_pc_bus;
                snap_stage_instr <= stage_instr_bus;
                snap_hazard <= hazard_flags;
            end
            prev_snapshot_en <= snapshot_en;
        end
    end

endmodule

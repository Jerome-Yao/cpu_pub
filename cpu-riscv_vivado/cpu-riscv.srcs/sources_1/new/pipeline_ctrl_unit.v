`timescale 1ns / 1ps
// pipeline_ctrl_unit.v
// PCTRL-001: arbitrate redirect, debug, and hazard pipeline controls

module pipeline_ctrl_unit (
    input  wire hazard_stall_if,
    input  wire hazard_stall_id,
    input  wire hazard_bubble_ex,
    input  wire acc_stall_ex,
    input  wire mem_stall_mem,
    input  wire redirect_valid,
    input  wire debug_halt,
    input  wire debug_step,
    output reg  stall_if,
    output reg  stall_id,
    output reg  bubble_ex,
    output reg  hold_ex,
    output reg  hold_ifid,
    output reg  hold_idex,
    output reg  hold_exmem,
    output reg  hold_memwb,
    output reg  flush_ifid,
    output reg  flush_idex,
    output reg  pipe_run_en
);

    always @(*) begin
        stall_if = 1'b0;
        stall_id = 1'b0;
        bubble_ex = 1'b0;
        hold_ex = 1'b0;
        hold_ifid = 1'b0;
        hold_idex = 1'b0;
        hold_exmem = 1'b0;
        hold_memwb = 1'b0;
        flush_ifid = 1'b0;
        flush_idex = 1'b0;
        pipe_run_en = 1'b1;

        if (redirect_valid) begin
            flush_ifid = 1'b1;
            flush_idex = 1'b1;
            pipe_run_en = 1'b1;
        end else if (debug_halt) begin
            if (debug_step) begin
                pipe_run_en = 1'b1;
            end else begin
                stall_if = 1'b1;
                stall_id = 1'b1;
                pipe_run_en = 1'b0;
            end
        end else if (acc_stall_ex || mem_stall_mem) begin
            stall_if = 1'b1;
            stall_id = 1'b1;
            hold_ex = 1'b1;
            hold_ifid = 1'b1;
            hold_idex = 1'b1;
            hold_exmem = 1'b1;
            hold_memwb = 1'b1;
        end else begin
            stall_if = hazard_stall_if;
            stall_id = hazard_stall_id;
            bubble_ex = hazard_bubble_ex;
        end
    end

endmodule

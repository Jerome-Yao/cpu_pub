`timescale 1ns / 1ps
// debug_ctrl.v
// DBG-CTRL-001: pause/step/continue debug execution controls

module debug_ctrl (
    input  wire clk,
    input  wire rst_n,
    input  wire dbg_pause_req,
    input  wire dbg_step_req,
    input  wire dbg_continue_req,
    input  wire core_busy,
    output reg  debug_halt,
    output reg  debug_step,
    output reg  debug_mode
);

    reg prev_step_req;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            debug_halt <= 1'b0;
            debug_step <= 1'b0;
            debug_mode <= 1'b0;
            prev_step_req <= 1'b0;
        end else begin
            debug_step <= 1'b0;

            if (dbg_continue_req) begin
                debug_halt <= 1'b0;
                debug_mode <= 1'b0;
            end else if (dbg_pause_req) begin
                debug_halt <= 1'b1;
                debug_mode <= 1'b1;
            end else if (debug_halt && dbg_step_req && !prev_step_req) begin
                debug_step <= 1'b1;
                debug_halt <= 1'b1;
                debug_mode <= 1'b1;
            end

            prev_step_req <= dbg_step_req;
        end
    end

endmodule

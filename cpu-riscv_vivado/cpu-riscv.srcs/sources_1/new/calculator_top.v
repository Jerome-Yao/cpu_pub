`timescale 1ns / 1ps
// calculator_top.v
// Standalone keyboard calculator top-level for EGo1 FPGA.
// Replaces TopDebug as the FPGA top module when using the calculator.
//
// Key mapping (PS/2 Set 2 scancodes):
//   0-9: 0x45,0x16,0x1E,0x26,0x25,0x2E,0x36,0x3D,0x3E,0x46
//   +: 0x79 (numpad)   -: 0x7B (numpad)
//   *: 0x7C (numpad)   /: 0x4A
//   Enter: 0x5A
//
// Input sequence: [digit]{1,2} OP [digit]{1,2} ENTER
// Any invalid key resets input. Result shown on 7-segment display.

module calculator_top (
    input  wire        clk,          // 100 MHz system clock
    input  wire        rst_n,        // active-low reset

    input  wire        ps2_clk,      // PS/2 clock from keyboard
    input  wire        ps2_data,     // PS/2 data from keyboard

    // 7-segment block 0 (left 4 digits DN0)
    output wire [6:0]  seg0,         // {A,B,C,D,E,F,G} active high
    output wire        seg0_dp,       // decimal point
    output wire [3:0]  dig0_sel,     // {DN0_K1,K2,K3,K4} active low

    // 7-segment block 1 (right 4 digits DN1, unused)
    output wire [6:0]  seg1,
    output wire        seg1_dp,
    output wire [3:0]  dig1_sel
);

    // ── Clock divider (100 MHz → 25 MHz) ────────────────────────
    reg [1:0] clk_div;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            clk_div <= 2'd0;
        else
            clk_div <= clk_div + 2'd1;
    end
    wire logic_clk = clk_div[1];  // 25 MHz

    // ── PS/2 receiver ────────────────────────────────────────────
    wire [7:0] ps2_keycode;
    wire       ps2_key_valid;

    ps2_rx u_ps2_rx (
        .clk       (logic_clk),
        .rst_n     (rst_n),
        .ps2_clk   (ps2_clk),
        .ps2_data  (ps2_data),
        .keycode   (ps2_keycode),
        .key_valid (ps2_key_valid)
    );

    // ── Calculator FSM ───────────────────────────────────────────
    wire [13:0] calc_result;
    wire        calc_result_valid;
    wire [2:0]  calc_state;

    calculator_fsm u_fsm (
        .clk          (logic_clk),
        .rst_n        (rst_n),
        .keycode      (ps2_keycode),
        .key_valid    (ps2_key_valid),
        .result       (calc_result),
        .result_valid (calc_result_valid),
        .state_out    (calc_state)
    );

    // ── 7-segment display driver ─────────────────────────────────
    seg7_driver u_display (
        .clk          (logic_clk),
        .rst_n        (rst_n),
        .value        (calc_result),
        .value_valid  (calc_result_valid),
        .seg0         (seg0),
        .seg0_dp      (seg0_dp),
        .dig0_sel     (dig0_sel),
        .seg1         (seg1),
        .seg1_dp      (seg1_dp),
        .dig1_sel     (dig1_sel)
    );

endmodule

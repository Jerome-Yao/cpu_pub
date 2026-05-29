`timescale 1ns / 1ps
// seg7_driver.v
// Time-multiplexed 4-digit 7-segment display driver (common cathode).
// Converts 14-bit binary value to 4 BCD digits with leading-zero blanking.

module seg7_driver (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [13:0] value,        // value to display (0-9999)
    input  wire        value_valid,  // latch on posedge

    // Block 0 (left 4 digits) — DN0
    output reg  [6:0]  seg0,         // {A,B,C,D,E,F,G}, active high
    output reg         seg0_dp,       // decimal point
    output reg  [3:0]  dig0_sel,     // digit select {DN0_K1,K2,K3,K4}, active low

    // Block 1 (right 4 digits) — DN1 (unused, keep dark)
    output reg  [6:0]  seg1,
    output reg         seg1_dp,
    output reg  [3:0]  dig1_sel
);

    // ── BCD conversion (combinational) ───────────────────────────
    wire [13:0] disp_val;
    reg  [13:0] disp_val_r;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            disp_val_r <= 14'd0;
        else if (value_valid)
            disp_val_r <= value;
    end
    assign disp_val = disp_val_r;

    wire [3:0] digit3 = disp_val / 1000;
    wire [3:0] digit2 = (disp_val / 100) % 10;
    wire [3:0] digit1 = (disp_val / 10) % 10;
    wire [3:0] digit0 = disp_val % 10;

    // ── Scan counter ─────────────────────────────────────────────
    // 2-bit counter cycles through 4 digits
    reg [14:0] scan_cnt;
    wire scan_tick = (scan_cnt == 15'd0);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            scan_cnt <= 15'd0;
        else
            scan_cnt <= scan_cnt + 15'd1;
    end

    // ── Digit select (one-hot, active high) ──────────────────────
    // On EGo1 the physical order is K1=leftmost ... K4=rightmost.
    // digit_idx==0 carries the ones place (digit0) -> drive K4 (rightmost).
    // digit_idx==3 carries the thousands place (digit3) -> drive K1 (leftmost).
    wire [1:0] digit_idx = scan_cnt[14:13];  // top 2 bits → 0-3

    always @(*) begin
        case (digit_idx)
            2'd0: dig0_sel = 4'b1000;  // K4 = physical rightmost (ones)
            2'd1: dig0_sel = 4'b0100;  // K3
            2'd2: dig0_sel = 4'b0010;  // K2
            2'd3: dig0_sel = 4'b0001;  // K1 = physical leftmost (thousands)
        endcase
        dig1_sel = 4'b0000;  // block 1 all off
    end

    // ── Current digit value (0-9) ────────────────────────────────
    wire [3:0] cur_digit;
    assign cur_digit = (digit_idx == 2'd0) ? digit0 :
                       (digit_idx == 2'd1) ? digit1 :
                       (digit_idx == 2'd2) ? digit2 :
                                             digit3;

    // ── Leading-zero blanking ────────────────────────────────────
    // Blank a digit if it AND all more-significant digits are zero.
    // (e.g. value=70 -> only digit1 and digit0 light up.)
    wire blank;
    assign blank = (digit_idx == 2'd3 && digit3 == 4'd0) ? 1'b1 :
                   (digit_idx == 2'd2 && digit3 == 4'd0 && digit2 == 4'd0) ? 1'b1 :
                   (digit_idx == 2'd1 && digit3 == 4'd0 && digit2 == 4'd0 && digit1 == 4'd0) ? 1'b1 :
                   1'b0;

    // ── 7-segment LUT ────────────────────────────────────────────
    // {A,B,C,D,E,F,G}, active high, common cathode
    function [6:0] seg_lut(input [3:0] d);
        case (d)
            4'd0: seg_lut = 7'b1111110;  // 0
            4'd1: seg_lut = 7'b0110000;  // 1
            4'd2: seg_lut = 7'b1101101;  // 2
            4'd3: seg_lut = 7'b1111001;  // 3
            4'd4: seg_lut = 7'b0110011;  // 4
            4'd5: seg_lut = 7'b1011011;  // 5
            4'd6: seg_lut = 7'b1011111;  // 6
            4'd7: seg_lut = 7'b1110000;  // 7
            4'd8: seg_lut = 7'b1111111;  // 8
            4'd9: seg_lut = 7'b1111011;  // 9
            default: seg_lut = 7'b0000000;
        endcase
    endfunction

    // ── Output ───────────────────────────────────────────────────
    always @(*) begin
        if (blank) begin
            seg0    = 7'b0000000;
            seg0_dp = 1'b0;
        end else begin
            seg0    = seg_lut(cur_digit);
            seg0_dp = 1'b0;
        end
        // Block 1 always dark
        seg1    = 7'b0000000;
        seg1_dp = 1'b0;
    end

endmodule

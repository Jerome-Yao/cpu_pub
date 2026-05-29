`timescale 1ns / 1ps
// calculator_fsm.v
// Keyboard calculator FSM: parse "NUM1 OP NUM2 ENTER", compute, output result.
// Supports + - * / on two-digit (0-99) operands.
// Any invalid keypress resets to IDLE.

module calculator_fsm (
    input  wire        clk,
    input  wire        rst_n,

    // PS/2 keycode input (valid for one cycle)
    input  wire [7:0]  keycode,
    input  wire        key_valid,

    // Result output (valid when result_valid=1)
    output reg  [13:0] result,
    output reg         result_valid,

    // Debug: current state
    output wire [2:0]  state_out
);

    // ── Scancode decoding ────────────────────────────────────────
    // Returns 0-9 for digits, 10='+', 11='-', 12='*', 13='/', 14=Enter, 15=invalid
    // `shifted` flag: when Shift is currently held, certain keys produce
    // different symbols (Shift+8 -> *, Shift+/= -> +).
    function [3:0] decode_scancode(input [7:0] sc, input shifted);
        case (sc)
            8'h45: decode_scancode = 4'd0;   // 0
            8'h16: decode_scancode = 4'd1;   // 1
            8'h1E: decode_scancode = 4'd2;   // 2
            8'h26: decode_scancode = 4'd3;   // 3
            8'h25: decode_scancode = 4'd4;   // 4
            8'h2E: decode_scancode = 4'd5;   // 5
            8'h36: decode_scancode = 4'd6;   // 6
            8'h3D: decode_scancode = 4'd7;   // 7
            8'h3E: decode_scancode = shifted ? 4'd12 : 4'd8; // Shift+8 -> *, else 8
            8'h46: decode_scancode = 4'd9;   // 9
            8'h79: decode_scancode = 4'd10;  // + (numpad)
            8'h55: decode_scancode = 4'd10;  // = key -> + (with or without shift)
            8'h7B: decode_scancode = 4'd11;  // - (numpad)
            8'h4E: decode_scancode = 4'd11;  // - (main keyboard)
            8'h7C: decode_scancode = 4'd12;  // * (numpad)
            8'h4A: decode_scancode = 4'd13;  // / (slash / numpad /)
            8'h5A: decode_scancode = 4'd14;  // Enter
            default: decode_scancode = 4'd15; // invalid
        endcase
    endfunction

    // ── FSM states ───────────────────────────────────────────────
    localparam S_IDLE   = 3'd0;
    localparam S_NUM1   = 3'd1;   // accumulating operand 1 (1-2 digits)
    localparam S_OP     = 3'd2;   // got operator, waiting for operand 2
    localparam S_NUM2   = 3'd3;   // accumulating operand 2 (1-2 digits)
    localparam S_RESULT = 3'd4;   // showing result

    reg [2:0] state;
    reg [6:0] num1;       // operand 1 (0-99)
    reg [6:0] num2;       // operand 2 (0-99)
    reg [1:0] op;         // 0=+, 1=-, 2=*, 3=/
    reg [1:0] d1_count;   // digit count for num1 (0-2)
    reg [1:0] d2_count;   // digit count for num2 (0-2)
    reg       f0_seen;    // break-code prefix (0xF0)
    reg       e0_seen;    // extended-key prefix (0xE0)
    reg       shift_held; // tracked so Shift+8 produces '*'

    wire [3:0] decoded;
    assign decoded = decode_scancode(keycode, shift_held);

    wire is_digit   = (decoded <= 4'd9);
    wire is_op      = (decoded >= 4'd10 && decoded <= 4'd13);
    wire is_enter   = (decoded == 4'd14);

    // Shift handled separately (its state is needed for symbol modifiers).
    wire is_shift = (keycode == 8'h12) ||  // Shift left
                    (keycode == 8'h59);    // Shift right

    // Other modifier keys: ignored without affecting FSM.
    wire is_modifier = (keycode == 8'h11) ||  // Alt
                       (keycode == 8'h14) ||  // Ctrl
                       (keycode == 8'h58) ||  // Caps Lock
                       (keycode == 8'h77);    // Num Lock

    // ── Computation ──────────────────────────────────────────────
    wire [13:0] compute_result;
    assign compute_result =
        (op == 2'd0) ? (num1 + num2) :
        (op == 2'd1) ? ((num1 >= num2) ? (num1 - num2) : 14'd0) :
        (op == 2'd2) ? (num1 * num2) :
        (num2 != 7'd0) ? (num1 / num2) : 14'd0;

    // ── FSM ──────────────────────────────────────────────────────
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state   <= S_IDLE;
            num1    <= 7'd0;
            num2    <= 7'd0;
            op      <= 2'd0;
            d1_count <= 2'd0;
            d2_count <= 2'd0;
            result  <= 14'd0;
            result_valid <= 1'b0;
            f0_seen <= 1'b0;
            e0_seen <= 1'b0;
            shift_held <= 1'b0;
        end else begin
            result_valid <= 1'b0;  // default: pulse

            if (key_valid) begin
                // ── Break-code / extended-key prefix handling ────
                if (keycode == 8'hF0) begin
                    f0_seen <= 1'b1;
                end else if (f0_seen) begin
                    // break code's keycode byte
                    f0_seen <= 1'b0;
                    if (is_shift) shift_held <= 1'b0;
                    // other break codes ignored
                end else if (keycode == 8'hE0) begin
                    e0_seen <= 1'b1;
                end else if (e0_seen) begin
                    e0_seen <= 1'b0;  // extended key byte → ignore
                end else if (is_shift) begin
                    shift_held <= 1'b1;
                    // shift make → just record state, don't touch FSM
                end else if (is_modifier) begin
                    // modifier key → ignore, don't reset FSM
                end else begin
                    // Clean up any stale flags
                    f0_seen <= 1'b0;
                    e0_seen <= 1'b0;
                case (state)
                    S_IDLE: begin
                        if (is_digit) begin
                            num1    <= {3'd0, decoded};
                            d1_count <= 2'd1;
                            state   <= S_NUM1;
                        end
                        // non-digit ignored (stays in IDLE)
                    end

                    S_NUM1: begin
                        if (is_digit && d1_count < 2'd2) begin
                            num1    <= num1 * 7'd10 + {3'd0, decoded};
                            d1_count <= d1_count + 2'd1;
                            // stay in S_NUM1
                        end else if (is_op) begin
                            op    <= decoded - 4'd10;
                            state <= S_OP;
                        end else begin
                            // too many digits or invalid key → reset
                            num1    <= 7'd0;
                            d1_count <= 2'd0;
                            state   <= S_IDLE;
                        end
                    end

                    S_OP: begin
                        if (is_digit) begin
                            num2    <= {3'd0, decoded};
                            d2_count <= 2'd1;
                            state   <= S_NUM2;
                        end else begin
                            // invalid → reset
                            num1    <= 7'd0;
                            d1_count <= 2'd0;
                            state   <= S_IDLE;
                        end
                    end

                    S_NUM2: begin
                        if (is_digit && d2_count < 2'd2) begin
                            num2    <= num2 * 7'd10 + {3'd0, decoded};
                            d2_count <= d2_count + 2'd1;
                            // stay in S_NUM2
                        end else if (is_enter) begin
                            result  <= compute_result;
                            result_valid <= 1'b1;
                            state   <= S_RESULT;
                        end else begin
                            // too many digits or invalid → reset
                            {num1, num2} <= 14'd0;
                            {d1_count, d2_count} <= 4'd0;
                            state   <= S_IDLE;
                        end
                    end

                    S_RESULT: begin
                        // Any keypress → restart
                        num1    <= 7'd0;
                        num2    <= 7'd0;
                        d1_count <= 2'd0;
                        d2_count <= 2'd0;
                        state   <= S_IDLE;
                    end

                    default: state <= S_IDLE;
                endcase
                end  // else (non-break, non-modifier)
            end  // if (key_valid)
        end  // else (not reset)
    end  // always

    assign state_out = state;

endmodule

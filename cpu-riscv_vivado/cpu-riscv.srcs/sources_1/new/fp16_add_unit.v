`timescale 1ns / 1ps
// fp16_add_unit.v
// Custom-0 accelerator: IEEE-754 binary16 floating-point addition.
//
// Bound to acc_op = 4'b0101 (FP16_ADD). One-cycle combinational result on the
// same contract as fp16_classify_unit / fp16_q34_unit, so the existing single-
// cycle and pipeline accelerator wiring picks it up unchanged.
//
// Format: 1 sign | 5 exponent | 10 mantissa (bias 15).
// Simplifications (acceptable for ISA-extension bonus, documented):
//   - Denormals are flushed to zero on input (FTZ).
//   - Rounding is round-toward-zero (truncation) -- no RNE.
//   - NaN propagation: if either operand is NaN, result is canonical qNaN
//     (0x7E00). Inf + (-Inf) returns canonical qNaN.
//   - Inf + finite returns Inf with the Inf's sign.
//   - Result denormals are flushed to signed zero.

module fp16_add_unit (
    input  wire        acc_valid,
    input  wire [3:0]  acc_op,
    input  wire [31:0] acc_src1,
    input  wire [31:0] acc_src2,
    output wire        acc_done,
    output wire [31:0] acc_result,
    output wire        acc_err
);

    localparam [3:0] FP16_ADD_OP = 4'b0101;

    wire op_match = acc_valid && (acc_op == FP16_ADD_OP);
    assign acc_done = op_match;
    assign acc_err  = 1'b0;

    // ---------------- Unpack inputs ----------------
    wire        s1 = acc_src1[15];
    wire [4:0]  e1 = acc_src1[14:10];
    wire [9:0]  m1 = acc_src1[9:0];
    wire        s2 = acc_src2[15];
    wire [4:0]  e2 = acc_src2[14:10];
    wire [9:0]  m2 = acc_src2[9:0];

    wire a_is_zero = (e1 == 5'b00000);   // FTZ: treat denorm as zero
    wire b_is_zero = (e2 == 5'b00000);
    wire a_is_inf  = (e1 == 5'b11111) && (m1 == 10'b0);
    wire b_is_inf  = (e2 == 5'b11111) && (m2 == 10'b0);
    wire a_is_nan  = (e1 == 5'b11111) && (m1 != 10'b0);
    wire b_is_nan  = (e2 == 5'b11111) && (m2 != 10'b0);

    // Effective 11-bit significands with implicit 1 (or 0 for zero/FTZ input).
    wire [10:0] sig_a = a_is_zero ? 11'b0 : {1'b1, m1};
    wire [10:0] sig_b = b_is_zero ? 11'b0 : {1'b1, m2};

    // ---------------- Order operands by exponent ----------------
    // big_* has the larger (or equal) exponent.
    wire        a_bigger_or_eq = (e1 >= e2);
    wire        sign_big       = a_bigger_or_eq ? s1 : s2;
    wire        sign_small     = a_bigger_or_eq ? s2 : s1;
    wire [4:0]  exp_big        = a_bigger_or_eq ? e1 : e2;
    wire [10:0] sig_big        = a_bigger_or_eq ? sig_a : sig_b;
    wire [10:0] sig_small_raw  = a_bigger_or_eq ? sig_b : sig_a;
    wire [4:0]  exp_diff       = (a_bigger_or_eq ? (e1 - e2) : (e2 - e1));

    // Align the smaller operand by right-shifting. Saturate the shift at 11 so
    // we never need to model >11 of guard bits.
    wire [4:0]  shift_amt = (exp_diff > 5'd11) ? 5'd11 : exp_diff;
    wire [10:0] sig_small_aligned = sig_small_raw >> shift_amt;

    // ---------------- Add or subtract ----------------
    wire same_sign = (sign_big == sign_small);
    wire [11:0] sum  = {1'b0, sig_big} + {1'b0, sig_small_aligned};
    wire [11:0] diff = {1'b0, sig_big} - {1'b0, sig_small_aligned};
    wire [11:0] add_res_raw = same_sign ? sum : diff;
    // Result sign is sign_big (since |big| >= |small|, even when subtracting).

    // ---------------- Normalize ----------------
    // For same-sign add, top can be 12 bits if carry generated; shift right.
    // For diff-sign subtract, leading zeros may appear; shift left up to 11.
    reg [11:0] norm_sig;
    reg [5:0]  norm_exp;   // signed-ish via 6 bits to detect underflow

    reg [3:0]  lz;
    always @(*) begin
        // Count leading zeros (search MSB-first over 12 bits).
        if      (add_res_raw[11]) lz = 4'd0;
        else if (add_res_raw[10]) lz = 4'd1;
        else if (add_res_raw[9])  lz = 4'd2;
        else if (add_res_raw[8])  lz = 4'd3;
        else if (add_res_raw[7])  lz = 4'd4;
        else if (add_res_raw[6])  lz = 4'd5;
        else if (add_res_raw[5])  lz = 4'd6;
        else if (add_res_raw[4])  lz = 4'd7;
        else if (add_res_raw[3])  lz = 4'd8;
        else if (add_res_raw[2])  lz = 4'd9;
        else if (add_res_raw[1])  lz = 4'd10;
        else if (add_res_raw[0])  lz = 4'd11;
        else                      lz = 4'd12;   // exact zero
    end

    always @(*) begin
        if (lz == 4'd12) begin
            // Exact zero
            norm_sig = 12'b0;
            norm_exp = 6'b0;
        end else if (add_res_raw[11]) begin
            // Carry case (sum of two operands w/ implicit 1 each): shift right 1,
            // exponent += 1.
            norm_sig = add_res_raw >> 1;
            norm_exp = {1'b0, exp_big} + 6'd1;
        end else begin
            // lz from position 10 down to 0: shift left (lz-1) so the leading 1
            // ends up at bit 10. Adjust exponent by -(lz-1).
            norm_sig = add_res_raw << (lz - 4'd1);
            norm_exp = {1'b0, exp_big} - {2'b0, (lz - 4'd1)};
        end
    end

    // ---------------- Special cases & pack ----------------
    // For exact cancellation (x + -x), IEEE-754 round-to-nearest mode returns +0;
    // overriding sign here matches the host reference (struct/numpy) behavior.
    wire        result_sign = (lz == 4'd12) ? 1'b0 : sign_big;
    wire [10:0] result_mant_full = norm_sig[10:0]; // top of normalized = implicit 1 at bit 10
    wire [9:0]  result_mant = result_mant_full[9:0];
    // norm_exp valid if both unsigned not too small and not >= 31.
    wire        exp_overflow  = (norm_exp >= 6'd31);
    wire        exp_underflow = (norm_exp == 6'd0) || norm_exp[5];

    reg  [15:0] fp16_out;
    always @(*) begin
        if (a_is_nan || b_is_nan || (a_is_inf && b_is_inf && (s1 != s2))) begin
            fp16_out = 16'h7E00;   // canonical qNaN
        end else if (a_is_inf) begin
            fp16_out = {s1, 5'b11111, 10'b0};
        end else if (b_is_inf) begin
            fp16_out = {s2, 5'b11111, 10'b0};
        end else if (a_is_zero && b_is_zero) begin
            // -0 + -0 = -0; otherwise +0
            fp16_out = {s1 & s2, 15'b0};
        end else if (a_is_zero) begin
            fp16_out = acc_src2[15:0];
        end else if (b_is_zero) begin
            fp16_out = acc_src1[15:0];
        end else if (exp_overflow) begin
            fp16_out = {result_sign, 5'b11111, 10'b0};   // overflow -> inf
        end else if (exp_underflow) begin
            fp16_out = {result_sign, 15'b0};             // underflow -> signed zero (FTZ)
        end else begin
            fp16_out = {result_sign, norm_exp[4:0], result_mant};
        end
    end

    assign acc_result = op_match ? {16'b0, fp16_out} : 32'b0;

endmodule

`timescale 1ns / 1ps
// fp16_mul_unit.v
// Custom-0 accelerator: IEEE-754 binary16 floating-point multiplication.
//
// Bound to acc_op = 4'b0110 (FP16_MUL). Combinational result, single-cycle on
// the same contract as fp16_add_unit. The 11x11 significand multiplier is
// built from 11 conditional shifts + a 22-bit add tree (NO Verilog `*`).
//
// Format: 1 sign | 5 exponent | 10 mantissa (bias 15).
// Simplifications (acceptable for ISA-extension bonus, documented):
//   - Denormals are flushed to zero on input (FTZ).
//   - Rounding is round-toward-zero (truncation).
//   - NaN propagation: if either operand is NaN OR Inf*0, result is qNaN.
//   - Inf*finite => Inf with xor-sign.
//   - Result denormals are flushed to signed zero.

module fp16_mul_unit (
    input  wire        acc_valid,
    input  wire [3:0]  acc_op,
    input  wire [31:0] acc_src1,
    input  wire [31:0] acc_src2,
    output wire        acc_done,
    output wire [31:0] acc_result,
    output wire        acc_err
);

    localparam [3:0] FP16_MUL_OP = 4'b0110;

    wire op_match = acc_valid && (acc_op == FP16_MUL_OP);
    assign acc_done = op_match;
    assign acc_err  = 1'b0;

    // ---------------- Unpack ----------------
    wire        s1 = acc_src1[15];
    wire [4:0]  e1 = acc_src1[14:10];
    wire [9:0]  m1 = acc_src1[9:0];
    wire        s2 = acc_src2[15];
    wire [4:0]  e2 = acc_src2[14:10];
    wire [9:0]  m2 = acc_src2[9:0];

    wire a_is_zero = (e1 == 5'b00000);
    wire b_is_zero = (e2 == 5'b00000);
    wire a_is_inf  = (e1 == 5'b11111) && (m1 == 10'b0);
    wire b_is_inf  = (e2 == 5'b11111) && (m2 == 10'b0);
    wire a_is_nan  = (e1 == 5'b11111) && (m1 != 10'b0);
    wire b_is_nan  = (e2 == 5'b11111) && (m2 != 10'b0);

    wire [10:0] sig_a = {1'b1, m1};
    wire [10:0] sig_b = {1'b1, m2};

    wire result_sign = s1 ^ s2;

    // ---------------- Structural 11x11 shift-add multiplier ----------------
    // For each bit i of sig_b, conditionally add (sig_a << i) into the
    // 22-bit accumulator. This is fully combinational; no `*` is used.
    wire [21:0] pp [10:0];
    genvar gi;
    generate
        for (gi = 0; gi < 11; gi = gi + 1) begin : g_pp
            assign pp[gi] = sig_b[gi] ? ({11'b0, sig_a} << gi) : 22'h0;
        end
    endgenerate

    wire [21:0] prod = pp[0]  + pp[1]  + pp[2]  + pp[3]  +
                       pp[4]  + pp[5]  + pp[6]  + pp[7]  +
                       pp[8]  + pp[9]  + pp[10];

    // After multiplying two normalized 1.f forms, the product is in the range
    // [1.0, 4.0), so bit 21 or bit 20 of `prod` is the leading 1.

    // ---------------- Normalize + bias exponent ----------------
    // sum_exp = e1 + e2 - 15 (bias).
    // If prod[21] == 1 -> result mantissa = prod[20:11], sum_exp += 1.
    // Else (prod[20] == 1) -> result mantissa = prod[19:10].
    wire [6:0] exp_sum_raw = {2'b0, e1} + {2'b0, e2};   // up to 5'd30 + 5'd30 = 60
    wire signed [7:0] exp_unbiased =
        $signed({1'b0, exp_sum_raw}) - 8'sd15;

    wire        prod_top = prod[21];
    wire signed [7:0] norm_exp_s = exp_unbiased + (prod_top ? 8'sd1 : 8'sd0);
    wire [9:0]  norm_mant = prod_top ? prod[20:11] : prod[19:10];

    // ---------------- Overflow / underflow ----------------
    wire exp_overflow  = norm_exp_s >= 8'sd31;
    wire exp_underflow = norm_exp_s <= 8'sd0;   // FTZ: drop denormals to zero

    reg [15:0] fp16_out;
    always @(*) begin
        if (a_is_nan || b_is_nan ||
            (a_is_zero && b_is_inf) ||
            (a_is_inf && b_is_zero)) begin
            fp16_out = 16'h7E00;   // qNaN
        end else if (a_is_zero || b_is_zero) begin
            fp16_out = {result_sign, 15'b0};
        end else if (a_is_inf || b_is_inf) begin
            fp16_out = {result_sign, 5'b11111, 10'b0};
        end else if (exp_overflow) begin
            fp16_out = {result_sign, 5'b11111, 10'b0};
        end else if (exp_underflow) begin
            fp16_out = {result_sign, 15'b0};
        end else begin
            fp16_out = {result_sign, norm_exp_s[4:0], norm_mant};
        end
    end

    assign acc_result = op_match ? {16'b0, fp16_out} : 32'b0;

endmodule

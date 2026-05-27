`timescale 1ns / 1ps
// RV32M multiply/divide execution unit.
//
// The multiplier is implemented with the textbook shift-and-add algorithm so
// the design never relies on Verilog `*` operator (per project bonus rules
// against using `*` / `/` operators).
//
// Multiplier algorithm (32 cycles, magnitude only):
//   Start: accum_hi = 0, accum_lo = |multiplier|, multiplicand = |multiplicand|
//   Each cycle:
//     if accum_lo[0]: {carry, sum} = accum_hi + multiplicand   (33-bit add)
//     else          : {carry, sum} = {1'b0, accum_hi}
//     {accum_hi, accum_lo} = {carry, sum, accum_lo[31:1]}      (shift right by 1)
//   After 32 cycles: {accum_hi, accum_lo} == |op1| * |op2|
//   Then apply sign for signed product variants.
//
// Divider algorithm (32 cycles): standard restoring divider, unchanged.
//
// run_en gates state advancement so debug halt can freeze progress.

module mdu_unit (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        run_en,
    input  wire        mdu_valid,
    input  wire [2:0]  mdu_op,
    input  wire [31:0] src1,
    input  wire [31:0] src2,
    output wire        mdu_ready,
    output wire        mdu_done,
    output wire        mdu_busy,
    output reg  [31:0] mdu_result
);

    localparam MDU_MUL    = 3'b000;
    localparam MDU_MULH   = 3'b001;
    localparam MDU_MULHSU = 3'b010;
    localparam MDU_MULHU  = 3'b011;
    localparam MDU_DIV    = 3'b100;
    localparam MDU_DIVU   = 3'b101;
    localparam MDU_REM    = 3'b110;
    localparam MDU_REMU   = 3'b111;

    localparam ST_IDLE = 2'b00;
    localparam ST_MUL  = 2'b01;
    localparam ST_DIV  = 2'b10;
    localparam ST_DONE = 2'b11;

    // -------- operation classifiers --------
    wire op_is_mul = (mdu_op == MDU_MUL) ||
                     (mdu_op == MDU_MULH) ||
                     (mdu_op == MDU_MULHSU) ||
                     (mdu_op == MDU_MULHU);
    wire op_is_divrem = (mdu_op == MDU_DIV) ||
                        (mdu_op == MDU_DIVU) ||
                        (mdu_op == MDU_REM) ||
                        (mdu_op == MDU_REMU);
    wire op_is_signed_div = (mdu_op == MDU_DIV) || (mdu_op == MDU_REM);

    // ====================================================
    // State + result holding registers
    // ====================================================
    reg [1:0]  state;
    reg [2:0]  op_r;
    reg        done_r;
    reg [31:0] result_r;

    // ====================================================
    // Multiplier datapath (shift-and-add, no * operator)
    // ====================================================
    //
    // For MUL (low 32 bits), the low 32 bits of (a*b) are identical for signed,
    // unsigned, and signed*unsigned interpretations when operands are reinterpreted
    // bitwise. So MUL is computed as |a|*|b| with NO sign correction.
    //
    // For MULH   : signed   * signed   -> need sign correction
    // For MULHSU : signed   * unsigned -> only src1 sign affects the result sign
    // For MULHU  : unsigned * unsigned -> no sign correction

    wire mul_src1_signed_in = (mdu_op == MDU_MULH) || (mdu_op == MDU_MULHSU);
    wire mul_src2_signed_in = (mdu_op == MDU_MULH);

    wire src1_is_neg = mul_src1_signed_in && src1[31];
    wire src2_is_neg = mul_src2_signed_in && src2[31];

    wire [31:0] mul_a_mag_init = src1_is_neg ? (~src1 + 32'd1) : src1;
    wire [31:0] mul_b_mag_init = src2_is_neg ? (~src2 + 32'd1) : src2;

    // Whether the final 64-bit magnitude must be negated for the requested op.
    // (MUL low word never negated.)
    wire mul_result_neg_init = (mdu_op != MDU_MUL) && (src1_is_neg ^ src2_is_neg);

    reg        mul_result_neg_r;
    reg [31:0] mul_multiplicand_r;  // |a|, held constant during MUL
    reg [31:0] mul_accum_hi_r;
    reg [31:0] mul_accum_lo_r;      // initialized to |b|; shifts right into accum_hi
    reg [5:0]  mul_count_r;

    // Single combinational shift-and-add step
    wire [32:0] mul_add_lhs    = {1'b0, mul_accum_hi_r};
    wire [32:0] mul_add_rhs    = mul_accum_lo_r[0] ? {1'b0, mul_multiplicand_r} : 33'h0;
    wire [32:0] mul_sum_carry  = mul_add_lhs + mul_add_rhs;
    wire [31:0] mul_next_hi    = mul_sum_carry[32:1];   // shifted right by 1
    wire [31:0] mul_next_lo    = {mul_sum_carry[0], mul_accum_lo_r[31:1]};

    // Final 64-bit magnitude AFTER the LAST step
    wire [63:0] mul_final_mag      = {mul_next_hi, mul_next_lo};
    wire [63:0] mul_final_signed   = mul_result_neg_r ? (~mul_final_mag + 64'd1)
                                                       : mul_final_mag;

    // ====================================================
    // Divider datapath (restoring, unchanged algorithm)
    // ====================================================
    wire [31:0] src1_abs = (op_is_signed_div && src1[31]) ? (~src1 + 32'd1) : src1;
    wire [31:0] src2_abs = (op_is_signed_div && src2[31]) ? (~src2 + 32'd1) : src2;
    wire div_by_zero = (src2 == 32'h0000_0000);
    wire signed_overflow = (mdu_op == MDU_DIV || mdu_op == MDU_REM) &&
                           (src1 == 32'h8000_0000) &&
                           (src2 == 32'hFFFF_FFFF);

    reg [31:0] div_dividend_r;
    reg [31:0] div_divisor_r;
    reg [31:0] div_quotient_r;
    reg [32:0] div_remainder_r;
    reg [5:0]  div_count_r;
    reg        div_quotient_neg_r;
    reg        div_remainder_neg_r;

    wire [32:0] div_trial_remainder = {div_remainder_r[31:0], div_dividend_r[31]};
    wire        div_trial_ge = div_trial_remainder >= {1'b0, div_divisor_r};
    wire [32:0] div_next_remainder = div_trial_ge ?
                                       (div_trial_remainder - {1'b0, div_divisor_r}) :
                                       div_trial_remainder;
    wire [31:0] div_next_quotient = {div_quotient_r[30:0], div_trial_ge};
    wire [31:0] div_next_dividend = {div_dividend_r[30:0], 1'b0};
    wire [31:0] div_signed_quotient  = div_quotient_neg_r ?
                                          (~div_next_quotient + 32'd1) : div_next_quotient;
    wire [31:0] div_signed_remainder = div_remainder_neg_r ?
                                          (~div_next_remainder[31:0] + 32'd1) :
                                          div_next_remainder[31:0];

    // ====================================================
    // Outputs
    // ====================================================
    assign mdu_ready = (state == ST_IDLE);
    assign mdu_done  = done_r && run_en;
    assign mdu_busy  = (state == ST_MUL) || (state == ST_DIV) ||
                       (mdu_valid && (op_is_mul || op_is_divrem) &&
                        state == ST_IDLE && !done_r);

    always @(*) begin
        mdu_result = result_r;
    end

    // ====================================================
    // FSM
    // ====================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state               <= ST_IDLE;
            op_r                <= 3'b000;
            done_r              <= 1'b0;
            result_r            <= 32'h0000_0000;

            mul_result_neg_r    <= 1'b0;
            mul_multiplicand_r  <= 32'h0000_0000;
            mul_accum_hi_r      <= 32'h0000_0000;
            mul_accum_lo_r      <= 32'h0000_0000;
            mul_count_r         <= 6'd0;

            div_dividend_r      <= 32'h0000_0000;
            div_divisor_r       <= 32'h0000_0000;
            div_quotient_r      <= 32'h0000_0000;
            div_remainder_r     <= 33'h0;
            div_count_r         <= 6'd0;
            div_quotient_neg_r  <= 1'b0;
            div_remainder_neg_r <= 1'b0;
        end else if (run_en) begin
            case (state)
                ST_IDLE: begin
                    done_r <= 1'b0;
                    if (mdu_valid && op_is_mul) begin
                        op_r               <= mdu_op;
                        mul_multiplicand_r <= mul_a_mag_init;
                        mul_accum_hi_r     <= 32'h0000_0000;
                        mul_accum_lo_r     <= mul_b_mag_init;
                        mul_result_neg_r   <= mul_result_neg_init;
                        mul_count_r        <= 6'd32;
                        state              <= ST_MUL;
                    end else if (mdu_valid && op_is_divrem) begin
                        op_r <= mdu_op;
                        if (div_by_zero) begin
                            result_r <= ((mdu_op == MDU_DIV) || (mdu_op == MDU_DIVU)) ?
                                            32'hFFFF_FFFF : src1;
                            state    <= ST_DONE;
                            done_r   <= 1'b1;
                        end else if (signed_overflow) begin
                            result_r <= (mdu_op == MDU_DIV) ? 32'h8000_0000 : 32'h0000_0000;
                            state    <= ST_DONE;
                            done_r   <= 1'b1;
                        end else begin
                            div_dividend_r      <= src1_abs;
                            div_divisor_r       <= src2_abs;
                            div_quotient_r      <= 32'h0000_0000;
                            div_remainder_r     <= 33'h0;
                            div_count_r         <= 6'd32;
                            div_quotient_neg_r  <= op_is_signed_div && (src1[31] ^ src2[31]);
                            div_remainder_neg_r <= op_is_signed_div && src1[31];
                            state               <= ST_DIV;
                        end
                    end
                end

                // --------- 32-step shift-and-add multiplier ----------
                ST_MUL: begin
                    mul_accum_hi_r <= mul_next_hi;
                    mul_accum_lo_r <= mul_next_lo;
                    mul_count_r    <= mul_count_r - 6'd1;

                    if (mul_count_r == 6'd1) begin
                        // Final step: choose high or low word of signed final magnitude.
                        if (op_r == MDU_MUL)
                            result_r <= mul_final_signed[31:0];
                        else
                            result_r <= mul_final_signed[63:32];
                        state  <= ST_DONE;
                        done_r <= 1'b1;
                    end
                end

                // --------- 32-step restoring divider ----------
                ST_DIV: begin
                    div_dividend_r  <= div_next_dividend;
                    div_quotient_r  <= div_next_quotient;
                    div_remainder_r <= div_next_remainder;
                    div_count_r     <= div_count_r - 6'd1;

                    if (div_count_r == 6'd1) begin
                        if ((op_r == MDU_DIV) || (op_r == MDU_DIVU)) begin
                            result_r <= (op_r == MDU_DIV) ? div_signed_quotient :
                                                            div_next_quotient;
                        end else begin
                            result_r <= (op_r == MDU_REM) ? div_signed_remainder :
                                                            div_next_remainder[31:0];
                        end
                        state  <= ST_DONE;
                        done_r <= 1'b1;
                    end
                end

                ST_DONE: begin
                    state  <= ST_IDLE;
                    done_r <= 1'b0;
                end

                default: begin
                    state  <= ST_IDLE;
                    done_r <= 1'b0;
                end
            endcase
        end
    end

endmodule

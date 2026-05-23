`timescale 1ns / 1ps
// RV32M multiply/divide execution unit.
// Multiply operations complete combinationally. Divide/remainder operations use
// a 32-step restoring divider and obey run_en so debug halt can freeze progress.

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
    localparam ST_BUSY = 2'b01;
    localparam ST_DONE = 2'b10;

    wire signed [31:0] src1_s = src1;
    wire signed [31:0] src2_s = src2;

    wire signed [63:0] product_ss = $signed(src1_s) * $signed(src2_s);
    wire signed [63:0] product_su = $signed({{32{src1[31]}}, src1}) *
                                    $signed({32'b0, src2});
    wire [63:0] product_uu = src1 * src2;

    wire op_is_mul = (mdu_op == MDU_MUL) ||
                     (mdu_op == MDU_MULH) ||
                     (mdu_op == MDU_MULHSU) ||
                     (mdu_op == MDU_MULHU);
    wire op_is_divrem = (mdu_op == MDU_DIV) ||
                        (mdu_op == MDU_DIVU) ||
                        (mdu_op == MDU_REM) ||
                        (mdu_op == MDU_REMU);
    wire op_is_signed = (mdu_op == MDU_DIV) || (mdu_op == MDU_REM);

    reg [1:0] state;
    reg [2:0] div_op;
    reg [31:0] div_dividend;
    reg [31:0] div_divisor;
    reg [31:0] div_quotient;
    reg [32:0] div_remainder;
    reg [5:0] div_count;
    reg quotient_neg;
    reg remainder_neg;
    reg done_r;
    reg [31:0] div_result_r;

    wire [31:0] src1_abs = (op_is_signed && src1[31]) ? (~src1 + 32'd1) : src1;
    wire [31:0] src2_abs = (op_is_signed && src2[31]) ? (~src2 + 32'd1) : src2;
    wire div_by_zero = (src2 == 32'h0000_0000);
    wire signed_overflow = (mdu_op == MDU_DIV || mdu_op == MDU_REM) &&
                           (src1 == 32'h8000_0000) &&
                           (src2 == 32'hFFFF_FFFF);

    wire [32:0] trial_remainder = {div_remainder[31:0], div_dividend[31]};
    wire trial_ge = trial_remainder >= {1'b0, div_divisor};
    wire [32:0] next_remainder = trial_ge ?
                                  (trial_remainder - {1'b0, div_divisor}) :
                                  trial_remainder;
    wire [31:0] next_quotient = {div_quotient[30:0], trial_ge};
    wire [31:0] next_dividend = {div_dividend[30:0], 1'b0};
    wire [31:0] signed_quotient = quotient_neg ? (~next_quotient + 32'd1) : next_quotient;
    wire [31:0] signed_remainder = remainder_neg ? (~next_remainder[31:0] + 32'd1) :
                                                   next_remainder[31:0];

    assign mdu_ready = (state == ST_IDLE);
    assign mdu_done = (mdu_valid && run_en && op_is_mul) || (done_r && run_en);
    assign mdu_busy = (state == ST_BUSY) ||
                      (mdu_valid && op_is_divrem && (state != ST_DONE));

    always @(*) begin
        if (op_is_mul) begin
            case (mdu_op)
                MDU_MUL: begin
                    mdu_result = product_ss[31:0];
                end
                MDU_MULH: begin
                    mdu_result = product_ss[63:32];
                end
                MDU_MULHSU: begin
                    mdu_result = product_su[63:32];
                end
                MDU_MULHU: begin
                    mdu_result = product_uu[63:32];
                end
                default: begin
                    mdu_result = 32'h0000_0000;
                end
            endcase
        end else begin
            mdu_result = div_result_r;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= ST_IDLE;
            div_op <= 3'b000;
            div_dividend <= 32'h0000_0000;
            div_divisor <= 32'h0000_0000;
            div_quotient <= 32'h0000_0000;
            div_remainder <= 33'h0;
            div_count <= 6'd0;
            quotient_neg <= 1'b0;
            remainder_neg <= 1'b0;
            done_r <= 1'b0;
            div_result_r <= 32'h0000_0000;
        end else begin
            case (state)
                ST_IDLE: begin
                    done_r <= 1'b0;
                    if (run_en && mdu_valid && op_is_divrem) begin
                        div_op <= mdu_op;
                        if (div_by_zero) begin
                            div_result_r <= ((mdu_op == MDU_DIV) || (mdu_op == MDU_DIVU)) ?
                                            32'hFFFF_FFFF : src1;
                            state <= ST_DONE;
                            done_r <= 1'b1;
                        end else if (signed_overflow) begin
                            div_result_r <= (mdu_op == MDU_DIV) ? 32'h8000_0000 : 32'h0000_0000;
                            state <= ST_DONE;
                            done_r <= 1'b1;
                        end else begin
                            div_dividend <= src1_abs;
                            div_divisor <= src2_abs;
                            div_quotient <= 32'h0000_0000;
                            div_remainder <= 33'h0;
                            div_count <= 6'd32;
                            quotient_neg <= op_is_signed && (src1[31] ^ src2[31]);
                            remainder_neg <= op_is_signed && src1[31];
                            state <= ST_BUSY;
                        end
                    end
                end

                ST_BUSY: begin
                    if (run_en) begin
                        div_dividend <= next_dividend;
                        div_quotient <= next_quotient;
                        div_remainder <= next_remainder;
                        div_count <= div_count - 6'd1;

                        if (div_count == 6'd1) begin
                            if ((div_op == MDU_DIV) || (div_op == MDU_DIVU)) begin
                                div_result_r <= (div_op == MDU_DIV) ? signed_quotient : next_quotient;
                            end else begin
                                div_result_r <= (div_op == MDU_REM) ? signed_remainder :
                                                                    next_remainder[31:0];
                            end
                            state <= ST_DONE;
                            done_r <= 1'b1;
                        end
                    end
                end

                ST_DONE: begin
                    if (run_en) begin
                        state <= ST_IDLE;
                        done_r <= 1'b0;
                    end
                end

                default: begin
                    state <= ST_IDLE;
                    done_r <= 1'b0;
                end
            endcase
        end
    end

endmodule

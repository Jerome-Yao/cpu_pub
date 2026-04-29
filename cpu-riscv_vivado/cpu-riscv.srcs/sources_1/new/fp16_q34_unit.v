`timescale 1ns / 1ps
// fp16_q34_unit.v
// FP16Q-001: convert IEEE754 binary16 payload in acc_src1[15:0] to signed Q3.4

module fp16_q34_unit (
    input  wire        acc_valid,
    input  wire [3:0]  acc_op,
    input  wire [31:0] acc_src1,
    input  wire [31:0] acc_src2,
    output wire        acc_done,
    output wire [31:0] acc_result,
    output wire        acc_err
);

    localparam [3:0] FP16_Q34_OP = 4'b0100;

    wire op_match;
    wire sign_bit;
    wire [4:0] exp_field;
    wire [9:0] frac_field;
    wire is_zero;
    wire is_subnormal;
    wire is_inf;
    wire is_nan;
    wire is_special;
    wire [10:0] significand;

    reg [31:0] scaled_mag;
    reg [7:0] q34_value;
    reg q34_err;

    assign op_match = acc_valid && (acc_op == FP16_Q34_OP);
    assign sign_bit = acc_src1[15];
    assign exp_field = acc_src1[14:10];
    assign frac_field = acc_src1[9:0];
    assign is_zero = (exp_field == 5'b00000) && (frac_field == 10'b0);
    assign is_subnormal = (exp_field == 5'b00000) && (frac_field != 10'b0);
    assign is_inf = (exp_field == 5'b11111) && (frac_field == 10'b0);
    assign is_nan = (exp_field == 5'b11111) && (frac_field != 10'b0);
    assign is_special = is_inf || is_nan;
    assign significand = {1'b1, frac_field};

    always @(*) begin
        scaled_mag = 32'b0;
        q34_value = 8'b0;
        q34_err = 1'b0;

        if (is_nan) begin
            q34_value = 8'h00;
            q34_err = 1'b1;
        end else if (is_inf) begin
            q34_value = sign_bit ? 8'h80 : 8'h7F;
            q34_err = 1'b1;
        end else if (is_zero || is_subnormal) begin
            q34_value = 8'h00;
        end else begin
            if (exp_field >= 5'd21) begin
                scaled_mag = significand << (exp_field - 5'd21);
            end else begin
                scaled_mag = significand >> (5'd21 - exp_field);
            end

            if (!sign_bit) begin
                if (scaled_mag >= 32'd127) begin
                    q34_value = 8'h7F;
                end else begin
                    q34_value = scaled_mag[7:0];
                end
            end else begin
                if (scaled_mag >= 32'd128) begin
                    q34_value = 8'h80;
                end else if (scaled_mag == 32'd0) begin
                    q34_value = 8'h00;
                end else begin
                    q34_value = (~scaled_mag[7:0]) + 8'd1;
                end
            end
        end
    end

    assign acc_done = op_match;
    assign acc_result = op_match ? {24'b0, q34_value} : 32'b0;
    assign acc_err = op_match ? q34_err : 1'b0;

endmodule

`timescale 1ns / 1ps
// fp16_classify_unit.v
// FP16C-001: classify IEEE754 binary16 payload in acc_src1[15:0]

module fp16_classify_unit (
    input  wire        acc_valid,
    input  wire [3:0]  acc_op,
    input  wire [31:0] acc_src1,
    input  wire [31:0] acc_src2,
    output wire        acc_done,
    output wire [31:0] acc_result,
    output wire        acc_err
);

    localparam [3:0] FP16_CLASSIFY_OP = 4'b0011;

    wire op_match;
    wire [4:0] exp_field;
    wire [9:0] frac_field;
    reg  [2:0] class_code;

    assign op_match = acc_valid && (acc_op == FP16_CLASSIFY_OP);
    assign exp_field = acc_src1[14:10];
    assign frac_field = acc_src1[9:0];

    always @(*) begin
        if (exp_field == 5'b00000) begin
            class_code = (frac_field == 10'b0) ? 3'd0 : 3'd4;
        end else if (exp_field == 5'b11111) begin
            class_code = (frac_field == 10'b0) ? 3'd1 : 3'd2;
        end else begin
            class_code = 3'd3;
        end
    end

    assign acc_done = op_match;
    assign acc_result = op_match ? {29'b0, class_code} : 32'b0;
    assign acc_err = 1'b0;

endmodule

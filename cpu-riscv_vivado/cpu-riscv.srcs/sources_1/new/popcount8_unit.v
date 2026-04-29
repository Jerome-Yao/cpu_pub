`timescale 1ns / 1ps
// popcount8_unit.v
// POP8-001: count set bits in acc_src1[7:0]

module popcount8_unit (
    input  wire        acc_valid,
    input  wire [3:0]  acc_op,
    input  wire [31:0] acc_src1,
    input  wire [31:0] acc_src2,
    output wire        acc_done,
    output wire [31:0] acc_result,
    output wire        acc_err
);

    localparam [3:0] POP8_OP = 4'b0010;

    wire op_match;
    wire [3:0] popcount;

    assign op_match = acc_valid && (acc_op == POP8_OP);
    assign popcount = acc_src1[0] + acc_src1[1] + acc_src1[2] + acc_src1[3] +
                      acc_src1[4] + acc_src1[5] + acc_src1[6] + acc_src1[7];

    assign acc_done = op_match;
    assign acc_result = op_match ? {28'b0, popcount} : 32'b0;
    assign acc_err = 1'b0;

endmodule

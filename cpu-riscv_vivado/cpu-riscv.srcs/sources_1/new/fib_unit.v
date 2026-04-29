// fib_unit.v
// Fibonacci Accelerator Unit (FIB-001)
// Computes fib(n) for n <= 47, overflow for n > 47

`timescale 1ns / 1ps

module fib_unit (
    input wire        clk,
    input wire        rst_n,
    input wire        run_en,
    input wire        acc_valid,
    input wire [3:0]  acc_op,
    input wire [31:0] acc_src1,
    input wire [31:0] acc_src2,
    output reg        acc_done,
    output reg [31:0] acc_result,
    output reg        acc_err
);

    localparam FIB_OP = 4'b0001;

    localparam [1:0] IDLE    = 2'b00;
    localparam [1:0] CHECK   = 2'b01;
    localparam [1:0] COMPUTE = 2'b10;
    localparam [1:0] DONE    = 2'b11;

    reg [1:0]  state;
    reg [1:0]  next_state;
    reg [7:0]  n;
    reg [7:0]  counter;
    reg [31:0] fib_n;
    reg [31:0] fib_nm1;

    wire [7:0] n_in = acc_src1[7:0];
    wire overflow = (n_in > 8'd47);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= IDLE;
            n         <= 8'd0;
            counter   <= 8'd0;
            fib_n     <= 32'd0;
            fib_nm1   <= 32'd0;
            acc_done  <= 1'b0;
            acc_result <= 32'd0;
            acc_err   <= 1'b0;
        end else if (run_en) begin
            state <= next_state;
            case (state)
                IDLE: begin
                    n        <= n_in;
                    counter  <= 8'd2;
                    fib_n    <= 32'd1;
                    fib_nm1  <= 32'd0;
                    acc_done <= 1'b0;
                    acc_err  <= 1'b0;
                end
                CHECK: begin
                    if (overflow) begin
                        acc_result <= 32'hFFFF_FFFF;
                        acc_err   <= 1'b1;
                    end else if (n == 8'd0) begin
                        acc_result <= 32'd0;
                    end else if (n == 8'd1) begin
                        acc_result <= 32'd1;
                    end
                end
                COMPUTE: begin
                    if (counter <= n) begin
                        fib_nm1   <= fib_n;
                        fib_n     <= fib_n + fib_nm1;
                        counter   <= counter + 8'd1;
                    end else begin
                        acc_result <= fib_n;
                    end
                end
                DONE: begin
                    acc_done <= 1'b1;
                end
                default: begin
                    state <= IDLE;
                end
            endcase
        end
    end

    always @(*) begin
        next_state = state;
        case (state)
            IDLE: begin
                if (acc_valid && acc_op == FIB_OP)
                    next_state = CHECK;
            end
            CHECK: begin
                if (overflow || n == 8'd0 || n == 8'd1)
                    next_state = DONE;
                else
                    next_state = COMPUTE;
            end
            COMPUTE: begin
                if (counter > n)
                    next_state = DONE;
            end
            DONE: begin
                if (!acc_valid)
                    next_state = IDLE;
            end
            default: next_state = IDLE;
        endcase
    end

endmodule

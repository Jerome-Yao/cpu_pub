`timescale 1ns / 1ps
// ps2_rx.v
// PS/2 keyboard protocol receiver.
// - 2-flop synchroniser on ps2_clk and ps2_data for CDC
// - Falling-edge detection on synchronised ps2_clk
// - 11-bit shift register: [10]=stop, [9]=parity, [8:1]=data, [0]=start
// - Valid frame check: start==0, stop==1, odd parity over data+parity
// - key_valid is a single-cycle pulse

module ps2_rx (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        ps2_clk,
    input  wire        ps2_data,
    output wire [7:0]  keycode,
    output reg         key_valid
);

    // ── 2-flop synchronisers ──────────────────────────────────────
    reg ps2_clk_sync0,  ps2_clk_sync1;
    reg ps2_data_sync0, ps2_data_sync1;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ps2_clk_sync0  <= 1'b1;
            ps2_clk_sync1  <= 1'b1;
            ps2_data_sync0 <= 1'b1;
            ps2_data_sync1 <= 1'b1;
        end else begin
            ps2_clk_sync0  <= ps2_clk;
            ps2_clk_sync1  <= ps2_clk_sync0;
            ps2_data_sync0 <= ps2_data;
            ps2_data_sync1 <= ps2_data_sync0;
        end
    end

    // ── Falling-edge detection ────────────────────────────────────
    reg ps2_clk_prev;
    wire ps2_clk_falling;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            ps2_clk_prev <= 1'b1;
        else
            ps2_clk_prev <= ps2_clk_sync1;
    end

    assign ps2_clk_falling = ps2_clk_prev && !ps2_clk_sync1;

    // ── FSM ───────────────────────────────────────────────────────
    localparam IDLE    = 2'd0;
    localparam RECEIVE = 2'd1;
    localparam DONE    = 2'd2;

    reg [1:0]  state;
    reg [10:0] shift_reg;      // [10]=stop [9]=parity [8:1]=data [0]=start
    reg [3:0]  bit_count;
    reg [7:0]  keycode_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= IDLE;
            shift_reg   <= 11'd0;
            bit_count   <= 4'd0;
            keycode_reg <= 8'd0;
            key_valid   <= 1'b0;
        end else begin
            key_valid <= 1'b0;   // default: single-cycle pulse

            case (state)
                IDLE: begin
                    // Start bit: ps2_clk falling while ps2_data is low
                    if (ps2_clk_falling && !ps2_data_sync1) begin
                        shift_reg <= {ps2_data_sync1, shift_reg[10:1]};
                        bit_count <= 4'd1;
                        state     <= RECEIVE;
                    end
                end

                RECEIVE: begin
                    if (ps2_clk_falling) begin
                        shift_reg <= {ps2_data_sync1, shift_reg[10:1]};
                        if (bit_count == 4'd10) begin
                            state <= DONE;
                        end else begin
                            bit_count <= bit_count + 4'd1;
                        end
                    end
                end

                DONE: begin
                    // Check: start==0, stop==1, odd parity over data[7:0]+parity
                    if (!shift_reg[0] && shift_reg[10] && (^shift_reg[9:1])) begin
                        keycode_reg <= shift_reg[8:1];
                        key_valid   <= 1'b1;
                    end
                    state     <= IDLE;
                    bit_count <= 4'd0;
                end

                default: begin
                    state     <= IDLE;
                    bit_count <= 4'd0;
                end
            endcase
        end
    end

    assign keycode = keycode_reg;

endmodule

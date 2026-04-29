`timescale 1ns / 1ps
// LSU - Load Store Unit
// Handles memory address generation, load/store handshake, and alignment checking
// Protocol: valid/ready handshake with dmem

module lsu(
    input         clk,
    input         rst_n,
    input         lsu_valid,      // LSU request valid
    input         is_load,        // Load operation
    input         is_store,       // Store operation
    input  [2:0]  funct3,         // Width/sign mode
    input  [31:0] addr_base,     // Base address
    input  [31:0] addr_offs,     // Offset address
    input  [31:0] store_data,    // Data to store
    input  [31:0] dmem_rdata,    // Memory read data
    input         dmem_ready,     // Memory ready
    output reg    lsu_done,       // Operation complete
    output wire   lsu_stall,      // Active high while waiting for memory response
    output reg [31:0] load_result, // Loaded data
    output        dmem_valid,    // Memory request valid
    output        dmem_we,       // Memory write enable
    output [31:0] dmem_addr,     // Memory address
    output [31:0] dmem_wdata     // Memory write data
);

    // Effective address calculation (combinational)
    wire [31:0] req_addr_now;
    assign req_addr_now = addr_base + addr_offs;

    // Misaligned access detection depends on access width.
    wire misaligned;
    assign misaligned =
        (((is_load || is_store) && (funct3 == 3'b001 || funct3 == 3'b101)) && req_addr_now[0]) ||
        (((is_load || is_store) && funct3 == 3'b010) && (req_addr_now[1:0] != 2'b00));

    // Transaction grants
    wire grant_load;
    wire grant_store;

    assign grant_load = lsu_valid & is_load & ~misaligned;
    assign grant_store = lsu_valid & is_store & ~misaligned;

    // FSM states
    localparam IDLE = 1'b0;
    localparam ACT  = 1'b1;  // Wait for memory response

    reg state;
    reg next_state;
    reg [31:0] hold_addr;
    reg [31:0] hold_wdata;
    reg        hold_is_load;
    reg        hold_is_store;
    reg        hold_misaligned;
    reg [2:0]  hold_funct3;

    wire req_valid_now;
    assign req_valid_now = grant_load | grant_store;

    wire use_hold_req;
    assign use_hold_req = (state == ACT);

    assign dmem_valid = use_hold_req ? (hold_is_load || hold_is_store) : req_valid_now;
    assign dmem_we = use_hold_req ? hold_is_store : grant_store;
    assign dmem_addr = use_hold_req ? hold_addr : req_addr_now;
    assign lsu_stall = (req_valid_now && !dmem_ready) || ((state == ACT) && !dmem_ready);

    wire [31:0] active_addr;
    wire [2:0]  active_funct3;
    wire [7:0]  selected_byte;
    wire [15:0] selected_half;
    wire [31:0] load_result_decoded;
    wire [31:0] active_store_data;
    wire [31:0] store_result_merged;

    assign active_addr = use_hold_req ? hold_addr : req_addr_now;
    assign active_funct3 = use_hold_req ? hold_funct3 : funct3;
    assign active_store_data = use_hold_req ? hold_wdata : store_data;

    assign selected_byte =
        (active_addr[1:0] == 2'b00) ? dmem_rdata[7:0] :
        (active_addr[1:0] == 2'b01) ? dmem_rdata[15:8] :
        (active_addr[1:0] == 2'b10) ? dmem_rdata[23:16] :
                                      dmem_rdata[31:24];

    assign selected_half = active_addr[1] ? dmem_rdata[31:16] : dmem_rdata[15:0];

    assign load_result_decoded =
        (active_funct3 == 3'b000) ? {{24{selected_byte[7]}}, selected_byte} :
        (active_funct3 == 3'b001) ? {{16{selected_half[15]}}, selected_half} :
        (active_funct3 == 3'b010) ? dmem_rdata :
        (active_funct3 == 3'b100) ? {24'h0, selected_byte} :
        (active_funct3 == 3'b101) ? {16'h0, selected_half} :
                                    32'h0000_0000;

    assign store_result_merged =
        (active_funct3 == 3'b000) ?
            ((active_addr[1:0] == 2'b00) ? {dmem_rdata[31:8], active_store_data[7:0]} :
             (active_addr[1:0] == 2'b01) ? {dmem_rdata[31:16], active_store_data[7:0], dmem_rdata[7:0]} :
             (active_addr[1:0] == 2'b10) ? {dmem_rdata[31:24], active_store_data[7:0], dmem_rdata[15:0]} :
                                            {active_store_data[7:0], dmem_rdata[23:0]}) :
        (active_funct3 == 3'b001) ?
            (active_addr[1] ? {active_store_data[15:0], dmem_rdata[15:0]} :
                              {dmem_rdata[31:16], active_store_data[15:0]}) :
        active_store_data;

    assign dmem_wdata = (use_hold_req ? hold_is_store : grant_store) ? store_result_merged
                                                                      : active_store_data;

    // State transition logic
    always @(*) begin
        case (state)
            IDLE: begin
                if (lsu_valid & misaligned) begin
                    next_state = IDLE;
                end else if (req_valid_now & dmem_ready) begin
                    next_state = IDLE;
                end else if (req_valid_now & ~dmem_ready) begin
                    next_state = ACT;
                end else begin
                    next_state = IDLE;
                end
            end
            ACT: begin
                if (dmem_ready) begin
                    next_state = IDLE;
                end else begin
                    next_state = ACT;
                end
            end
            default: next_state = IDLE;
        endcase
    end

    // State register - updates on clock edge
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            hold_addr <= 32'h0;
            hold_wdata <= 32'h0;
            hold_is_load <= 1'b0;
            hold_is_store <= 1'b0;
            hold_misaligned <= 1'b0;
            hold_funct3 <= 3'b000;
        end else begin
            state <= next_state;
            if ((state == IDLE) && lsu_valid && misaligned) begin
                hold_addr <= req_addr_now;
                hold_wdata <= store_data;
                hold_is_load <= is_load;
                hold_is_store <= is_store;
                hold_misaligned <= 1'b1;
                hold_funct3 <= funct3;
            end else if ((state == IDLE) && req_valid_now && !misaligned) begin
                hold_addr <= req_addr_now;
                hold_wdata <= store_data;
                hold_is_load <= is_load;
                hold_is_store <= is_store;
                hold_misaligned <= 1'b0;
                hold_funct3 <= funct3;
            end else if ((state == ACT) && dmem_ready) begin
                hold_addr <= 32'h0;
                hold_wdata <= 32'h0;
                hold_is_load <= 1'b0;
                hold_is_store <= 1'b0;
                hold_misaligned <= 1'b0;
                hold_funct3 <= 3'b000;
            end
        end
    end

    // Output logic - purely combinational based on state
    wire misaligned_done;
    assign misaligned_done = lsu_valid & misaligned;

    always @(*) begin
        lsu_done = 1'b0;
        load_result = 32'h0;

        case (state)
            IDLE: begin
                if (misaligned_done) begin
                    lsu_done = 1'b1;
                    load_result = 32'h0;
                end else if (grant_load & dmem_ready) begin
                    lsu_done = 1'b1;
                    load_result = load_result_decoded;
                end else if (grant_store & dmem_ready) begin
                    lsu_done = 1'b1;
                end
            end
            ACT: begin
                if (dmem_ready) begin
                    lsu_done = 1'b1;
                    if (hold_is_load) begin
                        load_result = load_result_decoded;
                    end
                end
            end
            default: begin
                lsu_done = 1'b0;
            end
        endcase
    end

endmodule

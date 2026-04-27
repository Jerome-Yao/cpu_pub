// LSU - Load Store Unit
// Handles memory address generation, load/store handshake, and alignment checking
// Protocol: valid/ready handshake with dmem

module lsu(
    input         clk,
    input         rst_n,
    input         lsu_valid,      // LSU request valid
    input         is_load,        // Load operation
    input         is_store,       // Store operation
    input  [31:0] addr_base,     // Base address
    input  [31:0] addr_offs,     // Offset address
    input  [31:0] store_data,    // Data to store
    input  [31:0] dmem_rdata,    // Memory read data
    input         dmem_ready,     // Memory ready
    output reg    lsu_done,       // Operation complete
    output reg[31:0] load_result, // Loaded data
    output        dmem_valid,    // Memory request valid
    output        dmem_we,       // Memory write enable
    output [31:0] dmem_addr,     // Memory address
    output [31:0] dmem_wdata     // Memory write data
);

    // Effective address calculation (combinational)
    assign dmem_addr = addr_base + addr_offs;

    // Misaligned access detection: address must be word-aligned
    wire misaligned;
    assign misaligned = (dmem_addr[1:0] != 2'b00);

    // Transaction grants
    wire grant_load;
    wire grant_store;

    assign grant_load = lsu_valid & is_load & ~misaligned;
    assign grant_store = lsu_valid & is_store & ~misaligned;

    // Memory request valid: when we have a valid access and memory is ready
    assign dmem_valid = (grant_load | grant_store) & dmem_ready;

    // Memory write enable: store operations only
    assign dmem_we = grant_store & dmem_ready;

    // Memory write data
    assign dmem_wdata = store_data;

    // FSM states
    localparam IDLE = 2'b00;
    localparam ACT  = 2'b01;  // Wait for memory response
    localparam DONE = 2'b10;

    reg [1:0] state;
    reg [1:0] next_state;

    // State transition logic
    always @(*) begin
        case (state)
            IDLE: begin
                if (lsu_valid & misaligned) begin
                    next_state = DONE;  // Misaligned - complete immediately
                end else if (lsu_valid & ~misaligned & dmem_ready) begin
                    next_state = DONE;  // Immediate completion when ready
                end else if (lsu_valid & ~misaligned & ~dmem_ready) begin
                    next_state = ACT;   // Wait for memory
                end else begin
                    next_state = IDLE;
                end
            end
            ACT: begin
                if (dmem_ready) begin
                    next_state = DONE;
                end else begin
                    next_state = ACT;
                end
            end
            DONE: begin
                next_state = IDLE;
            end
            default: next_state = IDLE;
        endcase
    end

    // State register - updates on clock edge
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end

    // Output logic - combinational based on state
    // Misaligned access completes immediately without clock transition
    wire misaligned_done;
    assign misaligned_done = lsu_valid & misaligned;

    always @(*) begin
        lsu_done = 1'b0;
        load_result = 32'h0;

        case (state)
            IDLE: begin
                lsu_done = misaligned_done;  // Misaligned completes combinatorially
            end
            ACT: begin
                lsu_done = 1'b0;
            end
            DONE: begin
                lsu_done = 1'b1;
                if (misaligned) begin
                    load_result = 32'h0;  // Return 0 for misaligned
                end else if (is_load) begin
                    load_result = dmem_rdata;
                end
            end
            default: begin
                lsu_done = 1'b0;
            end
        endcase
    end

    // Load result capture on clock edge when entering DONE from ACT
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            load_result <= 32'h0;
        end else if (state == ACT & dmem_ready) begin
            // Capture data when memory acknowledges
            load_result <= dmem_rdata;
        end else if (state == DONE & misaligned) begin
            load_result <= 32'h0;
        end
    end

endmodule

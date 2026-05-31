`timescale 1ns / 1ps
// ============================================================================
// lsu.v — Load/Store 单元 (Load-Store Unit)
// ============================================================================
// 【语义合同 / Semantic Contract】
//   输入 : lsu_valid         — LSU 请求有效
//          is_load           — Load 操作标志
//          is_store          — Store 操作标志
//          funct3[2:0]       — 宽度/符号模式 (000=LB, 001=LH, 010=LW, 100=LBU, 101=LHU)
//          addr_base[31:0]   — 基址 (在 single_cycle_core 里连 rs1_val)
//          addr_offs[31:0]   — 偏移 (在 single_cycle_core 里连 imm_out)
//          store_data[31:0]  — 存储数据 (rs2_val)
//          dmem_rdata[31:0]  — 数据内存读出
//          dmem_ready        — 数据内存就绪
//   输出 : lsu_done          — 操作完成
//          lsu_stall         — 忙停信号 (→ core stall_if)
//          load_result[31:0] — Load 数据 (已做符号/零扩展 + 字节/半字选择)
//          dmem_valid/we/addr/wdata — 数据内存接口
//   语义 : 处理 load 和 store 操作，含:
//          - 地址计算: req_addr = addr_base + addr_offs
//          - 地址对齐检查 (misaligned detection)
//          - valid/ready 握手协议 (支持 dmem 反压)
//          - Load: 从 dmem_rdata 按 funct3 提取/扩展正确宽度的数据
//          - Store: 按 funct3 合并写入数据 (byte/halfword/word)
//          - FSM: IDLE ↔ ACT (等 dmem_ready)
//
// 【地址接口 — 关键连线】
//   在 single_cycle_core 里的 LSU 实例化:
//     .addr_base (rs1_val)     ← ★ 基址 = rs1
//     .addr_offs (imm_out)     ← ★ 偏移 = 立即数
//   地址 = rs1_val + imm_out (标准 RV32I load/store)
//
//   如果新指令需要不同的地址计算 (如 rs2*4 做偏移):
//   → 在 single_cycle_core 的 LSU 连线处加 mux
//   示例: .addr_offs = is_lwx ? (rs2_val << 2) : imm_out;
//
// 【什么时候改 / When to modify】
//   - 新 load/store 宽度/符号模式 → controller 加 funct3 case
//   - 地址计算方式不同 → 改 single_cycle_core 里的 LSU 连线, 不改 LSU 本体
//   - LSU 本身一般是稳定的，不需要直接改
// ============================================================================
// Handles memory address generation, load/store handshake, and alignment checking
// Protocol: valid/ready handshake with dmem

module lsu(
    input         clk,
    input         rst_n,
    input         lsu_valid,      // LSU request valid
    input         is_load,        // Load operation
    input         is_store,       // Store operation
    input  [2:0]  funct3,         // Width/sign mode
    input  [31:0] addr_base,     // Base address (rs1_val in single_cycle_core)
    input  [31:0] addr_offs,     // Offset address (imm_out in single_cycle_core)
    input  [31:0] store_data,    // Data to store (rs2_val)
    input  [31:0] dmem_rdata,    // Memory read data
    input         dmem_ready,     // Memory ready
    output reg    lsu_done,       // Operation complete
    output wire   lsu_stall,      // Active high while waiting for memory response
    output reg [31:0] load_result, // Loaded data (sign/zero extended)
    output        dmem_valid,    // Memory request valid
    output        dmem_we,       // Memory write enable
    output [31:0] dmem_addr,     // Memory address
    output [31:0] dmem_wdata     // Memory write data
);

    // Effective address calculation (combinational)
    // ★ addr = base + offset
    wire [31:0] req_addr_now;
    assign req_addr_now = addr_base + addr_offs;

    // Misaligned access detection depends on access width.
    // - halfword (funct3=001/101): addr[0] must be 0
    // - word (funct3=010): addr[1:0] must be 00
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
    localparam ACT  = 1'b1;  // Wait for memory response (dmem_ready)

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

    // dmem interface — use held values during ACT state
    assign dmem_valid = use_hold_req ? (hold_is_load || hold_is_store) : req_valid_now;
    assign dmem_we    = use_hold_req ? hold_is_store                    : grant_store;
    assign dmem_addr  = use_hold_req ? hold_addr                       : req_addr_now;
    assign lsu_stall  = (req_valid_now && !dmem_ready) || ((state == ACT) && !dmem_ready);

    wire [31:0] active_addr;
    wire [2:0]  active_funct3;
    wire [7:0]  selected_byte;
    wire [15:0] selected_half;
    wire [31:0] load_result_decoded;
    wire [31:0] active_store_data;
    wire [31:0] store_result_merged;

    assign active_addr    = use_hold_req ? hold_addr    : req_addr_now;
    assign active_funct3  = use_hold_req ? hold_funct3  : funct3;
    assign active_store_data = use_hold_req ? hold_wdata : store_data;

    // Byte selection based on addr[1:0] for LB/LBU
    assign selected_byte =
        (active_addr[1:0] == 2'b00) ? dmem_rdata[7:0]  :
        (active_addr[1:0] == 2'b01) ? dmem_rdata[15:8] :
        (active_addr[1:0] == 2'b10) ? dmem_rdata[23:16] :
                                      dmem_rdata[31:24];

    // Halfword selection based on addr[1] for LH/LHU
    assign selected_half = active_addr[1] ? dmem_rdata[31:16] : dmem_rdata[15:0];

    // Load result decoding: sign/zero extend based on funct3
    // funct3: 000=LB(sign), 001=LH(sign), 010=LW, 100=LBU(zero), 101=LHU(zero)
    assign load_result_decoded =
        (active_funct3 == 3'b000) ? {{24{selected_byte[7]}}, selected_byte} :
        (active_funct3 == 3'b001) ? {{16{selected_half[15]}}, selected_half} :
        (active_funct3 == 3'b010) ? dmem_rdata :
        (active_funct3 == 3'b100) ? {24'h0, selected_byte} :
        (active_funct3 == 3'b101) ? {16'h0, selected_half} :
                                    32'h0000_0000;

    // Store data merging: for SB/SH, merge byte/halfword into existing word
    assign store_result_merged =
        (active_funct3 == 3'b000) ?
            ((active_addr[1:0] == 2'b00) ? {dmem_rdata[31:8], active_store_data[7:0]} :
             (active_addr[1:0] == 2'b01) ? {dmem_rdata[31:16], active_store_data[7:0], dmem_rdata[7:0]} :
             (active_addr[1:0] == 2'b10) ? {dmem_rdata[31:24], active_store_data[7:0], dmem_rdata[15:0]} :
                                            {active_store_data[7:0], dmem_rdata[23:0]}) :
        (active_funct3 == 3'b001) ?
            (active_addr[1] ? {active_store_data[15:0], dmem_rdata[15:0]} :
                              {dmem_rdata[31:16], active_store_data[15:0]}) :
        active_store_data;   // SW: write full word

    assign dmem_wdata = (use_hold_req ? hold_is_store : grant_store) ? store_result_merged
                                                                       : active_store_data;

    // State transition logic (combinational)
    always @(*) begin
        case (state)
            IDLE: begin
                if (lsu_valid & misaligned) begin
                    // Misaligned access: done immediately with error (load_result=0)
                    next_state = IDLE;
                end else if (req_valid_now & dmem_ready) begin
                    // Memory responds immediately → single-cycle transaction
                    next_state = IDLE;
                end else if (req_valid_now & ~dmem_ready) begin
                    // Memory not ready → enter ACT to wait
                    next_state = ACT;
                end else begin
                    next_state = IDLE;
                end
            end
            ACT: begin
                if (dmem_ready) begin
                    // Memory responded → done
                    next_state = IDLE;
                end else begin
                    // Keep waiting
                    next_state = ACT;
                end
            end
            default: next_state = IDLE;
        endcase
    end

    // State register + hold registers (clocked)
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

    // Output logic — purely combinational based on state
    wire misaligned_done;
    assign misaligned_done = lsu_valid & misaligned;

    always @(*) begin
        lsu_done = 1'b0;
        load_result = 32'h0;

        case (state)
            IDLE: begin
                if (misaligned_done) begin
                    // Misaligned: done immediately with load_result=0
                    lsu_done = 1'b1;
                    load_result = 32'h0;
                end else if (grant_load & dmem_ready) begin
                    // Load completed in single cycle
                    lsu_done = 1'b1;
                    load_result = load_result_decoded;
                end else if (grant_store & dmem_ready) begin
                    // Store completed in single cycle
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

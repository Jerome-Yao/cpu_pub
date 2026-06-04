`timescale 1ns / 1ps
// ============================================================================
// fetch_unit.v — 取指单元 (Instruction Fetch Unit)
// ============================================================================
// 【语义合同 / Semantic Contract】
//   输入 : clk, rst_n
//          fetch_en         — 取指使能 (受 debug_halt/debug_step/模式控制)
//          redirect_valid   — 跳转/分支/trap 重定向有效
//          redirect_pc      — 重定向目标 PC
//          stall_if         — 暂停取指 (LSU/ACC/MDU 未完成时)
//          flush_if         — 冲刷取指
//   输出 : pc_if[31:0]      — 当前 PC (指令地址)
//          instr_valid_if   — 当前拍取指有效
//          imem_addr[31:0]  — 指令内存地址 (= pc_if)
//   语义 : 每拍 PC 加 4 (顺序取 32-bit 指令)，除非:
//          - redirect_valid=1 → PC ← redirect_pc (跳转/分支/trap)
//          - stall_if=1     → PC 保持 (等待 LSU/ACC/MDU)
//          - rst_n=0        → PC = 0x0000_0000
//
// 【什么时候改 / When to modify】
//   ★ 基本不动。新指令再怪，只要还是 32-bit 顺序取指，fetch 就不用改。
//   仅在以下情况需要改:
//   - 指令宽度不是 32-bit (如 16-bit 压缩指令) → 改 PC 增量
//   - 需要支持非 4 字节对齐的取指
//   - 需要分支预测 (流水线)
// ============================================================================
// Handles PC updates, redirects, stalls, and flushes for RISC-V CPU
//
// PC Update Priority (high to low):
//   1. Reset (rst_n=0)        → PC = 0x0000_0000
//   2. Redirect (redirect_valid=1) → PC = redirect_pc
//   3. Stall (stall_if=1)     → PC holds
//   4. Normal                 → PC = PC + 4

module fetch_unit (
    input wire clk,
    input wire rst_n,

    // Control signals
    input wire fetch_en,
    input wire redirect_valid,
    input wire [31:0] redirect_pc,
    input wire stall_if,
    input wire flush_if,

    // Outputs
    output reg [31:0] pc_if,
    output wire instr_valid_if,
    output wire [31:0] imem_addr
);

    // PC update logic — 时序逻辑
    // 优先级: reset > redirect > stall > normal increment
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // 复位: PC 归零
            pc_if <= 32'h0000_0000;
        end else if (redirect_valid) begin
            // 跳转/分支/trap: PC 跳转到目标地址
            pc_if <= redirect_pc;
        end else if (!stall_if && fetch_en) begin
            // 正常取指: PC += 4 (32-bit 指令, 4 字节对齐)
            pc_if <= pc_if + 32'd4;
        end
        // else: stall 或 fetch_en=0 时 PC 保持不变
    end

    // imem 地址 = 当前 PC
    assign imem_addr = pc_if;

    // 组合逻辑: fetch_en=1 时指令有效 (单周期核无流水线启动延迟)
    assign instr_valid_if = fetch_en;

endmodule

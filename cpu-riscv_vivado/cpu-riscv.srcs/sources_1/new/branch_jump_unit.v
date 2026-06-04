`timescale 1ns / 1ps
// ============================================================================
// branch_jump_unit.v — 分支跳转单元 (Branch and Jump Unit)
// ============================================================================
// 【语义合同 / Semantic Contract】
//   输入 : pc_curr[31:0]     — 当前 PC
//          rs1_val[31:0]     — rs1 寄存器值 (JALR 用)
//          imm_i[31:0]       — I-type 立即数 (JALR 偏移)
//          imm_b[31:0]       — B-type 立即数 (分支偏移)
//          imm_j[31:0]       — J-type 立即数 (JAL 偏移)
//          is_branch         — 是否分支指令 (B-type)
//          is_jal            — 是否 JAL
//          is_jalr           — 是否 JALR
//          branch_taken      — 分支条件是否满足 (在 single_cycle_core 里算)
//   输出 : redirect_pc[31:0] — 重定向目标 PC
//          redirect_valid    — 是否需要重定向
//          link_pc[31:0]     — 链接地址 (PC+4, 用于 JAL/JALR 写回)
//   语义 : 计算跳转/分支的目标地址和链接地址。纯组合逻辑。
//          - JAL:    redirect_pc = pc_curr + imm_j
//          - JALR:   redirect_pc = (rs1_val + imm_i) & ~1 (bit0 强制 0)
//          - Branch: redirect_pc = pc_curr + imm_b (仅当 branch_taken=1)
//          - Link:   link_pc = pc_curr + 4 (JAL/JALR 的返回地址)
//
// 【redirect 最终优先级】
//   本模块产生 bju_redirect_valid/bju_redirect_pc。
//   在 single_cycle_core 里有更高优先级的 redirect:
//     redirect_valid = trap_pulse || mret_pulse || bju_redirect_valid;
//     redirect_pc    = trap_pulse ? mtvec_q :
//                      mret_pulse ? mepc_q  :
//                                   bju_redirect_pc;
//   所以 trap(ecall) > mret > branch/jump
//
// 【什么时候改 / When to modify】
//   基本不动。除非老师要求支持新的跳转模式 (如条件跳转链接、间接分支等)。
//   如果要改 PC → 可能涉及 redirect 链路的修改 (中等复杂度)。
// ============================================================================
// Calculates branch/jump targets and link addresses for RISC-V CPU
//
// Function: Combinational redirect target generation for JAL, JALR, and branch-compare
// - JAL:   redirect_pc = pc_curr + imm_j
// - JALR:  redirect_pc = (rs1_val + imm_i) & ~1  (bit0 forced to 0 per RISCV spec)
// - Branch:redirect_pc = pc_curr + imm_b (only when is_branch && branch_taken)
// - Link:  link_pc = pc_curr + 4 (for both jal and jalr)

module branch_jump_unit (
    input  wire [31:0] pc_curr,
    input  wire [31:0] rs1_val,
    input  wire [31:0] imm_i,          // I-type immediate (for JALR)
    input  wire [31:0] imm_b,          // B-type immediate (for branch)
    input  wire [31:0] imm_j,          // J-type immediate (for JAL)
    input  wire        is_branch,
    input  wire        is_jal,
    input  wire        is_jalr,
    input  wire        branch_taken,   // Pre-computed in single_cycle_core

    output reg  [31:0] redirect_pc,
    output reg         redirect_valid,
    output reg  [31:0] link_pc
);

    // JAL target: pc + J-type immediate (21-bit, sign-extended by imm_gen)
    wire [31:0] jal_target;
    assign jal_target = pc_curr + imm_j;

    // JALR target: (rs1 + I-type immediate) with bit0 masked to 0
    // bit0 强制 0 是为了 2 字节对齐 (RISCV spec 要求)
    wire [31:0] jalr_target;
    assign jalr_target = {rs1_val + imm_i} & 32'hFFFF_FFFE;

    // Branch target: pc + B-type immediate (13-bit, bit0 always 0 in imm_gen)
    wire [31:0] branch_target;
    assign branch_target = pc_curr + imm_b;

    // Link address is always pc + 4 for both jal and jalr
    wire [31:0] link_addr;
    assign link_addr = pc_curr + 32'd4;

    // ★ Combinational redirect logic — 优先级: JAL > JALR > Branch
    always @(*) begin
        if (is_jal) begin
            redirect_valid = 1'b1;
            redirect_pc = jal_target;
        end else if (is_jalr) begin
            redirect_valid = 1'b1;
            redirect_pc = jalr_target;
        end else if (is_branch && branch_taken) begin
            redirect_valid = 1'b1;
            redirect_pc = branch_target;
        end else begin
            redirect_valid = 1'b0;
            redirect_pc = 32'h0;
        end
    end

    // ★ Link PC: JAL 和 JALR 都需要写回 PC+4 到 rd
    always @(*) begin
        if (is_jal || is_jalr) begin
            link_pc = link_addr;
        end else begin
            link_pc = 32'h0;
        end
    end

endmodule

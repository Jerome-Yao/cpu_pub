`timescale 1ns / 1ps
// ============================================================================
// Decode Unit - 指令字段提取（纯组合逻辑）
// ============================================================================
//
// 【模块作用】
//   把 32-bit 指令 `instr` 按 RV32I 字段位置切成 opcode/rd/rs1/rs2/funct3/funct7
//   还输出一个 imm_sel 告诉 imm_gen "用哪种立即数格式"
//
// 【输入】
//   instr        — 当前要执行的 32-bit 指令（来自 imem_rdata）
//   instr_valid  — 这一拍取指是否有效（来自 fetch_unit 的 fetch_en）
//
// 【输出】
//   dec_valid    — 解码是否成功（opcode 在已知 case 里 = 1）
//   opcode/rd_idx/rs1_idx/rs2_idx/funct3/funct7 — 切出来的字段
//   imm_sel      — 立即数格式选择（送给 imm_gen.v）
//                  3'b000: I-type (addi/jalr/lw 等，imm 在 [31:20])
//                  3'b001: S-type (sw/sh/sb，imm 拼接)
//                  3'b010: B-type (beq/bne，imm 拼接)
//                  3'b011: U-type (lui/auipc，imm 在 [31:12])
//                  3'b100: J-type (jal，imm 拼接)
//   情况 A: 老师给的 opcode 已经在下面 case 列表里（很常见）
//          → 不用动这个文件，去改 controller.v 加 funct3/funct7 分支即可
//   情况 B: 老师给的 opcode 是全新的（比如自定义 8-bit opcode）
//          → 在 case (instr[6:0]) 外面加一个 if 分支（位切片可以任意改）
//          → 例：if (instr[31:28] == 4'h5) begin
//                  opcode  = 7'b1111111;          // 内部唯一标识
//                  rd_idx  = {1'b0, instr[27:24]}; // 4-bit 寄存器号补 0
//                  rs1_idx = {1'b0, instr[23:20]};
//                  ...
//                  dec_valid = 1'b1;
//                end
//   情况 C: 立即数布局非 5 种标准格式
//          → 在 imm_gen.v 加新 imm_sel case，这里同步发新的 imm_sel 值
// ============================================================================

module decode_unit(
    input  [31:0] instr,        // 当前 32-bit 指令
    input         instr_valid,  // 取指有效
    output reg    dec_valid,    // 解码成功标志
    output reg [6:0] opcode,    // [6:0]  指令类别码
    output reg [4:0] rd_idx,    // [11:7] 目的寄存器号（送 regfile.wr_addr）
    output reg [4:0] rs1_idx,   // [19:15] 源寄存器 1 号
    output reg [4:0] rs2_idx,   // [24:20] 源寄存器 2 号
    output reg [2:0] funct3,    // [14:12] 功能码 3 bit（区分同 opcode 下的子指令）
    output reg [6:0] funct7,    // [31:25] 功能码 7 bit（区分 ADD/SUB、SRL/SRA 等）
    output reg [2:0] imm_sel    // 告诉 imm_gen 用哪种立即数格式
);

    always @(*) begin
        if (!instr_valid) begin
            dec_valid = 1'b0;
            opcode   = 7'b0;
            rd_idx   = 5'b0;
            rs1_idx  = 5'b0;
            rs2_idx  = 5'b0;
            funct3   = 3'b0;
            funct7   = 7'b0;
            imm_sel  = 3'b000;
        end
        else begin
            // ─── 按 opcode (instr[6:0]) 切字段 ───────────────────────
            // 不同 opcode 对应的字段位置不同（特别是立即数）
            case (instr[6:0])
                // ─ R-type (add/sub/and/or/xor/sll/srl/sra/slt/sltu) + 加速器 ─
                // 三个寄存器操作数都用：rd、rs1、rs2
                // funct3 + funct7 联合区分具体指令
                7'b0110011, 7'b0001011: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b000;
                end

                // ─ I-type (addi/andi/lw/jalr/ecall 等) ─
                // 用 rd + rs1 + 12-bit 立即数（imm 在 [31:20]，符号扩展）
                // imm_sel=000 让 imm_gen 走 I-type 分支
                7'b0010011, 7'b0000011, 7'b1100111, 7'b0001111, 7'b1110011: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b000;
                end

                // ─ S-type (sw/sh/sb) ─
                // 用 rs1（地址基址）+ rs2（要存的数据）+ 12-bit 立即数（拼接）
                // 没有 rd（store 不写寄存器）
                7'b0100011: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b001;
                end

                // ─ B-type (beq/bne/blt/bge) 条件分支 ─
                // rs1 rs2 比较 + 13-bit 立即数偏移（拼接，最低位强制 0）
                7'b1100011: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b010;
                end

                // ─ U-type (lui, auipc) ─
                // 20-bit 上位立即数（左移 12 位变成 32-bit）
                // LUI: rd = imm << 12；AUIPC: rd = PC + (imm << 12)
                7'b0110111, 7'b0010111: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b011;
                end

                // ─ J-type (jal) 无条件跳转 ─
                // 21-bit 立即数偏移（拼接，最低位 0），写回 PC+4 到 rd
                7'b1101111: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b100;
                end

                // ─ 未知 opcode ─
                // dec_valid=0 让下游把这条指令当 NOP 处理（不写寄存器、不写内存）
                default: begin
                    dec_valid = 1'b0;
                    opcode   = 7'b0;
                    rd_idx   = 5'b0;
                    rs1_idx  = 5'b0;
                    rs2_idx  = 5'b0;
                    funct3   = 3'b0;
                    funct7   = 7'b0;
                    imm_sel  = 3'b000;
                end
            endcase
        end
    end

endmodule

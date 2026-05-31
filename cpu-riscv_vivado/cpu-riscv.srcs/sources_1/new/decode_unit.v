`timescale 1ns / 1ps
// ============================================================================
// decode_unit.v — 指令字段提取器 (Instruction Field Extractor)
// ============================================================================
// 【语义合同 / Semantic Contract】
//   输入 : instr[31:0]      — 32-bit 原始指令字
//          instr_valid      — 当前拍指令有效
//   输出 : opcode[6:0]      — 操作码字段 (驱动 controller case)
//          rd_idx[4:0]      — 目的寄存器号 → regfile.wr_addr
//          rs1_idx[4:0]     — 源寄存器1号  → regfile.rd_addr1
//          rs2_idx[4:0]     — 源寄存器2号  → regfile.rd_addr2
//          funct3[2:0]      — 功能码低3位  → controller sub-decode / LSU 宽度
//          funct7[6:0]      — 功能码高7位  → controller sub-decode (R-type 区分)
//          imm_sel[2:0]     — 立即数类型选择 → imm_gen
//          dec_valid        — 解码有效标志
//   语义 : 把 32-bit 指令切成字段，后续模块用字段驱动整个 datapath。
//          ** 本质是纯位切片器 ** — 没有任何"必须按 RV32I 切"的硬性要求。
//          你想从哪几位切 opcode 都可以，只要切出来的字段能正确驱动后续逻辑。
//
// 【什么时候改 / When to modify】
//   ★ 老师给的非 RV32I 字段位置 → 这里必改。
//   改法 (见 §4 指导):
//     1. 不要清空原有 case，在 `case (instr[6:0])` 外层加一个 `if` 分支
//        (或者用 if-else 链在原有 case 之前先检测新 opcode 位置)
//     2. 新 opcode 必须能唯一识别"这是新指令还是 RV32I 老指令" — 别撞车
//     3. 若寄存器位数不够 (如 4-bit) → 高位补 0 到 5 bit，regfile 自然只用 x0–x15
//     4. 新指令可能需要新的 imm_sel 值 (3'b101/3'b110/3'b111 可用)
//        decode_unit 发新 imm_sel，imm_gen 同步加 case
//
//   示例：老师规定 opcode 在高 8 位 [31:24]，rd/rs1/rs2 各 4 bit:
//     case (instr[31:24])
//         8'hXX: begin
//             opcode   = instr[31:24];            // 高 8 位
//             rd_idx   = {1'b0, instr[23:20]};    // 4-bit → 补 0 到 5 bit
//             rs1_idx  = {1'b0, instr[19:16]};
//             rs2_idx  = {1'b0, instr[15:12]};
//             funct3   = 3'b000;
//             funct7   = 7'b0;
//             imm_sel  = 3'b101;                  // 新 imm_sel 值
//             dec_valid = 1'b1;
//         end
//         default: ... // fallback 到原有 RV32I case
//     endcase
// ============================================================================
// Imm select encoding (RV32I):
//   3'b000: I-type (addi, jalr, lw, etc.)
//   3'b001: S-type (sb, sh, sw)
//   3'b010: B-type (beq, bne, blt, bge)
//   3'b011: U-type (lui, auipc)
//   3'b100: J-type (jal)
//   3'b101: 自定义立即数格式 1 (可用于扩展)
//   3'b110: 自定义立即数格式 2 (可用于扩展)
//   3'b111: 自定义立即数格式 3 (可用于扩展)
// ============================================================================
// Implements DEC-001: opcode, register indices, funct fields, immediate type select
// Pure combinational logic, single-cycle output
// Feeds controller and imm_gen modules

module decode_unit(
    input  [31:0] instr,
    input         instr_valid,
    output reg    dec_valid,
    output reg [6:0] opcode,
    output reg [4:0] rd_idx,
    output reg [4:0] rs1_idx,
    output reg [4:0] rs2_idx,
    output reg [2:0] funct3,
    output reg [6:0] funct7,
    output reg [2:0] imm_sel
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
            // ============================================================
            // ★ 现场考试扩展点: 如果老师给了非 RV32I 的字段位置，
            //    在下面这个 case 之前加 if-else 分支先检测新 opcode 位置。
            //    例如: else if (instr[31:28] == 4'h5) begin ... end
            //    确保新分支在原有 case 之前 → 避免跟 RV32I 撞车。
            // ============================================================
            // 【考试扩展点】在此处添加自定义指令格式检测
            // ============================================================
            case (instr[6:0])   // opcode 在 [6:0] — RV32I 标准位置
                // ============================================================
                // R-type 和 accelerator custom-0 共用 R-type 寄存器字段
                // R-type: opcode=7'b0110011
                // custom-0: opcode=7'b0001011  (加速器指令空间)
                // 字段位置 (RV32I 标准):
                //   opcode[6:0], rd[11:7], funct3[14:12],
                //   rs1[19:15], rs2[24:20], funct7[31:25]
                // ============================================================
                7'b0110011, 7'b0001011: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b000;      // R-type 不用立即数，但填合法值
                end

                // I-type: 算术立即数、load、jalr、fence、system
                // 字段: opcode[6:0], rd[11:7], funct3[14:12],
                //       rs1[19:15], imm[31:20]
                7'b0010011, 7'b0000011, 7'b1100111, 7'b0001111, 7'b1110011: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];
                    imm_sel  = 3'b000;      // I-type 立即数: sign-extend [31:20]
                end

                // S-type: store 指令
                // 字段: opcode[6:0], imm[11:7]=rd 位, funct3[14:12],
                //       rs1[19:15], rs2[24:20], imm[31:25]=funct7 位
                // 注意: S-type 的 imm 是拆成两段的 → imm_gen 负责拼
                7'b0100011: begin
                    dec_valid = 1'b1;
                    opcode   = instr[6:0];
                    rd_idx   = instr[11:7];    // 实际是 imm[4:0]，但 S-type 不写回
                    rs1_idx  = instr[19:15];
                    rs2_idx  = instr[24:20];
                    funct3   = instr[14:12];
                    funct7   = instr[31:25];   // 实际是 imm[11:5]
                    imm_sel  = 3'b001;
                end

                // B-type: 分支指令
                // 字段: opcode[6:0], imm[11]=instr[7], imm[4:1]=instr[11:8],
                //       funct3[14:12], rs1[19:15], rs2[24:20],
                //       imm[10:5]=instr[30:25], imm[12]=instr[31]
                // imm 是乱序排列的 → imm_gen 负责重排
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

                // U-type: lui, auipc
                // 字段: opcode[6:0], rd[11:7], imm[31:12]
                // 20-bit 上立即数，直接左移 12 位使用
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

                // J-type: jal
                // 字段: opcode[6:0], rd[11:7],
                //       imm[19:12]=instr[19:12], imm[11]=instr[20],
                //       imm[10:1]=instr[30:21], imm[20]=instr[31]
                // imm 非连续排列 → imm_gen 负责重排 + 符号扩展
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

                // 未知 opcode → 无效指令 (ctrl_valid=0 → 当做 NOP 处理)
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

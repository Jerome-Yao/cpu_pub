`timescale 1ns / 1ps
// ============================================================================
// Controller - 指令 → 控制信号 映射（纯组合逻辑）
// ============================================================================
//
// 【模块作用】
//   每条新指令必改这里。根据 opcode/funct3/funct7 决定整个 datapath 怎么走：
//   - alu_op       告诉 ALU 做什么运算
//   - reg_write_en 要不要写回 rd（store/branch 不写）
//   - src2_is_imm  ALU 第二输入用 rs2 还是 imm
//   - ctrl_valid   这条指令是否合法（=0 当 NOP 处理）
//   - acc_valid / mdu_valid / csr_valid 走加速器/MDU/CSR 路径
//
// 【加新指令模板】
//   在对应 opcode 的 case 里加 funct3/funct7 分支，4 个必赋值：
//       alu_op       = 4'b????;  // 给 alu 的运算码（要在 alu.v 加对应 case）
//       reg_write_en = 1'b1;     // 要写回 rd（store/branch 设 0）
//       src2_is_imm  = 1'b?;     // R-type=0，I-type=1
//       ctrl_valid   = 1'b1;     // 不设的话整条被当 NOP
//
// 【latch 陷阱】
//   每个新 case 这 4 个赋值<必须全写>，漏写一个 synth 会报 "latch inferred"。
// ============================================================================
//
// Decode table:
//   add:     alu_op=4'b0011  reg_write_en=1  src2_is_imm=1
//   sub:     alu_op=4'b0100  reg_write_en=1  src2_is_imm=1
//   and:     alu_op=4'b0000  reg_write_en=1  src2_is_imm=1
//   or:      alu_op=4'b0001  reg_write_en=1  src2_is_imm=1
//   xor:     alu_op=4'b0010  reg_write_en=1  src2_is_imm=1
//   sll:     alu_op=4'b0101  reg_write_en=1  src2_is_imm=1
//   srl:     alu_op=4'b0110  reg_write_en=1  src2_is_imm=1
//   sra:     alu_op=4'b0111  reg_write_en=1  src2_is_imm=1
//   slt:     alu_op=4'b1000  reg_write_en=1  src2_is_imm=1
//   sltu:    alu_op=4'b1001  reg_write_en=1  src2_is_imm=1
//   addi:    alu_op=4'b0011  reg_write_en=1  src2_is_imm=1
//   andi:    alu_op=4'b0000  reg_write_en=1  src2_is_imm=1
//   ori:     alu_op=4'b0001  reg_write_en=1  src2_is_imm=1
//   xori:    alu_op=4'b0010  reg_write_en=1  src2_is_imm=1
//   slti:    alu_op=4'b1000  reg_write_en=1  src2_is_imm=1
//   sltiu:   alu_op=4'b1001  reg_write_en=1  src2_is_imm=1
//   slli:    alu_op=4'b0101  reg_write_en=1  src2_is_imm=1
//   srli:    alu_op=4'b0110  reg_write_en=1  src2_is_imm=1
//   srai:    alu_op=4'b0111  reg_write_en=1  src2_is_imm=1
//   lui:     alu_op=4'b1100  reg_write_en=1  src2_is_imm=1
//   auipc:   alu_op=4'b1101  reg_write_en=1  src2_is_imm=1
//   jal:     alu_op=4'b1110  reg_write_en=1  src2_is_imm=0
//   jalr:    alu_op=4'b1110  reg_write_en=1  src2_is_imm=0
//   invalid: ctrl_valid=0

module controller(
    input  [31:0] instr,
    output reg [3:0] alu_op,
    output reg       reg_write_en,
    output reg       src2_is_imm,
    output reg       ctrl_valid,
    output reg       acc_valid,
    output reg [3:0] acc_op,
    output reg       mdu_valid,
    output reg [2:0] mdu_op,
    // SYSTEM / CSR / trap decode (added for ecall + CSR support)
    output reg       csr_valid,    // 1 = CSR instruction (rd write uses csr_old)
    output reg [1:0] csr_op,       // 01=CSRRW, 10=CSRRS, 11=CSRRC, 00=read-only
    output reg       is_ecall,
    output reg       is_mret
);

    always @(*) begin
        acc_valid = 1'b0;
        acc_op = 4'b0000;
        mdu_valid = 1'b0;
        mdu_op = 3'b000;
        csr_valid = 1'b0;
        csr_op    = 2'b00;
        is_ecall  = 1'b0;
        is_mret   = 1'b0;
        // ─── 主 case：按 opcode 分发 ──────────────────────────────────
        case (instr[6:0])
            // ═══════ R-type: 0110011 ═══════════════════════════════════
            // 三寄存器算术（add/sub/and/or/xor/sll/srl/sra/slt/sltu）+ RV32M
            // funct3 区分大类，funct7 区分子类（如 ADD vs SUB、SRL vs SRA）
            // 这里 src2_is_imm = 0（用 rs2，不用立即数）
            7'b0110011: begin
                // funct7=0000001 → RV32M 乘除法（MUL/MULH/MULHSU/MULHU/DIV/DIVU/REM/REMU）
                // mdu_valid 拉高让 mdu_unit 接管，结果通过 wb_mux 走 ALU 路径回写
                if (instr[31:25] == 7'b0000001) begin
                    alu_op = 4'b0011;
                    reg_write_en = 1'b1;
                    src2_is_imm = 1'b0;
                    ctrl_valid = 1'b1;
                    mdu_valid = 1'b1;
                    mdu_op = instr[14:12];
                end else begin
                    case (instr[14:12])  // funct3
                        3'b000: begin  // add/sub
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0011;  // ADD
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else if (instr[31:25] == 7'b0100000) begin
                                alu_op = 4'b0100;  // SUB
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b001: begin  // sll
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0101;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b010: begin  // slt
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b1000;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b011: begin  // sltu
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b1001;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b100: begin  // xor
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0010;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b101: begin  // srl/sra
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0110;  // SRL
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else if (instr[31:25] == 7'b0100000) begin
                                alu_op = 4'b0111;  // SRA
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b110: begin  // or
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0001;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b111: begin  // and
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0000;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;  // R-type uses rs2, not imm
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        default: begin
                            {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                        end
                    endcase
                end
            end

            // ═══════ I-type 算术: 0010011 ═════════════════════════════
            // 立即数算术（addi/andi/ori/xori/slti/sltiu/slli/srli/srai）
            // src2_is_imm = 1（用 imm 不用 rs2）
            7'b0010011: begin
                case (instr[14:12])  // funct3
                    3'b000: begin  // addi
                        alu_op = 4'b0011;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b001: begin  // slli
                        if (instr[31:25] == 7'b0000000) begin
                            alu_op = 4'b0101;
                            reg_write_en = 1'b1;
                            src2_is_imm = 1'b1;
                            ctrl_valid = 1'b1;
                        end
                        else begin
                            {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                        end
                    end

                    3'b010: begin  // slti
                        alu_op = 4'b1000;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b011: begin  // sltiu
                        alu_op = 4'b1001;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b100: begin  // xori
                        alu_op = 4'b0010;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b101: begin  // srli/srai
                        if (instr[31:25] == 7'b0000000) begin
                            alu_op = 4'b0110;  // srli
                            reg_write_en = 1'b1;
                            src2_is_imm = 1'b1;
                            ctrl_valid = 1'b1;
                        end
                        else if (instr[31:25] == 7'b0100000) begin
                            alu_op = 4'b0111;  // srai
                            reg_write_en = 1'b1;
                            src2_is_imm = 1'b1;
                            ctrl_valid = 1'b1;
                        end
                        else begin
                            {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                        end
                    end

                    3'b110: begin  // ori
                        alu_op = 4'b0001;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b111: begin  // andi
                        alu_op = 4'b0000;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    default: begin
                        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                    end
                endcase
            end

            // ═══════ I-type Load: 0000011 ═════════════════════════════
            // 内存读（lw/lb/lh/lbu/lhu）
            // 这里 alu_op=ADD 用来算地址 = rs1 + imm，实际 load 由 lsu 处理
            // funct3 区分访问宽度和符号扩展（在 lsu.v 里看）
            7'b0000011: begin
                case (instr[14:12])
                    3'b000: begin  // lb
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    3'b001: begin  // lh
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    3'b010: begin  // lw
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    3'b100: begin  // lbu
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    3'b101: begin  // lhu
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    default: begin
                        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                    end
                endcase
            end

            // ═══════ S-type Store: 0100011 ════════════════════════════
            // 内存写（sw/sh/sb）
            // 注意 reg_write_en=0（store 不写寄存器）
            // alu_op=ADD 算地址，rs2 是要存的数据
            7'b0100011: begin
                case (instr[14:12])
                    3'b010: begin  // sw
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b0;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    default: begin
                        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                    end
                endcase
            end

            // ═══════ B-type Branch: 1100011 ═══════════════════════════
            // 条件分支（beq/bne/blt/bge），reg_write_en=0（不写寄存器）
            // 实际比较和跳转由 branch_jump_unit 处理，alu_op 这里随便填
            7'b1100011: begin
                case (instr[14:12])
                    3'b000: begin  // beq
                        alu_op = 4'b0011;  // comparator
                        reg_write_en = 1'b0;
                        src2_is_imm = 1'b0;
                        ctrl_valid = 1'b1;
                    end
                    3'b001: begin  // bne
                        alu_op = 4'b0011;
                        reg_write_en = 1'b0;
                        src2_is_imm = 1'b0;
                        ctrl_valid = 1'b1;
                    end
                    3'b100: begin  // blt
                        alu_op = 4'b0011;
                        reg_write_en = 1'b0;
                        src2_is_imm = 1'b0;
                        ctrl_valid = 1'b1;
                    end
                    3'b101: begin  // bge
                        alu_op = 4'b0011;
                        reg_write_en = 1'b0;
                        src2_is_imm = 1'b0;
                        ctrl_valid = 1'b1;
                    end
                    default: begin
                        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                    end
                endcase
            end

            // ═══════ U-type LUI: 0110111 ═══════════════════════════════
            // rd = imm << 12（高 20 位立即数）。ALU 直接 pass src2
            // 在 single_cycle_core.v 里 src1 被忽略（用 imm 当 src2）
            7'b0110111: begin
                alu_op = 4'b1100;  // LUI: pass upper imm directly
                reg_write_en = 1'b1;
                src2_is_imm = 1'b1;
                ctrl_valid = 1'b1;
            end

            // ═══════ U-type AUIPC: 0010111 ═════════════════════════════
            // rd = PC + (imm << 12)
            // 关键：alu_src1 在 single_cycle_core.v 里有 mux，is_auipc=1 时改成 pc_if
            7'b0010111: begin
                alu_op = 4'b1101;  // AUIPC: pc + upper_imm
                reg_write_en = 1'b1;
                src2_is_imm = 1'b1;
                ctrl_valid = 1'b1;
            end

            // ═══════ J-type JAL: 1101111 ═══════════════════════════════
            // 无条件跳转 + rd = PC+4
            // alu_op=link（在 alu.v 里 result=src1，single_cycle_core 把 PC+4 接到 src1）
            // 实际跳转由 branch_jump_unit 处理，wb_sel=link 走 link_pc 路径
            7'b1101111: begin
                alu_op = 4'b1110;
                reg_write_en = 1'b1;
                src2_is_imm = 1'b0;
                ctrl_valid = 1'b1;
            end

            // ═══════ I-type JALR: 1100111 ══════════════════════════════
            // 间接跳转：target = (rs1 + imm) & ~1，rd = PC+4
            // funct3 必须 = 000，其他值非法
            7'b1100111: begin
                if (instr[14:12] == 3'b000) begin
                    alu_op = 4'b1110;
                    reg_write_en = 1'b1;
                    src2_is_imm = 1'b0;
                    ctrl_valid = 1'b1;
                end
                else begin
                    {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                end
            end

            // ═══════ Custom-0 加速器: 0001011 ══════════════════════════
            // funct7 的高 4 位作为 acc_op 选 6 个加速器之一：
            //   0001=fib  0010=popcount  0011=fp16_classify
            //   0100=fp16_q34  0101=fp16_add  0110=fp16_mul
            // acc_valid=1 → wb_mux 走 acc_res 路径
            7'b0001011: begin
                alu_op = 4'b0000;
                reg_write_en = 1'b1;
                src2_is_imm = 1'b0;
                ctrl_valid = 1'b1;
                acc_valid = 1'b1;
                acc_op = instr[31:28];
            end

            // ═══════ SYSTEM: 1110011 (ECALL / MRET / CSR) ══════════════
            // funct3=000 + imm=0x000 → ECALL（触发 trap，跳转到 mtvec）
            // funct3=000 + imm=0x302 → MRET（从 trap 返回，PC ← mepc）
            // funct3=001/010/011    → CSRRW/RS/RC（读写 CSR）
            // ⚠ Pipeline mode 暂不支持 ECALL/CSR，只有 mode=0 单周期工作
            7'b1110011: begin
                case (instr[14:12])
                    3'b000: begin  // PRIV: ecall / mret
                        // Differentiate by imm12 (instr[31:20])
                        // 0x000 = ECALL, 0x302 = MRET
                        alu_op       = 4'b0000;
                        reg_write_en = 1'b0;
                        src2_is_imm  = 1'b0;
                        ctrl_valid   = 1'b1;
                        if (instr[31:20] == 12'h000)
                            is_ecall = 1'b1;
                        else if (instr[31:20] == 12'h302)
                            is_mret = 1'b1;
                    end
                    3'b001: begin  // CSRRW
                        alu_op       = 4'b0000;
                        reg_write_en = 1'b1;       // rd <= csr_old
                        src2_is_imm  = 1'b0;
                        ctrl_valid   = 1'b1;
                        csr_valid    = 1'b1;
                        csr_op       = 2'b01;
                    end
                    3'b010: begin  // CSRRS
                        alu_op       = 4'b0000;
                        reg_write_en = 1'b1;
                        src2_is_imm  = 1'b0;
                        ctrl_valid   = 1'b1;
                        csr_valid    = 1'b1;
                        csr_op       = 2'b10;
                    end
                    3'b011: begin  // CSRRC
                        alu_op       = 4'b0000;
                        reg_write_en = 1'b1;
                        src2_is_imm  = 1'b0;
                        ctrl_valid   = 1'b1;
                        csr_valid    = 1'b1;
                        csr_op       = 2'b11;
                    end
                    default: begin
                        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                    end
                endcase
            end

            default: begin
                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
            end
        endcase
    end

endmodule

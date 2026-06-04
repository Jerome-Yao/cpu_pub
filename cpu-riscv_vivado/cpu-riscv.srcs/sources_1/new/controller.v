`timescale 1ns / 1ps
// ============================================================================
// controller.v — 指令解码 → 控制信号映射 (Instruction Decode to Control)
// ============================================================================
// 【语义合同 / Semantic Contract】
//   输入 : instr[31:0]      — 32-bit 原始指令字
//   输出 : alu_op[3:0]      — 告诉 ALU 做什么运算 (见 alu.v op_sel 编码表)
//          reg_write_en     — 要不要写回目的寄存器 rd
//          src2_is_imm      — ALU 第二操作数选 imm_out(=1) 还是 rs2_val(=0)
//          ctrl_valid       — 当前指令是否合法 (=0 则被当作 NOP 处理)
//          acc_valid/acc_op — 加速器使能 + 操作码 (custom-0 空间)
//          mdu_valid/mdu_op — 乘除法单元使能 + 操作码
//          csr_valid/csr_op — CSR 指令使能 + 操作类型
//          is_ecall/is_mret — 系统调用 / 异常返回标志
//   语义 : 根据指令"是哪条"，决定整个 datapath 怎么走。
//          alu_op → ALU 运算选择;
//          reg_write_en → 控制写回;
//          src2_is_imm → 控制 ALU src2 mux (在 single_cycle_core 里);
//          ctrl_valid → (=0 时 decode 结果被忽略，指令当 NOP)。
//
// 【什么时候改 / When to modify】
//   ★ 每条新指令必改。在对应 opcode 的 case 分支里加一个判断。
//
//   新增一条指令的最小改动 (4 个永远不能忘的赋值):
//     alu_op       = 4'b????;   // 给 ALU 的运算码 (见 alu.v)
//     reg_write_en = 1'b1;      // 要写回 rd
//     src2_is_imm  = 1'b?;      // 用立即数时 = 1
//     ctrl_valid   = 1'b1;      // 否则被当 NOP，指令不起作用
//   ⚠ 漏赋值任何一个 → 会推断出 latch (综合报错)，或者指令静默无效。
//
//   如何区分同一 opcode 下的不同指令:
//   - R-type (7'b0110011): funct3 + funct7 组合
//   - I-type (7'b0010011): funct3 (部分需要 funct7 区分 slli/srli/srai)
//   - load/store: funct3 区分宽度
//   - custom-0 (7'b0001011): acc_op = instr[31:28]
//
//   ★ 如果新 opcode 不在 RV32I 的 [6:0] 位置:
//     在 `case (instr[6:0])` 的 default 分支里用 instr[高位] 兜底判断。
//     或者更干净的: 让 decode_unit 输出一个内部 opcode，controller 用那个做 case。
//     临场最快: default 里加 if 判断 instr[31:28] 等高位字段。
// ============================================================================
// Control signal encoding:
//   alu_op:      见 alu.v 头部 op_sel 编码表 (14 种 op)
//   acc_op:      instr[31:28] — 加速器操作选择
//   mdu_op:      instr[14:12] — funct3 直通乘除法单元
//   csr_op:      01=CSRRW, 10=CSRRS, 11=CSRRC
// ============================================================================
// Implements CTRL-001: decode known instructions into control outputs
// Pure combinational logic, no latch inference (full case coverage)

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
        // ★ default 赋值 — 避免 latch inference
        // 每个 output 必须在这里设初始值，后续 case 只覆盖需要的分支
        acc_valid = 1'b0;
        acc_op = 4'b0000;
        mdu_valid = 1'b0;
        mdu_op = 3'b000;
        csr_valid = 1'b0;
        csr_op    = 2'b00;
        is_ecall  = 1'b0;
        is_mret   = 1'b0;
        case (instr[6:0])   // opcode 在 [6:0] — RV32I 标准位置

            // ============================================================
            // R-type (opcode = 7'b0110011)
            // 指令集: ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND
            // 区分: funct3[14:12] + funct7[31:25]
            // ★ src2_is_imm = 0 — R-type 用 rs2，不用立即数
            // ============================================================
            7'b0110011: begin
                // funct7 = 7'b0000001 → 乘除法 (MDU)，不走 ALU
                if (instr[31:25] == 7'b0000001) begin
                    alu_op = 4'b0011;      // ADD (MDU 内部自己算，alu 结果被 mux 替换)
                    reg_write_en = 1'b1;
                    src2_is_imm = 1'b0;    // R-type: ALU src2 = rs2_val
                    ctrl_valid = 1'b1;
                    mdu_valid = 1'b1;
                    mdu_op = instr[14:12];
                end else begin
                    case (instr[14:12])  // funct3
                        // funct3=000: ADD (funct7=0000000) / SUB (funct7=0100000)
                        3'b000: begin
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0011;  // ADD
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;
                                ctrl_valid = 1'b1;
                            end
                            else if (instr[31:25] == 7'b0100000) begin
                                alu_op = 4'b0100;  // SUB
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b001: begin  // SLL (funct7=0000000)
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0101;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b010: begin  // SLT (funct7=0000000)
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b1000;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b011: begin  // SLTU (funct7=0000000)
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b1001;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b100: begin  // XOR (funct7=0000000)
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0010;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b101: begin  // SRL (funct7=0000000) / SRA (funct7=0100000)
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0110;  // SRL
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;
                                ctrl_valid = 1'b1;
                            end
                            else if (instr[31:25] == 7'b0100000) begin
                                alu_op = 4'b0111;  // SRA
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b110: begin  // OR (funct7=0000000)
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0001;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;
                                ctrl_valid = 1'b1;
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end

                        3'b111: begin  // AND (funct7=0000000)
                            if (instr[31:25] == 7'b0000000) begin
                                alu_op = 4'b0000;
                                reg_write_en = 1'b1;
                                src2_is_imm = 1'b0;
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

            // ============================================================
            // I-type 算术立即数 (opcode = 7'b0010011)
            // 指令集: ADDI, SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI
            // ★ src2_is_imm = 1 — ALU src2 = imm_out (立即数)
            // ============================================================
            7'b0010011: begin
                case (instr[14:12])  // funct3
                    3'b000: begin  // ADDI — 直接加法
                        alu_op = 4'b0011;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b001: begin  // SLLI — 需要 funct7=0000000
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

                    3'b010: begin  // SLTI
                        alu_op = 4'b1000;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b011: begin  // SLTIU
                        alu_op = 4'b1001;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b100: begin  // XORI
                        alu_op = 4'b0010;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b101: begin  // SRLI (funct7=0000000) / SRAI (funct7=0100000)
                        if (instr[31:25] == 7'b0000000) begin
                            alu_op = 4'b0110;  // SRLI
                            reg_write_en = 1'b1;
                            src2_is_imm = 1'b1;
                            ctrl_valid = 1'b1;
                        end
                        else if (instr[31:25] == 7'b0100000) begin
                            alu_op = 4'b0111;  // SRAI
                            reg_write_en = 1'b1;
                            src2_is_imm = 1'b1;
                            ctrl_valid = 1'b1;
                        end
                        else begin
                            {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                        end
                    end

                    3'b110: begin  // ORI
                        alu_op = 4'b0001;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end

                    3'b111: begin  // ANDI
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

            // ============================================================
            // I-type Load (opcode = 7'b0000011)
            // 指令集: LB, LH, LW, LBU, LHU
            // ALU 算地址: addr = rs1 + imm; LSU 负责宽度/sign处理
            // ============================================================
            7'b0000011: begin
                case (instr[14:12])  // funct3 区分宽度
                    3'b000: begin  // LB  — 符号扩展字节
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    3'b001: begin  // LH  — 符号扩展半字
                        alu_op = 4'b0011;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    3'b010: begin  // LW  — 32-bit 整字 load
                        alu_op = 4'b0011;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    3'b100: begin  // LBU — 零扩展字节
                        alu_op = 4'b0011;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    3'b101: begin  // LHU — 零扩展半字
                        alu_op = 4'b0011;
                        reg_write_en = 1'b1;
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    default: begin
                        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                    end
                endcase
            end

            // ============================================================
            // S-type Store (opcode = 7'b0100011)
            // 指令集: SW (支持 SB/SH 扩展)
            // ALU 算地址: addr = rs1 + imm; LSU 负责写内存
            // ★ reg_write_en = 0 — store 不写回寄存器
            // ============================================================
            7'b0100011: begin
                case (instr[14:12])
                    3'b010: begin  // SW — 32-bit store
                        alu_op = 4'b0011;  // base + offset
                        reg_write_en = 1'b0;  // store 不写回
                        src2_is_imm = 1'b1;
                        ctrl_valid = 1'b1;
                    end
                    default: begin
                        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                    end
                endcase
            end

            // ============================================================
            // B-type Branch (opcode = 7'b1100011)
            // 指令集: BEQ, BNE, BLT, BGE
            // controller 只设 alu_op=ADD (给 branch_jump_unit 用);
            // 实际分支判断在 single_cycle_core 的 branch_taken 逻辑里
            // ★ reg_write_en = 0 — 分支不写回寄存器
            // ★ src2_is_imm = 0 — 比较两个寄存器
            // ============================================================
            7'b1100011: begin
                case (instr[14:12])
                    3'b000: begin  // BEQ
                        alu_op = 4'b0011;
                        reg_write_en = 1'b0;
                        src2_is_imm = 1'b0;
                        ctrl_valid = 1'b1;
                    end
                    3'b001: begin  // BNE
                        alu_op = 4'b0011;
                        reg_write_en = 1'b0;
                        src2_is_imm = 1'b0;
                        ctrl_valid = 1'b1;
                    end
                    3'b100: begin  // BLT
                        alu_op = 4'b0011;
                        reg_write_en = 1'b0;
                        src2_is_imm = 1'b0;
                        ctrl_valid = 1'b1;
                    end
                    3'b101: begin  // BGE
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

            // ============================================================
            // U-type LUI (opcode = 7'b0110111)
            // rd = imm[31:12] << 12
            // ALU op_sel=4'b1100: src2 就是 upper_imm 已经在位置上了
            // ============================================================
            7'b0110111: begin
                alu_op = 4'b1100;  // LUI: pass upper imm directly
                reg_write_en = 1'b1;
                src2_is_imm = 1'b1;
                ctrl_valid = 1'b1;
            end

            // ============================================================
            // U-type AUIPC (opcode = 7'b0010111)
            // rd = PC + (imm[31:12] << 12)
            // ALU op_sel=4'b1101: src1=PC, src2=upper_imm
            // ★ src1 用 PC 而非 rs1 — 这个 mux 在 single_cycle_core 里:
            //   assign alu_src1 = is_auipc ? pc_if : rs1_val;
            // ============================================================
            7'b0010111: begin
                alu_op = 4'b1101;  // AUIPC: pc + upper_imm
                reg_write_en = 1'b1;
                src2_is_imm = 1'b1;
                ctrl_valid = 1'b1;
            end

            // ============================================================
            // J-type JAL (opcode = 7'b1101111)
            // rd = PC + 4; PC = PC + imm_j
            // ALU op_sel=4'b1110: link address = PC+4
            // redirect 在 branch_jump_unit 里算
            // ============================================================
            7'b1101111: begin
                alu_op = 4'b1110;
                reg_write_en = 1'b1;
                src2_is_imm = 1'b0;
                ctrl_valid = 1'b1;
            end

            // ============================================================
            // I-type JALR (opcode = 7'b1100111)
            // rd = PC + 4; PC = (rs1 + imm) & ~1
            // funct3 必须 = 000
            // ============================================================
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

            // ============================================================
            // Accelerator custom-0 (opcode = 7'b0001011)
            // 加速器指令空间，acc_op = instr[31:28] 选择具体加速器
            // ★ acc_valid=1 使能加速器路径，wb_sel 会选 acc_res
            // ★ 见 single_cycle_core 里的 wb_sel 计算:
            //   wb_sel = acc_ctrl_valid ? 3'b011 : ...
            // ============================================================
            7'b0001011: begin
                alu_op = 4'b0000;
                reg_write_en = 1'b1;
                src2_is_imm = 1'b0;
                ctrl_valid = 1'b1;
                acc_valid = 1'b1;
                acc_op = instr[31:28];   // 高 4 位选择加速器类型
            end

            // ============================================================
            // SYSTEM (opcode = 7'b1110011)
            // ECALL / MRET / CSRRW / CSRRS / CSRRC
            // ============================================================
            7'b1110011: begin
                case (instr[14:12])
                    3'b000: begin  // PRIV: ECALL / MRET
                        // 通过 imm12 (instr[31:20]) 区分:
                        //   0x000 = ECALL, 0x302 = MRET
                        alu_op       = 4'b0000;
                        reg_write_en = 1'b0;
                        src2_is_imm  = 1'b0;
                        ctrl_valid   = 1'b1;
                        if (instr[31:20] == 12'h000)
                            is_ecall = 1'b1;
                        else if (instr[31:20] == 12'h302)
                            is_mret = 1'b1;
                    end
                    3'b001: begin  // CSRRW — rd = csr_old; csr = rs1
                        alu_op       = 4'b0000;
                        reg_write_en = 1'b1;
                        src2_is_imm  = 1'b0;
                        ctrl_valid   = 1'b1;
                        csr_valid    = 1'b1;
                        csr_op       = 2'b01;
                    end
                    3'b010: begin  // CSRRS — rd = csr_old; csr = csr_old | rs1
                        alu_op       = 4'b0000;
                        reg_write_en = 1'b1;
                        src2_is_imm  = 1'b0;
                        ctrl_valid   = 1'b1;
                        csr_valid    = 1'b1;
                        csr_op       = 2'b10;
                    end
                    3'b011: begin  // CSRRC — rd = csr_old; csr = csr_old & ~rs1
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

            // ============================================================
            // ★ 未知 opcode → ctrl_valid=0 (NOP)
            //    考试时如果新指令的 opcode 不在 [6:0] 标准位置，
            //    可以在这里用 instr[高位字段] 兜底判断:
            //      if (instr[31:28] == 4'h5) begin ... end
            //    【考试扩展点】在此处添加非标准 opcode 位置的指令判断
            // ============================================================
            default: begin
                // 【考试扩展点】在此处兜底检测非 RV32I 字段位置的指令
                // 示例: if (instr[31:28] == 4'h5) begin ... end
                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
            end
        endcase
    end

endmodule

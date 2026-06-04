# 现场考试新指令应对速查（Exam Instruction Cheatsheet）

---

## 目录

1. [考试约束分析](#1-考试约束分析)
2. [可能借鉴的 ISA（指令池）](#2-可能借鉴的-isa指令池)
3. [按改代码方式分类（核心）](#3-按改代码方式分类)
4. [完整代码模板（按类别）](#4-完整代码模板按类别)
5. [决策树（30 秒看题归类）](#5-决策树30-秒看题归类)
6. [5 步现场操作流程](#6-5-步现场操作流程)
7. [紧急速查表](#7-紧急速查表)
8. [避坑清单](#8-避坑清单)
9. [现场改代码定位教学](#9-现场改代码定位教学)

---

## 1. 考试约束分析

### 已知条件（来自考试公告）
- 老师给：**指令格式 + opcode + 32-bit 机器码**（机器码不用你算）
- 测试样例格式：`0, [src1, src2], expect_result` → **两源一目的的 R-type 风格**
- 汇编占位符：固定用 `add s0, a2, a3` → rars 生成 hex → 替换机器码
- 测试方法：lw 从 `0x4000/4/8` 加载（编号 / src1 / src2），sw 到 `0x400c` 用于比对
- difftest 自动测试

### 推导出的题型边界
- 一定是 **R-type**（看测试格式：rd=s0, rs1=a0, rs2=a1）
- 一定是 **单条指令**（占位符是一行 add）
- 一定是 **rs1/rs2 → rd 的纯运算**（无内存访问、无跳转）
- 难度 = "和 RV32I 同等"，所以**不会**考浮点、不会考多周期、不会考改 datapath

### 95% 落在这两类
- **A**：纯 ALU 一拍能算完的运算（最常见）
- **B**：opcode 在 [6:0] 标准位置（不需要改 decode_unit）

---

## 2. 可能借鉴的 ISA（指令池）

### 2.1 RISC-V 标准扩展（最可能出处）

#### RVM 乘除（我们已实现，老师不会重复出）
`MUL / MULH / MULHSU / MULHU / DIV / DIVU / REM / REMU`

#### Zbb（Basic bit-manipulation）★ ★ ★ 重点
| 指令 | 语义 | 难度 |
|---|---|---|
| `ANDN rd, rs1, rs2` | rd = rs1 & ~rs2 | ⭐ |
| `ORN rd, rs1, rs2`  | rd = rs1 \| ~rs2 | ⭐ |
| `XNOR rd, rs1, rs2` | rd = ~(rs1 ^ rs2) | ⭐ |
| `MAX rd, rs1, rs2`  | rd = signed max | ⭐ |
| `MAXU rd, rs1, rs2` | rd = unsigned max | ⭐ |
| `MIN rd, rs1, rs2`  | rd = signed min | ⭐ |
| `MINU rd, rs1, rs2` | rd = unsigned min | ⭐ |
| `SEXT.B rd, rs1` | 字节符号扩展 | ⭐ |
| `SEXT.H rd, rs1` | 半字符号扩展 | ⭐ |
| `ZEXT.H rd, rs1` | 半字零扩展 | ⭐ |
| `ROL rd, rs1, rs2`  | 循环左移 | ⭐⭐ |
| `ROR rd, rs1, rs2`  | 循环右移 | ⭐⭐ |
| `CLZ rd, rs1` | 前导零计数 | ⭐⭐⭐ |
| `CTZ rd, rs1` | 后导零计数 | ⭐⭐⭐ |
| `CPOP rd, rs1` | 1 的个数（popcount）| ⭐⭐ |
| `REV8 rd, rs1` | 字节序反转 | ⭐⭐ |
| `ORC.B rd, rs1` | 字节级 OR-combine | ⭐⭐ |

#### Zba（Address generation）
| 指令 | 语义 |
|---|---|
| `SH1ADD rd, rs1, rs2` | rd = (rs1 << 1) + rs2 |
| `SH2ADD rd, rs1, rs2` | rd = (rs1 << 2) + rs2 |
| `SH3ADD rd, rs1, rs2` | rd = (rs1 << 3) + rs2 |

#### Zbs（Single-bit instructions）
| 指令 | 语义 |
|---|---|
| `BCLR rd, rs1, rs2` | rd = rs1 & ~(1 << rs2[4:0]) |
| `BSET rd, rs1, rs2` | rd = rs1 \| (1 << rs2[4:0]) |
| `BINV rd, rs1, rs2` | rd = rs1 ^ (1 << rs2[4:0]) |
| `BEXT rd, rs1, rs2` | rd = (rs1 >> rs2[4:0]) & 1 |

#### Zbc（Carryless multiply）— 难度偏高，不太可能考
`CLMUL / CLMULH / CLMULR`

---

### 2.2 LoongArch 独有

| 指令 | 语义 | 备注 |
|---|---|---|
| `ALSL rd, rs1, rs2, sa` | rd = (rs1 << sa) + rs2 | 类似 Zba SH*ADD |
| `MASKEQZ rd, rs1, rs2` | rd = (rs2 == 0) ? 0 : rs1 | 条件清零 |
| `MASKNEZ rd, rs1, rs2` | rd = (rs2 != 0) ? 0 : rs1 | 反向条件清零 |
| `BYTEPICK rd, rs1, rs2, sa` | 按字节选 | 比较复杂 |
| `BSTRPICK rd, rs1, msbd, lsbd` | 位域提取 | 用立即数指定范围 |
| `BSTRINS rd, rs1, msbd, lsbd` | 位域插入 | 同上 |
| `CRC32 rd, rs1, rs2` | CRC32 | 太复杂，不会考 |

---

### 2.3 MIPS 特色

| 指令 | 语义 | 备注 |
|---|---|---|
| `NOR rd, rs1, rs2` | rd = ~(rs1 \| rs2) | MIPS 没有 NOT，用 NOR 替代 |
| `MOVN rd, rs1, rs2` | if (rs2 != 0) rd = rs1 | Move if Non-zero |
| `MOVZ rd, rs1, rs2` | if (rs2 == 0) rd = rs1 | Move if Zero |
| `SEB rd, rs1` | 字节符号扩展（同 SEXT.B）| |
| `SEH rd, rs1` | 半字符号扩展（同 SEXT.H）| |
| `WSBH rd, rs1` | 字节交换 | |
| `CLO rd, rs1` | 前导 1 计数（count leading ones）| |

---

### 2.4 ARM 特色

| 指令 | 语义 | 备注 |
|---|---|---|
| `BIC rd, rs1, rs2` | rd = rs1 & ~rs2 | Bit Clear（= RV Zbb 的 ANDN）|
| `MVN rd, rs1` | rd = ~rs1 | Move Negated |
| `RSB rd, rs1, rs2` | rd = rs2 - rs1 | Reverse Subtract |
| `RBIT rd, rs1` | 位反转（= BITREV）| |
| `REV rd, rs1` | 字节反转（= REV8）| |
| `REV16 rd, rs1` | 半字内字节反转 | |
| `CLZ rd, rs1` | 前导零计数 | |

---

### 2.5 DLX / 教科书自创（最可能！老师自由发挥）

| 指令 | 语义 | 难度 |
|---|---|---|
| `ABS rd, rs1` | rd = \|rs1\| | ⭐ |
| `NEG rd, rs1` | rd = -rs1 | ⭐ |
| `AVG rd, rs1, rs2` | rd = (rs1 + rs2) / 2 | ⭐ |
| `SEQ rd, rs1, rs2` | rd = (rs1 == rs2) ? 1 : 0 | ⭐ |
| `SNE rd, rs1, rs2` | rd = (rs1 != rs2) ? 1 : 0 | ⭐ |
| `SGT rd, rs1, rs2` | rd = (rs1 > rs2) ? 1 : 0 | ⭐ |
| `SLE rd, rs1, rs2` | rd = (rs1 <= rs2) ? 1 : 0 | ⭐ |
| `SGE rd, rs1, rs2` | rd = (rs1 >= rs2) ? 1 : 0 | ⭐ |
| `ADDC rd, rs1, rs2` | rd = rs1 + rs2 + 1（with carry）| ⭐ |
| `SUM rd, rs1, rs2` | rd = rs1 + rs2 + 某常数 | ⭐ |
| `XADD rd, rs1, rs2` | 自定义加法变种 | ⭐ |

---

## 3. 按改代码方式分类

> **核心思想**：根据"改哪些文件 / 改多少行"分类。难度从低到高。

### 类别 A：纯 ALU 运算（**改 2 个文件**，95% 落这里）
- 改 `alu.v` 加新 op_sel case
- 改 `controller.v` R-type case 加 funct7 分支
- 不改 decode_unit / imm_gen / wb_mux / single_cycle_core

涵盖：算术 / 逻辑 / 移位 / 比较 / 字节扩展 / 条件传送 / 复合（ALSL/SH*ADD）

### 类别 B：立即数运算（**改 3 个文件**）
- 改 `alu.v` + `controller.v` （同 A）
- 如果立即数布局非标准：还改 `imm_gen.v`

### 类别 C：双周期运算（罕见）
- 改 `alu.v` 用 clk + 状态机
- result_valid 配合 stall

### 类别 D：非标准指令格式（罕见）
- 改 `decode_unit.v` 在 case 外加 if 分支
- 改 `controller.v` 兜底判断

---

## 4. 完整代码模板（按类别）

> **每个模板都包含**：opcode 设计 + controller.v 完整 diff + alu.v 完整 diff + 汇编占位 + 期望结果。直接复制粘贴用。

---

### 🔥 模板 0：万能 R-type 通用模板（背下来）

**假设**：老师给的指令是 R-type，opcode = `0110011`（同 ADD），funct3 = `000`，funct7 = `0010000`（自定义）。
**机器码**：老师给 `0x20XXXXXX`（XX 是 rs2、rs1、rd 的拼接）

#### Step 1: 改 `controller.v`

定位：`controller.v` 行 ~99，R-type funct3=000 的 case 里（ADD/SUB 之后）

```verilog
                        3'b000: begin  // add/sub/<新指令>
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
                            // ★★★ 在这里加新指令 ★★★
                            else if (instr[31:25] == 7'b0010000) begin   // 替换成老师的 funct7
                                alu_op       = 4'b1010;  // 用空闲 op_sel
                                reg_write_en = 1'b1;     // R-type 要写回
                                src2_is_imm  = 1'b0;     // R-type 不用立即数
                                ctrl_valid   = 1'b1;     // 必须 = 1，否则被当 NOP
                            end
                            else begin
                                {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
                            end
                        end
```

#### Step 2: 改 `alu.v`

定位：`alu.v` 行 ~112（4'b1001 SLTU 之后，4'b1100 LUI 之前）

```verilog
            4'b1001: begin
                result = (src1 < src2) ? 32'b1 : 32'b0;
                result_valid = 1'b1;
            end

            // ★★★ 在这里加新运算 ★★★
            4'b1010: begin
                result = <在这里写运算表达式>;
                result_valid = 1'b1;
            end

            // ─ LUI ... (后面不动)
```

#### Step 3: 改 hex（参见第 6 节）

---

### 类别 A1：算术运算

#### A1-1: `MAX rd, rs1, rs2`（signed maximum）★ 最高频
- 来源：RV Zbb / LoongArch / 教学
- 难度：⭐
- 编码建议：opcode=0110011, funct3=000, funct7=0010000

**alu.v 加：**
```verilog
4'b1010: begin   // MAX
    result = ($signed(src1) > $signed(src2)) ? src1 : src2;
    result_valid = 1'b1;
end
```

**controller.v 加（在 funct3=000 case 里加 else if）：**
```verilog
else if (instr[31:25] == 7'b0010000) begin   // MAX
    alu_op       = 4'b1010;
    reg_write_en = 1'b1;
    src2_is_imm  = 1'b0;
    ctrl_valid   = 1'b1;
end
```

**测试期望**：src1=5, src2=-3 → rd=5。src1=-10, src2=-20 → rd=-10。

---

#### A1-2: `MIN rd, rs1, rs2`
```verilog
4'b1010: begin   // MIN
    result = ($signed(src1) < $signed(src2)) ? src1 : src2;
    result_valid = 1'b1;
end
```

---

#### A1-3: `MAXU rd, rs1, rs2`（unsigned max）
```verilog
4'b1010: begin   // MAXU
    result = (src1 > src2) ? src1 : src2;   // 默认无符号
    result_valid = 1'b1;
end
```

---

#### A1-4: `MINU rd, rs1, rs2`
```verilog
4'b1010: begin   // MINU
    result = (src1 < src2) ? src1 : src2;
    result_valid = 1'b1;
end
```

---

#### A1-5: `ABS rd, rs1`（绝对值，只用 rs1）
```verilog
4'b1010: begin   // ABS
    result = ($signed(src1) < 0) ? (~src1 + 32'd1) : src1;
    result_valid = 1'b1;
end
```

**注意**：ABS 是一元运算，但我们仍然按 R-type 处理（rs2 字段在指令里可能是 0 也可能被忽略）。`-src1` 在 Verilog 里写成 `~src1 + 1` 更稳。

---

#### A1-6: `NEG rd, rs1`
```verilog
4'b1010: begin   // NEG
    result = (~src1) + 32'd1;
    result_valid = 1'b1;
end
```

---

#### A1-7: `AVG rd, rs1, rs2`（平均值，可能有溢出陷阱）
```verilog
// 简单版（可能溢出）：
4'b1010: begin   // AVG
    result = $signed(src1 + src2) >>> 1;
    result_valid = 1'b1;
end

// 防溢出版（用 (a&b) + ((a^b)>>1)）：
4'b1010: begin
    result = (src1 & src2) + (($signed(src1 ^ src2)) >>> 1);
    result_valid = 1'b1;
end
```

---

#### A1-8: `ADDC rd, rs1, rs2`（加法 +1，有些教学指令）
```verilog
4'b1010: begin   // ADD-with-carry-bit-set
    result = src1 + src2 + 32'd1;
    result_valid = 1'b1;
end
```

---

### 类别 A2：逻辑运算

#### A2-1: `NAND rd, rs1, rs2`
```verilog
4'b1010: begin   // NAND
    result = ~(src1 & src2);
    result_valid = 1'b1;
end
```

---

#### A2-2: `NOR rd, rs1, rs2`（MIPS 特色，没有 NOT 时用它）
```verilog
4'b1010: begin   // NOR
    result = ~(src1 | src2);
    result_valid = 1'b1;
end
```

---

#### A2-3: `XNOR rd, rs1, rs2`（= XOR 取反）
```verilog
4'b1010: begin   // XNOR
    result = ~(src1 ^ src2);
    result_valid = 1'b1;
end
```

---

#### A2-4: `ANDN rd, rs1, rs2`（= ARM 的 BIC）
```verilog
4'b1010: begin   // ANDN / BIC
    result = src1 & ~src2;
    result_valid = 1'b1;
end
```

---

#### A2-5: `ORN rd, rs1, rs2`
```verilog
4'b1010: begin   // ORN
    result = src1 | ~src2;
    result_valid = 1'b1;
end
```

---

### 类别 A3：移位 / 位操作

#### A3-1: `ROL rd, rs1, rs2`（循环左移）
```verilog
4'b1010: begin   // ROL
    result = (src1 << src2[4:0]) | (src1 >> (32 - src2[4:0]));
    result_valid = 1'b1;
end
```

**注意**：当 src2[4:0]=0 时，`32 - 0 = 32`，对 32-bit 数右移 32 是<u>未定义行为</u>。Vivado 综合通常给 0，所以结果仍正确（左移 0 = 原值）。如要保险：

```verilog
// 安全版
wire [4:0] sh = src2[4:0];
4'b1010: begin
    result = (sh == 0) ? src1 : (src1 << sh) | (src1 >> (32 - sh));
    result_valid = 1'b1;
end
```

但在 `always @(*)` 里不能声明 wire，必须把 sh 计算放进表达式：

```verilog
4'b1010: begin   // ROL (inline-safe)
    if (src2[4:0] == 5'b0)
        result = src1;
    else
        result = (src1 << src2[4:0]) | (src1 >> (32 - src2[4:0]));
    result_valid = 1'b1;
end
```

---

#### A3-2: `ROR rd, rs1, rs2`（循环右移）
```verilog
4'b1010: begin   // ROR
    if (src2[4:0] == 5'b0)
        result = src1;
    else
        result = (src1 >> src2[4:0]) | (src1 << (32 - src2[4:0]));
    result_valid = 1'b1;
end
```

---

#### A3-3: `BITREV / RBIT rd, rs1`（位反转，32 位翻转）

**方法 1：循环展开（最稳）**
```verilog
4'b1010: begin   // BITREV
    result = {src1[0],  src1[1],  src1[2],  src1[3],
              src1[4],  src1[5],  src1[6],  src1[7],
              src1[8],  src1[9],  src1[10], src1[11],
              src1[12], src1[13], src1[14], src1[15],
              src1[16], src1[17], src1[18], src1[19],
              src1[20], src1[21], src1[22], src1[23],
              src1[24], src1[25], src1[26], src1[27],
              src1[28], src1[29], src1[30], src1[31]};
    result_valid = 1'b1;
end
```

**方法 2：integer 循环（如果允许）**
```verilog
integer i;  // 必须在 module 顶层声明，不在 always 里
4'b1010: begin
    for (i = 0; i < 32; i = i + 1) result[i] = src1[31-i];
    result_valid = 1'b1;
end
```

---

#### A3-4: `REV8 / REV rd, rs1`（字节反转）
```verilog
4'b1010: begin   // REV8
    result = {src1[7:0], src1[15:8], src1[23:16], src1[31:24]};
    result_valid = 1'b1;
end
```

---

#### A3-5: `REV16 rd, rs1`（半字内字节反转）
```verilog
4'b1010: begin   // REV16
    result = {src1[23:16], src1[31:24], src1[7:0], src1[15:8]};
    result_valid = 1'b1;
end
```

---

#### A3-6: `POPCOUNT / CPOP rd, rs1`（1 的个数）
```verilog
4'b1010: begin   // POPCOUNT
    result = src1[0]  + src1[1]  + src1[2]  + src1[3]  +
             src1[4]  + src1[5]  + src1[6]  + src1[7]  +
             src1[8]  + src1[9]  + src1[10] + src1[11] +
             src1[12] + src1[13] + src1[14] + src1[15] +
             src1[16] + src1[17] + src1[18] + src1[19] +
             src1[20] + src1[21] + src1[22] + src1[23] +
             src1[24] + src1[25] + src1[26] + src1[27] +
             src1[28] + src1[29] + src1[30] + src1[31];
    result_valid = 1'b1;
end
```

**注**：32 个 1-bit 相加最大值是 32，可以放在 6 bit 里。直接加没问题。

---

#### A3-7: `CLZ rd, rs1`（前导零计数）—— 复杂！

**方法：priority encoder 风格**
```verilog
4'b1010: begin   // CLZ
    casez (src1)
        32'b1???????????????????????????????: result = 32'd0;
        32'b01??????????????????????????????: result = 32'd1;
        32'b001?????????????????????????????: result = 32'd2;
        32'b0001????????????????????????????: result = 32'd3;
        // ... 总共 33 个 case
        32'b00000000000000000000000000000001: result = 32'd31;
        32'b00000000000000000000000000000000: result = 32'd32;
        default: result = 32'd32;
    endcase
    result_valid = 1'b1;
end
```

⚠ **太长，不推荐手写**。如果老师真考 CLZ，时间不够就拒绝答这一题。

---

#### A3-8: `CTZ rd, rs1`（后导零计数）
类似 CLZ 但反方向，同样麻烦。

---

#### A3-9: `BCLR rd, rs1, rs2`（Zbs，清除某一位）
```verilog
4'b1010: begin   // BCLR: rd = rs1 & ~(1 << rs2[4:0])
    result = src1 & ~(32'b1 << src2[4:0]);
    result_valid = 1'b1;
end
```

---

#### A3-10: `BSET rd, rs1, rs2`（设置某一位）
```verilog
4'b1010: begin   // BSET
    result = src1 | (32'b1 << src2[4:0]);
    result_valid = 1'b1;
end
```

---

#### A3-11: `BEXT rd, rs1, rs2`（提取某一位）
```verilog
4'b1010: begin   // BEXT
    result = (src1 >> src2[4:0]) & 32'b1;
    result_valid = 1'b1;
end
```

---

### 类别 A4：比较类（Set if X）

#### A4-1: `SEQ rd, rs1, rs2`（set if equal）
```verilog
4'b1010: begin   // SEQ
    result = (src1 == src2) ? 32'd1 : 32'd0;
    result_valid = 1'b1;
end
```

---

#### A4-2: `SNE rd, rs1, rs2`（set if not equal）
```verilog
4'b1010: begin   // SNE
    result = (src1 != src2) ? 32'd1 : 32'd0;
    result_valid = 1'b1;
end
```

---

#### A4-3: `SGT rd, rs1, rs2`（set if greater than, signed）
```verilog
4'b1010: begin   // SGT
    result = ($signed(src1) > $signed(src2)) ? 32'd1 : 32'd0;
    result_valid = 1'b1;
end
```

---

#### A4-4: `SLE rd, rs1, rs2`（set if less or equal）
```verilog
4'b1010: begin   // SLE
    result = ($signed(src1) <= $signed(src2)) ? 32'd1 : 32'd0;
    result_valid = 1'b1;
end
```

---

#### A4-5: `SGE rd, rs1, rs2`（set if greater or equal）
```verilog
4'b1010: begin   // SGE
    result = ($signed(src1) >= $signed(src2)) ? 32'd1 : 32'd0;
    result_valid = 1'b1;
end
```

---

### 类别 A5：字节 / 半字扩展

#### A5-1: `SEXT.B rd, rs1`（字节符号扩展）
```verilog
4'b1010: begin   // SEXT.B
    result = {{24{src1[7]}}, src1[7:0]};
    result_valid = 1'b1;
end
```

**测试**：src1=0x000000FF → rd=0xFFFFFFFF（-1）。src1=0x0000007F → rd=0x0000007F（127）。

---

#### A5-2: `SEXT.H rd, rs1`（半字符号扩展）
```verilog
4'b1010: begin   // SEXT.H
    result = {{16{src1[15]}}, src1[15:0]};
    result_valid = 1'b1;
end
```

---

#### A5-3: `ZEXT.B rd, rs1`（字节零扩展，等于 AND 0xFF）
```verilog
4'b1010: begin   // ZEXT.B
    result = {24'b0, src1[7:0]};
    result_valid = 1'b1;
end
```

---

#### A5-4: `ZEXT.H rd, rs1`（半字零扩展）
```verilog
4'b1010: begin   // ZEXT.H
    result = {16'b0, src1[15:0]};
    result_valid = 1'b1;
end
```

---

### 类别 A6：条件传送（CMOV）

#### A6-1: `MOVN rd, rs1, rs2`（MIPS, if rs2 != 0 then rd = rs1）

⚠ **特殊**：当条件不成立时，rd 应保持原值。但我们的 datapath 是单周期，rd 每个有效指令都会被覆盖。
**变通方法**：当 rs2==0 时，让 alu_op = ADD with src2=x0（即 result = rs1）。但这需要改 reg_write_en，太麻烦。
**更简单**：直接当条件不成立时，让 result = 0（语义可能和原 ISA 不完全一致，但考试只看结果对错）：

```verilog
4'b1010: begin   // MOVN: rd = (rs2 != 0) ? rs1 : 0  (近似)
    result = (src2 != 32'b0) ? src1 : 32'b0;
    result_valid = 1'b1;
end
```

如果老师严格要求"条件不成立时 rd 保持"，则需要在 controller.v 里加 `reg_write_en = (rs2 != 0)`，但这需要把 rs2_val 引到 controller，复杂。

---

#### A6-2: `MASKEQZ rd, rs1, rs2`（LoongArch, rd = (rs2 == 0) ? 0 : rs1）
```verilog
4'b1010: begin   // MASKEQZ
    result = (src2 == 32'b0) ? 32'b0 : src1;
    result_valid = 1'b1;
end
```

---

#### A6-3: `MASKNEZ rd, rs1, rs2`（rd = (rs2 != 0) ? 0 : rs1）
```verilog
4'b1010: begin   // MASKNEZ
    result = (src2 != 32'b0) ? 32'b0 : src1;
    result_valid = 1'b1;
end
```

---

### 类别 A7：复合操作（Shift-Add 类）

#### A7-1: `SH1ADD rd, rs1, rs2`（rd = (rs1 << 1) + rs2）
```verilog
4'b1010: begin   // SH1ADD
    result = (src1 << 1) + src2;
    result_valid = 1'b1;
end
```

---

#### A7-2: `SH2ADD rd, rs1, rs2`
```verilog
4'b1010: begin   // SH2ADD
    result = (src1 << 2) + src2;
    result_valid = 1'b1;
end
```

---

#### A7-3: `SH3ADD rd, rs1, rs2`
```verilog
4'b1010: begin
    result = (src1 << 3) + src2;
    result_valid = 1'b1;
end
```

---

#### A7-4: `ALSL rd, rs1, rs2, sa`（LoongArch, rd = (rs1 << sa) + rs2，sa 是 2-bit 立即数）

⚠ 涉及指令里的立即数 sa（2-bit），需要从指令字段抠出来。如果 sa 在 instr[16:15] 之类的位置，需要在 controller 里把它传给 ALU。但 ALU 没多余输入端口。

**变通**：如果 sa 是固定值（如老师说"我们的 ALSL sa 永远 = 2"），就和 SH2ADD 一样。
**否则**：需要扩展 ALU 加一个 `sa` 输入端口，比较麻烦。

如果老师确实给变长 sa，考虑用 SH1ADD/SH2ADD/SH3ADD 三个固定版本应付。

---

### 类别 B：立即数运算（I-type）

#### B-1: `XADDI rd, rs1, imm`（带立即数的算术）

**和 R-type 唯一区别**：opcode 用 I-type（0010011），src2_is_imm = 1。

**controller.v 加（在 7'b0010011 case 里）：**
```verilog
3'b???: begin  // 替换成老师的 funct3
    alu_op       = 4'b1010;
    reg_write_en = 1'b1;
    src2_is_imm  = 1'b1;     // ★ 区别：用立即数
    ctrl_valid   = 1'b1;
end
```

**alu.v 同 R-type 模板**（ALU 不区分 imm/rs2，反正 src2 都是 32-bit 数）。

---

#### B-2: 立即数布局非标准（罕见）

如果老师说"imm 在 [11:4]"（不是标准 [31:20]），改 imm_gen.v：

```verilog
// imm_gen.v 加新 case
3'b101: imm_out = {24'b0, instr[11:4]};   // 8-bit 零扩展
// 或
3'b101: imm_out = {{24{instr[11]}}, instr[11:4]};   // 8-bit 符号扩展
```

然后在 decode_unit.v 对应 opcode 的 case 里发 `imm_sel = 3'b101`。

---

### 类别 D：非标准 opcode 位置（罕见，但要会）

#### D-1: opcode 在 instr[31:28]（高 4 位）

**改 decode_unit.v**（在所有 case 之前判断）：

```verilog
// decode_unit.v 修改 always 块
always @(*) begin
    if (!instr_valid) begin
        ... // 全清零
    end
    else if (instr[31:28] == 4'h5) begin   // ★ 老师指定的高位 opcode
        dec_valid = 1'b1;
        opcode    = 7'b1111111;            // 内部不冲突的标识值
        rd_idx    = instr[27:23];          // 老师指定的 rd 位置
        rs1_idx   = instr[22:18];
        rs2_idx   = instr[17:13];
        funct3    = 3'b000;
        funct7    = 7'b0000000;
        imm_sel   = 3'b000;
    end
    else case (instr[6:0])
        ... // 原有 RV32I case 保留
    endcase
end
```

**改 controller.v**（在 default 里兜底判断）：

```verilog
default: begin
    if (instr[31:28] == 4'h5) begin   // 同样的检测
        alu_op       = 4'b1010;
        reg_write_en = 1'b1;
        src2_is_imm  = 1'b0;
        ctrl_valid   = 1'b1;
    end else begin
        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
    end
end
```

---

#### D-2: 寄存器号只有 4 bit（只能用 x0-x15）

**改 decode_unit.v** 在切片时补 0：

```verilog
rd_idx  = {1'b0, instr[27:24]};   // 4-bit 寄存器号 + 高位补 0
rs1_idx = {1'b0, instr[23:20]};
rs2_idx = {1'b0, instr[19:16]};
```

regfile 仍然 32 个寄存器，只是这条新指令只能访问 x0-x15。其他不变。

---

## 5. 决策树（30 秒看题归类）

```
老师给的指令长什么样？
│
├─ R-type（3 个寄存器，无立即数）
│   │
│   ├─ opcode 在 [6:0]?
│   │   ├─ 是 → 类别 A：改 controller + alu（最常见 95%）
│   │   └─ 否 → 类别 D-1：还要改 decode_unit
│   │
│   └─ 寄存器号是 5 bit 标准的?
│       ├─ 是 → 不需要额外处理
│       └─ 否（如 4 bit）→ 类别 D-2：decode_unit 补 0
│
├─ I-type（2 寄存器 + 立即数）
│   │
│   ├─ 立即数布局是标准 RV32I 5 种之一?
│   │   ├─ 是 → 类别 B-1：只改 controller + alu，src2_is_imm=1
│   │   └─ 否 → 类别 B-2：还要改 imm_gen
│   │
│
├─ 一元指令（只用 rs1，rd = f(rs1)）
│   │ 例：ABS, NEG, BITREV, REV8, SEXT.B/H, CLZ
│   │ 当作 R-type 处理（rs2 字段在指令里可能为 0），改 alu 即可
│   │
│
└─ 涉及内存访问 / PC 跳转 / 浮点 / 多周期
    └─ ★ 拒绝答题 ★ 这种题改 datapath，110 分钟根本来不及
```

---

## 6. 5 步现场操作流程

### Step 1: 看清题目（3 分钟）
- 拍照存证（题目纸条 + 测试样例）
- 在草稿纸上拆解指令机器码：opcode / funct3 / funct7 / rd / rs1 / rs2
- 确定属于第 5 节决策树哪个分支

### Step 2: 改 alu.v（5 分钟）
- 选空闲 op_sel（推荐 `4'b1010`）
- 加新 case，写运算表达式
- ★ 记得写 `result_valid = 1'b1`

### Step 3: 改 controller.v（5 分钟）
- 定位 opcode case（一般 `7'b0110011`）
- 在对应 funct3 子 case 里加 `else if (instr[31:25] == ...)` 分支
- 4 个赋值一个都不能少：alu_op / reg_write_en / src2_is_imm / ctrl_valid

### Step 4: 改 batch_test.mem / batch_test.hex（5 分钟）

测试程序模板（用 rars 生成，然后替换占位符）：

```asm
.text
    lui  a0, 0x4         # a0 = 0x4000
    lw   a1, 0(a0)       # 编号 (=0)
    lw   a2, 4(a0)       # src1
    lw   a3, 8(a0)       # src2
    add  s0, a2, a3      # ★ 占位符，rars 生成后替换成老师机器码
    sw   s0, 12(a0)      # 结果写到 0x400c
end_loop:
    jal  x0, end_loop    # 死循环
```

用 rars 生成 hex，找到 `add s0, a2, a3` 对应的那行机器码 `00d60433`，**替换为老师给的 32-bit 机器码**。详细替换流程见 [exam-hex-guide.md](exam-hex-guide.md)。

⚠ **路径**：如果现场打开的是最终提交包里的 `cpu_project.xpr`，优先改 `cpu_project.srcs/sources_1/imports/new/batch_test.mem`；如果还在开发仓库源码树里，才改 `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/batch_test.mem`。如果现场工程的 `instruction_memory.v` 明确使用 `.hex`，再改同目录下的 `batch_test.hex`。

### Step 5: Vivado 综合 + 上板（15 分钟）
1. **打开 Vivado**，工程已在 D 盘备份
2. **Flow Navigator → Generate Bitstream**（自动跑 synth + impl + bit）
3. 等 8-15 分钟（用 Tcl Console 看进度）
4. **Program Device**（Hardware Manager → Program → 选 .bit）
5. 在 difftest 工具里 Load + Run + 看 0x400c 结果

---

## 7. 紧急速查表

### 7.1 controller.v 4 信号常用值

| 指令类型 | alu_op | reg_write_en | src2_is_imm | ctrl_valid |
|---|---|---|---|---|
| 新 R-type 算术 | 4'b1010 | 1 | 0 | 1 |
| 新 I-type 立即数算术 | 4'b1010 | 1 | 1 | 1 |
| 新 store-like（不写回）| 0011 | **0** | 1 | 1 |
| 新 branch-like | 0011 | **0** | 0 | 1 |

### 7.2 alu.v 空闲 op_sel 编码

| 编码 | 状态 | 备注 |
|---|---|---|
| `4'b1010` | ✅ 空闲 | **推荐首选** |
| `4'b1011` | ✅ 空闲 | 备用 |
| `4'b1111` | ✅ 空闲 | 备用 |
| 其他 0000-1110 | ❌ 已占用 | RV32I / LUI / AUIPC / LINK |

### 7.3 Verilog 速查

| 想干啥 | 写法 |
|---|---|
| 有符号比较 | `$signed(a) < $signed(b)` |
| 有符号右移 | `$signed(a) >>> n` |
| 符号扩展 8→32 | `{{24{a[7]}}, a[7:0]}` |
| 零扩展 8→32 | `{24'b0, a[7:0]}` |
| 取反 (NOT) | `~a` |
| 取负 (negate) | `(~a) + 1` 或 `-a` |
| 拼接 | `{a, b, c}` |
| 按位复制 | `{N{a}}` (例：`{32{1'b1}}` = 全 1) |
| 三目 | `(cond) ? x : y` |
| 选位 | `a[7:0]` |
| 移位（位数取低 5 位）| `a << b[4:0]` |

### 7.4 hex 文件位置

优先使用：

最终提交包里优先改：

`cpu_project.srcs/sources_1/imports/new/batch_test.mem`

开发仓库源码树里对应的是：

`cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/batch_test.mem`

历史/备份路径可能还有：

`cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/batch_test.hex`

最终以 `instruction_memory.v` 里的 `$readmemh(HEX_FILE, mem)` 和 `HEX_FILE` 参数为准。当前上板最稳做法是让 `HEX_FILE = "batch_test.mem"`，并把 `batch_test.mem` 加入 Vivado 工程。

⚠ **修改后必须重新 generate bitstream**（不只是 synth），否则 .bit 里的 imem 还是旧数据。

### 7.5 difftest 操作

1. 启动 Difftest_gui v1.4
2. 串口连开发板（COM 选对，波特率默认即可）
3. Tab：**TestCase Verify**
4. Load → 选老师给的测试用例 csv/json
5. Run → 自动测试
6. 看结果：0x400c 对了 → ✅；否则 ❌

### 7.6 占位符技巧（最重要！）

```asm
# 占位符
add  s0, a2, a3        # 编号会替换成老师机器码

# 加载源操作数
lui  a0, 0x4           # a0 = 0x4000
lw   a1, 0(a0)         # 编号
lw   a2, 4(a0)         # src1 (a0 + 4)
lw   a3, 8(a0)         # src2 (a0 + 8)

# 输出
sw   s0, 12(a0)        # 0x400c

# 死循环（必须！防 PC 跑飞）
1: jal  x0, 1b
```

---

## 8. 避坑清单

### 8.1 controller.v
| 坑 | 现象 | 修复 |
|---|---|---|
| 漏赋值某个信号 | latch inferred（synth 报错）| 4 个信号永远全写 |
| 忘了 `ctrl_valid=1` | 指令被当 NOP，PC 走但啥也不发生 | 必须写 |
| R-type 写 `src2_is_imm=1` | ALU 用了 imm 代替 rs2，结果错 | R-type 写 0 |
| store/branch 写 `reg_write_en=1` | 寄存器被乱写 | store/branch 写 0 |
| 新 funct7 撞老 ADD/SUB | ADD 失效 | 用 `7'b0010000` 等没占用的值 |

### 8.2 alu.v
| 坑 | 现象 | 修复 |
|---|---|---|
| `alu_op` 写的值在 alu.v 没对应 case | ALU 输出 0 | 编号必须对应 |
| 漏写 `result_valid=1'b1` | latch inferred | 必须写 |
| 移位用 `src2` 而不是 `src2[4:0]` | 移位量太大，结果 0 | 必须用低 5 位 |
| SRA 没用 `$signed()` | 算术右移变成逻辑右移 | 必须 `$signed(src1) >>> ...` |
| 比较没用 `$signed()` | 有符号变无符号比较 | `($signed(a) < $signed(b))` |

### 8.3 hex / 工程
| 坑 | 现象 | 修复 |
|---|---|---|
| 改 hex 后没 generate bitstream | .bit 里还是旧指令 | 必须重跑 implementation |
| hex 文件没和工程关联 | `$readmemh` 找不到 | 检查 Sources 里 hex 是不是 .mem 文件类型 |
| 占位符 add 编码写错 | rars 算出来不是预期 hex | 用 rars 验证，对照 |
| 替换占位符替换错位置 | 别的 add 也被替换 | 全文搜索时认准 add s0,a2,a3 的唯一 hex |

### 8.4 测试环境
| 坑 | 现象 | 修复 |
|---|---|---|
| 用 mode=1（pipeline）测 | 新指令可能跟 hazard 逻辑冲突 | **用 mode=0 单周期最稳** |
| 重启 Vivado 后路径丢失 | 资料没保存到 D 盘，C 盘重启丢了 | **务必备份到 D 盘** |
| 没断开 hw_server 直接关 | 下次连不上板 | Tcl Console: `disconnect_hw_server` |

### 8.5 心理 / 时间管理
- **110 分钟时间分配**：5 min 看题 + 15 min 改代码 + 15 min 综合 + 10 min 上板测试 + 留 30 min buffer
- **不要慌**：题目大概率是 A1-A4 类，半小时能写完
- **不要硬刚**：遇到 CLZ/CTZ/BSTRPICK 这种复杂题，直接告诉老师"时间不够，拿部分分"
- **保存 commit**：每个改动 commit 一次，万一搞砸了 `git reset --hard` 回到上一个 commit

---

## 附录：常用机器码自查工具

### A.1 在线汇编器
- https://riscvasm.lucasteske.dev/ （rars 网页版）
- 但考试断网，**必须本地 rars**

### A.2 手算 R-type 机器码

```
RV32I R-type 32-bit 格式：
funct7  rs2    rs1   funct3  rd    opcode
[31:25] [24:20] [19:15] [14:12] [11:7] [6:0]
```

例：`MAX s0, a0, a1`（funct7=0010000, funct3=000, opcode=0110011）
- s0 = x8 = 01000
- a0 = x10 = 01010
- a1 = x11 = 01011

拼接：
```
0010000  01011  01010  000  01000  0110011
= 0010 0000 1011 0101 0000 0100 0011 0011
= 0x20B5_0433
```

### A.3 验证机器码

把老师给的 hex 拆开看是不是 R-type：
```
0x20B50433
= 0010 0000 1011 0101 0000 0100 0011 0011
  ↑funct7↑  ↑rs2↑  ↑rs1↑  ↑f3↑ ↑ rd ↑ ↑opcode↑
= 0010000  01011  01010  000   01000  0110011
= funct7=0010000, rs2=11, rs1=10, funct3=0, rd=8, opcode=0110011 ✓
```

---

## 9. 现场改代码定位教学

这一节回答“我到底该改哪个文件、改到哪一层”。现场不要凭感觉改，先按下面的层级判断。

### 9.1 只要是 `rd = f(rs1, rs2)`，优先只改两个文件

典型题：

```text
AAA s0, a0, a1
语义：s0 = a0 & ~a1
机器码：老师给 0x........
```

如果老师给的机器码仍然是 RV32I R-type 字段位置：

```text
[31:25] funct7
[24:20] rs2
[19:15] rs1
[14:12] funct3
[11:7]  rd
[6:0]   opcode
```

那只改：

- `controller.v`：识别新 `funct7/funct3/opcode`，输出新 `alu_op`
- `alu.v`：新增 `alu_op` 对应的运算表达式

不要改 `single_cycle_core.v`、`wb_mux.v`、`regfile.v`。

### 9.2 `controller.v` 的最小模板

在 `opcode = 7'b0110011` 的 R-type case 里，找到对应 `funct3`，加一个 `else if`：

```verilog
else if (instr[31:25] == 7'b0010000) begin   // TODO: 换成老师给的 funct7
    alu_op       = 4'b1010;  // TODO: 必须和 alu.v 新 case 一致
    reg_write_en = 1'b1;     // rd 要写回
    src2_is_imm  = 1'b0;     // R-type 用 rs2
    ctrl_valid   = 1'b1;     // 不写 1 就会被当 NOP
end
```

四个信号的含义：

| 信号 | 写错后的表现 |
|---|---|
| `alu_op` | 结果是 0 或走错旧运算 |
| `reg_write_en` | ALU 算对了但寄存器没写回 |
| `src2_is_imm` | R-type 错用立即数，结果离谱 |
| `ctrl_valid` | 指令被当成 NOP，结果常为 0 |

### 9.3 `alu.v` 的最小模板

在已有 case 后面加：

```verilog
4'b1010: begin   // TODO: 写新指令名和语义
    result = /* TODO: 运算表达式 */;
    result_valid = 1'b1;
end
```

常用表达式：

```verilog
// ANDN / BIC
result = src1 & ~src2;

// MAX signed
result = ($signed(src1) > $signed(src2)) ? src1 : src2;

// MIN signed
result = ($signed(src1) < $signed(src2)) ? src1 : src2;

// MAXU unsigned
result = (src1 > src2) ? src1 : src2;

// XNOR
result = ~(src1 ^ src2);

// SH1ADD
result = (src1 << 1) + src2;

// BSET
result = src1 | (32'b1 << src2[4:0]);

// BCLR
result = src1 & ~(32'b1 << src2[4:0]);

// SEXT.B
result = {{24{src1[7]}}, src1[7:0]};
```

### 9.4 什么时候必须改 `decode_unit.v`

只有字段位置不是 RV32I 标准位置时才改。

例：老师给的是高 4 位 opcode：

```text
[31:28] opcode
[27:23] rd
[22:18] rs1
[17:13] rs2
[12:0]  unused
```

则在 `decode_unit.v` 的原有 `case (instr[6:0])` 前面加优先分支：

```verilog
else if (instr[31:28] == 4'h5) begin
    dec_valid = 1'b1;
    opcode    = 7'b1111111;   // 内部唯一标识，避开现有 opcode
    rd_idx    = instr[27:23];
    rs1_idx   = instr[22:18];
    rs2_idx   = instr[17:13];
    funct3    = 3'b000;
    funct7    = 7'b0000000;
    imm_sel   = 3'b000;
end
```

然后 `controller.v` 也要能识别同一条新指令。现场最快可以直接在 `controller.v` 的 `default` 里兜底判断：

```verilog
default: begin
    if (instr[31:28] == 4'h5) begin
        alu_op       = 4'b1010;
        reg_write_en = 1'b1;
        src2_is_imm  = 1'b0;
        ctrl_valid   = 1'b1;
    end else begin
        {alu_op, reg_write_en, src2_is_imm, ctrl_valid} = 7'b0;
    end
end
```

### 9.5 什么时候改 `imm_gen.v`

只有老师给的是立即数指令，而且立即数字段不是现有 RV32I I/S/B/U/J 格式时才改。

例：立即数在低 8 位：

```text
[7:0] imm8
```

则给 `imm_gen.v` 加一个新 `imm_sel`：

```verilog
3'b101: imm_out = {24'b0, instr[7:0]};              // zero-extend
// 或
3'b101: imm_out = {{24{instr[7]}}, instr[7:0]};     // sign-extend
```

然后在 `decode_unit.v` 对应新指令分支里写：

```verilog
imm_sel = 3'b101;
```

`controller.v` 里必须：

```verilog
src2_is_imm = 1'b1;
```

### 9.6 什么时候改 `single_cycle_core.v` / `wb_mux.v`

现场尽量不要碰。只有结果来源不是 ALU 时才需要：

| 新指令类型 | 是否建议现场做 | 需要额外改动 |
|---|---|---|
| ALU 运算 | 建议 | 不需要 |
| load-like | 不建议 | `is_load`/LSU/wb_sel |
| store-like | 不建议 | LSU 写使能/地址 |
| branch/jump-like | 不建议 | redirect/PC |
| CSR/trap-like | 不建议 | csr_file/redirect |

如果老师题目允许选择，优先选 ALU 类。

### 9.7 修改后最小验证路径

1. 看 `imem_rdata` 是否等于老师机器码。
2. 看 `controller.v` 输出：`ctrl_valid=1`，`alu_op=4'b1010`。
3. 看 `alu.v` 输出：`result` 是否等于手算值，`result_valid=1`。
4. 看 `sw s0,12(a0)` 后 `0x400c` 是否等于 expected。

如果第 1 步错，是 hex/IMEM 问题；如果第 2 步错，是 controller 问题；如果第 3 步错，是 alu 问题；如果前三步都对但 Difftest 错，是写回或测试程序问题。

---

## 结语

**记住三句话**：

1. **95% 题目是 R-type 简单 ALU 运算**，只改 alu.v + controller.v 两个地方。
2. **4 个控制信号必须全赋值**：alu_op / reg_write_en / src2_is_imm / ctrl_valid。
3. **空闲 op_sel 用 `4'b1010`**，这是你的"祖传新指令编号"。

祝考试顺利。

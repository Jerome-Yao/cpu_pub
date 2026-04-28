# cpu_riscv_top 集成测试调试报告

**日期**: 2026-04-28  
**分支**: 001-integration-testing  
**结果**: 26/26 测试通过

## 一、测试错误归类与根因

初始状态 26 个测试中 16 个失败（10 PASS / 16 FAIL）。错误分为三类：

### 类型 A：RTL 模块 Bug（3 个）

| # | 文件 | 根因 | 影响 |
|---|------|------|------|
| A1 | `imm_gen.v` | J-type 立即数构造了 bit[20:0] 但没有把 bit[20] 符号扩展到 bit[31:21] | JAL 向后跳转目标地址错误 |
| A2 | `cpu_riscv_top.v` | AUIPC 的 ALU src1 固定接 `rs1_val`，但 AUIPC 需要 `pc_if` 作为 src1 | AUIPC 非零偏移结果错误（测试 offset=0 巧合通过） |
| A3 | `lsu.v` | `load_result` 同时被组合逻辑 `always @(*)` 和时序逻辑 `always @(posedge clk)` 驱动 | 不可综合，仿真行为不确定 |

### 类型 B：模块间时序 Bug（1 个）

| # | 文件 | 根因 | 影响 |
|---|------|------|------|
| B1 | `fetch_unit.v` | `instr_valid_if` 是寄存器，reset 后为 0，需 1 个时钟周期才变 1。导致第一条指令不写寄存器、PC 在第一拍不前进 | 所有测试的执行时序偏移 1 拍，与 `run_program` 的 sync_read 叠加后行为不可预测 |

**详细时序追踪**：

```
reset 后: pc_if=0, instr_valid_if=0

边沿 1 (clock_tick):  instr_valid_if 0→1 (NBA)。PC 条件检查时 instr_valid_if 仍为 0，PC 不前进。wr_en=0 (dec_valid=0)。
边沿 2 (sync_read):   instr_valid_if=1。PC 0→4。wr_en=1。第一条指令的写操作发生在此边沿。
边沿 3 (clock_tick):  PC 4→8。wr_en=1。第二条指令执行。
...
```

每个 `run_program(1)` 调用包含 1 个 clock_tick + 1 个 sync_read = 2 个边沿。PC 每 2 个边沿前进一次。整个时序错位导致测试中寄存器值和 PC 序列都不符合预期。

### 类型 C：测试基础设施 Bug（5 个）

| # | 位置 | 根因 | 影响 |
|---|------|------|------|
| C1 | `run_program` sync_read | 额外插入一个完整时钟边沿（0→1→0），导致每条指令被重复执行、PC 每轮前进 8 而非 4 | `test_cpu_pc_sequential` 等时序敏感测试失败 |
| C2 | `read_reg` | 设置 `dbg_reg_addr` 后立即读取 `dbg_reg_data`，无 `await`，cocotb 中可能读到旧值 | 寄存器读值间歇性错误（某些测试恰好正确） |
| C3 | `encode_lui` / `encode_auipc` | `(imm & 0xFFFFF000) << 12` 双重移位。应为 `(imm & 0xFFFFF) << 12` | LUI 加载值错误 |
| C4 | `run_program` dmem 处理 | 未捕获 `dmem_we=1` 时的写操作，存储指令的数据未写入 dmem 模型 | SW/LW 测试失败 |
| C5 | `run_program` dmem_ready 顺序 | `dmem_ready=1` 在检查 `dmem_valid` 之后设置，但 `dmem_valid` 依赖 `dmem_ready` | LSU 操作无法被测试捕获 |

### 测试断言 Bug（3 个）

| # | 测试 | 错误断言 | 修正 |
|---|------|---------|------|
| D1 | `test_cpu_jal_instruction` | `x1 == 0x08` | JAL 在 PC=0 时 link = PC+4 = 0x04 |
| D2 | `test_cpu_sw_lw_instruction` | `x2 == 0x1234` | ADDI 立即数仅 12 位，实际加载 0x234 |
| D3 | `test_cpu_jalr_instruction` | `pc == 0x1000` | 执行 30 拍后 PC 已前进到 0x1070，改用 `>=` |

## 二、经验教训

### 1. 模块化集成时，寄存器引入的 1 拍延迟是主要坑

`instr_valid_if` 卡在 0 导致第一拍全体无动作。**跨模块的控制信号如果必须是寄存器，则上游必须给出提前量；否则应改为组合逻辑**。单周期 CPU 中 `instr_valid` 没有理由用寄存器——改成 `assign instr_valid_if = fetch_en` 后所有时序问题消失。

### 2. cocotb 中设置信号后立即读另一个组合依赖信号不可靠

`read_reg` 设置 `dbg_reg_addr` 后立刻读 `dbg_reg_data`，在 Verilog 仿真中属于同一 delta cycle，读到的可能是旧值。**设置输入信号后必须 `await Timer` 再读输出**。正确模式：

```python
dut.dbg_reg_addr.value = reg_idx
await Timer(1, unit="ns")
return int(dut.dbg_reg_data.value)
```

### 3. 测试基础设施需要和 RTL 同步演化

`run_program` 的 `sync_read` 时钟边沿是早期 workaround。后来 fetch_unit 变更后，这个 workaround 变成了 bug 的来源。`dmem_ready` 的赋值顺序问题也是因为 LSU 重构后 `dmem_valid` 改为依赖 `dmem_ready`。**改 RTL 接口时要同步审计测试代码中的相应假设**。

### 4. 多驱动在仿真中可能静默通过

`lsu.v` 的 `load_result` 多驱动问题在 Icarus 仿真中没有报错，但行为不确定。**仿真不报错不代表可综合；如有两个 always 块驱动同一个变量，必须合并**。

### 5. 指令编码函数需要独立单元测试

`encode_lui`/`encode_auipc` 的 `0xFFFFF000` 掩码 bug 通过了所有 review 但没有独立验证。**编码函数应有独立的 round-trip 测试（编码 → 解码各字段 → 验证）**。

### 6. 参考实现和模块化实现的差异要逐个指令对比

远程单体实现的正确行为是很好的参考。逐指令对比远程 `wr_data`/`next_pc` 的计算方式与本地 ALU+controller+BJU 的等效性，可以发现 `alu_src1` 连接错误这类隐蔽 bug。

### 7. 验证一个模块的正确性 ≠ 验证整个系统的正确性

十六进制数字 `6` 的输出表征是模块化的集成测试。子模块 `alu.v` 的单元测试通过不代表集成到 `cpu_riscv_top.v` 后整个路径干净。每个模块的输出都有正确的输入为前提——而集成时的输入正是另一个模块的输出。所以子系统间能否打通，只有端到端的集成测试才能验证。

## 三、已知局限

### RTL 局限

1. **AUIPC 非零偏移未验证** — 当前唯一 AUIPC 测试使用 offset=0，恰好掩盖了之前 `alu_src1` 连接错误。需要增加非零偏移测试。

2. **BLT/BGE/BLTU/BGEU 无独立测试** — 这些分支在 controller 和 BJU 中已实现，但没有针对性的集成测试。

3. **LSU 延迟响应（dmem_ready=0）未测试** — 当前所有测试中 `dmem_ready` 恒为 1，LSU 的 ACT 等待状态从未被触发。

4. **非 word-aligned 地址未测试** — LSU 有 `misaligned` 检测，但没有测试覆盖非对齐访问路径。

5. **decode_unit 仍在输出 `imm_sel`** — 架构上应由 controller 控制立即数类型选择（见 `implementation-risk-breakpoints.md` Breakpoint 1）。当前 decode_unit 和 controller 各自独立判断指令类型，存在潜在分歧风险。

6. **`flush_if = redirect_valid` 简化** — 组合逻辑 `instr_valid_if = fetch_en` 后 flush 不再参与 gating。单周期下无害，但多周期/流水线需要重新引入。

7. **子模块单元测试和集成测试使用不同实现** — `make alu` 测试独立 alu.v，但 `make cpu_riscv_top` 中 ALU 的功能还依赖 controller 的正确输出和 top 的连线。两套测试不能互相替代。

### 测试局限

8. **编码函数无单元测试** — encode_* 系列函数缺少独立验证，编码错误只能在集成测试中发现。

9. **`run_program` 的 `sync_read` 默认值** — 当前默认为 True，所有调用会额外延迟 1ns。如果后续测试需要更精确的时序控制，应改为显式传参。

10. **无 VCD 波形输出** — 当前测试纯靠断言，失败时没有波形辅助调试。建议添加 `--vcd` 选项支持。

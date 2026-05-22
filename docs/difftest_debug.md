# Difftest / Debug 测试方案

本文基于当前仓库代码、测试和本地仿真结果整理。凡是仓库中没有直接实现或没有直接证据的内容，均以 `TODO` 标注。

## 1. 程序文件、写入位置与 IMEM 加载方式

### `assembly/batch_test.asm`

`assembly/batch_test.asm` 是面向 Difftest / TestCase Verify 风格的批量测试服务程序。它不是单次运行后退出的程序，而是一个常驻循环：

1. 从数据区读取 `CASE_ID`、`OPERAND1`、`OPERAND2`。
2. 根据 `CASE_ID` 分派到 `case0` 到 `case9`。
3. 执行对应指令或自定义加速器指令。
4. 将结果写回 `RESULT`。
5. 跳回 `loop` 等待下一组输入。

当前 `batch_test.asm` 覆盖的 case 包括：

- `case0`: `and`
- `case1`: `sll`
- `case2`: `sra`
- `case3`: `lui + add`
- `case4`: `jal + auipc + sub + add`
- `case5`: `jal + jalr + add`
- `case6`: `.word 0x1005060B`，当前自定义 `fib`
- `case7`: `.word 0x2005060B`，当前自定义 `popcount8`
- `case8`: `.word 0x3005060B`，当前自定义 `fp16_classify`
- `case9`: `.word 0x4005060B`，当前自定义 `fp16_q34`

### `assembly/batch_test.hex`

`assembly/batch_test.hex` 是 `batch_test.asm` 对应的 32-bit 十六进制机器码文本，每行一个 32-bit instruction word。当前 `instruction_memory.v` 默认使用它初始化指令存储器：

```verilog
parameter HEX_FILE = "batch_test.hex"
...
$readmemh(HEX_FILE, mem);
```

`instruction_memory` 使用 word-addressed RAM，CPU 和 host 都传入 byte address，内部用 `addr[ADDR_WIDTH+1:2]` 转换成 word index。因此：

- byte address `0x00000000` 读取 `batch_test.hex` 第 0 行。
- byte address `0x00000004` 读取第 1 行。
- 依此类推。

在 cocotb 中，`test_runner.py` 对 `test_instruction_memory`、`test_top_debug`、`test_top_debug_uart_serial` 会把 `assembly/batch_test.hex` 复制到对应 `tests/sim_build/<test>/batch_test.hex`，使 `$readmemh("batch_test.hex", mem)` 能在仿真工作目录中找到文件。

### `assembly/cpu_integration_basic.hex`

`assembly/cpu_integration_basic.hex` 是 `assembly/cpu_integration_basic.S` 对应的集成测试程序机器码。它覆盖 `addi/add/sub/and/or/sw/lw/beq/jal`，并把预期结果写入数据存储器地址：

- `0x100`: add result
- `0x104`: sub result
- `0x108`: and result
- `0x10c`: or result
- `0x110`: load result + 1
- `0x120`: pass flag
- `0x124`: fail flag

它不是 `instruction_memory.v` 的默认初始化文件。Vivado 仿真 testbench `tb_cpu_riscv_top_integration.v` 显式调用：

```verilog
$readmemh("cpu_integration_basic.hex", imem, 0, 19);
```

对应脚本 `scripts/run_vivado_cpu_integration_tb.tcl` 会把 `assembly/cpu_integration_basic.hex` 复制到 Vivado 仿真工作目录。

## 2. 测试数据区协议

### 当前实现：`0x00000100` 数据区

当前仓库真实代码中，批量测试数据区基址是 `0x00000100`：

```text
CASE_ID  = 0x00000100
OPERAND1 = 0x00000104
OPERAND2 = 0x00000108
RESULT   = 0x0000010C
```

证据：

- `assembly/batch_test.asm`: `.equ TEST_BASE, 0x00000100`
- `cpu-riscv_vivado/.../test_protocol.vh`: `TEST_BASE = 32'h0000_0100`
- `tests/test_top_debug.py`: `TEST_BASE = 0x00000100`

`tests/test_top_debug.py` 通过 `TopDebugHarness` 的 host data-memory 端口写入这 4 个 word，等待 CPU 服务循环运行，再从 `RESULT` 地址读回结果。

### TODO：`0x4000` 目标协议尚未同步到代码

用户要求的目标协议是：

```text
CASE_ID  = 0x00004000
OPERAND1 = 0x00004004
OPERAND2 = 0x00004008
RESULT   = 0x0000400C
```

当前仓库没有把 `0x4000` 作为批量测试数据区实现。若需要切换到 `0x4000`，至少需要同步修改：

- `assembly/batch_test.asm`
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/test_protocol.vh`
- `tests/test_top_debug.py`
- 重新生成 `assembly/batch_test.hex`

还需要确认 `data_memory` 的 `ADDR_WIDTH=12` 是否满足 `0x4000` 地址访问。当前 `data_memory` 默认 word count 为 `1 << 12`，内部索引使用 `addr[13:2]`，可寻址 byte 范围是 `0x0000` 到 `0x3FFF`。因此 `0x4000` 会折回 index 0，不能作为当前默认参数下的独立数据区使用。需要扩大 `ADDR_WIDTH` 或调整地址映射。

## 3. Difftest / Debug 原理

### 当前已实现链路

当前硬件链路是：

```text
Host / UART bytes
  -> UartRx
  -> DebugController
  -> TopDebugSystem
  -> instruction_memory / data_memory / cpu_riscv_top
  -> DebugController
  -> UartTx
  -> Host
```

`TopDebug.v` 提供三层封装：

- `TopDebug`: 板级顶层，只暴露 `clk/rst_n/mode/uart_rx/uart_tx`。
- `TopDebugHarness`: cocotb 使用的测试壳，额外暴露 host IMEM/DMEM、debug request、snapshot、perf counter。
- `TopDebugSystem`: 实际连接 `UartRx`、`UartTx`、`DebugController`、`instruction_memory`、`data_memory` 和 `cpu_riscv_top`。

`DebugController.v` 当前支持的 UART 命令如下：

| 命令 | 编码 | 功能 |
|---|---:|---|
| `CMD_PING` | `0x00` | 返回 `RESP_PONG=0x80` |
| `CMD_RESET` | `0x01` | 拉起 `cpu_reset`，并进入 halt |
| `CMD_RUN` | `0x02` | 清除 halt，CPU 继续运行 |
| `CMD_HALT` | `0x03` | CPU halt |
| `CMD_STEP` | `0x04` | halt 状态下产生 step pulse |
| `CMD_READ_REG` | `0x21` | 读一个寄存器 |
| `CMD_READ_PC` | `0x22` | 读 PC |
| `CMD_READ_INST` | `0x23` | 按 byte address 读 instruction memory |
| `CMD_READ_DMEM` | `0x24` | 按 byte address 读 data memory |
| `CMD_WRITE_INST` | `0x40` | 写 instruction memory |
| `CMD_WRITE_DMEM` | `0x41` | 写 data memory |

返回编码：

- `RESP_PONG = 0x80`
- `RESP_ACK = 0x81`
- `RESP_DATA32 = 0x82`
- `RESP_ERR = 0xFF`

`TopDebugSystem` 把 UART 控制转换成 `cpu_riscv_top` 的 debug request：

- `uart_cpu_halt` 上升沿 -> `dbg_pause_req`
- `uart_cpu_halt` 下降沿 -> `dbg_continue_req`
- halt 状态下 `uart_cpu_step` 上升沿 -> `dbg_step_req`

同时，UART 侧和 cocotb harness 侧共享同一套 host IMEM/DMEM 访问 mux：

- UART instruction access 优先于 `host_imem_*`
- UART data memory access 优先于 `host_dmem_*`
- `dbg_reg_addr` 非 0 时优先使用 harness 输入，否则使用 UART 命令中的寄存器地址

### TODO：Difftest GUI 观测项与当前 UART 命令不完全一致

项目需求文档 `cpu_final_project_requirements.md` 提到使用 Difftest 做离线评测，但当前仓库没有 Difftest GUI 源码，也没有 host 端协议实现。

当前 `DebugController` 可通过 UART 读 PC、寄存器、IMEM、DMEM，并控制 reset/run/halt/step；但没有 UART 命令直接读取以下信号：

- reg writeback event
- memory write event
- `perf_cycle_cnt`
- `perf_inst_cnt`
- status word

这些信号在 RTL 内部或 cocotb harness 中有部分可见：

- `cpu_riscv_top` 输出 `perf_cycle_cnt`、`perf_inst_cnt`。
- `pipeline_core` 内部有 `regfile_wr_en`、`memwb_*`、`dmem_we/dmem_valid` 等提交/访存相关信号。
- `TopDebugHarness` 暴露 perf counter 和 snapshot bus。

TODO：如果 Difftest GUI 必须读取 PC、instruction、reg writeback、memory write、cycle、instret、status，需要新增或扩展 UART debug 命令，或增加一个明确的 commit/status 调试总线并接入 `DebugController`。

## 4. `tests/` 下 cocotb 测试覆盖层级

`test_runner.py` 把测试分为 integration tests 和 unit tests。当前注册情况如下。

### CPU top / 集成层

| 文件 | 验证层级 | 主要覆盖 |
|---|---|---|
| `test_cpu_riscv_top.py` | `cpu_riscv_top` 集成 | reset、PC、x0、RV32I 算术/逻辑/移位/分支/跳转/load-store/subword/misaligned/wait-state，主要覆盖 single-cycle 默认路径 |
| `test_cpu_riscv_top_complex.py` | `cpu_riscv_top` 集成 | 多指令序列、循环、memory sequence、LUI/AUIPC、JAL/JALR、SLT、combined workload、fibonacci |
| `test_cpu_accelerators.py` | `cpu_riscv_top` 集成 | single-cycle top 中 custom-0 accelerator writeback：fib、popcount8、fp16_classify、fp16_q34 |
| `test_cpu_top_modes.py` | `cpu_riscv_top` dual-mode | mode 0 single-cycle、mode 1 pipeline、pipeline wait-state、subword load/store equivalence、unsigned branch、pipeline accelerator writeback |
| `test_debug_mode.py` | `cpu_riscv_top` debug 集成 | pipeline mode 下 pause、step、continue、snapshot、fib multicycle halt/continue |
| `test_benchmark_modes.py` | `cpu_riscv_top` benchmark 集成 | 同一 benchmark 在 single-cycle/pipeline 两种 mode 下运行，读取 perf counter 和 result sentinel |

### 基础功能单元

| 文件 | DUT | 主要覆盖 |
|---|---|---|
| `test_alu.py` | `alu` | AND、SLL、SRA、invalid op |
| `test_regfile.py` | `regfile` | reset、写读回、x0 恒 0、双读口、连续写、内部 write forwarding、debug read |
| `test_imm_gen.py` | `imm_gen` | I/S/B/U/J immediate 正负数、非法 `imm_sel`、zero instruction |
| `test_controller.py` | `controller` | 指令 decode 控制信号、invalid decode、custom accelerator decode |
| `test_decode_unit.py` | `decode_unit` | R/I/S/B/U/J 字段解析、valid gating、unknown opcode |
| `test_fetch_unit.py` | `fetch_unit` | reset PC、顺序取指、redirect、stall、flush、redirect priority、imem_addr |
| `test_branch_jump_unit.py` | `branch_jump_unit` | JAL/JALR target/link、bit0 mask、branch taken/not-taken、AUIPC 组合 |
| `test_lsu.py` | `lsu` | load/store、effective address、handshake、ready late、request hold、misaligned、aligned access |
| `test_wb_mux.py` | `wb_mux` | ALU/LSU/link/accelerator writeback 选择和非法选择 |

### Accelerator 单元

| 文件 | DUT | 主要覆盖 |
|---|---|---|
| `test_fib_unit.py` | `fib_unit` | n=0/1/10/20/47、overflow n=48/n=100 |
| `test_popcount8_unit.py` | `popcount8_unit` | zero/all ones/direct/random、opcode mismatch |
| `test_fp16_classify_unit.py` | `fp16_classify_unit` | directed/random FP16 classify |
| `test_fp16_q34_unit.py` | `fp16_q34_unit` | directed/random FP16 to Q3.4 |

### Pipeline / Debug 单元

| 文件 | DUT | 主要覆盖 |
|---|---|---|
| `test_hazard_detect_unit.py` | `hazard_detect_unit` | load-use rs1/rs2、非 load、x0、redirect suppress、rs2 unused |
| `test_forwarding_unit.py` | `forwarding_unit` | EX/MEM forwarding、MEM/WB forwarding、EX/MEM priority、x0 不转发 |
| `test_pipeline_ctrl_unit.py` | `pipeline_ctrl_unit` | hazard pass-through、redirect priority、debug halt、debug step、accelerator stall、memory stall |
| `test_debug_ctrl.py` | `debug_ctrl` | pause、step one-cycle pulse、running 状态 step ignore、continue、held-high step 去重 |
| `test_debug_snapshot.py` | `debug_snapshot` | snapshot capture、hold、rising-edge recapture |
| `test_pipeline_core_smoke.py` | `pipeline_core` | pipeline arithmetic/memory smoke、redirect smoke |
| `test_pipeline_hazards.py` | `pipeline_core` | EX/MEM forwarding、load-use stall、load-to-store forwarding、branch flush、unsigned branch、memory wait-state |
| `test_pipeline_microbenchmarks.py` | `pipeline_core` | forwarding、load-use、branch/jump flush、wrong-path kill、perf counter 微基准 |
| `test_pipeline_accelerators.py` | `pipeline_core` | pipeline 中 popcount8/fp16_classify/fp16_q34/fib writeback 并被后继指令消费 |

### Memory / TopDebug / UART

| 文件 | DUT | 主要覆盖 |
|---|---|---|
| `test_instruction_memory.py` | `instruction_memory` | `$readmemh("batch_test.hex")` 初始化和 host write |
| `test_data_memory.py` | `data_memory` | CPU/host 访问、同周期 host write 优先 |
| `test_top_debug.py` | `TopDebugHarness` | host DMEM 写入 batch service 数据区，分别在 single-cycle 和 pipeline mode 下执行 case0-case9 |
| `test_top_debug_uart_serial.py` | `TopDebug` | 板级 UART 串行收发路径，发送 `PING` 并接收 `PONG` |
| `test_debug_controller_uart.py` | `DebugController` | UART 命令状态机：ping/halt/run/step/read reg/read PC/read-write IMEM/DMEM |

## 5. Single-cycle 和 Pipeline 如何统一接到 TopDebug

统一路径是：

```text
TopDebug / TopDebugHarness
  -> TopDebugSystem
     -> instruction_memory
     -> data_memory
     -> cpu_riscv_top
        -> debug_ctrl
        -> single_cycle_core
        -> pipeline_core
        -> debug_snapshot
```

`cpu_riscv_top.v` 同时实例化 `single_cycle_core` 和 `pipeline_core`。`mode` 在 reset 后被锁存到 `mode_latched`，然后通过 mux 选择 active core 的外部接口：

- `imem_addr/imem_valid`
- `dmem_addr/dmem_wdata/dmem_we/dmem_valid`
- `dbg_pc/dbg_halted/dbg_reg_data`
- `perf_cycle_cnt/perf_inst_cnt`
- pipeline 专属 perf counter
- snapshot 输入 bus

`debug_ctrl` 是 shared control block，统一接收：

- `dbg_pause_req`
- `dbg_step_req`
- `dbg_continue_req`

并产生：

- `debug_halt`
- `debug_step`
- `debug_mode`

这两个 core 都接收同一组 `debug_halt/debug_step`。single-cycle 中 `fetch_en = ~debug_halt | debug_step`；pipeline 中 `debug_exec_en = ~debug_halt || debug_step`，并用它控制 pipeline register hold、perf counter 和 halt 状态。

## 6. Pipeline Difftest 应观察 commit，而不是 stall/flush 指令

pipeline 不能把 IF/ID 中出现过的指令都当作有效提交。当前 `pipeline_core.v` 的提交计数依据是：

```verilog
assign retire_valid = debug_exec_en && !ctrl_hold_memwb && memwb_valid;
...
if (retire_valid) begin
    perf_inst_cnt_r <= perf_inst_cnt_r + 64'd1;
end
```

这说明当前 RTL 已经把 `perf_inst_cnt` 绑定到 MEM/WB 级有效退休，而不是 fetch/decode。Difftest 也应采用同样原则：

- stall 周期不产生 commit。
- flush/bubble/wrong-path 指令不产生 commit。
- halt 状态不产生 commit。
- load/store 只有走到有效退休/有效访存时才应被 host 比对。

TODO：当前 `cpu_riscv_top` / `TopDebug` 没有对外暴露完整 commit bus。若 Difftest GUI 需要逐条比对，应新增明确的 pipeline commit 观测项，例如：

```text
commit_valid
commit_pc
commit_instr
commit_rd
commit_wen
commit_wdata
commit_mem_valid
commit_mem_we
commit_mem_addr
commit_mem_wdata
commit_status
```

这些信号应从 `memwb_valid`、`memwb_pc`、`memwb_instr`、`regfile_wr_en`、`memwb_rd_idx`、`wb_data` 和 LSU/MEM stage 的有效访存事件派生，而不是从 IF/ID stage 派生。

## 7. 如何新增 asm / hex / cocotb 测试

### 新增 batch service case

1. 修改 `assembly/batch_test.asm`，增加新的 `caseN` 分支和计算逻辑。
2. 更新 case 分派逻辑，确保 `CASE_ID` 能跳到新 case。
3. 重新生成 `assembly/batch_test.hex`。
4. 在 `tests/test_top_debug.py` 中新增 `run_case()` 断言，分别覆盖 mode 0 和 mode 1。
5. 运行：

```bash
uv run python test_runner.py test_top_debug
```

TODO：仓库当前没有记录 `batch_test.asm -> batch_test.hex` 的固定汇编命令；需要补充可复现脚本或 Makefile target。

### 新增普通集成程序 hex

1. 新建或修改 `assembly/*.S`。
2. 生成对应 `.hex`。
3. 如果用于 Vivado Verilog testbench，参考 `tb_cpu_riscv_top_integration.v` 调用 `$readmemh(...)`。
4. 如果用于 cocotb，优先在 Python 中使用 `IMEMModel.load_instruction()`，或在 runner 中复制所需 hex 到 build directory。

### 新增 cocotb 测试

1. 在 `tests/` 下创建 `test_<name>.py`。
2. 使用 `@cocotb.test()` 定义 async 测试。
3. 如果测试 `cpu_riscv_top`，把文件名加入 `test_runner.py` 的 `INTEGRATION_TESTS`。
4. 如果测试单独 RTL module，把文件名加入 `UNIT_TESTS`，并指定：

```python
"test_<name>": {
    "hdl_toplevel": "<module_name>",
    "sources": [RTL_PATH / "<module_name>.v", ...],
}
```

5. 运行单测：

```bash
uv run python test_runner.py test_<name>
```

6. 运行全量：

```bash
uv run python test_runner.py --all
```

## 8. 当前验证状态

### 本地 cocotb / Icarus 仿真

本次在当前仓库执行：

```powershell
$env:Path = "C:\iverilog\bin;$env:Path"
uv run python test_runner.py --all
```

观察到：

- `test_runner.py --all` 进程返回码为 0。
- `tests/sim_build/*/results.xml` 中只有 `test_pipeline_microbenchmarks/results.xml` 包含 failure。
- `test_pipeline_microbenchmarks` 共 11 个测试，其中 8 PASS、3 FAIL。

失败项：

| 测试 | 失败信号 |
|---|---|
| `test_micro_backward_taken_branch_only_exit_mispredicts` | 期望 `branch_flush == 1`，实际日志中 `branch_flush=0` |
| `test_micro_forward_taken_branch_flushes_wrong_path` | 期望 `branch_flush >= 1`，实际日志中 `branch_flush=0` |
| `test_micro_flush_kills_wrong_path_store` | 期望 `branch_flush >= 1`，实际日志中 `branch_flush=0` |

从失败断言看，当前问题集中在 pipeline microbenchmark 的 branch/flush performance counter 期望与 RTL 计数行为不一致。日志中的 result value / wrong-path kill 行为是否正确，需要单独追踪对应测试的 dmem 断言；本文不推断 root cause。

除上述 3 个 microbenchmark 断言外，本次 XML failure 扫描未发现其他 cocotb failure。

### 已有仿真覆盖可以支持的结论

基于当前测试和本次运行结果，可以认为以下功能已有 cocotb/Icarus 仿真覆盖，且本次未发现 failure：

- single-cycle top 的基础 RV32I 指令路径。
- dual-mode top 的 mode 0 / mode 1 基本执行路径。
- single-cycle 和 pipeline 的 accelerator writeback 路径。
- pipeline forwarding、load-use stall、memory wait-state、部分 branch/redirect 行为。
- debug pause / step / continue / snapshot 的 RTL 级行为。
- `TopDebugHarness` 下 batch service case0-case9 在 single-cycle 和 pipeline mode 的行为。
- `DebugController` 命令状态机。
- 板级 `TopDebug` UART `PING -> PONG` 串行路径。
- `instruction_memory` 默认加载 `batch_test.hex`。
- `data_memory` host/CPU arbitration。

### 仍需 Vivado synthesis / bitstream / 上板验证

以下内容不能仅凭当前 cocotb/Icarus 仿真确认：

- Vivado synthesis 是否通过。
- implementation timing 是否满足约束。
- `TopDebug.bit` 是否生成，并符合提交路径要求。
- FPGA 上 UART baud、reset、clock、CDC/BRAM 时序是否可靠。
- Difftest GUI v1.4 与当前 UART 协议是否完全兼容。
- Difftest GUI 是否需要读取 cycle/instret/status/reg writeback/memory write 等当前 UART 命令尚未暴露的观测项。
- `0x4000` 测试数据区协议是否可用；当前实现仍是 `0x100`，且默认 `data_memory` 地址宽度会让 `0x4000` 折回。

建议后续验证顺序：

1. 修正或确认 `test_pipeline_microbenchmarks` 中 branch/flush counter 期望。
2. 如 Difftest 要求 `0x4000`，先扩大/修正 memory address mapping，再同步 asm/RTL/test/hex。
3. 明确 Difftest GUI 所需 UART 命令和 commit/status 观测格式。
4. 运行 Vivado synthesis / implementation / bitstream。
5. 使用真实 Difftest GUI 通过 UART 跑 batch service。

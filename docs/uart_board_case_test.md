# 上板 UART 与 Batch Case 测试流程

本文档说明当前仓库在 FPGA 板上通过 UART 跑 Difftest / TestCase batch 的具体流程。内容基于当前代码和脚本，不确定处用 TODO 标注。

## 1. 当前仓库已确认的信息

### 板级顶层

当前板级顶层文件：

```text
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/TopDebug.v
```

顶层模块：

```verilog
module TopDebug (
    input wire clk,
    input wire rst_n,
    input wire mode,
    input wire uart_rx,
    output wire uart_tx
);
```

`TopDebug` 内部实例化 `TopDebugSystem`，并把 UART debug 通道接到 CPU / IMEM / DMEM debug 侧。

### 约束文件

当前约束文件：

```text
cpu-riscv_vivado/cpu-riscv.srcs/constrs_1/new/cpu_riscv_timing.xdc
```

已确认端口约束：

```tcl
create_clock -name clk -period 10.000 [get_ports clk]

set_property PACKAGE_PIN P17 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]

set_property PACKAGE_PIN P15 [get_ports rst_n]
set_property IOSTANDARD LVCMOS33 [get_ports rst_n]

set_property PACKAGE_PIN N5 [get_ports uart_rx]
set_property IOSTANDARD LVCMOS33 [get_ports uart_rx]

set_property PACKAGE_PIN T4 [get_ports uart_tx]
set_property IOSTANDARD LVCMOS33 [get_ports uart_tx]

set_property PACKAGE_PIN P5 [get_ports mode]
set_property IOSTANDARD LVCMOS33 [get_ports mode]
```

含义：

| 信号 | 管脚 | 用途 |
|---|---:|---|
| `clk` | P17 | 100 MHz 系统时钟 |
| `rst_n` | P15 | 低有效复位 |
| `uart_rx` | N5 | PC -> FPGA |
| `uart_tx` | T4 | FPGA -> PC |
| `mode` | P5 | CPU 模式选择，`0` 为 single-cycle，`1` 为 pipeline |

TODO：请按实际开发板确认 P17/P15/N5/T4/P5 是否与课程板卡原理图一致。

### UART 参数

当前 `DebugController.v` 注释和测试脚本使用：

```text
baud = 115200
data bits = 8
parity = none
stop bits = 1
```

也就是常见的 `115200 8N1`。

### Batch 数据区协议

当前已对齐 PDF / xlsx：

```text
CASE_ID  = 0x00004000
OPERAND1 = 0x00004004
OPERAND2 = 0x00004008
RESULT   = 0x0000400C
```

`assembly/batch_test.asm` 使用 `x3/gp` 作为 base：

```asm
lui x3, 0x4
```

当前 `data_memory.v` 默认 `ADDR_WIDTH=13`，因此 `0x4000` 能映射到有效数据存储地址，不会折回低地址。

### Batch 程序初始化

当前默认 batch 程序：

```text
assembly/batch_test.asm
assembly/batch_test.hex
```

`instruction_memory.v` 默认使用：

```verilog
parameter HEX_FILE = "batch_test.mem"
```

因此 bitstream 里应当包含 `batch_test.mem` 初始化后的指令存储内容。

当前仓库提供了固定脚本生成 `batch_test.hex`：

```powershell
uv run python scripts\assemble_batch_test.py
```

脚本会同时写两份 hex：

```text
assembly/batch_test.hex
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/batch_test.mem
```

第二份放在 Vivado `sources_1/new` 目录，扩展名使用 Vivado 文件选择器支持的 `.mem`，便于 synthesis 在处理 `instruction_memory.v` 的 `$readmemh("batch_test.mem", mem)` 时找到文件。

如果只想检查 hex 是否已经和 asm 同步：

```powershell
uv run python scripts\assemble_batch_test.py --check
```

这个脚本是项目内的小型 batch 专用汇编器，只支持 `assembly/batch_test.asm` 当前使用的指令子集。它不是通用 RISC-V assembler。

## 2. 上板前本地检查

上板前先跑仿真，确认当前 RTL 和 batch case 表是通过的。

PowerShell：

```powershell
$env:Path = "C:\iverilog\bin;$env:Path"
uv run python test_runner.py test_instruction_memory
uv run python test_runner.py test_top_debug
uv run python test_runner.py test_top_debug_uart_serial
uv run python test_runner.py test_debug_controller_uart
```

建议全量再跑一次：

```powershell
$env:Path = "C:\iverilog\bin;$env:Path"
uv run python test_runner.py --all
```

通过信号：

- `test_instruction_memory`：确认 `batch_test.mem` 能被 IMEM 加载。
- `test_top_debug`：确认 single-cycle / pipeline mode 下 batch case0-case17 都能通过。
- `test_top_debug_uart_serial`：确认板级 UART 串行路径至少能 `PING -> PONG`。
- `test_debug_controller_uart`：确认 `DebugController` 的 UART 命令状态机基本可用。

如果命令返回 0 但担心输出被截断，可以扫 cocotb XML：

```powershell
Select-String -Path tests\sim_build\*\results.xml -Pattern 'failure|errors="[1-9]|failures="[1-9]'
```

没有输出表示没有发现失败项。

## 3. Vivado 工程准备

当前仓库内没有提交 `.xpr` 文件，因此不能直接在 Vivado 的 `Open Project` 里打开 `cpu-riscv.srcs` 文件夹。`.srcs` 只是 Vivado 工程的源码目录，不是工程文件。

仓库提供了创建工程的 Tcl 脚本：

```text
scripts/create_vivado_project.tcl
```

因此下面给出三种方式：

1. 如果你本机已有 Vivado 工程，直接打开已有 `.xpr`。
2. 使用仓库 Tcl 脚本自动创建 `.xpr`。
3. 如果 Tcl 脚本不适配你的 Vivado/板卡，再手动新建工程，把当前 RTL / constraints 加进去。

### 方式 A：打开已有 Vivado 工程

PowerShell 中可以用：

```powershell
vivado .\path\to\your_project.xpr
```

或在 Vivado GUI 中：

```text
File -> Project -> Open -> 选择 .xpr
```

TODO：把实际 `.xpr` 路径记录到这里。

### 方式 B：用脚本创建 Vivado 工程

在 Windows PowerShell 中，从仓库根目录运行：

```powershell
cd C:\Users\JLee\cpu-project-deepsleep
vivado -mode batch -source scripts\create_vivado_project.tcl
```

或者先打开 Vivado GUI，然后在 Tcl Console 中运行：

```tcl
cd C:/Users/JLee/cpu-project-deepsleep
source scripts/create_vivado_project.tcl
```

脚本会创建：

```text
C:/Users/JLee/cpu-project-deepsleep/cpu-riscv_vivado/cpu-riscv/cpu-riscv.xpr
```

创建后再用 Vivado 打开这个 `.xpr`：

```text
File -> Project -> Open -> cpu-riscv_vivado/cpu-riscv/cpu-riscv.xpr
```

脚本当前设置：

```text
part = xc7a35tcsg324-1
top  = TopDebug
```

TODO：如果课程板卡不是 `xc7a35tcsg324-1`，需要修改 `scripts/create_vivado_project.tcl` 里的 `part_name`。

### 方式 C：手动新建 Vivado 工程

Vivado GUI：

1. `Create Project`
2. Project Type 选 `RTL Project`
3. 不使用 IP，不勾选第三方 IP。
4. Add Sources 时加入：

```text
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/*.v
```

5. Add Constraints 时加入：

```text
cpu-riscv_vivado/cpu-riscv.srcs/constrs_1/new/cpu_riscv_timing.xdc
```

6. 选择开发板对应 part。

当前 Tcl 脚本使用的 part 是：

```text
xc7a35tcsg324-1
```

TODO：如果课程板卡不是这个 part，以 Vivado board/part 设置和开发板手册为准。

7. 设置顶层模块为：

```text
TopDebug
```

检查点：

- `TopDebug.v` 必须在 Design Sources。
- `cpu_riscv_timing.xdc` 必须在 Constraints。
- `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/batch_test.mem` 必须能被 Vivado synthesis/implementation 找到并用于 `$readmemh("batch_test.mem", mem)` 初始化。

如果 Vivado 报找不到 `batch_test.mem`，先不要继续烧板。当前推荐做法是确认下面这个文件已经存在，并把它加入 Vivado Design Sources：

```text
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/batch_test.mem
```

Vivado GUI 中可以：

1. `Add Sources`
2. 选择 `Add or Create Design Sources`
3. 文件类型过滤器选择 `Memory Initialization Files (.mif, .mem)` 或 `All Files`
4. 添加 `cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/batch_test.mem`

当前 cocotb 是由 `test_runner.py` 自动复制 hex；Vivado 工程不会自动执行这个 Python 逻辑，所以修改 asm 后需要重新运行：

```powershell
uv run python scripts\assemble_batch_test.py
```

## 4. 生成 Bitstream

### GUI 流程

在 Vivado 左侧 Flow Navigator：

1. `Run Synthesis`
2. Synthesis 通过后，点 `Run Implementation`
3. Implementation 通过后，点 `Generate Bitstream`

必须检查：

- Synthesis 没有 fatal error。
- Implementation timing 至少没有严重 negative slack。
- `TopDebug` 是顶层。
- `batch_test.mem` 初始化没有 file-not-found。

### Tcl Console 流程

在 Vivado Tcl Console 中，如果工程已经打开：

```tcl
set_property top TopDebug [current_fileset]
update_compile_order -fileset sources_1

reset_run synth_1
launch_runs synth_1 -jobs 4
wait_on_run synth_1

reset_run impl_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
```

生成后的 bitstream 一般在：

```text
<vivado_project>/<project_name>.runs/impl_1/TopDebug.bit
```

TODO：实际路径取决于你的 Vivado project name 和 run 目录。

## 5. 烧录 Bitstream 到 FPGA

### GUI 流程

1. 用 USB 线连接 FPGA 板和电脑。
2. 打开板卡电源。
3. Vivado 左侧 `Open Hardware Manager`。
4. 点击 `Open Target -> Auto Connect`。
5. 连接成功后，右键 FPGA device，选择 `Program Device`。
6. Bitstream file 选择生成的：

```text
<vivado_project>/<project_name>.runs/impl_1/TopDebug.bit
```

7. 点击 `Program`。

烧录成功后，板子开始运行 `TopDebug`，IMEM 里应包含 `batch_test.mem` 对应的 batch service。

### Tcl Console 流程

下面命令需要在 Vivado Tcl Console 或 Vivado Tcl Shell 里执行：

```tcl
open_hw_manager
connect_hw_server
open_hw_target

set dev [lindex [get_hw_devices] 0]
current_hw_device $dev
refresh_hw_device $dev

set_property PROGRAM.FILE {C:/path/to/TopDebug.bit} $dev
program_hw_devices $dev
```

把 `{C:/path/to/TopDebug.bit}` 替换成实际 bitstream 路径。

如果有多个 FPGA device，不能盲目使用 `[lindex [get_hw_devices] 0]`，应先查看：

```tcl
get_hw_devices
```

然后选择正确 device。

## 6. 确认串口号

Windows PowerShell：

```powershell
Get-CimInstance Win32_SerialPort | Select-Object DeviceID,Name
```

也可以在：

```text
设备管理器 -> 端口 (COM 和 LPT)
```

查看板卡对应串口，比如：

```text
COM3
COM5
```

如果找不到串口：

- 确认 USB 线支持数据传输，不是纯充电线。
- 确认板卡电源打开。
- 确认驱动已安装。
- 关闭占用串口的软件，例如串口助手、Vivado terminal、旧的 Python 进程。

## 7. UART 连通性测试

当前仓库提供的最小 UART batch runner：

```text
scripts/run_difftest_batch.py
```

它的第一步就是发送 `PING`，期望收到 `PONG`。

如果缺少 `pyserial`：

```powershell
uv pip install pyserial
```

查看脚本参数：

```powershell
uv run python scripts\run_difftest_batch.py --help
```

最小连通 + batch 测试命令：

```powershell
uv run python scripts\run_difftest_batch.py --port COM3
```

把 `COM3` 换成实际串口号。

如果板子运行较慢或 case 偶发读到旧结果，可以增加 RUN 时间：

```powershell
uv run python scripts\run_difftest_batch.py --port COM3 --run-ms 20
```

当前脚本固定使用：

```text
baud = 115200
timeout = 1.0s
```

可显式指定：

```powershell
uv run python scripts\run_difftest_batch.py --port COM3 --baud 115200 --timeout 2.0 --run-ms 20
```

## 8. 选择 Single-cycle / Pipeline 模式

`mode` 是物理输入管脚 P5。

当前 UART 协议没有命令能切换 `mode`，所以模式由板上的实际电平决定：

```text
mode = 0 -> single-cycle
mode = 1 -> pipeline
```

TODO：P5 在具体开发板上对应哪个拨码/按键/跳线，需要按板卡约束和原理图确认。

建议测试顺序：

1. 把 `mode` 置 0。
2. 按复位键或重新烧录。
3. 跑：

```powershell
uv run python scripts\run_difftest_batch.py --port COM3 --mode-label single-cycle --run-ms 20
```

4. 把 `mode` 置 1。
5. 按复位键或重新烧录。
6. 跑：

```powershell
uv run python scripts\run_difftest_batch.py --port COM3 --mode-label pipeline --run-ms 20
```

注意：`--mode-label` 只影响日志文本，不会改变 FPGA 输入电平。

## 9. Batch Case 测试流程

脚本模拟 Difftest GUI 的 result-level batch 行为：

1. `PING`
2. `RESET`
3. `HALT`
4. 对每条 case：
   - `WRITE_DMEM 0x4000 = CASE_ID`
   - `WRITE_DMEM 0x4004 = OPERAND1`
   - `WRITE_DMEM 0x4008 = OPERAND2`
   - `WRITE_DMEM 0x400C = 0`
   - `RUN`
   - 等待 `--run-ms`
   - `HALT`
   - `READ_DMEM 0x400C`
   - 和 expected result 比较

当前脚本覆盖 `TestCase_Specification(4).xlsx` 中的 34 条原始 difftest 样例，并追加 14 条 RV32M 乘除扩展样例：

| Case | 功能 | 样例数 |
|---:|---|---:|
| 0 | `and` | 2 |
| 1 | `sll` | 2 |
| 2 | `sra` | 2 |
| 3 | `lui + add` | 2 |
| 4 | `jal + auipc` | 2 |
| 5 | `jal + jalr` | 2 |
| 6 | Fibonacci | 4 |
| 7 | popcount8 | 2 |
| 8 | fp16 classify | 9 |
| 9 | fp16 -> Q3.4 | 7 |
| 10 | `mul` | 1 |
| 11 | `mulh` | 1 |
| 12 | `mulhsu` | 1 |
| 13 | `mulhu` | 1 |
| 14 | `div` | 3 |
| 15 | `divu` | 2 |
| 16 | `rem` | 3 |
| 17 | `remu` | 2 |

通过时会看到类似：

```text
PASS ping
PASS reset
PASS halt
PASS case0 and_0: op1=0x00000F0F op2=0x00001234 expected=0x00000204 actual=0x00000204
...
SUMMARY PASS
```

失败时会看到：

```text
FAIL caseN name: op1=... op2=... expected=... actual=...
SUMMARY FAIL
```

## 10. 单独跑某类 Case

只跑某个 case id：

```powershell
uv run python scripts\run_difftest_batch.py --port COM3 --case 8 --run-ms 20
```

跑多个 case id：

```powershell
uv run python scripts\run_difftest_batch.py --port COM3 --case 0 --case 1 --case 2 --run-ms 20
```

这会运行该 case id 下的所有 xlsx 样例。

只跑 RV32M 乘除扩展 case：

```powershell
uv run python scripts\run_difftest_batch.py --port COM3 --case 10 --case 11 --case 12 --case 13 --case 14 --case 15 --case 16 --case 17 --run-ms 20
```

## 11. 使用官方 Difftest GUI 的流程

TODO：当前仓库没有官方 GUI 文件，也没有 GUI 的命令行接口；以下流程来自 PDF / xlsx 描述和当前 UART 协议对齐结果。

1. 烧录 `TopDebug.bit`。
2. 设置 `mode` 管脚为目标模式。
3. 打开 Difftest GUI。
4. 选择板卡对应串口，例如 `COM3`。
5. 设置 UART 参数为 `115200 8N1`。
6. 连接串口。
7. 在 GUI 的 `Test Cases` 区域输入 xlsx 中的 difftest 样例，例如：

```text
0,[0x00000f0f,0x00001234],0x0204
0,[0xffffffff,0x00001234],0x1234
```

8. 点击 `Run Batch Test`。
9. GUI 应通过 UART 写入：

```text
CASE_ID  -> 0x4000
OPERAND1 -> 0x4004
OPERAND2 -> 0x4008
```

10. CPU batch service 执行后把结果写到：

```text
RESULT -> 0x400C
```

11. GUI 读取 RESULT 并和 expected result 比较。

如果 GUI 失败但 `scripts/run_difftest_batch.py` 通过，优先检查 GUI 是否使用同一套 UART 命令协议和 `0x4000` 数据区协议。

## 12. 常见问题定位

### `uart_timeout`

现象：

```text
uart_timeout: expected 1 byte(s), got 0
```

排查：

1. 串口号是否正确。
2. 板子是否已烧录 `TopDebug.bit`。
3. `uart_rx/uart_tx` 管脚是否和板卡连接一致。
4. 波特率是否为 115200。
5. 是否有其他程序占用 COM 口。
6. `rst_n` 是否一直处于复位状态。

### `ping_failed`

现象：

```text
ping_failed: expected 0x80, got ...
```

排查：

1. FPGA 上运行的是否是当前 `TopDebug`。
2. UART RX/TX 是否接反。
3. bitstream 是否来自旧工程。
4. Vivado 是否把 `TopDebug` 设置成顶层。

### case 全部 FAIL

如果 `PING/RESET/HALT` 通过，但所有 case 都 FAIL：

1. 检查 `batch_test.mem` 是否被 IMEM 初始化进 bitstream。
2. 检查 CPU 是否真的从 PC=0 开始执行 batch service。
3. 检查 `mode` 电平是否稳定。
4. 增大 `--run-ms`：

```powershell
uv run python scripts\run_difftest_batch.py --port COM3 --run-ms 50
```

### 只有部分 case FAIL

先只跑失败 case：

```powershell
uv run python scripts\run_difftest_batch.py --port COM3 --case 9 --run-ms 20
```

然后对照本地仿真：

```powershell
$env:Path = "C:\iverilog\bin;$env:Path"
uv run python test_runner.py test_top_debug
```

如果仿真通过、上板失败，优先怀疑：

- Vivado 使用的源码不是当前源码。
- `batch_test.mem` 没有同步。
- 时序未收敛。
- UART/BRAM debug 跨时钟访问在板上不稳定。

### 写入 DMEM 后读回不对

可以先不用 RUN，改脚本或用串口工具单独验证 `WRITE_DMEM` / `READ_DMEM`。

当前 `DebugController` 协议：

| 命令 | 码值 | payload | 响应 |
|---|---:|---|---|
| `PING` | `0x00` | 无 | `0x80` |
| `RESET` | `0x01` | 无 | `0x81` |
| `RUN` | `0x02` | 无 | `0x81` |
| `HALT` | `0x03` | 无 | `0x81` |
| `STEP` | `0x04` | 无 | `0x81` |
| `READ_REG` | `0x21` | reg index 1B | `0x82 + data[31:0]` |
| `READ_PC` | `0x22` | 无 | `0x82 + data[31:0]` |
| `READ_INST` | `0x23` | addr 4B big-endian | `0x82 + data[31:0]` |
| `READ_DMEM` | `0x24` | addr 4B big-endian | `0x82 + data[31:0]` |
| `WRITE_INST` | `0x40` | addr 4B + data 4B big-endian | `0x81` |
| `WRITE_DMEM` | `0x41` | addr 4B + data 4B big-endian | `0x81` |

当前协议没有：

- run N cycles
- commit trace
- cycle counter read
- instret counter read
- pipeline status word read
- UART 命令切换 `mode`

因此当前上板脚本只做 result-level comparison。

## 13. 推荐交付前记录

每次上板测试后建议记录：

```text
日期：
Git commit / branch：
Vivado version：
Board model：
Bitstream path：
Top module：TopDebug
Mode：single-cycle / pipeline
COM port：
Command：
Result：PASS / FAIL
失败 case：
备注：
```

示例：

```text
日期：2026-05-22
Branch：main
Vivado version：TODO
Board model：TODO
Bitstream：TODO/TopDebug.bit
Mode：pipeline
COM port：COM3
Command：uv run python scripts\run_difftest_batch.py --port COM3 --mode-label pipeline --run-ms 20
Result：PASS
```

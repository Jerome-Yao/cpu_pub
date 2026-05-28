# 流水线性能测试方法

## 测试目的

本文档说明本项目中单周期核心与流水线核心的性能对比方法。测试方法由两部分组成：

- 使用 Vivado timing report 得到单周期核心和流水线核心的真实时钟周期。
- 使用行为仿真统计每个 benchmark 需要的执行周期数。

## ⚠️ 历史 Bug 与修复说明 (2026-05-28)

早期 `cpu_riscv_*_timing_wrapper.v` 用 64-bit `perf_cycle_cnt` 自由计数器，
加上 imem 输出寄存器化，导致：

1. WNS 关键路径完全被 64-bit 计数器的 16 级 CARRY4 进位链占据
2. 单周期和流水线 WNS 完全相同 (= 6.417ns @ 10ns constraint → 都报 279MHz)
3. 真实 CPU 数据通路被综合工具切断 / 屏蔽

修复后的状态：

- 所有 `perf_*_cnt` 计数器缩到 32-bit (8 级 CARRY4, 不再支配关键路径)
- `cpu_riscv_single_timing_wrapper.v` 使用 **async-read 分布式 RAM**, 让单周期
  完整的 `pc_if → imem → decode → ALU → dmem → wb → regfile.D` 路径直接
  暴露在 setup 窗口 (这才是教科书定义的单周期长组合路径)
- `cpu_riscv_pipeline_timing_wrapper.v` 保持 sync-read RAM (IF 寄存器和 BRAM
  输出寄存器天然落在 IF/ID 边界)
- `scripts/vivado_ooc_core_timing.tcl` 增加了对所有 8 个 perf counter
  寄存器的 `set_false_path` 排除, 避免 datapath 视图被污染

期望的 Fmax 范围 (`xc7a35tcsg324-1`):

```text
单周期: ~20-40 MHz   (取决于具体 LUT 利用率, 关键路径在 ALU 后链)
流水线: ~70-100 MHz  (取决于 hazard 控制扇出是否优化)
```

如果测出来超过 100 MHz, 通常是 timing wrapper 错把关键路径切短了 (例如又
不小心给 imem 加了寄存器或没把所有 perf counter 排除掉)。

最终用下面的公式计算真实执行时间：

```text
执行时间 = 仿真测得周期数 * Vivado timing 得到的真实时钟周期
```

这样做的原因是：流水线核心通常可以提高时钟频率，但也可能因为填充、排空、stall、flush 等原因使用更多周期。因此不能只看周期数，也不能只看频率，必须把两者结合起来。

## 测试文件

用于 Vivado timing 的 wrapper 文件是：

```text
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_single_timing_wrapper.v
cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_pipeline_timing_wrapper.v
```

用于性能仿真的 testbench 是：

```text
cpu-riscv_vivado/cpu-riscv.srcs/sim_1/new/tb_cpu_riscv_pipeline_perf_metrics.v
```

注意：`tb_cpu_riscv_pipeline_perf_metrics.v` 只能加入 Vivado 的 Simulation Sources，不能加入 Design Sources。该文件中包含 `$display`、`$finish`、`repeat`、仿真时钟生成等仿真专用语句，不能综合成硬件。

## Vivado Timing 测试方法

单周期核心和流水线核心需要分别测 timing。

测单周期核心时，Vivado 顶层模块设置为：

```text
cpu_riscv_single_timing_wrapper
```

测流水线核心时，Vivado 顶层模块设置为：

```text
cpu_riscv_pipeline_timing_wrapper
```

需要添加时钟约束，例如：

```tcl
create_clock -period 10.000 -name clk [get_ports clk]
```

综合或实现后，打开 Report Timing Summary，读取 WNS：

```text
WNS = Worst Negative Slack
```

真实时钟周期的估算方式是：

```text
真实时钟周期 = 约束周期 - WNS
```

例如，约束周期为 10 ns 时：

```text
single WNS   = -4.790 ns
pipeline WNS = -1.652 ns

single 真实周期   = 10 - (-4.790) = 14.790 ns
pipeline 真实周期 = 10 - (-1.652) = 11.652 ns
```

对应频率为：

```text
频率 MHz = 1000 / 周期 ns
```

所以：

```text
single   = 67.613 MHz
pipeline = 85.822 MHz
```

## 行为仿真测试方法

行为仿真的顶层模块是：

```text
tb_cpu_riscv_pipeline_perf_metrics
```

该 testbench 会对同一个 benchmark 分别运行两次：

```text
mode = 0：运行单周期核心
mode = 1：运行流水线核心
```

benchmark 结束条件是向下面的地址写入结果：

```text
0x00000200
```

testbench 会统计：

- `cycles`：核心内部性能计数器记录的周期数。
- `ext_cycles`：testbench 等到结果写入所经历的外部周期数。
- `inst`：核心内部性能计数器记录的退休指令数。
- `result`：benchmark 最终计算结果。

仿真时需要把 Vivado timing 得到的真实周期作为 plusargs 传入：

```text
+SINGLE_CLK_NS=<单周期真实周期> +PIPE_CLK_NS=<流水线真实周期>
```

以上面的 timing 结果为例：

```text
+SINGLE_CLK_NS=14.790 +PIPE_CLK_NS=11.652
```

在 Vivado XSim 中可以通过 Tcl 设置：

```tcl
set_property xsim.simulate.xsim.more_options {-testplusarg SINGLE_CLK_NS=14.790 -testplusarg PIPE_CLK_NS=11.652} [get_filesets sim_1]
launch_simulation
run all
```

## Benchmark 分类

testbench 中包含两类 benchmark。

第一类是 hazard-heavy benchmark：

```text
arithmetic_loop
raw_hazard_loop
load_use_loop
```

这类 benchmark 主要测试短循环、RAW 数据相关、load-use hazard、分支 flush 等情况。它们更容易暴露流水线的 stall 和 flush 开销。

第二类是 pipeline-friendly benchmark：

```text
independent_alu_stream
unrolled_independent_loop
```

这类 benchmark 尽量减少数据相关和分支比例，更适合体现流水线在稳定吞吐场景下的优势。

## 输出指标解释

testbench 会为每个 benchmark 输出以下指标。

周期比例：

```text
single/pipeline cycle ratio = single_cycles / pipeline_cycles
```

如果该值大于 1，说明流水线使用的周期更少。如果小于 1，说明流水线使用的周期更多。

真实执行时间：

```text
single_time = single_cycles * SINGLE_CLK_NS
pipe_time   = pipeline_cycles * PIPE_CLK_NS
speedup     = single_time / pipe_time
```

如果 `speedup > 1`，说明流水线真实运行时间更短。如果 `speedup < 1`，说明流水线更慢。

频率：

```text
single_freq = 1000 / SINGLE_CLK_NS
pipe_freq   = 1000 / PIPE_CLK_NS
actual_freq_ratio = pipe_freq / single_freq
```

`actual_freq_ratio` 表示流水线核心相对于单周期核心的真实频率提升。

流水线周期额外开销：

```text
pipeline_overhead = (pipeline_cycles - single_cycles) / single_cycles
```

该值表示流水线比单周期多用了多少比例的周期。

break-even Tpipe：

```text
break_even_Tpipe = single_time / pipeline_cycles
```

如果流水线真实周期小于这个值，则该 benchmark 中流水线会比单周期更快。

required frequency ratio：

```text
required_freq_ratio = pipeline_cycles / single_cycles
```

流水线频率提升必须超过这个比例，才能抵消额外周期并获得加速。

CPI：

```text
CPI = cycles / retired_instructions
```

当前设计中，单周期核心 CPI 预期接近 1。流水线 CPI 可能大于 1，因为它包含填充、排空、stall 和 flush 开销。

## 结果解读示例

使用以下 timing 参数：

```text
SINGLE_CLK_NS = 14.790
PIPE_CLK_NS   = 11.652
```

此时频率提升为：

```text
actual_freq_ratio = 85.822 / 67.613 = 1.269x
```

对于 `raw_hazard_loop`，测试结果为：

```text
single   cycles=75
pipeline cycles=100
speedup=0.952x
required_freq_ratio > 1.333x
```

解释：流水线真实频率提升为 1.269x，但该 benchmark 需要超过 1.333x 的频率提升才能打平。因此流水线在该测试中仍然略慢。

对于 `independent_alu_stream`，测试结果为：

```text
single   cycles=257
pipeline cycles=260
speedup=1.255x
required_freq_ratio > 1.012x
```

解释：流水线只多用了 3 个周期，而真实频率提升达到 1.269x，超过了所需的 1.012x，因此流水线在该测试中明显更快。

## Timing 瓶颈分析方法

得到 pipeline WNS 后，需要进一步查看最差路径：

```text
Report Timing Summary -> Intra-Clock Paths -> clk -> Setup
```

在当前观察到的 pipeline timing report 中，最差路径从：

```text
u_pipeline/exmem_rd_idx_reg[*]/C
```

到：

```text
u_pipeline/idex_rs1_idx_reg[*]/CE
u_pipeline/idex_rs2_idx_reg[*]/CE
u_pipeline/idex_instr_reg[*]/CE
```

该路径的 net delay 很大，而且 high fanout 很高，说明当前瓶颈主要不是 ALU 数据通路，而是 hazard/control 逻辑驱动大量 ID/EX 寄存器 CE 端口造成的高扇出控制路径。

针对该瓶颈，在 `pipeline_core.v` 中做了如下优化：

```text
ID/EX 数据字段只在 ID stall 时保持；
flush/bubble 只清除会产生副作用的控制字段。
```

这样可以减少 flush/bubble 控制信号到大量 ID/EX payload 寄存器 CE 端口的依赖，降低高扇出控制路径对 timing 的影响。

优化后需要重新运行 Vivado timing，并重点检查：

- WNS 是否改善。
- 最差路径是否还落在大量 `idex_*_reg[*]/CE` 端口。
- 新的最差路径是否转移到更局部的数据路径或控制路径。

## 总结

该测试方法把流水线性能拆成两个因素：

```text
1. Vivado timing 得到的频率提升。
2. 行为仿真得到的周期额外开销。
```

流水线真正更快的条件是：

```text
流水线频率提升 > 流水线周期额外开销
```

因此，hazard-heavy benchmark 可能仍然更偏向单周期核心，而长指令流、独立计算较多的 pipeline-friendly benchmark 更能体现流水线的吞吐优势。
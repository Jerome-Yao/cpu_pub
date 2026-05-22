# ISA 指令扩展测试与性能报告

## 1. 测试目标

本报告对应 `Requirements.md` 中 ISA instruction extension 要求：

- 提供自定义扩展指令。
- 提供自定义测试用例并测试通过。
- 说明相比课上基础 CPU 的结构修改。
- 展示相比纯软件实现的性能提升。

当前项目实现的 ISA 扩展不是 `ecall`，而是 `custom-0` opcode 下的硬件加速指令：

| case | 扩展功能 | 单元 |
|---:|---|---|
| 6 | Fibonacci | `fib_unit` |
| 7 | popcount8 | `popcount8_unit` |
| 8 | FP16 classify | `fp16_classify_unit` |
| 9 | FP16 -> Q3.4 | `fp16_q34_unit` |

## 2. 指令编码和结构修改

当前自定义指令使用 RISC-V `custom-0` opcode：

```text
opcode = 7'b0001011
acc_op = instr[31:28]
```

`acc_op` 映射如下：

| `acc_op` | 功能 |
|---:|---|
| `0x1` | Fibonacci |
| `0x2` | popcount8 |
| `0x3` | FP16 classify |
| `0x4` | FP16 -> Q3.4 |

以 Fibonacci 为例，当前 batch 程序中使用的机器码为：

```text
0x1005060B
```

相对课上基础 CPU，当前 CPU 结构做了这些扩展：

1. `controller.v` 识别 `custom-0` opcode，并输出 `acc_valid` / `acc_op`。
2. `decode_unit.v` 将 custom-0 指令按 R-type 字段读取 `rd` / `rs1` / `rs2`。
3. `single_cycle_core.v` 和 `pipeline_core.v` 均接入 accelerator datapath。
4. 数据通路增加 `fib_unit`、`popcount8_unit`、`fp16_classify_unit`、`fp16_q34_unit`。
5. writeback mux 增加 accelerator result 写回路径。
6. pipeline mode 下，multi-cycle Fibonacci 通过 stall 保持流水线，直到 accelerator done 后再提交。

## 3. 正确性测试

测试命令：

```powershell
uv run python scripts\run_isa_extension_tests.py --port COM3 --mode-label isa-ext --run-ms 20
```

该脚本先通过 UART 自动加载 `batch_test.mem`，然后只运行 batch Difftest 中的 case 6/7/8/9。

测试数据区：

```text
CASE_ID  = 0x00004000
OPERAND1 = 0x00004004
OPERAND2 = 0x00004008
RESULT   = 0x0000400C
```

上板测试结果：

| case | 测试数量 | 结果 |
|---:|---:|---|
| 6 Fibonacci | 4 | PASS |
| 7 popcount8 | 2 | PASS |
| 8 FP16 classify | 9 | PASS |
| 9 FP16 -> Q3.4 | 7 | PASS |

总结果：

```text
SUMMARY PASS
```

因此，当前四类 ISA 扩展在上板 UART Difftest result-level comparison 下均通过。

## 4. 性能测试方法

性能对比使用 `scripts/run_board_perf.py`。

测试方法不是测 UART 往返时间，而是在 CPU 写入 benchmark 结果地址时锁存板上 CPU 内部计数器：

```text
RESULT_ADDR = 0x00000200
```

脚本读取：

| UART 命令 | 含义 |
|---|---|
| `READ_STATUS = 0x27` | bit0 表示 benchmark 已完成 |
| `READ_PERF_CYCLE = 0x25` | 读取完成时锁存的 cycle counter |
| `READ_PERF_INST = 0x26` | 读取完成时锁存的 instret counter |

本报告只用 `cycles` 作为性能主证据。当前 pipeline 下 `instret/CPI` 对 custom multi-cycle 指令的统计口径存在不稳定现象，因此不作为评分主证据。

## 5. Fibonacci 软件实现 vs 硬件扩展指令

测试命令：

```powershell
uv run python scripts\run_board_perf.py --port COM3 --mode-label isa-ext `
  --benchmark fib20_soft `
  --benchmark fib20_accel
```

两个 benchmark 都计算：

```text
fib(20) = 6765 = 0x00001A6D
```

### 第一次测量

| benchmark | result | cycles | instret | program words |
|---|---:|---:|---:|---:|
| `fib20_soft` | `0x00001A6D` | 108 | 103 | 10 |
| `fib20_accel` | `0x00001A6D` | 28 | 1 | 4 |

cycle speedup：

```text
108 / 28 = 3.86x
```

### 第二次测量

| benchmark | result | cycles | instret | program words |
|---|---:|---:|---:|---:|
| `fib20_soft` | `0x00001A6D` | 103 | 103 | 10 |
| `fib20_accel` | `0x00001A6D` | 25 | 2 | 4 |

cycle speedup：

```text
103 / 25 = 4.12x
```

## 6. 结论

Fibonacci 扩展指令与纯 RV32I 软件循环计算同一个输入 `fib(20)`，输出结果均为 `0x00001A6D`。

按板上锁存的 cycle counter 计算：

```text
software cycles:     103 - 108
accelerator cycles:   25 - 28
speedup:            about 3.9x - 4.1x
```

因此，当前 ISA extension 不只是功能正确，也展示了相比纯软件实现的硬件加速收益。

## 7. 注意事项

1. 若先运行性能脚本，再运行 batch Difftest，必须重新加载 `batch_test.mem`，否则 IMEM 中可能仍是 performance benchmark。
2. `run_isa_extension_tests.py` 已经自动加载 `batch_test.mem`，可避免该问题。
3. 本报告不使用 `instret/CPI` 作为 custom 指令性能主证据，因为当前上板结果显示 `fib20_accel` 的 instret 在 1 和 2 之间变化，说明该计数对 multi-cycle accelerator 的提交口径还不稳定。
4. 如果需要更严格的 instruction-level difftest，应新增 pipeline commit bus；当前 UART Difftest 为 result-level comparison。

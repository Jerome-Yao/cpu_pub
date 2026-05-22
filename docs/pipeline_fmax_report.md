# Pipeline Fmax / Timing 性能证明报告

TODO：当前环境尚未生成 `vivado_reports/ooc_perf_sweep/final_summary.csv`，因此本报告等待 Vivado OOC Fmax sweep 数据填充。

先运行：

```powershell
vivado -mode batch -source scripts/vivado_ooc_perf_sweep.tcl -tclargs xc7a35tcsg324-1 2.000 10.000 0.050
```

如果搜索范围过紧或运行过慢，使用保守范围：

```powershell
vivado -mode batch -source scripts/vivado_ooc_perf_sweep.tcl -tclargs xc7a35tcsg324-1 4.000 20.000 0.100
```

然后生成最终报告：

```powershell
uv run python scripts/generate_pipeline_fmax_report.py
```

固定使用的上板 cycle 数据：

| mode | benchmark | result | cycles |
|---|---|---:|---:|
| single-cycle | `unrolled_independent_loop` | `0x00000024` | 87 |
| pipeline | `unrolled_independent_loop` | `0x00000024` | 82 |

cycle-only speedup：

```text
87 / 82 = 1.061x
```

最终报告将从 `final_summary.csv` 读取：

```text
single_min_passing_period_ns
pipeline_min_passing_period_ns
single_fmax_mhz
pipeline_fmax_mhz
pipeline_fmax_div_single_fmax
```

并计算：

```text
single_runtime_ns   = 87 * single_min_passing_period_ns
pipeline_runtime_ns = 82 * pipeline_min_passing_period_ns
overall_speedup     = single_runtime_ns / pipeline_runtime_ns
```

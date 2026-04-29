# cpu-riscv Benchmark Report Draft

## 1. Purpose

This document records the current benchmark methodology and measured results for the dual-mode
`cpu_riscv_top` implementation.

The project requirement in [Requirements.md](C:/Users/JLee/cpu-project-deepsleep/Requirements.md)
for architecture optimization is not only to implement a pipeline CPU, but also to:

- integrate single-cycle and pipeline cores into one top module,
- run the same workload on both modes,
- demonstrate correct handling of control hazards and data hazards,
- provide performance evidence.

This report is therefore focused on:

1. benchmark contract,
2. workloads,
3. measurement method,
4. current measured results,
5. interpretation and remaining gaps.

## 2. Current Measurement Contract

### 2.1 Benchmark completion rule

All benchmark programs terminate by writing one 32-bit result word to:

- `RESULT_ADDR = 0x00000200`

The benchmark runner treats the cycle containing this sentinel store as the completion point.

### 2.2 Measurement method

The current benchmark flow measures two counters:

1. **Testbench cycle count**
   - Counted externally by the cocotb benchmark runner
   - Starts after reset release
   - Stops when the sentinel store to `0x00000200` occurs

2. **RTL performance counters**
   - `perf_cycle_cnt[63:0]`
   - `perf_inst_cnt[63:0]`

Current validation shows `perf_cycle_cnt` matches the benchmark runner's cycle count for the
benchmark tests.

### 2.3 Mode selection

Each benchmark is run twice through the same top module:

- `mode = 0`: single-cycle core
- `mode = 1`: pipeline core

## 3. Benchmark Workloads

The current benchmark suite is implemented as assembly-style assets under:

- [bench_arithmetic_loop.S](C:/Users/JLee/cpu-project-deepsleep/tests/asm/bench_arithmetic_loop.S)
- [bench_raw_hazard_loop.S](C:/Users/JLee/cpu-project-deepsleep/tests/asm/bench_raw_hazard_loop.S)
- [bench_load_use_loop.S](C:/Users/JLee/cpu-project-deepsleep/tests/asm/bench_load_use_loop.S)

These files are assembled by the lightweight local benchmark assembler:

- [asm_utils.py](C:/Users/JLee/cpu-project-deepsleep/tests/asm_utils.py)

### 3.1 arithmetic_loop

Goal:

- baseline loop throughput comparison
- loop branch behavior

Key structure:

- `add`
- `addi`
- loop counter decrement
- `bne` back-edge

Primary stress:

- branch/control overhead
- baseline ALU throughput

### 3.2 raw_hazard_loop

Goal:

- stress forwarding path behavior

Key structure:

- chained `add`
- dependent `addi`
- loop `bne`

Primary stress:

- EX/MEM forwarding
- MEM/WB forwarding
- loop control hazard

### 3.3 load_use_loop

Goal:

- stress load-use stall behavior
- exercise memory path in both modes

Key structure:

- `lw`
- immediate dependent `addi`
- `sw`
- loop `bne`

Primary stress:

- load-use hazard
- LSU path
- loop control hazard

## 4. Reproduction Command

Current benchmark regression can be reproduced with:

```powershell
$env:Path='C:\iverilog\bin;' + $env:Path
$env:UV_CACHE_DIR='.uv-cache'
uv run python test_runner.py test_benchmark_modes
```

Full regression including benchmark:

```powershell
$env:Path='C:\iverilog\bin;' + $env:Path
$env:UV_CACHE_DIR='.uv-cache'
uv run python test_runner.py --all
```

## 5. Current Measured Results

The latest measured results are:

| Benchmark | Mode | Cycles | Perf Cycles | Perf Inst | Result |
|---|---:|---:|---:|---:|---:|
| arithmetic_loop | single-cycle | 68 | 68 | 68 | `0x00000088` |
| arithmetic_loop | pipeline | 101 | 101 | 67 | `0x00000088` |
| raw_hazard_loop | single-cycle | 75 | 75 | 75 | `0x12309CE5` |
| raw_hazard_loop | pipeline | 100 | 100 | 74 | `0x12309CE5` |
| load_use_loop | single-cycle | 43 | 43 | 43 | `0x00000009` |
| load_use_loop | pipeline | 69 | 69 | 42 | `0x00000009` |

Derived cycle ratios:

| Benchmark | `single / pipeline` | Interpretation |
|---|---:|---|
| arithmetic_loop | `0.673x` | pipeline is slower under current cycle model |
| raw_hazard_loop | `0.750x` | pipeline is slower under current cycle model |
| load_use_loop | `0.623x` | pipeline is slower under current cycle model |

## 6. What Has Been Proven

The current benchmark infrastructure proves the following:

1. The same workload runs correctly on both core modes.
2. The benchmark completion contract is stable and reproducible.
3. The top-level `perf_cycle_cnt` is consistent with external cycle measurement for these tests.
4. The three workloads cover the intended hazard classes:
   - branch/control hazard,
   - RAW forwarding pressure,
   - load-use hazard.

## 7. What Has Not Been Proven Yet

The current results do **not** prove pipeline speedup.

Under the current measurement model:

- same simulation cycle cost for both modes,
- same clock period assumption,
- no synthesis timing advantage credited to pipeline mode,

the measured pipeline cycle counts are higher than the single-cycle counts for the current
benchmark suite.

Therefore, the current state satisfies:

- functional dual-mode benchmarking,
- reproducible benchmark execution,
- performance measurement infrastructure,

but does **not yet satisfy a strong “pipeline shows performance improvement” claim**.

## 8. Likely Reasons for the Current Result

Based on current RTL structure, the most plausible causes are:

1. **Pipeline fill and drain overhead**
   - Short loop bodies make fixed pipeline overhead more visible.

2. **Conservative stall/hold policies**
   - The current design uses correctness-first hold behavior for:
     - multicycle `fib`
     - MEM wait-state
   - This favors correctness over throughput.

3. **No clock-frequency benefit is modeled**
   - The current benchmark compares cycle counts only.
   - It does not include any post-synthesis or post-implementation evidence that the pipeline can
     run at a meaningfully shorter clock period.

4. **Single-cycle model is already cycle-efficient in this testbench**
   - In the current verification environment, many single-cycle operations retire in one modeled
     cycle, so the pipeline does not automatically win on raw cycle count.

## 9. Remaining Gaps Against Requirement

Relative to the architecture optimization requirement in
[Requirements.md](C:/Users/JLee/cpu-project-deepsleep/Requirements.md):

### Closed

- one top module supports both single-cycle and pipeline modes
- benchmark workloads exist
- same workloads run on both modes
- hazard classes are covered
- cycle and instruction measurement path exists

### Still open

1. **Performance gain evidence**
   - Current benchmark data does not show pipeline outperforming single-cycle.

2. **Assembly test scope**
   - Benchmark asm assets now exist, but the broader custom assembly regression suite is still not
     complete.

3. **Final course-facing presentation material**
   - This document is a draft, not yet the final polished delivery artifact.

## 10. Recommended Next Steps

### Option A: Keep current benchmark/report and state the limitation explicitly

Use this report as evidence that:

- benchmarking is implemented,
- measurement is reproducible,
- current pipeline is functionally correct,
- current cycle-only comparison does not yet show speedup.

Tradeoff:

- honest and defensible,
- but weaker for the architecture-optimization bonus.

### Option B: Extend the performance claim with timing evidence

To make a stronger pipeline optimization claim, add one or both of:

1. **Post-synthesis timing comparison**
   - show that pipeline mode can run at a shorter clock period
   - compare estimated total runtime:
     - `single_cycle_time = single_cycles * Tsc`
     - `pipeline_time = pipeline_cycles * Tpipe`

2. **Longer throughput-oriented workloads**
   - larger loops
   - more amortization of pipeline fill/drain
   - less dominance from fixed startup overhead

Tradeoff:

- stronger architecture-optimization argument,
- but requires more evidence collection beyond current cocotb cycle measurement.

## 11. Related Files

- [test_benchmark_modes.py](C:/Users/JLee/cpu-project-deepsleep/tests/test_benchmark_modes.py)
- [benchmark_utils.py](C:/Users/JLee/cpu-project-deepsleep/tests/benchmark_utils.py)
- [asm_utils.py](C:/Users/JLee/cpu-project-deepsleep/tests/asm_utils.py)
- [bench_arithmetic_loop.S](C:/Users/JLee/cpu-project-deepsleep/tests/asm/bench_arithmetic_loop.S)
- [bench_raw_hazard_loop.S](C:/Users/JLee/cpu-project-deepsleep/tests/asm/bench_raw_hazard_loop.S)
- [bench_load_use_loop.S](C:/Users/JLee/cpu-project-deepsleep/tests/asm/bench_load_use_loop.S)
- [cpu_riscv_top.v](C:/Users/JLee/cpu-project-deepsleep/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v)
- [single_cycle_core.v](C:/Users/JLee/cpu-project-deepsleep/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/single_cycle_core.v)
- [pipeline_core.v](C:/Users/JLee/cpu-project-deepsleep/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/pipeline_core.v)

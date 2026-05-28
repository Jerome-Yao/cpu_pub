import cocotb

from asm_utils import assemble_program
from benchmark_utils import (
    BenchmarkResult,
    DATA_BASE_ADDR,
    RESULT_ADDR,
    load_program,
    run_benchmark,
)
from cpu_riscv_top_utils import (
    DMEMModel,
    IMEMModel,
    reset_dut,
)


async def run_modes_for_program(
    dut,
    program: list[tuple[int, int]],
    dmem_init: dict[int, int] | None = None,
    max_cycles: int = 2000,
) -> tuple[BenchmarkResult, BenchmarkResult]:
    results = []
    for mode in (0, 1):
        await reset_dut(dut)
        imem = IMEMModel()
        dmem = DMEMModel()
        load_program(imem, program)
        for address, data in (dmem_init or {}).items():
            dmem.write(address, data)
        result = await run_benchmark(dut, imem, dmem, mode, max_cycles=max_cycles)
        results.append(result)
    return results[0], results[1]


def assert_mode_equivalence(single: BenchmarkResult, pipeline: BenchmarkResult):
    assert single.result_addr == RESULT_ADDR
    assert pipeline.result_addr == RESULT_ADDR
    assert single.result_value == pipeline.result_value, (
        f"mode result mismatch: single={hex(single.result_value)} "
        f"pipeline={hex(pipeline.result_value)}"
    )


def log_benchmark_result(name: str, single: BenchmarkResult, pipeline: BenchmarkResult):
    speedup = single.cycles / pipeline.cycles
    cocotb.log.info(
        "%s cycles: single=%d pipeline=%d speedup=%.3fx result=0x%08X perf(single)=(%d,%d) "
        "perf(pipe)=(cycles=%d,instret=%d,stalls=%d,load_use=%d,branch_flush=%d,"
        "mispredict=%d,fwd_exmem=%d,fwd_memwb=%d)",
        name,
        single.cycles,
        pipeline.cycles,
        speedup,
        single.result_value,
        single.perf_cycles,
        single.perf_insts,
        pipeline.perf_cycles,
        pipeline.perf_insts,
        pipeline.perf_stalls,
        pipeline.perf_load_use_stalls,
        pipeline.perf_branch_flushes,
        pipeline.perf_mispredicts,
        pipeline.perf_forward_exmem,
        pipeline.perf_forward_memwb,
    )
    assert single.perf_cycles == single.cycles
    assert pipeline.perf_cycles == pipeline.cycles
    assert single.perf_insts > 0
    assert pipeline.perf_insts > 0


@cocotb.test()
async def test_benchmark_arithmetic_loop_modes(dut):
    """Arithmetic loop benchmark: same result, pipeline should be faster."""
    program = assemble_program("tests/asm/bench_arithmetic_loop.S")
    single, pipeline = await run_modes_for_program(dut, program, max_cycles=400)
    assert_mode_equivalence(single, pipeline)
    log_benchmark_result("arithmetic_loop", single, pipeline)


@cocotb.test()
async def test_benchmark_linear_throughput_modes(dut):
    """Long straight-line benchmark: same result with low branch density."""
    program = assemble_program("tests/asm/bench_linear_throughput.S")
    single, pipeline = await run_modes_for_program(dut, program, max_cycles=300)
    assert_mode_equivalence(single, pipeline)
    log_benchmark_result("linear_throughput", single, pipeline)


@cocotb.test()
async def test_benchmark_raw_hazard_loop_modes(dut):
    """RAW-heavy benchmark: same result, pipeline should benefit from forwarding."""
    program = assemble_program("tests/asm/bench_raw_hazard_loop.S")
    single, pipeline = await run_modes_for_program(dut, program, max_cycles=500)
    assert_mode_equivalence(single, pipeline)
    log_benchmark_result("raw_hazard_loop", single, pipeline)


@cocotb.test()
async def test_benchmark_load_use_loop_modes(dut):
    """Load-use benchmark: same result, pipeline should still beat single-cycle."""
    program = assemble_program("tests/asm/bench_load_use_loop.S")
    single, pipeline = await run_modes_for_program(
        dut,
        program,
        dmem_init={DATA_BASE_ADDR: 1},
        max_cycles=600,
    )
    assert_mode_equivalence(single, pipeline)
    log_benchmark_result("load_use_loop", single, pipeline)


@cocotb.test()
async def test_benchmark_store_data_forwarding_modes(dut):
    """Store-data chain benchmark: same result with low branch density and MEM forwarding."""
    program = assemble_program("tests/asm/bench_store_data_forwarding.S")
    single, pipeline = await run_modes_for_program(
        dut,
        program,
        dmem_init={DATA_BASE_ADDR: 0x55AA1234},
        max_cycles=300,
    )
    assert_mode_equivalence(single, pipeline)
    log_benchmark_result("store_data_forwarding", single, pipeline)


@cocotb.test()
async def test_benchmark_independent_alu_stream_modes(dut):
    """Independent ALU stream benchmark: branch-free pipeline-friendly workload."""
    program = assemble_program("tests/asm/bench_independent_alu_stream.S")
    single, pipeline = await run_modes_for_program(dut, program, max_cycles=300)
    assert_mode_equivalence(single, pipeline)
    log_benchmark_result("independent_alu_stream", single, pipeline)


@cocotb.test()
async def test_benchmark_unrolled_independent_loop_modes(dut):
    """Unrolled independent loop benchmark: amortize branch overhead across ALU ops."""
    program = assemble_program("tests/asm/bench_unrolled_independent_loop.S")
    single, pipeline = await run_modes_for_program(dut, program, max_cycles=600)
    assert_mode_equivalence(single, pipeline)
    log_benchmark_result("unrolled_independent_loop", single, pipeline)


@cocotb.test()
async def test_benchmark_long_loop_200_modes(dut):
    """200-iteration arithmetic loop: pipeline CPI ~1.01 shows overhead is fill/drain only."""
    program = assemble_program("tests/asm/bench_long_loop_200.S")
    single, pipeline = await run_modes_for_program(dut, program, max_cycles=2000)
    assert_mode_equivalence(single, pipeline)
    log_benchmark_result("long_loop_200", single, pipeline)

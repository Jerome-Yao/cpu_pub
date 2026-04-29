from dataclasses import dataclass

from cocotb.triggers import Timer

from cpu_riscv_top_utils import IMEMModel, DMEMModel, clock_tick


RESULT_ADDR = 0x00000200
DATA_BASE_ADDR = 0x00000100
NOP = 0x00000013


@dataclass
class BenchmarkResult:
    mode: int
    cycles: int
    perf_cycles: int
    perf_insts: int
    result_value: int
    result_addr: int


def load_program(imem: IMEMModel, program: list[tuple[int, int]]):
    for address, instruction in program:
        imem.load_instruction(address, instruction)


async def run_benchmark(
    dut,
    imem: IMEMModel,
    dmem: DMEMModel,
    mode: int,
    max_cycles: int = 2000,
) -> BenchmarkResult:
    """Run until the benchmark writes its sentinel result word."""
    dut.mode.value = mode

    for cycle in range(1, max_cycles + 1):
        try:
            pc_val = int(dut.imem_addr.value)
            dut.imem_rdata.value = imem.read(pc_val)
        except ValueError:
            dut.imem_rdata.value = NOP

        dut.dmem_ready.value = 1
        await Timer(1, unit="ns")

        sentinel_hit = False
        result_value = 0
        try:
            if int(dut.dmem_valid.value):
                addr_val = int(dut.dmem_addr.value)
                if int(dut.dmem_we.value):
                    write_val = int(dut.dmem_wdata.value)
                    dmem.write(addr_val, write_val)
                    if addr_val == RESULT_ADDR:
                        sentinel_hit = True
                        result_value = write_val & 0xFFFFFFFF
                else:
                    dut.dmem_rdata.value = dmem.read(addr_val)
            else:
                dut.dmem_rdata.value = 0
        except ValueError:
            dut.dmem_rdata.value = 0

        await clock_tick(dut)

        if sentinel_hit:
            await Timer(1, unit="ns")
            perf_cycles = int(dut.perf_cycle_cnt.value)
            perf_insts = int(dut.perf_inst_cnt.value)
            return BenchmarkResult(
                mode=mode,
                cycles=cycle,
                perf_cycles=perf_cycles,
                perf_insts=perf_insts,
                result_value=result_value,
                result_addr=RESULT_ADDR,
            )

    raise AssertionError(
        f"benchmark did not finish within {max_cycles} cycles in mode {mode}"
    )

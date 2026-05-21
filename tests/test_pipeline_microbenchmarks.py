import cocotb
from cocotb.triggers import Timer

from cpu_riscv_top_utils import (
    DMEMModel,
    IMEMModel,
    encode_addi,
    encode_beq,
    encode_bne,
    encode_jal,
    encode_jalr,
    encode_lui,
    encode_lw,
    encode_sw,
    read_reg,
    reset_dut,
    clock_tick,
)


NOP = 0x00000013
RESULT_ADDR = 0x00000200
SCRATCH_ADDR = 0x00000100
DATA_ADDR = 0x00001000


def load_program(imem: IMEMModel, program: list[tuple[int, int]]):
    for address, instruction in program:
        imem.load_instruction(address, instruction)


async def reset_pipeline_core(dut):
    dut.debug_halt.value = 0
    dut.debug_step.value = 0
    await reset_dut(dut)


def counter(dut, name: str) -> int:
    return int(getattr(dut, name).value)


def counter_snapshot(dut) -> dict[str, int]:
    return {
        "cycles": counter(dut, "perf_cycle_cnt"),
        "instret": counter(dut, "perf_inst_cnt"),
        "stalls": counter(dut, "perf_stall_cnt"),
        "load_use": counter(dut, "perf_load_use_stall_cnt"),
        "branch_flush": counter(dut, "perf_branch_flush_cnt"),
        "mispredict": counter(dut, "perf_mispredict_cnt"),
        "fwd_exmem": counter(dut, "perf_forward_exmem_cnt"),
        "fwd_memwb": counter(dut, "perf_forward_memwb_cnt"),
    }


async def run_until_result_store(
    dut,
    imem: IMEMModel,
    dmem: DMEMModel,
    max_cycles: int = 120,
) -> tuple[int, dict[str, int]]:
    for cycle in range(1, max_cycles + 1):
        try:
            dut.imem_rdata.value = imem.read(int(dut.imem_addr.value))
        except ValueError:
            dut.imem_rdata.value = NOP

        dut.dmem_ready.value = 1
        await Timer(1, unit="ns")

        result_seen = False
        try:
            if int(dut.dmem_valid.value):
                addr = int(dut.dmem_addr.value)
                if int(dut.dmem_we.value):
                    data = int(dut.dmem_wdata.value)
                    dmem.write(addr, data)
                    result_seen = addr == RESULT_ADDR
                else:
                    dut.dmem_rdata.value = dmem.read(addr)
            else:
                dut.dmem_rdata.value = 0
        except ValueError:
            dut.dmem_rdata.value = 0

        await clock_tick(dut)

        if result_seen:
            await Timer(1, unit="ns")
            return cycle, counter_snapshot(dut)

    raise AssertionError(f"microbenchmark did not finish in {max_cycles} cycles")


def log_metrics(name: str, cycles: int, metrics: dict[str, int]):
    cpi = metrics["cycles"] / metrics["instret"]
    cocotb.log.info(
        "MICROBENCH,%s,cycles=%d,instret=%d,CPI=%.3f,stalls=%d,load_use=%d,"
        "branch_flush=%d,mispredict=%d,fwd_exmem=%d,fwd_memwb=%d",
        name,
        cycles,
        metrics["instret"],
        cpi,
        metrics["stalls"],
        metrics["load_use"],
        metrics["branch_flush"],
        metrics["mispredict"],
        metrics["fwd_exmem"],
        metrics["fwd_memwb"],
    )


@cocotb.test()
async def test_micro_forwarding_exmem_no_stall(dut):
    await reset_pipeline_core(dut)
    imem = IMEMModel()
    dmem = DMEMModel()
    load_program(
        imem,
        [
            (0x00, encode_addi(1, 0, 7)),
            (0x04, encode_addi(2, 1, 5)),
            (0x08, encode_sw(0, 2, RESULT_ADDR)),
            (0x0C, NOP),
            (0x10, NOP),
        ],
    )

    cycles, metrics = await run_until_result_store(dut, imem, dmem)
    log_metrics("forward_exmem", cycles, metrics)

    assert dmem.read(RESULT_ADDR) == 12
    assert metrics["fwd_exmem"] >= 1
    assert metrics["stalls"] == 0
    assert metrics["load_use"] == 0


@cocotb.test()
async def test_micro_forwarding_memwb_no_stall(dut):
    await reset_pipeline_core(dut)
    imem = IMEMModel()
    dmem = DMEMModel()
    load_program(
        imem,
        [
            (0x00, encode_addi(1, 0, 7)),
            (0x04, encode_addi(4, 0, 1)),
            (0x08, encode_addi(2, 1, 5)),
            (0x0C, encode_sw(0, 2, RESULT_ADDR)),
            (0x10, NOP),
            (0x14, NOP),
        ],
    )

    cycles, metrics = await run_until_result_store(dut, imem, dmem)
    log_metrics("forward_memwb", cycles, metrics)

    assert dmem.read(RESULT_ADDR) == 12
    assert metrics["fwd_memwb"] >= 1
    assert metrics["stalls"] == 0
    assert metrics["load_use"] == 0


@cocotb.test()
async def test_micro_load_use_lw_to_alu_stalls_once(dut):
    await reset_pipeline_core(dut)
    imem = IMEMModel()
    dmem = DMEMModel()
    dmem.write(DATA_ADDR, 41)
    load_program(
        imem,
        [
            (0x00, encode_lui(1, 0x00001)),
            (0x04, NOP),
            (0x08, NOP),
            (0x0C, encode_lw(2, 1, 0)),
            (0x10, encode_addi(3, 2, 1)),
            (0x14, encode_sw(0, 3, RESULT_ADDR)),
            (0x18, NOP),
        ],
    )

    cycles, metrics = await run_until_result_store(dut, imem, dmem)
    log_metrics("load_use_lw_to_alu", cycles, metrics)

    assert dmem.read(RESULT_ADDR) == 42
    assert metrics["load_use"] == 1


@cocotb.test()
async def test_micro_load_use_lw_to_branch_stalls(dut):
    await reset_pipeline_core(dut)
    imem = IMEMModel()
    dmem = DMEMModel()
    dmem.write(DATA_ADDR, 3)
    load_program(
        imem,
        [
            (0x00, encode_lui(1, 0x00001)),
            (0x04, NOP),
            (0x08, NOP),
            (0x0C, encode_lw(2, 1, 0)),
            (0x10, encode_beq(2, 0, 8)),
            (0x14, encode_addi(3, 0, 55)),
            (0x18, encode_sw(0, 3, RESULT_ADDR)),
            (0x1C, NOP),
        ],
    )

    cycles, metrics = await run_until_result_store(dut, imem, dmem)
    log_metrics("load_use_lw_to_branch", cycles, metrics)

    assert dmem.read(RESULT_ADDR) == 55
    assert metrics["load_use"] >= 1


@cocotb.test()
async def test_micro_load_use_lw_to_store_address_stalls(dut):
    await reset_pipeline_core(dut)
    imem = IMEMModel()
    dmem = DMEMModel()
    dmem.write(DATA_ADDR, RESULT_ADDR)
    load_program(
        imem,
        [
            (0x00, encode_lui(1, 0x00001)),
            (0x04, encode_addi(3, 0, 77)),
            (0x08, NOP),
            (0x0C, encode_lw(2, 1, 0)),
            (0x10, encode_sw(2, 3, 0)),
            (0x14, NOP),
            (0x18, NOP),
        ],
    )

    cycles, metrics = await run_until_result_store(dut, imem, dmem)
    log_metrics("load_use_lw_to_store_address", cycles, metrics)

    assert dmem.read(RESULT_ADDR) == 77
    assert metrics["load_use"] >= 1


@cocotb.test()
async def test_micro_load_to_store_data_uses_forwarding_no_stall(dut):
    await reset_pipeline_core(dut)
    imem = IMEMModel()
    dmem = DMEMModel()
    dmem.write(DATA_ADDR, 0x12345678)
    load_program(
        imem,
        [
            (0x00, encode_lui(1, 0x00001)),
            (0x04, NOP),
            (0x08, NOP),
            (0x0C, encode_lw(2, 1, 0)),
            (0x10, encode_sw(0, 2, RESULT_ADDR)),
            (0x14, NOP),
            (0x18, NOP),
        ],
    )

    cycles, metrics = await run_until_result_store(dut, imem, dmem)
    log_metrics("load_to_store_data_forward", cycles, metrics)

    assert dmem.read(RESULT_ADDR) == 0x12345678
    assert metrics["load_use"] == 0
    assert metrics["fwd_memwb"] >= 1


@cocotb.test()
async def test_micro_backward_taken_branch_only_exit_mispredicts(dut):
    await reset_pipeline_core(dut)
    imem = IMEMModel()
    dmem = DMEMModel()
    load_program(
        imem,
        [
            (0x00, encode_addi(1, 0, 3)),
            (0x04, encode_addi(1, 1, -1)),
            (0x08, encode_bne(1, 0, -4)),
            (0x0C, encode_sw(0, 1, RESULT_ADDR)),
            (0x10, NOP),
            (0x14, NOP),
        ],
    )

    cycles, metrics = await run_until_result_store(dut, imem, dmem)
    log_metrics("backward_taken_branch", cycles, metrics)

    assert dmem.read(RESULT_ADDR) == 0
    assert metrics["branch_flush"] == 1
    assert metrics["mispredict"] == 1


@cocotb.test()
async def test_micro_forward_taken_branch_flushes_wrong_path(dut):
    await reset_pipeline_core(dut)
    imem = IMEMModel()
    dmem = DMEMModel()
    load_program(
        imem,
        [
            (0x00, encode_beq(0, 0, 8)),
            (0x04, encode_addi(3, 0, 99)),
            (0x08, encode_addi(3, 0, 42)),
            (0x0C, encode_sw(0, 3, RESULT_ADDR)),
            (0x10, NOP),
        ],
    )

    cycles, metrics = await run_until_result_store(dut, imem, dmem)
    log_metrics("forward_taken_branch", cycles, metrics)

    assert dmem.read(RESULT_ADDR) == 42
    assert metrics["branch_flush"] >= 1
    assert metrics["mispredict"] >= 1


@cocotb.test()
async def test_micro_jal_target_executes_once_and_wrong_path_killed(dut):
    await reset_pipeline_core(dut)
    imem = IMEMModel()
    dmem = DMEMModel()
    load_program(
        imem,
        [
            (0x00, encode_jal(1, 8)),
            (0x04, encode_sw(0, 1, SCRATCH_ADDR)),
            (0x08, encode_addi(5, 5, 1)),
            (0x0C, encode_sw(0, 5, RESULT_ADDR)),
            (0x10, NOP),
        ],
    )

    cycles, metrics = await run_until_result_store(dut, imem, dmem)
    log_metrics("jal_target_once", cycles, metrics)

    assert dmem.read(SCRATCH_ADDR) == 0
    assert dmem.read(RESULT_ADDR) == 1
    assert await read_reg(dut, 1) == 4


@cocotb.test()
async def test_micro_jalr_wrong_path_store_killed(dut):
    await reset_pipeline_core(dut)
    imem = IMEMModel()
    dmem = DMEMModel()
    load_program(
        imem,
        [
            (0x00, encode_addi(1, 0, 16)),
            (0x04, encode_jalr(2, 1, 0)),
            (0x08, encode_sw(0, 1, SCRATCH_ADDR)),
            (0x0C, encode_addi(3, 0, 99)),
            (0x10, encode_addi(3, 0, 7)),
            (0x14, encode_sw(0, 3, RESULT_ADDR)),
            (0x18, NOP),
        ],
    )

    cycles, metrics = await run_until_result_store(dut, imem, dmem)
    log_metrics("jalr_wrong_path_kill", cycles, metrics)

    assert dmem.read(SCRATCH_ADDR) == 0
    assert dmem.read(RESULT_ADDR) == 7
    assert await read_reg(dut, 2) == 8


@cocotb.test()
async def test_micro_flush_kills_wrong_path_store(dut):
    await reset_pipeline_core(dut)
    imem = IMEMModel()
    dmem = DMEMModel()
    load_program(
        imem,
        [
            (0x00, encode_beq(0, 0, 12)),
            (0x04, encode_addi(4, 0, 123)),
            (0x08, encode_sw(0, 4, SCRATCH_ADDR)),
            (0x0C, encode_addi(5, 0, 88)),
            (0x10, encode_sw(0, 5, RESULT_ADDR)),
            (0x14, NOP),
        ],
    )

    cycles, metrics = await run_until_result_store(dut, imem, dmem)
    log_metrics("flush_kill_store", cycles, metrics)

    assert dmem.read(SCRATCH_ADDR) == 0
    assert dmem.read(RESULT_ADDR) == 88
    assert metrics["branch_flush"] >= 1

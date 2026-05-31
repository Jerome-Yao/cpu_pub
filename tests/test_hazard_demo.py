# Hazard demonstration program — verify both single-cycle and pipeline modes
# produce identical correct dmem state after running assembly/hazard_demo.hex.
#
# Expected dmem state after the program finishes:
#   dmem[0x200] = 25      Section A (RAW data hazard chain) result
#   dmem[0x204] = 32      Section B (load-use stall) result
#   dmem[0x208] = 100     Section C (branch taken to skip) result
#   dmem[0x20C] = 0       Section C shadow instr must NOT execute

from pathlib import Path

import cocotb
from cocotb.triggers import Timer

from cpu_riscv_top_utils import (
    DMEMModel,
    IMEMModel,
    run_program,
)


HEX_PATH = Path(__file__).resolve().parents[1] / "assembly" / "hazard_demo.hex"


def load_hex(path):
    imem = IMEMModel()
    with open(path, "r") as f:
        for word_idx, line in enumerate(f):
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            instr = int(line, 16)
            imem.load_instruction(word_idx * 4, instr)
    return imem


async def reset_with_mode(dut, mode_value, cycles=5):
    dut.mode.value = mode_value
    dut.dbg_pause_req.value = 0
    dut.dbg_step_req.value = 0
    dut.dbg_continue_req.value = 0
    dut.dbg_snapshot_req.value = 0
    dut.rst_n.value = 0
    for _ in range(cycles):
        dut.clk.value = 0
        await Timer(1, unit="ns")
        dut.clk.value = 1
        await Timer(1, unit="ns")
    dut.mode.value = mode_value
    dut.rst_n.value = 1
    dut.clk.value = 0
    await Timer(1, unit="ns")


async def run_and_check(dut, mode_name, mode_value):
    await reset_with_mode(dut, mode_value)

    imem = load_hex(HEX_PATH)
    dmem = DMEMModel()
    # ~400 cycles is plenty for 19 instructions on either mode
    await run_program(dut, imem, dmem, 400)

    s_a   = dmem.read(0x200)
    s_b   = dmem.read(0x204)
    s_c   = dmem.read(0x208)
    s_shd = dmem.read(0x20C)

    dut._log.info(
        f"[{mode_name}] A=0x{s_a:08X} B=0x{s_b:08X} C=0x{s_c:08X} shadow=0x{s_shd:08X}"
    )

    assert s_a == 25, (
        f"[{mode_name}] Section A (RAW hazard chain) failed: "
        f"expected dmem[0x200]=25, got {s_a}"
    )
    assert s_b == 32, (
        f"[{mode_name}] Section B (load-use stall) failed: "
        f"expected dmem[0x204]=32, got {s_b}"
    )
    assert s_c == 100, (
        f"[{mode_name}] Section C (branch taken) failed: "
        f"expected dmem[0x208]=100, got {s_c}"
    )
    assert s_shd == 0, (
        f"[{mode_name}] Section C shadow instructions executed (mispredict not flushed!): "
        f"expected dmem[0x20C]=0, got {s_shd}"
    )


@cocotb.test()
async def test_hazard_demo_single_cycle(dut):
    """hazard_demo.hex on single-cycle mode — baseline correctness."""
    await run_and_check(dut, "single", 0)


@cocotb.test()
async def test_hazard_demo_pipeline(dut):
    """hazard_demo.hex on pipeline mode — must produce same dmem as single."""
    await run_and_check(dut, "pipeline", 1)

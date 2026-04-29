import cocotb
from cocotb.triggers import Timer


async def clock_tick(dut):
    dut.clk.value = 0
    await Timer(1, unit="ns")
    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")


async def reset_dut(dut):
    dut.rst_n.value = 0
    dut.dbg_pause_req.value = 0
    dut.dbg_step_req.value = 0
    dut.dbg_continue_req.value = 0
    dut.core_busy.value = 0
    await clock_tick(dut)
    await clock_tick(dut)
    dut.rst_n.value = 1
    await Timer(1, unit="ns")


@cocotb.test()
async def test_pause_halts_and_enters_debug_mode(dut):
    await reset_dut(dut)

    dut.dbg_pause_req.value = 1
    await clock_tick(dut)
    dut.dbg_pause_req.value = 0
    await Timer(1, unit="ns")

    assert int(dut.debug_halt.value) == 1, "pause must assert debug_halt"
    assert int(dut.debug_mode.value) == 1, "pause must enter debug_mode"
    assert int(dut.debug_step.value) == 0, "pause must not assert debug_step"


@cocotb.test()
async def test_step_pulses_for_one_cycle_while_halted(dut):
    await reset_dut(dut)

    dut.dbg_pause_req.value = 1
    await clock_tick(dut)
    dut.dbg_pause_req.value = 0

    dut.dbg_step_req.value = 1
    await clock_tick(dut)
    assert int(dut.debug_step.value) == 1, "accepted step must pulse debug_step"
    assert int(dut.debug_halt.value) == 1, "step must remain halted"
    assert int(dut.debug_mode.value) == 1, "step must remain in debug mode"

    await clock_tick(dut)
    assert int(dut.debug_step.value) == 0, "debug_step pulse must clear next cycle"


@cocotb.test()
async def test_step_ignored_when_not_halted(dut):
    await reset_dut(dut)

    dut.dbg_step_req.value = 1
    await clock_tick(dut)
    dut.dbg_step_req.value = 0
    await Timer(1, unit="ns")

    assert int(dut.debug_step.value) == 0, "step while running must be ignored"
    assert int(dut.debug_halt.value) == 0, "step while running must not halt core"
    assert int(dut.debug_mode.value) == 0, "step while running must not enter debug mode"


@cocotb.test()
async def test_continue_clears_halt_and_mode(dut):
    await reset_dut(dut)

    dut.dbg_pause_req.value = 1
    await clock_tick(dut)
    dut.dbg_pause_req.value = 0

    dut.dbg_continue_req.value = 1
    await clock_tick(dut)
    dut.dbg_continue_req.value = 0
    await Timer(1, unit="ns")

    assert int(dut.debug_halt.value) == 0, "continue must clear debug_halt"
    assert int(dut.debug_mode.value) == 0, "continue must clear debug_mode"
    assert int(dut.debug_step.value) == 0, "continue must not leave stale debug_step"


@cocotb.test()
async def test_repeated_high_step_request_only_pulses_once_per_rising_edge(dut):
    await reset_dut(dut)

    dut.dbg_pause_req.value = 1
    await clock_tick(dut)
    dut.dbg_pause_req.value = 0

    dut.dbg_step_req.value = 1
    await clock_tick(dut)
    assert int(dut.debug_step.value) == 1, "first rising edge must pulse"

    await clock_tick(dut)
    assert int(dut.debug_step.value) == 0, "held-high step request must not retrigger"

    dut.dbg_step_req.value = 0
    await clock_tick(dut)
    dut.dbg_step_req.value = 1
    await clock_tick(dut)
    assert int(dut.debug_step.value) == 1, "second rising edge must pulse again"

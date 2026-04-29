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
    dut.snapshot_en.value = 0
    dut.rf_snapshot_bus.value = 0
    dut.stage_pc_bus.value = 0
    dut.stage_instr_bus.value = 0
    dut.hazard_flags.value = 0
    await clock_tick(dut)
    await clock_tick(dut)
    dut.rst_n.value = 1
    await Timer(1, unit="ns")


@cocotb.test()
async def test_snapshot_captures_on_rising_edge(dut):
    await reset_dut(dut)

    rf = int("1234" * 64, 16)
    pcs = int("89ABCDEF" * 5, 16)
    instrs = int("13579BDF" * 5, 16)
    hazard = 0xA5

    dut.rf_snapshot_bus.value = rf
    dut.stage_pc_bus.value = pcs
    dut.stage_instr_bus.value = instrs
    dut.hazard_flags.value = hazard
    dut.snapshot_en.value = 1
    await clock_tick(dut)
    dut.snapshot_en.value = 0
    await Timer(1, unit="ns")

    assert int(dut.snap_valid.value) == 1, "first capture must assert snap_valid"
    assert int(dut.snap_rf.value) == rf, "snap_rf mismatch after capture"
    assert int(dut.snap_stage_pc.value) == pcs, "snap_stage_pc mismatch after capture"
    assert int(dut.snap_stage_instr.value) == instrs, "snap_stage_instr mismatch after capture"
    assert int(dut.snap_hazard.value) == hazard, "snap_hazard mismatch after capture"


@cocotb.test()
async def test_snapshot_holds_until_next_capture(dut):
    await reset_dut(dut)

    dut.rf_snapshot_bus.value = 0x11
    dut.stage_pc_bus.value = 0x22
    dut.stage_instr_bus.value = 0x33
    dut.hazard_flags.value = 0x44
    dut.snapshot_en.value = 1
    await clock_tick(dut)
    dut.snapshot_en.value = 0

    dut.rf_snapshot_bus.value = 0xAA
    dut.stage_pc_bus.value = 0xBB
    dut.stage_instr_bus.value = 0xCC
    dut.hazard_flags.value = 0xDD
    await clock_tick(dut)
    await Timer(1, unit="ns")

    assert int(dut.snap_rf.value) == 0x11, "snapshot must hold previous rf frame"
    assert int(dut.snap_stage_pc.value) == 0x22, "snapshot must hold previous pc frame"
    assert int(dut.snap_stage_instr.value) == 0x33, "snapshot must hold previous instr frame"
    assert int(dut.snap_hazard.value) == 0x44, "snapshot must hold previous hazard frame"


@cocotb.test()
async def test_snapshot_requires_new_rising_edge_for_recapture(dut):
    await reset_dut(dut)

    dut.rf_snapshot_bus.value = 0x1
    dut.snapshot_en.value = 1
    await clock_tick(dut)
    assert int(dut.snap_rf.value) == 0x1, "first rising edge must capture"

    dut.rf_snapshot_bus.value = 0x2
    await clock_tick(dut)
    assert int(dut.snap_rf.value) == 0x1, "held-high snapshot_en must not recapture"

    dut.snapshot_en.value = 0
    await clock_tick(dut)
    dut.rf_snapshot_bus.value = 0x3
    dut.snapshot_en.value = 1
    await clock_tick(dut)
    assert int(dut.snap_rf.value) == 0x3, "second rising edge must capture new frame"

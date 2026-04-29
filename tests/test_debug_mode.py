import cocotb
from cocotb.triggers import Timer

from cpu_riscv_top_utils import (
    DMEMModel,
    IMEMModel,
    encode_addi,
    read_pc,
    read_reg,
    reset_dut,
)


def load_program(imem: IMEMModel, program: list[tuple[int, int]]):
    for address, instruction in program:
        imem.load_instruction(address, instruction)


async def drive_cycle(dut, imem: IMEMModel, dmem: DMEMModel):
    try:
        dut.imem_rdata.value = imem.read(int(dut.imem_addr.value))
    except ValueError:
        dut.imem_rdata.value = 0x00000013

    dut.dmem_ready.value = 1
    await Timer(1, unit="ns")
    try:
        if int(dut.dmem_valid.value):
            addr_val = int(dut.dmem_addr.value)
            if int(dut.dmem_we.value):
                dmem.write(addr_val, int(dut.dmem_wdata.value))
            else:
                dut.dmem_rdata.value = dmem.read(addr_val)
        else:
            dut.dmem_rdata.value = 0
    except ValueError:
        dut.dmem_rdata.value = 0

    dut.clk.value = 0
    await Timer(1, unit="ns")
    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")


@cocotb.test()
async def test_pipeline_debug_pause_step_continue_and_snapshot(dut):
    """Mode 1 should support halt, single-step, continue, and snapshot capture."""
    dut.mode.value = 1
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_addi(1, 0, 5)),
        (0x04, encode_addi(2, 1, 3)),
        (0x08, encode_addi(3, 2, 4)),
        (0x0C, encode_addi(4, 3, 5)),
        (0x10, 0x00000013),
        (0x14, 0x00000013),
    ]
    load_program(imem, program)

    for _ in range(4):
        await drive_cycle(dut, imem, dmem)

    dut.dbg_pause_req.value = 1
    await drive_cycle(dut, imem, dmem)
    dut.dbg_pause_req.value = 0
    await Timer(1, unit="ns")

    pc_before = read_pc(dut)
    for _ in range(3):
        await drive_cycle(dut, imem, dmem)
    pc_after_hold = read_pc(dut)

    assert int(dut.dbg_mode.value) == 1
    assert int(dut.dbg_halted.value) == 1
    assert pc_after_hold == pc_before, f"PC changed while halted: before=0x{pc_before:08X}, after=0x{pc_after_hold:08X}"

    dut.dbg_snapshot_req.value = 1
    await drive_cycle(dut, imem, dmem)
    dut.dbg_snapshot_req.value = 0
    await Timer(1, unit="ns")

    assert int(dut.dbg_snap_valid.value) == 1
    assert int(dut.dbg_snap_stage_pc.value) != 0

    dut.dbg_step_req.value = 1
    await drive_cycle(dut, imem, dmem)
    dut.dbg_step_req.value = 0
    await Timer(1, unit="ns")

    pc_after_step = read_pc(dut)
    assert pc_after_step != pc_before, \
        f"Single-step should advance architectural state, but PC stayed at 0x{pc_before:08X}"

    await drive_cycle(dut, imem, dmem)
    pc_after_rehalt = read_pc(dut)
    assert pc_after_rehalt == pc_after_step, \
        f"Pipeline should halt again after one step, but PC changed from 0x{pc_after_step:08X} to 0x{pc_after_rehalt:08X}"

    dut.dbg_continue_req.value = 1
    await drive_cycle(dut, imem, dmem)
    dut.dbg_continue_req.value = 0
    await Timer(1, unit="ns")

    assert int(dut.dbg_mode.value) == 0
    assert int(dut.dbg_halted.value) == 0

    for _ in range(10):
        await drive_cycle(dut, imem, dmem)

    assert await read_reg(dut, 1) == 5
    assert await read_reg(dut, 2) == 8
    assert await read_reg(dut, 3) == 12

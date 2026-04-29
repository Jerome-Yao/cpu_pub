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

CUSTOM0_OPCODE = 0x0B
FIB_OP = 0b0001


def load_program(imem: IMEMModel, program: list[tuple[int, int]]):
    for address, instruction in program:
        imem.load_instruction(address, instruction)


def encode_acc(instr_rd: int, instr_rs1: int, instr_rs2: int, acc_op: int) -> int:
    return (
        ((acc_op & 0xF) << 28)
        | ((instr_rs2 & 0x1F) << 20)
        | ((instr_rs1 & 0x1F) << 15)
        | ((instr_rd & 0x1F) << 7)
        | CUSTOM0_OPCODE
    )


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

    await drive_cycle(dut, imem, dmem)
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


@cocotb.test()
async def test_debug_halt_freezes_pipeline_fib_mid_execution(dut):
    """Mode 1 pause during multicycle fib should freeze PC and architectural results."""
    dut.mode.value = 1
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_addi(1, 0, 10)),
        (0x04, encode_acc(2, 1, 0, FIB_OP)),
        (0x08, encode_addi(3, 2, 1)),
        (0x0C, 0x00000013),
        (0x10, 0x00000013),
    ]
    load_program(imem, program)

    for _ in range(5):
        await drive_cycle(dut, imem, dmem)

    dut.dbg_pause_req.value = 1
    await drive_cycle(dut, imem, dmem)
    dut.dbg_pause_req.value = 0
    await Timer(1, unit="ns")

    pc_before = read_pc(dut)
    x2_before = await read_reg(dut, 2)
    x3_before = await read_reg(dut, 3)

    dut.dbg_snapshot_req.value = 1
    await drive_cycle(dut, imem, dmem)
    dut.dbg_snapshot_req.value = 0
    await Timer(1, unit="ns")
    snap_pc_a = int(dut.dbg_snap_stage_pc.value)
    snap_instr_a = int(dut.dbg_snap_stage_instr.value)
    snap_hazard_a = int(dut.dbg_snap_hazard.value)

    for _ in range(3):
        await drive_cycle(dut, imem, dmem)

    pc_after = read_pc(dut)
    x2_after = await read_reg(dut, 2)
    x3_after = await read_reg(dut, 3)

    dut.dbg_snapshot_req.value = 1
    await drive_cycle(dut, imem, dmem)
    dut.dbg_snapshot_req.value = 0
    await Timer(1, unit="ns")
    snap_pc_b = int(dut.dbg_snap_stage_pc.value)
    snap_instr_b = int(dut.dbg_snap_stage_instr.value)
    snap_hazard_b = int(dut.dbg_snap_hazard.value)

    assert int(dut.dbg_halted.value) == 1
    assert pc_after == pc_before, f"PC changed while fib was halted: before=0x{pc_before:08X}, after=0x{pc_after:08X}"
    assert x2_after == x2_before, f"x2 changed while fib was halted: before={x2_before}, after={x2_after}"
    assert x3_after == x3_before, f"x3 changed while fib was halted: before={x3_before}, after={x3_after}"
    assert snap_pc_b == snap_pc_a, "stage PC snapshot changed while halted"
    assert snap_instr_b == snap_instr_a, "stage instruction snapshot changed while halted"
    assert snap_hazard_b == snap_hazard_a, "hazard snapshot changed while halted"


@cocotb.test()
async def test_debug_step_advances_pipeline_fib_one_cycle(dut):
    """Mode 1 single-step during fib should not break halt semantics, and continue should still complete fib."""
    dut.mode.value = 1
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_addi(1, 0, 10)),
        (0x04, encode_acc(2, 1, 0, FIB_OP)),
        (0x08, encode_addi(3, 2, 1)),
        (0x0C, 0x00000013),
        (0x10, 0x00000013),
    ]
    load_program(imem, program)

    for _ in range(5):
        await drive_cycle(dut, imem, dmem)

    dut.dbg_pause_req.value = 1
    await drive_cycle(dut, imem, dmem)
    dut.dbg_pause_req.value = 0
    await Timer(1, unit="ns")

    pc_before = read_pc(dut)
    x2_before = await read_reg(dut, 2)
    x3_before = await read_reg(dut, 3)

    dut.dbg_step_req.value = 1
    await drive_cycle(dut, imem, dmem)
    dut.dbg_step_req.value = 0
    await Timer(1, unit="ns")

    pc_after_step = read_pc(dut)
    x2_after_step = await read_reg(dut, 2)
    x3_after_step = await read_reg(dut, 3)

    for _ in range(2):
        await drive_cycle(dut, imem, dmem)

    pc_after_rehalt = read_pc(dut)
    x2_after_rehalt = await read_reg(dut, 2)
    x3_after_rehalt = await read_reg(dut, 3)

    assert int(dut.dbg_halted.value) == 1
    assert pc_after_step == pc_before, \
        f"PC changed unexpectedly during fib debug step: before=0x{pc_before:08X}, after=0x{pc_after_step:08X}"
    assert x2_after_step == x2_before, f"x2 changed unexpectedly during fib debug step: before={x2_before}, after={x2_after_step}"
    assert x3_after_step == x3_before, f"x3 changed unexpectedly during fib debug step: before={x3_before}, after={x3_after_step}"
    assert pc_after_rehalt == pc_after_step, \
        f"PC changed after re-halt: step=0x{pc_after_step:08X}, rehalt=0x{pc_after_rehalt:08X}"
    assert x2_after_rehalt == x2_after_step, f"x2 changed after re-halt: step={x2_after_step}, rehalt={x2_after_rehalt}"
    assert x3_after_rehalt == x3_after_step, f"x3 changed after re-halt: step={x3_after_step}, rehalt={x3_after_rehalt}"

    dut.dbg_continue_req.value = 1
    await drive_cycle(dut, imem, dmem)
    dut.dbg_continue_req.value = 0
    await Timer(1, unit="ns")

    assert int(dut.dbg_halted.value) == 0

    for _ in range(20):
        await drive_cycle(dut, imem, dmem)

    assert await read_reg(dut, 2) == 55
    assert await read_reg(dut, 3) == 56


@cocotb.test()
async def test_debug_continue_completes_pipeline_fib(dut):
    """Mode 1 continue after fib halt should resume and retire the fib result."""
    dut.mode.value = 1
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    program = [
        (0x00, encode_addi(1, 0, 10)),
        (0x04, encode_acc(2, 1, 0, FIB_OP)),
        (0x08, encode_addi(3, 2, 1)),
        (0x0C, 0x00000013),
        (0x10, 0x00000013),
    ]
    load_program(imem, program)

    for _ in range(5):
        await drive_cycle(dut, imem, dmem)

    dut.dbg_pause_req.value = 1
    await drive_cycle(dut, imem, dmem)
    dut.dbg_pause_req.value = 0
    await Timer(1, unit="ns")

    assert int(dut.dbg_halted.value) == 1

    dut.dbg_continue_req.value = 1
    await drive_cycle(dut, imem, dmem)
    dut.dbg_continue_req.value = 0
    await Timer(1, unit="ns")

    assert int(dut.dbg_halted.value) == 0

    for _ in range(20):
        await drive_cycle(dut, imem, dmem)

    assert await read_reg(dut, 2) == 55
    assert await read_reg(dut, 3) == 56

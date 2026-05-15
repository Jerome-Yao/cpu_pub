import cocotb
from cocotb.triggers import Timer


async def drive(
    dut,
    *,
    hazard_stall_if,
    hazard_stall_id,
    hazard_bubble_ex,
    acc_stall_ex,
    mem_stall_mem,
    redirect_valid,
    debug_halt,
    debug_step,
):
    dut.hazard_stall_if.value = hazard_stall_if
    dut.hazard_stall_id.value = hazard_stall_id
    dut.hazard_bubble_ex.value = hazard_bubble_ex
    dut.acc_stall_ex.value = acc_stall_ex
    dut.mem_stall_mem.value = mem_stall_mem
    dut.redirect_valid.value = redirect_valid
    dut.debug_halt.value = debug_halt
    dut.debug_step.value = debug_step
    await Timer(1, unit="ns")
    return {
        "stall_if": int(dut.stall_if.value),
        "stall_id": int(dut.stall_id.value),
        "bubble_ex": int(dut.bubble_ex.value),
        "hold_ex": int(dut.hold_ex.value),
        "hold_ifid": int(dut.hold_ifid.value),
        "hold_idex": int(dut.hold_idex.value),
        "hold_exmem": int(dut.hold_exmem.value),
        "hold_memwb": int(dut.hold_memwb.value),
        "flush_ifid": int(dut.flush_ifid.value),
        "flush_idex": int(dut.flush_idex.value),
        "pipe_run_en": int(dut.pipe_run_en.value),
    }


@cocotb.test()
async def test_hazard_pass_through(dut):
    outputs = await drive(
        dut,
        hazard_stall_if=1,
        hazard_stall_id=1,
        hazard_bubble_ex=1,
        acc_stall_ex=0,
        mem_stall_mem=0,
        redirect_valid=0,
        debug_halt=0,
        debug_step=0,
    )
    assert outputs == {
        "stall_if": 1,
        "stall_id": 1,
        "bubble_ex": 1,
        "hold_ex": 0,
        "hold_ifid": 0,
        "hold_idex": 0,
        "hold_exmem": 0,
        "hold_memwb": 0,
        "flush_ifid": 0,
        "flush_idex": 0,
        "pipe_run_en": 1,
    }, f"unexpected hazard arbitration outputs: {outputs}"


@cocotb.test()
async def test_redirect_has_highest_priority(dut):
    outputs = await drive(
        dut,
        hazard_stall_if=1,
        hazard_stall_id=1,
        hazard_bubble_ex=1,
        acc_stall_ex=1,
        mem_stall_mem=1,
        redirect_valid=1,
        debug_halt=1,
        debug_step=0,
    )
    assert outputs == {
        "stall_if": 0,
        "stall_id": 0,
        "bubble_ex": 0,
        "hold_ex": 0,
        "hold_ifid": 0,
        "hold_idex": 0,
        "hold_exmem": 0,
        "hold_memwb": 0,
        "flush_ifid": 1,
        "flush_idex": 1,
        "pipe_run_en": 1,
    }, f"unexpected redirect priority outputs: {outputs}"


@cocotb.test()
async def test_debug_halt_blocks_pipeline(dut):
    outputs = await drive(
        dut,
        hazard_stall_if=1,
        hazard_stall_id=1,
        hazard_bubble_ex=1,
        acc_stall_ex=1,
        mem_stall_mem=1,
        redirect_valid=0,
        debug_halt=1,
        debug_step=0,
    )
    assert outputs == {
        "stall_if": 1,
        "stall_id": 1,
        "bubble_ex": 0,
        "hold_ex": 0,
        "hold_ifid": 0,
        "hold_idex": 0,
        "hold_exmem": 0,
        "hold_memwb": 0,
        "flush_ifid": 0,
        "flush_idex": 0,
        "pipe_run_en": 0,
    }, f"unexpected debug halt outputs: {outputs}"


@cocotb.test()
async def test_debug_step_runs_one_cycle_while_halted(dut):
    outputs = await drive(
        dut,
        hazard_stall_if=1,
        hazard_stall_id=1,
        hazard_bubble_ex=1,
        acc_stall_ex=1,
        mem_stall_mem=1,
        redirect_valid=0,
        debug_halt=1,
        debug_step=1,
    )
    assert outputs == {
        "stall_if": 0,
        "stall_id": 0,
        "bubble_ex": 0,
        "hold_ex": 0,
        "hold_ifid": 0,
        "hold_idex": 0,
        "hold_exmem": 0,
        "hold_memwb": 0,
        "flush_ifid": 0,
        "flush_idex": 0,
        "pipe_run_en": 1,
    }, f"unexpected debug step outputs: {outputs}"


@cocotb.test()
async def test_acc_stall_holds_ex_without_bubbling(dut):
    outputs = await drive(
        dut,
        hazard_stall_if=0,
        hazard_stall_id=0,
        hazard_bubble_ex=0,
        acc_stall_ex=1,
        mem_stall_mem=0,
        redirect_valid=0,
        debug_halt=0,
        debug_step=0,
    )
    assert outputs == {
        "stall_if": 1,
        "stall_id": 1,
        "bubble_ex": 0,
        "hold_ex": 1,
        "hold_ifid": 1,
        "hold_idex": 1,
        "hold_exmem": 1,
        "hold_memwb": 1,
        "flush_ifid": 0,
        "flush_idex": 0,
        "pipe_run_en": 1,
    }, f"unexpected accelerator stall outputs: {outputs}"


@cocotb.test()
async def test_mem_stall_holds_pipeline_without_bubbling(dut):
    outputs = await drive(
        dut,
        hazard_stall_if=0,
        hazard_stall_id=0,
        hazard_bubble_ex=0,
        acc_stall_ex=0,
        mem_stall_mem=1,
        redirect_valid=0,
        debug_halt=0,
        debug_step=0,
    )
    assert outputs == {
        "stall_if": 1,
        "stall_id": 1,
        "bubble_ex": 0,
        "hold_ex": 1,
        "hold_ifid": 1,
        "hold_idex": 1,
        "hold_exmem": 1,
        "hold_memwb": 1,
        "flush_ifid": 0,
        "flush_idex": 0,
        "pipe_run_en": 1,
    }, f"unexpected memory stall outputs: {outputs}"

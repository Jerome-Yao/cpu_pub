import cocotb
from cocotb.triggers import Timer


TEST_BASE = 0x00000100
CASE_ID = TEST_BASE + 0x0
OPERAND1 = TEST_BASE + 0x4
OPERAND2 = TEST_BASE + 0x8
RESULT = TEST_BASE + 0xC


async def tick(dut):
    dut.clk.value = 0
    await Timer(1, unit="ns")
    dut.clk.value = 1
    await Timer(1, unit="ns")




async def host_write(dut, addr, data):
    dut.host_dmem_addr.value = addr
    dut.host_dmem_wdata.value = data
    dut.host_dmem_we.value = 1
    await tick(dut)
    dut.host_dmem_we.value = 0


async def reset_and_seed(dut, mode):
    dut.mode.value = mode
    dut.uart_rx.value = 1
    dut.host_imem_we.value = 0
    dut.host_imem_addr.value = 0
    dut.host_imem_wdata.value = 0
    dut.host_dmem_we.value = 0
    dut.host_dmem_addr.value = 0
    dut.host_dmem_wdata.value = 0
    dut.dbg_pause_req.value = 0
    dut.dbg_step_req.value = 0
    dut.dbg_continue_req.value = 0
    dut.dbg_snapshot_req.value = 0
    dut.dbg_reg_addr.value = 0
    dut.rst_n.value = 0
    for _ in range(3):
        await tick(dut)
    await host_write(dut, CASE_ID, 0)
    await host_write(dut, OPERAND1, 0)
    await host_write(dut, OPERAND2, 0)
    await host_write(dut, RESULT, 0)
    dut.rst_n.value = 1


async def run_case(dut, case_id, operand1, operand2, cycles):
    await host_write(dut, CASE_ID, case_id)
    await host_write(dut, OPERAND1, operand1)
    await host_write(dut, OPERAND2, operand2)
    await host_write(dut, RESULT, 0)
    dut.host_dmem_addr.value = RESULT
    for _ in range(cycles):
        await tick(dut)
    await Timer(1, unit="ns")
    return int(dut.host_dmem_rdata.value)




@cocotb.test()
async def test_batch_service_single_cycle(dut):
    await reset_and_seed(dut, mode=0)
    assert await run_case(dut, 0, 0xA5A55A5A, 0x0F0FF0F0, 80) == 0x05055050
    assert await run_case(dut, 1, 0x00000003, 0x00000004, 80) == 0x00000030
    assert await run_case(dut, 2, 0x80000000, 0x0000001F, 80) == 0xFFFFFFFF
    assert await run_case(dut, 3, 0x10000000, 0, 80) == 0x22345000
    assert await run_case(dut, 4, 0x00000010, 0, 80) == 0x12345010
    assert await run_case(dut, 5, 0x00000005, 0x00000006, 80) == 0x0000000B
    assert await run_case(dut, 6, 10, 0, 120) == 55
    assert await run_case(dut, 7, 0xA7, 0, 80) == 5
    assert await run_case(dut, 8, 0x7C00, 0, 80) == 1
    assert await run_case(dut, 9, 0x4200, 0, 80) == 0x30


@cocotb.test()
async def test_batch_service_pipeline(dut):
    await reset_and_seed(dut, mode=1)
    assert await run_case(dut, 0, 0xA5A55A5A, 0x0F0FF0F0, 120) == 0x05055050
    assert await run_case(dut, 1, 0x00000003, 0x00000004, 120) == 0x00000030
    assert await run_case(dut, 2, 0x80000000, 0x0000001F, 120) == 0xFFFFFFFF
    assert await run_case(dut, 3, 0x10000000, 0, 120) == 0x22345000
    assert await run_case(dut, 4, 0x00000010, 0, 120) == 0x12345010
    assert await run_case(dut, 5, 0x00000005, 0x00000006, 120) == 0x0000000B
    assert await run_case(dut, 6, 10, 0, 180) == 55
    assert await run_case(dut, 7, 0xA7, 0, 120) == 5
    assert await run_case(dut, 8, 0x7C00, 0, 120) == 1
    assert await run_case(dut, 9, 0x4200, 0, 120) == 0x30

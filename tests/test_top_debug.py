import cocotb
from cocotb.triggers import Timer


TEST_BASE = 0x00004000
CASE_ID = TEST_BASE + 0x0
OPERAND1 = TEST_BASE + 0x4
OPERAND2 = TEST_BASE + 0x8
RESULT = TEST_BASE + 0xC

XLSX_BATCH_CASES = [
    (0, 0x00000F0F, 0x00001234, 0x00000204),
    (0, 0xFFFFFFFF, 0x00001234, 0x00001234),
    (1, 0x12481248, 0x00000004, 0x24812480),
    (1, 0x00000001, 0x0000002D, 0x00002000),
    (2, 0x71240000, 0x00000018, 0x00000071),
    (2, 0x81231234, 0x00000024, 0xF8123123),
    (3, 0x10000000, 0x00000000, 0x22345000),
    (3, 0x00000001, 0x00000000, 0x12345001),
    (4, 0x00000000, 0x00000000, 0x12345000),
    (4, 0x00000010, 0x00000000, 0x12345010),
    (5, 0x00000005, 0x00000006, 0x0000000B),
    (5, 0x00000001, 0x00000002, 0x00000003),
    (6, 0x00000001, 0x00000000, 0x00000001),
    (6, 0x00000002, 0x00000000, 0x00000001),
    (6, 0x00000003, 0x00000000, 0x00000002),
    (6, 0x00000004, 0x00000000, 0x00000003),
    (7, 0x000000C1, 0x00000000, 0x00000003),
    (7, 0x000000F8, 0x00000000, 0x00000005),
    (8, 0x00008000, 0x00000000, 0x00000000),
    (8, 0x00000000, 0x00000000, 0x00000000),
    (8, 0x00007C00, 0x00000000, 0x00000001),
    (8, 0x0000FC00, 0x00000000, 0x00000001),
    (8, 0x0000FC01, 0x00000000, 0x00000002),
    (8, 0x00002026, 0x00000000, 0x00000003),
    (8, 0x0000C202, 0x00000000, 0x00000003),
    (8, 0x00000003, 0x00000000, 0x00000004),
    (8, 0x000080E1, 0x00000000, 0x00000004),
    (9, 0x00003C00, 0x00000000, 0x00000010),
    (9, 0x00003E00, 0x00000000, 0x00000018),
    (9, 0x00004200, 0x00000000, 0x00000030),
    (9, 0x0000C400, 0x00000000, 0x000000C0),
    (9, 0x00004240, 0x00000000, 0x00000032),
    (9, 0x0000BF00, 0x00000000, 0x000000E4),
    (9, 0x00004099, 0x00000000, 0x00000024),
    (10, 0xFFFFFFF9, 0x00000003, 0xFFFFFFEB),
    (11, 0xFFFFFFFE, 0x80000000, 0x00000001),
    (12, 0xFFFFFFFE, 0x80000000, 0xFFFFFFFF),
    (13, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFE),
    (14, 0xFFFFFFF9, 0x00000003, 0xFFFFFFFE),
    (14, 0x12345678, 0x00000000, 0xFFFFFFFF),
    (14, 0x80000000, 0xFFFFFFFF, 0x80000000),
    (15, 0xFFFFFFFE, 0x00000002, 0x7FFFFFFF),
    (15, 0xFFFFFFFF, 0x00000000, 0xFFFFFFFF),
    (16, 0xFFFFFFF9, 0x00000003, 0xFFFFFFFF),
    (16, 0x12345678, 0x00000000, 0x12345678),
    (16, 0x80000000, 0xFFFFFFFF, 0x00000000),
    (17, 0xFFFFFFFE, 0x00000003, 0x00000002),
    (17, 0xABCDEF01, 0x00000000, 0xABCDEF01),
]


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
    if hasattr(dut, 'ps2_clk'):
        dut.ps2_clk.value = 1
    if hasattr(dut, 'ps2_data'):
        dut.ps2_data.value = 1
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
    for case_id, operand1, operand2, expected in XLSX_BATCH_CASES:
        # Multi-cycle ops need a larger budget: case 6 (fib accelerator),
        # cases 10-13 (RV32M shift-add multiplier, ~33 cycles per mul),
        # cases 14-17 (RV32M restoring divider, ~32 cycles per div/rem).
        cycles = 160 if case_id in {6, 10, 11, 12, 13, 14, 15, 16, 17} else 80
        actual = await run_case(dut, case_id, operand1, operand2, cycles)
        assert actual == expected, (
            f"case{case_id} op1=0x{operand1:08X} op2=0x{operand2:08X}: "
            f"expected 0x{expected:08X}, got 0x{actual:08X}"
        )


@cocotb.test()
async def test_batch_service_pipeline(dut):
    await reset_and_seed(dut, mode=1)
    for case_id, operand1, operand2, expected in XLSX_BATCH_CASES:
        cycles = 220 if case_id in {6, 10, 11, 12, 13, 14, 15, 16, 17} else 120
        actual = await run_case(dut, case_id, operand1, operand2, cycles)
        assert actual == expected, (
            f"case{case_id} op1=0x{operand1:08X} op2=0x{operand2:08X}: "
            f"expected 0x{expected:08X}, got 0x{actual:08X}"
        )

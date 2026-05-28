import cocotb
from cocotb.triggers import Timer


BIT_CYCLES = 868


async def tick(dut):
    dut.clk.value = 0
    await Timer(1, unit="ns")
    dut.clk.value = 1
    await Timer(1, unit="ns")


async def wait_cycles(dut, cycles):
    for _ in range(cycles):
        await tick(dut)


async def reset_dut(dut):
    dut.mode.value = 0
    dut.uart_rx.value = 1
    if hasattr(dut, 'ps2_clk'):
        dut.ps2_clk.value = 1
    if hasattr(dut, 'ps2_data'):
        dut.ps2_data.value = 1
    dut.rst_n.value = 0
    await wait_cycles(dut, 8)
    dut.rst_n.value = 1
    await wait_cycles(dut, 8)


async def uart_send_byte(dut, value):
    dut.uart_rx.value = 0
    await wait_cycles(dut, BIT_CYCLES)
    for bit in range(8):
        dut.uart_rx.value = (value >> bit) & 1
        await wait_cycles(dut, BIT_CYCLES)
    dut.uart_rx.value = 1
    await wait_cycles(dut, BIT_CYCLES)


async def uart_recv_byte(dut, max_cycles=BIT_CYCLES * 30):
    for _ in range(max_cycles):
        if int(dut.uart_tx.value) == 0:
            break
        await tick(dut)
    else:
        raise AssertionError("Timed out waiting for UART TX start bit")

    await wait_cycles(dut, BIT_CYCLES + BIT_CYCLES // 2)
    value = 0
    for bit in range(8):
        value |= int(dut.uart_tx.value) << bit
        await wait_cycles(dut, BIT_CYCLES)

    assert int(dut.uart_tx.value) == 1
    await wait_cycles(dut, BIT_CYCLES)
    return value


@cocotb.test()
async def test_board_top_uart_ping(dut):
    await reset_dut(dut)
    await uart_send_byte(dut, 0x00)
    assert await uart_recv_byte(dut) == 0x80

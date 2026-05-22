import cocotb
from cocotb.triggers import Timer


RESP_PONG = 0x80
RESP_ACK = 0x81
RESP_DATA32 = 0x82


async def tick(dut):
    dut.clk.value = 0
    await Timer(1, unit="ns")
    dut.clk.value = 1
    await Timer(1, unit="ns")


async def reset_dut(dut):
    dut.rx_data.value = 0
    dut.rx_valid.value = 0
    dut.tx_busy.value = 0
    dut.dbg_reg_data.value = 0
    dut.inst_rd_data.value = 0
    dut.dmem_rd_data.value = 0
    dut.perf_cycle_data.value = 0
    dut.perf_inst_data.value = 0
    dut.status_data.value = 0
    dut.dbg_pc.value = 0
    dut.rst_n.value = 0
    for _ in range(3):
        await tick(dut)
    dut.rst_n.value = 1
    await tick(dut)


async def send_byte(dut, value):
    dut.rx_data.value = value
    dut.rx_valid.value = 1
    await tick(dut)
    dut.rx_valid.value = 0
    await tick(dut)


async def collect_response(dut, count, max_cycles=80):
    response = []
    for _ in range(max_cycles):
        await tick(dut)
        if int(dut.tx_start.value):
            response.append(int(dut.tx_data.value))
            if len(response) == count:
                return response
    raise AssertionError(f"Timed out waiting for {count} response byte(s), got {response}")


async def send_command(dut, command, payload=None, response_len=1):
    await send_byte(dut, command)
    for byte in payload or []:
        await send_byte(dut, byte)
    response = await collect_response(dut, response_len)
    for _ in range(4):
        await tick(dut)
    return response


def word_to_bytes(value):
    return [
        (value >> 24) & 0xFF,
        (value >> 16) & 0xFF,
        (value >> 8) & 0xFF,
        value & 0xFF,
    ]


def bytes_to_word(response):
    assert response[0] == RESP_DATA32
    return (response[1] << 24) | (response[2] << 16) | (response[3] << 8) | response[4]


@cocotb.test()
async def test_ping_halt_run_step_and_reads(dut):
    await reset_dut(dut)

    assert await send_command(dut, 0x00) == [RESP_PONG]
    assert await send_command(dut, 0x03) == [RESP_ACK]
    assert int(dut.cpu_halt.value) == 1

    assert await send_command(dut, 0x04) == [RESP_ACK]
    assert int(dut.cpu_halt.value) == 1

    dut.dbg_pc.value = 0x00000024
    assert bytes_to_word(await send_command(dut, 0x22, response_len=5)) == 0x00000024

    dut.dbg_reg_data.value = 0x12345678
    assert bytes_to_word(await send_command(dut, 0x21, [5], response_len=5)) == 0x12345678
    assert int(dut.dbg_reg_addr.value) == 5

    dut.perf_cycle_data.value = 0x00000123
    dut.perf_inst_data.value = 0x00000045
    dut.status_data.value = 0x00000001
    assert bytes_to_word(await send_command(dut, 0x25, response_len=5)) == 0x00000123
    assert bytes_to_word(await send_command(dut, 0x26, response_len=5)) == 0x00000045
    assert bytes_to_word(await send_command(dut, 0x27, response_len=5)) == 0x00000001

    assert await send_command(dut, 0x02) == [RESP_ACK]
    assert int(dut.cpu_halt.value) == 0


@cocotb.test()
async def test_instruction_and_data_memory_commands(dut):
    await reset_dut(dut)

    inst_addr = 0x00000010
    inst_data = 0xDEADBEEF
    payload = word_to_bytes(inst_addr) + word_to_bytes(inst_data)
    assert await send_command(dut, 0x40, payload) == [RESP_ACK]
    assert int(dut.inst_dbg_addr.value) == inst_addr
    assert int(dut.inst_wr_data.value) == inst_data

    dut.inst_rd_data.value = inst_data
    assert bytes_to_word(await send_command(dut, 0x23, word_to_bytes(inst_addr), response_len=5)) == inst_data

    dmem_addr = 0x00000100
    dmem_data = 0xA5A55A5A
    payload = word_to_bytes(dmem_addr) + word_to_bytes(dmem_data)
    assert await send_command(dut, 0x41, payload) == [RESP_ACK]
    assert int(dut.dmem_dbg_addr.value) == dmem_addr
    assert int(dut.dmem_wr_data.value) == dmem_data

    dut.dmem_rd_data.value = dmem_data
    assert bytes_to_word(await send_command(dut, 0x24, word_to_bytes(dmem_addr), response_len=5)) == dmem_data

import cocotb
from cocotb.triggers import Timer


async def tick(dut):
    dut.clk.value = 0
    await Timer(1, unit="ns")
    dut.clk.value = 1
    await Timer(1, unit="ns")


@cocotb.test()
async def test_cpu_and_host_accesses(dut):
    dut.cpu_valid.value = 0
    dut.cpu_we.value = 0
    dut.cpu_addr.value = 0
    dut.cpu_wdata.value = 0
    dut.host_we.value = 0
    dut.host_addr.value = 0
    dut.host_wdata.value = 0

    await Timer(1, unit="ns")
    assert int(dut.cpu_ready.value) == 1

    dut.cpu_valid.value = 1
    dut.cpu_we.value = 1
    dut.cpu_addr.value = 0x00000100
    dut.cpu_wdata.value = 0x11223344
    await tick(dut)

    dut.cpu_we.value = 0
    await Timer(1, unit="ns")
    assert int(dut.cpu_rdata.value) == 0x11223344

    dut.host_we.value = 1
    dut.host_addr.value = 0x00000104
    dut.host_wdata.value = 0xA5A5A5A5
    await tick(dut)
    dut.host_we.value = 0
    await Timer(1, unit="ns")
    assert int(dut.host_rdata.value) == 0xA5A5A5A5


@cocotb.test()
async def test_host_write_wins_same_cycle_collision(dut):
    dut.cpu_valid.value = 1
    dut.cpu_we.value = 1
    dut.cpu_addr.value = 0x0000010C
    dut.cpu_wdata.value = 0x11111111
    dut.host_we.value = 1
    dut.host_addr.value = 0x0000010C
    dut.host_wdata.value = 0x22222222

    await tick(dut)
    dut.cpu_we.value = 0
    dut.host_we.value = 0
    await Timer(1, unit="ns")
    assert int(dut.host_rdata.value) == 0x22222222

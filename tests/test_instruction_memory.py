import cocotb
from cocotb.triggers import Timer


async def tick(dut):
    dut.clk.value = 0
    await Timer(1, unit="ns")
    dut.clk.value = 1
    await Timer(1, unit="ns")


@cocotb.test()
async def test_batch_hex_initialization_and_host_write(dut):
    dut.host_we.value = 0
    dut.cpu_addr.value = 0
    await tick(dut)
    assert int(dut.cpu_rdata.value) == 0x000041B7

    dut.host_addr.value = 0x00000004
    dut.host_wdata.value = 0xDEADBEEF
    dut.host_we.value = 1
    await tick(dut)
    dut.host_we.value = 0

    dut.cpu_addr.value = 0x00000004
    await tick(dut)
    assert int(dut.cpu_rdata.value) == 0xDEADBEEF

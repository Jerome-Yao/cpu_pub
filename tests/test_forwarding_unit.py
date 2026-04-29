import cocotb
from cocotb.triggers import Timer


async def drive(
    dut,
    *,
    idex_rs1,
    idex_rs2,
    exmem_regwrite,
    exmem_rd,
    memwb_regwrite,
    memwb_rd,
):
    dut.idex_rs1.value = idex_rs1
    dut.idex_rs2.value = idex_rs2
    dut.exmem_regwrite.value = exmem_regwrite
    dut.exmem_rd.value = exmem_rd
    dut.memwb_regwrite.value = memwb_regwrite
    dut.memwb_rd.value = memwb_rd
    await Timer(1, unit="ns")
    return (
        int(dut.fwd_a_sel.value),
        int(dut.fwd_b_sel.value),
    )


@cocotb.test()
async def test_forward_from_exmem(dut):
    outputs = await drive(
        dut,
        idex_rs1=5,
        idex_rs2=6,
        exmem_regwrite=1,
        exmem_rd=5,
        memwb_regwrite=0,
        memwb_rd=0,
    )
    assert outputs == (0b10, 0b00), f"expected EX/MEM forward on A only, got {outputs}"


@cocotb.test()
async def test_forward_from_memwb(dut):
    outputs = await drive(
        dut,
        idex_rs1=1,
        idex_rs2=6,
        exmem_regwrite=0,
        exmem_rd=0,
        memwb_regwrite=1,
        memwb_rd=6,
    )
    assert outputs == (0b00, 0b01), f"expected MEM/WB forward on B only, got {outputs}"


@cocotb.test()
async def test_exmem_priority_over_memwb(dut):
    outputs = await drive(
        dut,
        idex_rs1=4,
        idex_rs2=4,
        exmem_regwrite=1,
        exmem_rd=4,
        memwb_regwrite=1,
        memwb_rd=4,
    )
    assert outputs == (0b10, 0b10), f"expected EX/MEM priority on both operands, got {outputs}"


@cocotb.test()
async def test_x0_never_forwards(dut):
    outputs = await drive(
        dut,
        idex_rs1=0,
        idex_rs2=0,
        exmem_regwrite=1,
        exmem_rd=0,
        memwb_regwrite=1,
        memwb_rd=0,
    )
    assert outputs == (0b00, 0b00), f"expected x0 to suppress forwarding, got {outputs}"

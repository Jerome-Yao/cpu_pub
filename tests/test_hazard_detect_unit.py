import cocotb
from cocotb.triggers import Timer


async def drive(
    dut,
    *,
    id_valid,
    id_rs1,
    id_rs2,
    ex_valid,
    ex_rd,
    ex_is_load,
    redirect_valid,
):
    dut.id_valid.value = id_valid
    dut.id_rs1.value = id_rs1
    dut.id_rs2.value = id_rs2
    dut.ex_valid.value = ex_valid
    dut.ex_rd.value = ex_rd
    dut.ex_is_load.value = ex_is_load
    dut.redirect_valid.value = redirect_valid
    await Timer(1, unit="ns")
    return (
        int(dut.stall_if.value),
        int(dut.stall_id.value),
        int(dut.bubble_ex.value),
    )


@cocotb.test()
async def test_load_use_hazard_rs1(dut):
    outputs = await drive(
        dut,
        id_valid=1,
        id_rs1=5,
        id_rs2=2,
        ex_valid=1,
        ex_rd=5,
        ex_is_load=1,
        redirect_valid=0,
    )
    assert outputs == (1, 1, 1), f"expected load-use hazard outputs (1,1,1), got {outputs}"


@cocotb.test()
async def test_load_use_hazard_rs2(dut):
    outputs = await drive(
        dut,
        id_valid=1,
        id_rs1=4,
        id_rs2=7,
        ex_valid=1,
        ex_rd=7,
        ex_is_load=1,
        redirect_valid=0,
    )
    assert outputs == (1, 1, 1), f"expected load-use hazard outputs (1,1,1), got {outputs}"


@cocotb.test()
async def test_no_hazard_when_not_load(dut):
    outputs = await drive(
        dut,
        id_valid=1,
        id_rs1=5,
        id_rs2=5,
        ex_valid=1,
        ex_rd=5,
        ex_is_load=0,
        redirect_valid=0,
    )
    assert outputs == (0, 0, 0), f"expected no hazard outputs, got {outputs}"


@cocotb.test()
async def test_no_hazard_for_x0_destination(dut):
    outputs = await drive(
        dut,
        id_valid=1,
        id_rs1=0,
        id_rs2=3,
        ex_valid=1,
        ex_rd=0,
        ex_is_load=1,
        redirect_valid=0,
    )
    assert outputs == (0, 0, 0), f"expected no hazard for x0 destination, got {outputs}"


@cocotb.test()
async def test_redirect_suppresses_hazard(dut):
    outputs = await drive(
        dut,
        id_valid=1,
        id_rs1=8,
        id_rs2=9,
        ex_valid=1,
        ex_rd=8,
        ex_is_load=1,
        redirect_valid=1,
    )
    assert outputs == (0, 0, 0), f"expected redirect to suppress hazard outputs, got {outputs}"

"""Unit tests for csr_file.v (minimal M-mode CSR subset).

Verifies:
 - CSRRW / CSRRS / CSRRC semantics on every supported CSR
 - commit_en gating (no-op when low)
 - trap entry side-effects (mepc/mcause/mtval/mstatus.MIE/MPIE)
 - mret side-effects (MIE <- MPIE; MPIE <- 1)
"""
import cocotb
from cocotb.triggers import Timer


CSR_MSTATUS  = 0x300
CSR_MTVEC    = 0x305
CSR_MSCRATCH = 0x340
CSR_MEPC     = 0x341
CSR_MCAUSE   = 0x342
CSR_MTVAL    = 0x343


async def tick(dut):
    dut.clk.value = 0
    await Timer(1, unit="ns")
    dut.clk.value = 1
    await Timer(1, unit="ns")


async def reset(dut):
    dut.rst_n.value = 0
    dut.csr_addr.value = 0
    dut.csr_op.value = 0
    dut.csr_wdata.value = 0
    dut.commit_en.value = 0
    dut.trap_valid.value = 0
    dut.trap_epc.value = 0
    dut.trap_cause.value = 0
    dut.trap_tval.value = 0
    dut.mret_valid.value = 0
    await tick(dut)
    await tick(dut)
    dut.rst_n.value = 1
    await tick(dut)


async def csr_op(dut, addr, op, wdata, commit=1):
    """Apply one CSR op for one clock and return the read-before-write value."""
    dut.csr_addr.value = addr
    dut.csr_op.value = op
    dut.csr_wdata.value = wdata
    dut.commit_en.value = commit
    await Timer(1, unit="ns")
    rdata = int(dut.csr_rdata.value)
    await tick(dut)
    dut.commit_en.value = 0
    dut.csr_op.value = 0
    return rdata


async def csr_read(dut, addr):
    dut.csr_addr.value = addr
    dut.csr_op.value = 0
    dut.commit_en.value = 0
    await Timer(1, unit="ns")
    return int(dut.csr_rdata.value)


@cocotb.test()
async def test_csrrw_each_csr(dut):
    await reset(dut)
    pairs = [
        (CSR_MTVEC,    0xCAFE_1000),   # low 2 bits forced to 0 -> writes 0xCAFE_1000
        (CSR_MSCRATCH, 0xDEAD_BEEF),
        (CSR_MEPC,     0x1234_5678),
        (CSR_MCAUSE,   0x0000_000B),
        (CSR_MTVAL,    0xABCD_1234),
    ]
    for addr, value in pairs:
        await csr_op(dut, addr, 0b01, value)

    assert await csr_read(dut, CSR_MTVEC)    == 0xCAFE_1000
    assert await csr_read(dut, CSR_MSCRATCH) == 0xDEAD_BEEF
    assert await csr_read(dut, CSR_MEPC)     == 0x1234_5678
    assert await csr_read(dut, CSR_MCAUSE)   == 0x0000_000B
    assert await csr_read(dut, CSR_MTVAL)    == 0xABCD_1234


@cocotb.test()
async def test_csrrs_sets_bits(dut):
    await reset(dut)
    await csr_op(dut, CSR_MSCRATCH, 0b01, 0x0000_00FF)   # init to 0x000000FF
    await csr_op(dut, CSR_MSCRATCH, 0b10, 0x0000_FF00)   # set 0x0000FF00
    assert await csr_read(dut, CSR_MSCRATCH) == 0x0000_FFFF


@cocotb.test()
async def test_csrrc_clears_bits(dut):
    await reset(dut)
    await csr_op(dut, CSR_MSCRATCH, 0b01, 0xFFFF_FFFF)
    await csr_op(dut, CSR_MSCRATCH, 0b11, 0x0F0F_0F0F)   # clear those bits
    assert await csr_read(dut, CSR_MSCRATCH) == 0xF0F0_F0F0


@cocotb.test()
async def test_commit_en_gates_writes(dut):
    await reset(dut)
    # First write with commit=1 to seed
    await csr_op(dut, CSR_MSCRATCH, 0b01, 0x1111_2222, commit=1)
    assert await csr_read(dut, CSR_MSCRATCH) == 0x1111_2222
    # Now attempt write with commit=0 -> must NOT change state
    await csr_op(dut, CSR_MSCRATCH, 0b01, 0xDEAD_BEEF, commit=0)
    assert await csr_read(dut, CSR_MSCRATCH) == 0x1111_2222


@cocotb.test()
async def test_trap_entry_records_state(dut):
    await reset(dut)
    # Seed mstatus.MIE=1 (bit 3 = 0x8)
    await csr_op(dut, CSR_MSTATUS, 0b01, 0x0000_0008)
    assert (await csr_read(dut, CSR_MSTATUS)) & 0x8

    # Pulse trap_valid for one cycle
    dut.trap_valid.value = 1
    dut.trap_epc.value = 0x0000_0040
    dut.trap_cause.value = 0x0000_000B   # ecall from M-mode
    dut.trap_tval.value = 0xABCD_1234
    dut.csr_op.value = 0
    dut.commit_en.value = 0
    await tick(dut)
    dut.trap_valid.value = 0

    assert await csr_read(dut, CSR_MEPC)   == 0x0000_0040
    assert await csr_read(dut, CSR_MCAUSE) == 0x0000_000B
    assert await csr_read(dut, CSR_MTVAL)  == 0xABCD_1234
    mstatus = await csr_read(dut, CSR_MSTATUS)
    assert (mstatus & 0x08) == 0,    f"MIE should be cleared, got 0x{mstatus:08X}"
    assert (mstatus & 0x80) != 0,    f"MPIE should be set,     got 0x{mstatus:08X}"


@cocotb.test()
async def test_mret_restores_mie(dut):
    await reset(dut)
    # Set MIE=0, MPIE=1 (looks like state right after a trap)
    await csr_op(dut, CSR_MSTATUS, 0b01, 0x0000_0080)
    dut.mret_valid.value = 1
    await tick(dut)
    dut.mret_valid.value = 0
    mstatus = await csr_read(dut, CSR_MSTATUS)
    assert (mstatus & 0x08) != 0,    f"MIE should be restored to 1, got 0x{mstatus:08X}"
    assert (mstatus & 0x80) != 0,    f"MPIE should remain 1,        got 0x{mstatus:08X}"

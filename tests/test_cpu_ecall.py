"""Integration test for ECALL + CSR + MRET round trip in single-cycle mode.

Program layout (each entry is one 32-bit word at the listed address):
    0x00 : addi t0, x0, 0x80         # tvec base (handler at 0x80)
    0x04 : csrrw x0, mtvec, t0       # mtvec <- 0x80
    0x08 : addi t1, x0, 0            # marker = 0
    0x0C : ecall                     # trap to mtvec
    0x10 : addi t1, t1, 5            # post-trap marker (after handler returns)
    0x14 : sw t1, 0x40(x0)           # store final marker at dmem[0x40]
    ...  : nops

Handler at 0x80:
    0x80 : csrrs t2, mcause, x0      # read mcause (expect 0x0B)
    0x84 : sw t2, 0x44(x0)           # observe mcause at dmem[0x44]
    0x88 : csrrs t3, mepc, x0        # read mepc (should be 0x0C)
    0x8C : sw t3, 0x48(x0)           # observe mepc at dmem[0x48]
    0x90 : addi t3, t3, 4            # advance past the ecall
    0x94 : csrrw x0, mepc, t3        # write mepc back
    0x98 : addi t1, x0, 7            # set marker to 7 (we ran the handler)
    0x9C : mret                      # return to 0x10

After full program:
    dmem[0x40] = 12         (handler set t1 to 7, then post-trap added 5)
    dmem[0x44] = 0x0B       (mcause: ecall from M-mode)
    dmem[0x48] = 0x0C       (mepc = address of the ECALL instruction)
"""

import cocotb
from cocotb.triggers import Timer

from cpu_riscv_top_utils import (
    DMEMModel,
    IMEMModel,
    encode_addi,
    encode_csrrs,
    encode_csrrw,
    encode_ecall,
    encode_jal,
    encode_mret,
    encode_sw,
    run_program,
)

NOP = 0x00000013

CSR_MTVEC  = 0x305
CSR_MEPC   = 0x341
CSR_MCAUSE = 0x342


async def reset_single_cycle(dut, cycles: int = 5):
    dut.mode.value = 0
    dut.dbg_pause_req.value = 0
    dut.dbg_step_req.value = 0
    dut.dbg_continue_req.value = 0
    dut.dbg_snapshot_req.value = 0
    dut.rst_n.value = 0
    for _ in range(cycles):
        dut.clk.value = 0
        await Timer(1, unit="ns")
        dut.clk.value = 1
        await Timer(1, unit="ns")
    dut.mode.value = 0
    dut.rst_n.value = 1
    dut.clk.value = 0
    await Timer(1, unit="ns")


def build_ecall_program() -> list[tuple[int, int]]:
    program: list[tuple[int, int]] = []

    # ----- Main path at 0x00 -----
    program.append((0x00, encode_addi(5, 0, 0x80)))           # t0 = 0x80
    program.append((0x04, encode_csrrw(0, CSR_MTVEC, 5)))     # mtvec <- t0
    program.append((0x08, encode_addi(6, 0, 0)))              # t1 = 0
    program.append((0x0C, encode_ecall()))                    # trap
    program.append((0x10, encode_addi(6, 6, 5)))              # t1 += 5 (post-mret)
    program.append((0x14, encode_sw(0, 6, 0x40)))             # dmem[0x40] = t1
    # IMPORTANT: spin in place AFTER the post-mret store so the CPU does not
    # fall through sequential NOPs into the handler region at 0x80.
    program.append((0x18, encode_jal(0, 0)))                  # jal x0, 0x18 (self-loop)

    # Filler nops between 0x1C and 0x80 (unreachable, just keeps imem clean)
    for addr in range(0x1C, 0x80, 4):
        program.append((addr, NOP))

    # ----- Handler at 0x80 -----
    program.append((0x80, encode_csrrs(7, CSR_MCAUSE, 0)))    # t2 = mcause
    program.append((0x84, encode_sw(0, 7, 0x44)))             # dmem[0x44] = t2
    program.append((0x88, encode_csrrs(28, CSR_MEPC, 0)))     # t3 = mepc
    program.append((0x8C, encode_sw(0, 28, 0x48)))            # dmem[0x48] = t3
    program.append((0x90, encode_addi(28, 28, 4)))            # t3 += 4
    program.append((0x94, encode_csrrw(0, CSR_MEPC, 28)))     # mepc <- t3
    program.append((0x98, encode_addi(6, 0, 7)))              # t1 = 7
    program.append((0x9C, encode_mret()))                     # mret -> 0x10

    # Padding after handler
    for addr in range(0xA0, 0xC0, 4):
        program.append((addr, NOP))

    return program


@cocotb.test()
async def test_ecall_roundtrip_single_cycle(dut):
    """ECALL → handler runs and reads mcause/mepc → mret returns to ecall+4."""
    await reset_single_cycle(dut)

    imem = IMEMModel()
    dmem = DMEMModel()
    for addr, word in build_ecall_program():
        imem.load_instruction(addr, word)

    # Need enough cycles to: setup (4) + handler entry/exec (~8) +
    # post-mret store (~2). Be generous.
    await run_program(dut, imem, dmem, 200)

    final_marker = dmem.read(0x40)
    mcause_obs   = dmem.read(0x44)
    mepc_obs     = dmem.read(0x48)

    assert mcause_obs == 0x0B, (
        f"mcause observed in handler should be 0x0B (ecall from M), "
        f"got 0x{mcause_obs:08X}"
    )
    assert mepc_obs == 0x0C, (
        f"mepc observed in handler should be 0x0C (PC of ECALL), "
        f"got 0x{mepc_obs:08X}"
    )
    assert final_marker == 12, (
        f"post-mret marker should be handler(t1=7) + post(+5) = 12, "
        f"got {final_marker}"
    )

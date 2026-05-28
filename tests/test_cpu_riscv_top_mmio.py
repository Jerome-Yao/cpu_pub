# MMIO Integration Test Suite for cpu_riscv_top
#
# Tests keyboard (PS/2) input and LED output via Memory-Mapped I/O.
# MMIO base: 0xFFFF0000
#   - 0xFFFF0000: KEYBOARD_DATA  [7:0]=keycode [8]=valid
#   - 0xFFFF0004: KEYBOARD_STATUS [0]=data_ready
#   - 0xFFFF0008: LED_CTRL       [5:0]=led_state

import cocotb
from cocotb.triggers import Timer, RisingEdge, FallingEdge

from tests.cpu_riscv_top_utils import (
    DMEMModel,
    IMEMModel,
    encode_addi,
    encode_andi,
    encode_beq,
    encode_bne,
    encode_jal,
    encode_lui,
    encode_lw,
    encode_sw,
    encode_xor,
    encode_xori,
)
from tests.ps2_model import PS2Model


async def _bg_clock(dut):
    while True:
        dut.clk.value = 0
        await Timer(1, unit="ns")
        dut.clk.value = 1
        await Timer(1, unit="ns")


async def _reset(dut, cycles=8):
    dut.rst_n.value = 0
    for _ in range(cycles):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1


def _setup_dut(dut):
    dut.mode.value = 0
    dut.dbg_pause_req.value = 0
    dut.dbg_step_req.value = 0
    dut.dbg_continue_req.value = 0
    dut.dbg_snapshot_req.value = 0
    dut.dbg_reg_addr.value = 0


async def _feed_and_tick(dut, imem, dmem):
    await FallingEdge(dut.clk)
    pc = int(dut.imem_addr.value)
    dut.imem_rdata.value = imem.read(pc)
    dut.dmem_ready.value = 1
    if int(dut.dmem_valid.value):
        addr = int(dut.dmem_addr.value)
        if int(dut.dmem_we.value):
            dmem.write(addr, int(dut.dmem_wdata.value))
        else:
            dut.dmem_rdata.value = dmem.read(addr)
    else:
        dut.dmem_rdata.value = 0
    await RisingEdge(dut.clk)


async def _run_cycles(dut, imem, dmem, num_cycles):
    for _ in range(num_cycles):
        await _feed_and_tick(dut, imem, dmem)


async def _run_until_deadloop(dut, imem, dmem, max_cycles=5000):
    prev_pc = -1
    same_count = 0
    for _ in range(max_cycles):
        await _feed_and_tick(dut, imem, dmem)
        await Timer(1, unit="ns")
        current_pc = int(dut.dbg_pc.value)
        if current_pc == prev_pc:
            same_count += 1
            if same_count >= 3:
                return True
        else:
            same_count = 0
        prev_pc = current_pc
    return False


async def _bg_feed_imem(dut, imem):
    while True:
        dut.imem_rdata.value = imem.read(int(dut.imem_addr.value))
        await RisingEdge(dut.clk)


# ══════════════════════════════════════════════════════════════════════
# Test 1: Read KEYBOARD_STATUS with no PS/2 data queued
# ══════════════════════════════════════════════════════════════════════


@cocotb.test()
async def test_mmio_read_keyboard_status_no_data(dut):
    cocotb.start_soon(_bg_clock(dut))
    _setup_dut(dut)
    PS2Model(dut, half_period_ns=500)
    await _reset(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    imem.load_instruction(0x00, encode_lui(5, 0xFFFF0))
    imem.load_instruction(0x04, encode_lw(6, 5, 4))
    imem.load_instruction(0x08, encode_sw(0, 6, 0x100))
    imem.load_instruction(0x0C, encode_beq(0, 0, 0))

    assert await _run_until_deadloop(dut, imem, dmem)
    assert dmem.read(0x100) == 0, "KEYBOARD_STATUS should be 0 with no data"


# ══════════════════════════════════════════════════════════════════════
# Test 2: KEYBOARD_STATUS shows data_ready after PS/2 keycode
# ══════════════════════════════════════════════════════════════════════


@cocotb.test()
async def test_mmio_keyboard_data_ready_after_ps2_keycode(dut):
    cocotb.start_soon(_bg_clock(dut))
    _setup_dut(dut)
    ps2 = PS2Model(dut, half_period_ns=500)
    await _reset(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # Polling loop: wait for data_ready, then store STATUS to DMEM[0x100]
    imem.load_instruction(0x00, encode_lui(5, 0xFFFF0))    # x5 = MMIO base
    imem.load_instruction(0x04, encode_lw(6, 5, 4))         # x6 = STATUS
    imem.load_instruction(0x08, encode_andi(6, 6, 1))       # mask bit 0
    imem.load_instruction(0x0C, encode_beq(6, 0, -8))       # poll (→ 0x04)
    imem.load_instruction(0x10, encode_sw(0, 6, 0x100))     # DMEM[0x100] = 1
    imem.load_instruction(0x14, encode_beq(0, 0, 0))        # dead loop

    cocotb.start_soon(ps2.send_keycode(0x29))
    assert await _run_until_deadloop(dut, imem, dmem, max_cycles=20000)

    result = dmem.read(0x100)
    assert result == 1, f"Expected STATUS=1 (data_ready), got {result}"


# ══════════════════════════════════════════════════════════════════════
# Test 3: Read KEYBOARD_DATA, verify keycode + valid bit,
#         verify data_ready cleared after read
# ══════════════════════════════════════════════════════════════════════


@cocotb.test()
async def test_mmio_read_keyboard_data(dut):
    cocotb.start_soon(_bg_clock(dut))
    _setup_dut(dut)
    ps2 = PS2Model(dut, half_period_ns=500)
    await _reset(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # Poll for data_ready → read KEYBOARD_DATA → read STATUS again
    imem.load_instruction(0x00, encode_lui(5, 0xFFFF0))     # x5 = MMIO base
    imem.load_instruction(0x04, encode_lw(6, 5, 4))          # x6 = STATUS
    imem.load_instruction(0x08, encode_andi(6, 6, 1))
    imem.load_instruction(0x0C, encode_beq(6, 0, -8))        # poll (→ 0x04)
    imem.load_instruction(0x10, encode_lw(7, 5, 0))          # x7 = KEYBOARD_DATA
    imem.load_instruction(0x14, encode_sw(0, 7, 0x100))      # DMEM[0x100] = data
    imem.load_instruction(0x18, encode_lw(8, 5, 4))          # x8 = STATUS (after read)
    imem.load_instruction(0x1C, encode_sw(0, 8, 0x104))      # DMEM[0x104] = status
    imem.load_instruction(0x20, encode_beq(0, 0, 0))

    cocotb.start_soon(ps2.send_keycode(0x29))
    assert await _run_until_deadloop(dut, imem, dmem, max_cycles=20000)

    keyboard_data = dmem.read(0x100)
    assert (keyboard_data & 0xFF) == 0x29, f"keycode should be 0x29, got 0x{keyboard_data & 0xFF:02X}"
    assert (keyboard_data >> 8) & 1 == 1, "valid bit should be 1"

    keyboard_status = dmem.read(0x104)
    assert keyboard_status == 0, f"STATUS should be 0 after read, got {keyboard_status}"


# ══════════════════════════════════════════════════════════════════════
# Test 4: Write LED_CTRL and read back
# ══════════════════════════════════════════════════════════════════════


@cocotb.test()
async def test_mmio_led_write_readback(dut):
    cocotb.start_soon(_bg_clock(dut))
    _setup_dut(dut)
    PS2Model(dut, half_period_ns=500)
    await _reset(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    imem.load_instruction(0x00, encode_lui(5, 0xFFFF0))
    imem.load_instruction(0x04, encode_addi(6, 0, 0x15))
    imem.load_instruction(0x08, encode_sw(5, 6, 8))
    imem.load_instruction(0x0C, encode_lw(7, 5, 8))
    imem.load_instruction(0x10, encode_sw(0, 7, 0x100))
    imem.load_instruction(0x14, encode_beq(0, 0, 0))

    assert await _run_until_deadloop(dut, imem, dmem)

    readback = dmem.read(0x100)
    assert (readback & 0x3F) == 0x15, f"LED_CTRL readback should be 0x15, got 0x{readback & 0x3F:02X}"
    assert int(dut.led.value) == 0x15, f"dut.led should be 0x15, got {int(dut.led.value)}"


# ══════════════════════════════════════════════════════════════════════
# Test 5: LED toggle loop — finite iterations, verify final state
# ══════════════════════════════════════════════════════════════════════


@cocotb.test()
async def test_mmio_led_toggle_loop(dut):
    cocotb.start_soon(_bg_clock(dut))
    _setup_dut(dut)
    PS2Model(dut, half_period_ns=500)
    await _reset(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # Toggle LED bit 0 six times, store final led_val to DMEM[0x100]
    imem.load_instruction(0x00, encode_lui(5, 0xFFFF0))
    imem.load_instruction(0x04, encode_addi(6, 0, 0))
    imem.load_instruction(0x08, encode_addi(10, 0, 6))
    imem.load_instruction(0x0C, encode_sw(5, 6, 8))
    imem.load_instruction(0x10, encode_xori(6, 6, 1))
    imem.load_instruction(0x14, encode_addi(10, 10, -1))
    imem.load_instruction(0x18, encode_bne(10, 0, -12))
    imem.load_instruction(0x1C, encode_sw(0, 6, 0x100))
    imem.load_instruction(0x20, encode_beq(0, 0, 0))

    assert await _run_until_deadloop(dut, imem, dmem)

    final_led_val = dmem.read(0x100)
    assert final_led_val == 0, f"Final led_val should be 0, got {final_led_val}"
    assert int(dut.led.value) == 1, f"LED should be 1 after 6 toggles, got {int(dut.led.value)}"


# ══════════════════════════════════════════════════════════════════════
# Test 6: Keyboard polling + LED toggle — space key toggles LED
# ══════════════════════════════════════════════════════════════════════


@cocotb.test()
async def test_mmio_keyboard_polling_led_toggle(dut):
    cocotb.start_soon(_bg_clock(dut))
    _setup_dut(dut)
    ps2 = PS2Model(dut, half_period_ns=500)
    await _reset(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # Polling loop: wait for space key, toggle LED, store result, loop back
    imem.load_instruction(0x00, encode_lui(5, 0xFFFF0))     # x5 = MMIO base
    imem.load_instruction(0x04, encode_lw(6, 5, 4))          # STATUS
    imem.load_instruction(0x08, encode_andi(6, 6, 1))
    imem.load_instruction(0x0C, encode_beq(6, 0, -8))        # poll
    imem.load_instruction(0x10, encode_lw(7, 5, 0))          # KEYBOARD_DATA
    imem.load_instruction(0x14, encode_andi(7, 7, 0xFF))
    imem.load_instruction(0x18, encode_addi(8, 0, 0x29))     # space = 0x29
    imem.load_instruction(0x1C, encode_bne(7, 8, -24))       # not space → poll
    imem.load_instruction(0x20, encode_lw(9, 5, 8))          # LED_CTRL
    imem.load_instruction(0x24, encode_xori(9, 9, 1))        # toggle
    imem.load_instruction(0x28, encode_sw(5, 9, 8))          # write LED
    imem.load_instruction(0x2C, encode_sw(0, 9, 0x100))      # DMEM[0x100] = LED
    imem.load_instruction(0x30, encode_jal(0, -44))          # loop (→ 0x04)

    # Sub-test A: single space key → LED toggles to 1
    cocotb.start_soon(ps2.send_keycode(0x29))
    await _run_cycles(dut, imem, dmem, 20000)
    assert dmem.read(0x100) == 1, f"LED should be 1 after space, got {dmem.read(0x100)}"
    assert int(dut.led.value) == 1, f"dut.led should be 1, got {int(dut.led.value)}"

    # Sub-test B: reset, send space → toggle to 1
    await _reset(dut)
    cocotb.start_soon(ps2.send_keycode(0x29))
    await _run_cycles(dut, imem, dmem, 20000)
    assert dmem.read(0x100) == 1, "LED should toggle to 1 on first space"

    # Sub-test C: reset, send space × 2 → toggle 0→1→0
    await _reset(dut)
    cocotb.start_soon(ps2.send_keycode(0x29))
    await _run_cycles(dut, imem, dmem, 20000)
    cocotb.start_soon(ps2.send_keycode(0x29))
    await _run_cycles(dut, imem, dmem, 20000)
    assert dmem.read(0x100) == 0, "LED should be 0 after two spaces"


# ══════════════════════════════════════════════════════════════════════
# Test 7: Keyboard 1-6 → toggle corresponding LED
# ══════════════════════════════════════════════════════════════════════


@cocotb.test()
async def test_mmio_keyboard_1to6_toggle_led(dut):
    cocotb.start_soon(_bg_clock(dut))
    _setup_dut(dut)
    ps2 = PS2Model(dut, half_period_ns=500)
    await _reset(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    prog = [
        encode_lui(5, 0xFFFF0),        # 0x00
        encode_lw(6, 5, 4),             # 0x04: STATUS
        encode_andi(6, 6, 1),           # 0x08
        encode_beq(6, 0, -8),           # 0x0C → poll
        encode_lw(7, 5, 0),             # 0x10: KEYBOARD_DATA
        encode_andi(7, 7, 0xFF),        # 0x14
    ]
    for sc in [0x16, 0x1E, 0x26, 0x25, 0x2E, 0x36]:
        prog.append(encode_addi(8, 0, sc))
        prog.append(encode_beq(7, 8, 48))
    prog.append(encode_jal(0, -68))
    do_toggle_addr = 0x78
    for i, mask in enumerate([1, 2, 4, 8, 16, 32]):
        addr = 0x4C + i * 8
        prog.append(encode_addi(9, 0, mask))
        if i < 5:
            prog.append(encode_jal(0, do_toggle_addr - (addr + 4)))
    prog.append(encode_lw(10, 5, 8))    # do_toggle
    prog.append(encode_xor(10, 10, 9))
    prog.append(encode_sw(5, 10, 8))
    prog.append(encode_jal(0, 0x04 - 0x84))

    for i, inst in enumerate(prog):
        imem.load_instruction(i * 4, inst)

    # Initial LED state should be 0
    assert int(dut.led.value) == 0

    # Press key 1 (scancode 0x16) → toggle LED[0]
    cocotb.start_soon(ps2.send_keycode(0x16))
    await _run_cycles(dut, imem, dmem, 15000)
    assert int(dut.led.value) == 1, f"After key 1: LED should be 0x01, got {int(dut.led.value)}"

    # Press key 1 again → toggle LED[0] back to 0
    cocotb.start_soon(ps2.send_keycode(0x16))
    await _run_cycles(dut, imem, dmem, 15000)
    assert int(dut.led.value) == 0, f"After key 1 x2: LED should be 0x00, got {int(dut.led.value)}"

    # Press key 2 → toggle LED[1]
    cocotb.start_soon(ps2.send_keycode(0x1E))
    await _run_cycles(dut, imem, dmem, 15000)
    assert int(dut.led.value) == 2, f"After key 2: LED should be 0x02, got {int(dut.led.value)}"

    # Press key 3 → toggle LED[2] (LED now 0x02 | 0x04 = 0x06)
    cocotb.start_soon(ps2.send_keycode(0x26))
    await _run_cycles(dut, imem, dmem, 15000)
    assert int(dut.led.value) == 6, f"After key 3: LED should be 0x06, got {int(dut.led.value)}"

    # Press key 4 → toggle LED[3] (LED now 0x06 | 0x08 = 0x0E)
    cocotb.start_soon(ps2.send_keycode(0x25))
    await _run_cycles(dut, imem, dmem, 15000)
    assert int(dut.led.value) == 0x0E, f"After key 4: LED should be 0x0E, got {int(dut.led.value):02X}"

    # Press key 5 → toggle LED[4] (LED now 0x0E | 0x10 = 0x1E)
    cocotb.start_soon(ps2.send_keycode(0x2E))
    await _run_cycles(dut, imem, dmem, 15000)
    assert int(dut.led.value) == 0x1E, f"After key 5: LED should be 0x1E, got {int(dut.led.value):02X}"

    # Press key 6 → toggle LED[5] (LED now 0x1E | 0x20 = 0x3E)
    cocotb.start_soon(ps2.send_keycode(0x36))
    await _run_cycles(dut, imem, dmem, 15000)
    assert int(dut.led.value) == 0x3E, f"After key 6: LED should be 0x3E, got {int(dut.led.value):02X}"

    # Press key 6 again → toggle LED[5] off (LED now 0x3E & ~0x20 = 0x1E)
    cocotb.start_soon(ps2.send_keycode(0x36))
    await _run_cycles(dut, imem, dmem, 15000)
    assert int(dut.led.value) == 0x1E, f"After key 6 x2: LED should be 0x1E, got {int(dut.led.value):02X}"

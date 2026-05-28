# keyboard_leds.s
# RISC-V RV32I assembly: poll PS/2 keyboard, toggle LEDs on keys 1-6
#
# PS/2 Set 2 scancodes:
#   1 = 0x16   2 = 0x1E   3 = 0x26
#   4 = 0x25   5 = 0x2E   6 = 0x36
#
# MMIO map:
#   0xFFFF0000  KEYBOARD_DATA   [7:0]=keycode [8]=valid
#   0xFFFF0004  KEYBOARD_STATUS [0]=data_ready
#   0xFFFF0008  LED_CTRL        [5:0]=led_state

    .section .text
    .globl _start

_start:
    lui  x5, 0xFFFF0          # x5 = MMIO base 0xFFFF0000

# --- poll loop ---
poll:
    lw   x6, 4(x5)            # x6 = KEYBOARD_STATUS
    andi x6, x6, 1            # mask bit 0 (data_ready)
    beq  x6, x0, poll         # no data → keep polling

    lw   x7, 0(x5)            # x7 = KEYBOARD_DATA
    andi x7, x7, 0xFF         # mask valid bit, keep only keycode

# --- key dispatch ---
    addi x8, x0, 0x16         # scancode for '1'
    beq  x7, x8, toggle_0

    addi x8, x0, 0x1E         # scancode for '2'
    beq  x7, x8, toggle_1

    addi x8, x0, 0x26         # scancode for '3'
    beq  x7, x8, toggle_2

    addi x8, x0, 0x25         # scancode for '4'
    beq  x7, x8, toggle_3

    addi x8, x0, 0x2E         # scancode for '5'
    beq  x7, x8, toggle_4

    addi x8, x0, 0x36         # scancode for '6'
    beq  x7, x8, toggle_5

    jal  x0, poll             # not 1-6 → ignore, back to polling

# --- toggle handlers (set mask in x9, jump to do_toggle) ---
toggle_0:
    addi x9, x0, 1            # mask = bit 0
    jal  x0, do_toggle

toggle_1:
    addi x9, x0, 2            # mask = bit 1
    jal  x0, do_toggle

toggle_2:
    addi x9, x0, 4            # mask = bit 2
    jal  x0, do_toggle

toggle_3:
    addi x9, x0, 8            # mask = bit 3
    jal  x0, do_toggle

toggle_4:
    addi x9, x0, 16           # mask = bit 4
    jal  x0, do_toggle

toggle_5:
    addi x9, x0, 32           # mask = bit 5
    # fall through to do_toggle

do_toggle:
    lw   x10, 8(x5)           # x10 = LED_CTRL
    xor  x10, x10, x9         # toggle the bit
    sw   x10, 8(x5)           # write back
    jal  x0, poll             # back to polling

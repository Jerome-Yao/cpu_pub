.text
.globl _start
_start:
    # Difftest data protocol:
    # 0x4000 = case id
    # 0x4004 = operand 1
    # 0x4008 = operand 2
    # 0x400c = result
    lui  a0, 0x4
    lw   a1, 0(a0)
    lw   a2, 4(a0)
    lw   a3, 8(a0)

    # Placeholder instruction.
    # RARS encodes this exact instruction as 00d60433.
    # Replace that word in the exported .hex/.mem with the teacher's machine code.
    add  s0, a2, a3

    sw   s0, 12(a0)

end_loop:
    jal  x0, end_loop

# CPU top integration program for Vivado simulation.
#
# Covered instructions:
#   addi, add, sub, and, or, sw, lw, beq, jal
#
# Expected data memory results:
#   0x100 = 17    add result: 12 + 5
#   0x104 = 7     sub result: 12 - 5
#   0x108 = 4     and result: 12 & 5
#   0x10c = 13    or result:  12 | 5
#   0x110 = 18    lw result + 1, only written if beq is taken
#   0x120 = 0x55  pass flag
#   0x124 = 0     fail flag must remain zero

    addi x1, x0, 12
    addi x2, x0, 5
    add  x3, x1, x2
    sub  x4, x1, x2
    and  x5, x1, x2
    or   x6, x1, x2

    sw   x3, 0x100(x0)
    sw   x4, 0x104(x0)
    sw   x5, 0x108(x0)
    sw   x6, 0x10c(x0)

    lw   x7, 0x100(x0)
    beq  x7, x3, pass1

    addi x10, x0, 1
    sw   x10, 0x124(x0)
    jal  x0, end

pass1:
    addi x8, x7, 1
    sw   x8, 0x110(x0)
    addi x10, x0, 0x55
    sw   x10, 0x120(x0)

end:
    jal  x0, end

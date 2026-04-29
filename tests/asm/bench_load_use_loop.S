# Load-use benchmark
# Data cell: 256(x0)
# Completion contract: sw x4, 512(x0)

    addi x1, x0, 8
loop:
    lw   x2, 256(x0)
    addi x3, x2, 1
    sw   x3, 256(x0)
    addi x1, x1, -1
    bne  x1, x0, loop
    lw   x4, 256(x0)
    sw   x4, 512(x0)
    nop

# RAW-heavy forwarding benchmark
# Completion contract: sw x2, 512(x0)

    addi x1, x0, 12
    addi x2, x0, 1
loop:
    add  x3, x2, x2
    add  x4, x3, x2
    add  x5, x4, x3
    addi x2, x5, 1
    addi x1, x1, -1
    bne  x1, x0, loop
    sw   x2, 512(x0)
    nop

# Unrolled independent loop benchmark
# Completion contract: sw x10, 512(x0)
#
# This keeps a loop branch, but amortizes it across several independent ALU ops.

    addi x1,  x0, 8
    addi x2,  x0, 1
    addi x3,  x0, 2
    addi x4,  x0, 3
    addi x5,  x0, 4
    addi x6,  x0, 5
    addi x7,  x0, 6
    addi x8,  x0, 7
    addi x9,  x0, 8
    addi x10, x0, 0
loop:
    add  x11, x2, x3
    add  x12, x4, x5
    add  x13, x6, x7
    add  x14, x8, x9
    add  x15, x11, x12
    add  x16, x13, x14
    add  x10, x15, x16
    addi x1, x1, -1
    bne  x1, x0, loop
    sw   x10, 512(x0)
    nop

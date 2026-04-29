# Arithmetic loop benchmark
# Completion contract: sw x2, 512(x0)

    addi x1, x0, 16
    addi x2, x0, 0
    addi x3, x0, 1
loop:
    add  x2, x2, x3
    addi x3, x3, 1
    addi x1, x1, -1
    bne  x1, x0, loop
    sw   x2, 512(x0)
    nop

# Long arithmetic loop (200 iterations)
# Demonstrates pipeline CPI approaching 1.0 when fill/drain overhead is
# amortized over many iterations.  Concretely: 4 instructions × 200 + 2
# prologue/epilogue = 802 retired instructions.  The pipeline needs ≈ 810
# cycles (4 fill + 800 steady + 2 mispredict exit + 4 drain), yielding
# CPI ≈ 1.01 — nearly identical cycle count to the single-cycle core.
#
# Completion contract: sw x2, 512(x0)
# Expected result: x2 = sum(1..200) = 200*201/2 = 20100 = 0x4E84

    addi x1, x0, 200     # x1 = counter (200 iterations)
    addi x2, x0, 0       # x2 = accumulator, initially 0
    addi x3, x0, 1       # x3 = increment, initially 1
loop:
    add  x2, x2, x3      # x2 += x3
    addi x3, x3, 1       # x3 += 1
    addi x1, x1, -1      # x1 -= 1
    bne  x1, x0, loop    # backward → BTFN predicts taken (correct 199/200 times)
    sw   x2, 512(x0)     # store final accumulator → completion signal
    nop

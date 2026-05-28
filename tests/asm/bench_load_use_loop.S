# Load-use benchmark (8 iterations)
# Data cell: 256(x0)
# Completion contract: sw x4, 512(x0)
#
# The independent addi (decrement counter) is placed between the lw and its
# consumer so the lw result is available from MEM/WB forwarding by the time
# the consumer reaches EX.  This eliminates the load-use bubble; the pipeline
# runs at full throughput despite the dependency.

    addi x1, x0, 8
loop:
    lw   x2, 256(x0)
    addi x1, x1, -1       # independent op fills the load-use delay slot
    addi x3, x2, 1        # now safe: x2 available via forwarding
    sw   x3, 256(x0)
    bne  x1, x0, loop
    lw   x4, 256(x0)
    sw   x4, 512(x0)
    nop

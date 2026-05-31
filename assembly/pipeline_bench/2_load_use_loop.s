# 2_load_use_loop.s
# lw followed by an immediate use of its rd. Pipeline MUST stall 1 cycle.
#
# This is the SAME program embedded in tb_cpu_riscv_pipeline_perf_metrics.v
# bench_id=2. Extracted here as a stand-alone .s for grading.
#
# Memory map:
#   dmem[0x200] = RESULT_ADDR (where the final answer is stored)

    .section .text
    .globl _start

_start:
    addi x1, x0, 8
    lw   x2, 256(x0)   ; load   (loop start)
    addi x3, x2, 1     ; *** LOAD-USE: x2 just loaded
    sw   x3, 256(x0)
    addi x1, x1, -1
    bne  x1, x0, -16
    lw   x4, 256(x0)
    sw   x4, 0x200(x0)
    nop

# 4_unrolled_independent_loop.s
# Loop reducing 8 independent values via balanced add tree (7 adds + counter + branch).
#
# This is the SAME program embedded in tb_cpu_riscv_pipeline_perf_metrics.v
# bench_id=4. Extracted here as a stand-alone .s for grading.
#
# Memory map:
#   dmem[0x200] = RESULT_ADDR (where the final answer is stored)

    .section .text
    .globl _start

_start:
    addi x1, x0, 8     ; loop counter = 8
    addi x2, x0, 1
    addi x3, x0, 2
    addi x4, x0, 3
    addi x5, x0, 4
    addi x6, x0, 5
    addi x7, x0, 6
    addi x8, x0, 7
    addi x9, x0, 8
    addi x10, x0, 0    ; result
    add  x11, x2, x3   ; level 1  (loop start)
    add  x12, x4, x5   ; level 1
    add  x13, x6, x7   ; level 1
    add  x14, x8, x9   ; level 1
    add  x15, x11, x12 ; level 2
    add  x16, x13, x14 ; level 2
    add  x10, x15, x16 ; level 3
    addi x1, x1, -1
    bne  x1, x0, -32
    sw   x10, 0x200(x0)
    nop

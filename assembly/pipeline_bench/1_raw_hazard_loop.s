# 1_raw_hazard_loop.s
# Each add reads the previous add's rd. Tests EX->EX forwarding (pipeline).
#
# This is the SAME program embedded in tb_cpu_riscv_pipeline_perf_metrics.v
# bench_id=1. Extracted here as a stand-alone .s for grading.
#
# Memory map:
#   dmem[0x200] = RESULT_ADDR (where the final answer is stored)

    .section .text
    .globl _start

_start:
    addi x1, x0, 12
    addi x2, x0, 1
    add  x3, x2, x2    ; RAW on x2  (loop start)
    add  x4, x3, x2    ; RAW on x3
    add  x5, x4, x3    ; RAW on x4
    addi x2, x5, 1     ; RAW on x5
    addi x1, x1, -1
    bne  x1, x0, -20
    sw   x2, 0x200(x0)
    nop

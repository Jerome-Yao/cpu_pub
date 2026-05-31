# 0_arithmetic_loop.s
# Plain ALU accumulator loop, 16 iterations. Friendly to forwarding.
#
# Same program embedded in tb_cpu_riscv_pipeline_perf_metrics.v bench_id=0.
#
# dmem[0x200] = RESULT_ADDR (final accumulator value)
# Expected: 1+2+3+...+16 = 136

    .section .text
    .globl _start

_start:
    addi x1, x0, 16    ; loop counter = 16
    addi x2, x0, 0     ; accumulator
    addi x3, x0, 1     ; increment value
    add  x2, x2, x3    ; LOOP_START: accum += incr
    addi x3, x3, 1     ; incr++
    addi x1, x1, -1    ; counter--
    bne  x1, x0, -12   ; branch back to LOOP_START if counter != 0
    sw   x2, 0x200(x0) ; store accumulator to RESULT_ADDR
    nop

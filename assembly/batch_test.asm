.equ TEST_BASE, 0x00000100
.equ CASE_ID,   TEST_BASE + 0x0
.equ OPERAND1,  TEST_BASE + 0x4
.equ OPERAND2,  TEST_BASE + 0x8
.equ RESULT,    TEST_BASE + 0xC

# Official TestCase Verify service loop from TestCase_Specification(4).xlsx.

start:
    addi x5, x0, TEST_BASE

loop:
    lw   x6, 0(x5)
    lw   x10, 4(x5)
    lw   x11, 8(x5)
    addi x7, x0, 0
    beq  x6, x7, case0
    addi x7, x0, 1
    beq  x6, x7, case1
    addi x7, x0, 2
    beq  x6, x7, case2
    addi x7, x0, 3
    beq  x6, x7, case3
    addi x7, x0, 4
    beq  x6, x7, case4
    addi x7, x0, 5
    beq  x6, x7, case5
    addi x7, x0, 6
    beq  x6, x7, case6
    addi x7, x0, 7
    beq  x6, x7, case7
    addi x7, x0, 8
    beq  x6, x7, case8
    addi x7, x0, 9
    beq  x6, x7, case9
    jal  x0, loop

case0:
    and  x12, x10, x11
    jal  x0, write_result

case1:
    sll  x12, x10, x11
    jal  x0, write_result

case2:
    sra  x12, x10, x11
    jal  x0, write_result

case3:
    lui  x12, 0x12345
    add  x12, x10, x12
    jal  x0, write_result

case4:
    jal   x12, case4_target
case4_target:
    auipc x13, 0x12345
    sub   x12, x13, x12
    add   x12, x12, x10
    jal   x0, write_result

case5:
    jal   x1, case5_func
    add   x12, x10, x11
    jal   x0, write_result
case5_func:
    jalr  x0, x1, 0

case6:
    .word 0x1005060B
    jal   x0, write_result

case7:
    .word 0x2005060B
    jal   x0, write_result

case8:
    .word 0x3005060B
    jal   x0, write_result

case9:
    .word 0x4005060B
    jal   x0, write_result

write_result:
    sw   x12, 12(x5)
    jal  x0, loop

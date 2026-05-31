# video_test.asm
# RARS-friendly two-case program for video demonstration.
#
# Difftest data area:
#   0x4000: case_id
#   0x4004: operand1
#   0x4008: operand2
#   0x400C: result
#
# Test case A:
#   0, [0x00000001, 0x0000002d], 0x2464c948
#   Meaning:
#     Combines AND, SLL, SRA, LUI+ADD, JAL+AUIPC, and JAL+JALR.
#     operand2 low 5 bits are used as the shift amount.
#
# Test case B:
#   1, [0x00000004, 0x0000bf00], 0x030301e4
#   Meaning:
#     Combines hardware-accelerated Fibonacci, popcount8, FP16 classify,
#     and FP16-to-Q3.4 through custom-0 instructions.
#     operand1 = 4 => fib(4) = 3.
#     fixed popcount input 0xc1 => 3 ones.
#     fixed classify input 0x7c00 => +Inf => type 1.
#     operand2 = 0xbf00 => FP16 -1.75 => Q3.4 0xe4.

.text
.globl start

start:
    lui  x3, 0x4             # x3 = 0x00004000, difftest data base

loop:
    lw   x6, 0(x3)           # case_id
    lw   x10, 4(x3)          # operand1
    lw   x11, 8(x3)          # operand2

    addi x7, x0, 0
    beq  x6, x7, case_basic_combo

    addi x7, x0, 1
    beq  x6, x7, case_accel_combo

    jal  x0, loop


case_basic_combo:
    # case0 style: logical AND
    # x10 = 0x00000001, x11 = 0x0000002d, so x12 = 1.
    and  x12, x10, x11

    # case1 style: SLL uses the low 5 bits of operand2.
    # 0x2d[4:0] = 13, so 1 << 13 = 0x00002000.
    sll  x13, x12, x11

    # case2 style: arithmetic right shift of a negative value.
    # x14 = 0x81231234, shift amount = 13, result = 0xfffc0918.
    lui  x14, 0x81231
    addi x14, x14, 0x234
    sra  x15, x14, x11

    # case3 style: LUI + ADD.
    # x16 = 0x12345000 + operand1 = 0x12345001.
    lui  x16, 0x12345
    add  x16, x16, x10

    # case4 style: JAL + AUIPC.
    # JAL saves the link address; AUIPC generates a PC-relative value.
    # Subtracting the link address leaves 0x12345000, then add operand1.
    jal  x17, basic_auipc_target
basic_auipc_target:
    auipc x18, 0x12345
    sub   x18, x18, x17
    add   x18, x18, x10

    # case5 style: JAL + JALR function call and return.
    jal  x1, basic_func
    add  x19, x10, x11      # 1 + 0x2d = 0x2e, executes after return
    jal  x0, basic_after_func
basic_func:
    jalr x0, x1, 0

basic_after_func:
    # Result signature:
    #   sll_result + sra_result + lui_add_result + jal_auipc_result + jalr_add
    # = 0x00002000 + 0xfffc0918 + 0x12345001 + 0x12345001 + 0x0000002e
    # = 0x2464c948
    add  x12, x13, x15
    add  x12, x12, x16
    add  x12, x12, x18
    add  x12, x12, x19
    jal  x0, write_result


case_accel_combo:
    # case6 style: Fibonacci custom-0 
    # operand1 = 4, expected fib(4) = 3.
    .word 0x1005060B        # acc_fib x12, x10, x0

    # case7 style: popcount8 custom-0 
    # 0xc1 = 1100_0001, expected popcount = 3.
    addi x21, x0, 0x0c1
    .word 0x200A868B        # acc_popcount8 x13, x21, x0

    # case8 style: FP16 classify custom-0 
    # 0x7c00 is +Infinity, expected type code = 1.
    lui  x22, 0x8
    addi x22, x22, -1024    # x22 = 0x00007c00
    .word 0x300B070B        # acc_fp16_classify x14, x22, x0

    # case9 style: FP16-to-Q3.4 custom-0
    # operand2 = 0xbf00 is -1.75, expected Q3.4 two's complement = 0xe4.
    .word 0x4005878B        # acc_fp16_q34 x15, x11, x0

    # Pack a signature:
    #   [fib(7:0), popcount(7:0), classify(7:0), q34(7:0)]
    # = [0x03, 0x03, 0x01, 0xe4] = 0x030301e4.
    addi x23, x0, 24
    sll  x12, x12, x23
    addi x23, x0, 16
    sll  x13, x13, x23
    addi x23, x0, 8
    sll  x14, x14, x23
    add  x12, x12, x13
    add  x12, x12, x14
    add  x12, x12, x15
    jal  x0, write_result


write_result:
    sw   x12, 12(x3)
    jal  x0, loop

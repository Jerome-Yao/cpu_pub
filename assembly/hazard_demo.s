# hazard_demo.s
#
# Pipeline hazard demonstration program for the dual-mode CPU.
# Runs identically (same final dmem state) on both single-cycle and pipeline
# modes, but on pipeline mode it exercises three different hazard handlers:
#
#   Section A: RAW data hazard (3 consecutive RAW dependencies)
#              -> pipeline must forward EX/MEM and MEM/WB results.
#              -> single-cycle is unaffected.
#
#   Section B: load-use hazard
#              -> pipeline cannot forward in the same cycle, must stall 1 cycle.
#              -> single-cycle is unaffected.
#
#   Section C: control hazard (branch mispredict on forward-jump)
#              -> our BTFNT predictor predicts forward-jump as not-taken;
#                 this branch is actually taken, so pipeline must flush 2 stages.
#              -> single-cycle just redirects PC, no flush penalty.
#
# Result observation points in dmem:
#   dmem[0x200] = 25     (Section A success)
#   dmem[0x204] = 32     (Section B success)
#   dmem[0x208] = 100    (Section C: branch taken to skip, then sw at skip)
#   dmem[0x20C] = 0      (Section C: shadow instr must NOT execute; reset value 0)
#
# All four asserts pass <=> all three hazards correctly handled.

    .section .text
    .globl _start

_start:
# =============================================================
# Section A: RAW data hazards
# Each add reads what the previous add just wrote.
# =============================================================
    addi  x1, x0, 5            # x1 = 5
    add   x2, x1, x1           # x2 = 10  ← RAW on x1 (EX -> EX forward)
    add   x3, x2, x1           # x3 = 15  ← RAW on x2
    add   x4, x3, x2           # x4 = 25  ← RAW on x3 and x2
    sw    x4, 0x200(x0)        # dmem[0x200] = 25

# =============================================================
# Section B: load-use hazard
# A load is immediately followed by a use of its rd.
# Pipeline MUST stall 1 cycle because load data is not ready
# until end of MEM stage; forwarding cannot bridge.
# =============================================================
    addi  x5, x0, 256          # x5 = 0x100 (data base)
    sw    x4, 0(x5)            # dmem[0x100] = 25 (set up data)
    lw    x10, 0(x5)           # x10 = 25  ← load
    addi  x11, x10, 7          # x11 = 32  ← load-use! must stall
    sw    x11, 0x204(x0)       # dmem[0x204] = 32

# =============================================================
# Section C: control hazard (forward branch, actually taken)
# BTFNT predicts forward branches NOT-taken; this one IS taken,
# so pipeline mispredicts and flushes the 2 shadow instructions.
# =============================================================
    addi  x12, x0, 1
    addi  x13, x0, 2
    bne   x12, x13, skip       # 1 != 2 -> taken; predictor said not-taken
    addi  x14, x0, 999         # SHADOW 1: must be flushed
    sw    x14, 0x20C(x0)       # SHADOW 2: must be flushed (dmem[0x20C] stays 0)

skip:
    addi  x15, x0, 100
    sw    x15, 0x208(x0)       # dmem[0x208] = 100

done:
    jal   x0, done             # spin forever (don't let PC walk past results)

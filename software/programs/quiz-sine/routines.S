// SPDX-License-Identifier: MIT
// quiz-sine: write the routines of Problem D of the quiz here, in RV32I
// assembly. The contracts are in quiz-sine.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// The harness gives no table: the coefficients A, B and C of quiz_sinq are yours
// to derive and to place (quiz-sine.h says how), and so is Q = 1024.
// Every routine below returns zeros, so every check fails until you replace it.

    .text

    .globl quiz_f32_to_bf16
    .type quiz_f32_to_bf16, @function
quiz_f32_to_bf16:               # a0 = the BF16 pattern of the binary32 pattern a0 (no NaN)
    srli    t0, a0, 16          # t0 = u >> 16
    andi    t0, t0, 1           # t0 = LSB of kept part (tie-to-even)
    li      t1, 0x7FFF          # rounding bias
    add     t0, t0, t1          # t0 = 0x7FFF + ((u >> 16) & 1)
    add     a0, a0, t0          # u + rounding bias
    srli    a0, a0, 16          # drop low 16 bits (upper 16 bits are 0)
    ret
    .size quiz_f32_to_bf16, .-quiz_f32_to_bf16

    .globl quiz_fold
    .type quiz_fold, @function
quiz_fold:                      # a0 = r (0 to Q), a1 = 1 when the sine of the angle a0 is negative
    srli    a1, a0, 11
    andi    a1, a1, 1           # a1 = neg = bit 11 of angle
    li      t0, 0x7FF
    and     a0, a0, t0          # a0 = p = angle & 0x7FF (angle mod 2Q)
    li      t1, 1024            # Q = 1024
    bleu    a0, t1, 1f          # if p <= Q, r = p
    li      t2, 2048            # 2Q = 2048
    sub     a0, t2, a0          # r = 2Q - p
1:
    ret
    .size quiz_fold, .-quiz_fold

    .globl quiz_mulq15
    .type quiz_mulq15, @function
quiz_mulq15:                    # a0 = (a0 * a1) >> 15, unsigned, the product below 2^32
    li      t0, 0               # acc = 0
    beqz    a1, 2f
1:
    andi    t1, a1, 1
    beqz    t1, 3f
    add     t0, t0, a0          # if (y & 1) acc += x
3:
    slli    a0, a0, 1           # x <<= 1
    srli    a1, a1, 1           # y >>= 1
    bnez    a1, 1b
2:
    srli    a0, t0, 15          # return acc >> 15
    ret
    .size quiz_mulq15, .-quiz_mulq15

    .globl quiz_sinq
    .type quiz_sinq, @function
quiz_sinq:                      # a0 = P(x / Q) in Q15, x = a0 from 0 to Q
    addi    sp, sp, -16
    sw      ra, 12(sp)
    sw      s0, 8(sp)
    sw      s1, 4(sp)

    slli    s0, a0, 5           # s0 = u = x << 5

    # u2 = (u * u) >> 15
    mv      a0, s0
    mv      a1, s0
    jal     ra, quiz_mulq15
    mv      s1, a0              # s1 = u2

    # t = B - ((C * u2) >> 15)
    li      a0, 2269            # C = 2269
    mv      a1, s1              # u2
    jal     ra, quiz_mulq15
    li      t0, 20922           # B = 20922
    sub     a1, t0, a0          # a1 = t

    # t = A - ((u2 * t) >> 15)
    mv      a0, s1              # u2
    jal     ra, quiz_mulq15
    li      t0, 51421           # A = 51421
    sub     a1, t0, a0          # a1 = t

    # p = (u * t) >> 15
    mv      a0, s0              # u
    jal     ra, quiz_mulq15     # a0 = p

    lw      s1, 4(sp)
    lw      s0, 8(sp)
    lw      ra, 12(sp)
    addi    sp, sp, 16
    ret
    .size quiz_sinq, .-quiz_sinq

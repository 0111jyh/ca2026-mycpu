// SPDX-License-Identifier: MIT
// quiz-arith: write the routines of Problem C of the quiz here, in RV32I
// assembly. The contracts are in quiz-arith.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// Every routine below returns zeros, so every check fails until you replace it.

    .text

    .globl quiz_mulu
    .type quiz_mulu, @function
quiz_mulu:                      # a0 = a * b modulo 2^32, a = a0, b = a1
    mv      t0, a0              # t0 = multiplicand (a)
    li      a0, 0               # a0 = accumulator
    beqz    a1, 2f
1:
    andi    t1, a1, 1
    beqz    t1, 3f
    add     a0, a0, t0
3:
    slli    t0, t0, 1
    srli    a1, a1, 1
    bnez    a1, 1b
2:
    ret
    .size quiz_mulu, .-quiz_mulu

    .globl quiz_qmul15
    .type quiz_qmul15, @function
quiz_qmul15:                    # a0 = a * b in Q15, rounded, a tie away from zero
    xor     t2, a0, a1          # sign of result in bit 31
    bgez    a0, 1f
    neg     a0, a0              # a0 = |a|
1:
    bgez    a1, 2f
    neg     a1, a1              # a1 = |b|
2:
    mv      t0, a0              # t0 = |a|
    li      a0, 0               # a0 = unsigned product (<= 2^30)
    beqz    a1, 5f
3:
    andi    t1, a1, 1
    beqz    t1, 4f
    add     a0, a0, t0
4:
    slli    t0, t0, 1
    srli    a1, a1, 1
    bnez    a1, 3b
5:
    lui     t1, 4               # t1 = 0x4000 (1 << 14)
    add     a0, a0, t1          # tie rounds away from zero
    srli    a0, a0, 15
    bgez    t2, 6f
    neg     a0, a0
6:
    ret
    .size quiz_qmul15, .-quiz_qmul15

    .globl quiz_udivmod
    .type quiz_udivmod, @function
quiz_udivmod:                   # a0 = n / d, a1 = n % d (unsigned, d != 0)
    mv      t0, a0              # t0 = n (shifts left; quotient fills LSBs)
    li      t1, 0               # t1 = remainder
    li      t2, 32              # t2 = loop count
1:
    srli    t3, t0, 31          # next MSB of n
    slli    t0, t0, 1
    slli    t1, t1, 1
    or      t1, t1, t3
    bltu    t1, a1, 2f
    sub     t1, t1, a1
    ori     t0, t0, 1
2:
    addi    t2, t2, -1
    bnez    t2, 1b
    mv      a0, t0              # a0 = quotient
    mv      a1, t1              # a1 = remainder
    ret
    .size quiz_udivmod, .-quiz_udivmod

    .globl quiz_isqrt
    .type quiz_isqrt, @function
quiz_isqrt:                     # a0 = floor(sqrt(x)), a1 = x - a0 * a0
    mv      t0, a0              # t0 = x (becomes remainder)
    li      t1, 0               # t1 = res
    lui     t2, 0x40000         # t2 = bit = 1 << 30
1:
    bgeu    t0, t2, 2f          # find highest power-of-4 <= x
    srli    t2, t2, 2
    bnez    t2, 1b
    li      a0, 0
    mv      a1, t0
    ret
2:
    add     t3, t1, t2          # t3 = res + bit
    srli    t1, t1, 1           # res >>= 1
    bltu    t0, t3, 3f
    sub     t0, t0, t3          # x -= res_old + bit
    add     t1, t1, t2          # res = (res_old >> 1) + bit
3:
    srli    t2, t2, 2           # bit >>= 2
    bnez    t2, 2b
    mv      a0, t1              # a0 = floor(sqrt(x))
    mv      a1, t0              # a1 = x - a0 * a0
    ret
    .size quiz_isqrt, .-quiz_isqrt

    .globl quiz_smin
    .type quiz_smin, @function
quiz_smin:                      # a0 = the smaller of a0 and a1 (signed)
    slt     t0, a1, a0          # t0 = (a1 < a0) ? 1 : 0
    sub     t1, a1, a0          # t1 = a1 - a0
    neg     t0, t0              # t0 = (a1 < a0) ? 0xFFFFFFFF : 0
    and     t1, t1, t0
    add     a0, a0, t1
    ret
    .size quiz_smin, .-quiz_smin

    .globl quiz_clz5
    .type quiz_clz5, @function
quiz_clz5:                      # a0 = the leading zeros of a0 (a0 != 0)
    li      t0, 0               # t0 = count
    srli    t1, a0, 16
    bnez    t1, 1f
    addi    t0, t0, 16
    slli    a0, a0, 16
1:
    srli    t1, a0, 24
    bnez    t1, 2f
    addi    t0, t0, 8
    slli    a0, a0, 8
2:
    srli    t1, a0, 28
    bnez    t1, 3f
    addi    t0, t0, 4
    slli    a0, a0, 4
3:
    srli    t1, a0, 30
    bnez    t1, 4f
    addi    t0, t0, 2
    slli    a0, a0, 2
4:
    srli    t1, a0, 31
    bnez    t1, 5f
    addi    t0, t0, 1
5:
    mv      a0, t0
    ret
    .size quiz_clz5, .-quiz_clz5

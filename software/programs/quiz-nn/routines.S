// SPDX-License-Identifier: MIT
// quiz-nn: write the routines of Problem E of the quiz here, in RV32I assembly.
// The contracts are in quiz-nn.h; the checks in main.c say what each routine
// must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// quiz_states (the array of states) is defined by main.c: use
// lui/addi with %hi(quiz_states) and %lo(quiz_states). The tables of the network
// come in through the pointer in a1 of quiz_net.
// Every routine below returns zeros, so every check fails until you replace it.

    .text

    .globl quiz_rank
    .type quiz_rank, @function
quiz_rank:                      # a0 = p * 1197 + o, p = a0, o = a1
    slli    t0, a0, 6           # t0 = 64 * p
    sub     t0, t0, a0          # t0 = 63 * p
    slli    t1, t0, 4           # t1 = 16 * 63 * p = 1008 * p
    slli    t2, t0, 1           # t2 = 2 * 63 * p  = 126 * p
    add     t0, t0, t1          # t0 = 1071 * p
    add     t0, t0, t2          # t0 = 1197 * p
    add     a0, t0, a1          # a0 = 1197 * p + o
    ret
    .size quiz_rank, .-quiz_rank

    .globl quiz_slot
    .type quiz_slot, @function
quiz_slot:                      # a0 = quiz_states + 130 * i, i = a0
    slli    t0, a0, 7           # t0 = 128 * i
    slli    t1, a0, 2           # t1 = 4 * i
    slli    t2, a0, 1           # t2 = 2 * i
    add     t0, t0, t1          # t0 = 132 * i
    sub     t0, t0, t2          # t0 = 130 * i
    lui     t1, %hi(quiz_states)
    addi    t1, t1, %lo(quiz_states)
    add     a0, t1, t0
    ret
    .size quiz_slot, .-quiz_slot

    .globl quiz_state_copy
    .type quiz_state_copy, @function
quiz_state_copy:                # element dst = element src, dst = a0, src = a1 (even)
    lui     t2, %hi(quiz_states)
    addi    t2, t2, %lo(quiz_states)

    # dst offset = 130 * dst
    slli    t0, a0, 7
    slli    t1, a0, 2
    add     t0, t0, t1
    slli    t1, a0, 1
    sub     t0, t0, t1
    add     a0, t2, t0          # a0 = &quiz_states[dst * 130]

    # src offset = 130 * src
    slli    t0, a1, 7
    slli    t1, a1, 2
    add     t0, t0, t1
    slli    t1, a1, 1
    sub     t0, t0, t1
    add     a1, t2, t0          # a1 = &quiz_states[src * 130]

    beq     a0, a1, 2f          # skip if dst == src

    li      t0, 32              # 32 words = 128 bytes
1:
    lw      t1, 0(a1)
    sw      t1, 0(a0)
    addi    a1, a1, 4
    addi    a0, a0, 4
    addi    t0, t0, -1
    bnez    t0, 1b

    lh      t1, 0(a1)           # last 2 bytes (halfword)
    sh      t1, 0(a0)
2:
    ret
    .size quiz_state_copy, .-quiz_state_copy

    .globl quiz_mul16
    .type quiz_mul16, @function
quiz_mul16:                     # a0 = a * b, a = a0, b = a1 from -4096 to 4096
    bgez    a1, 1f
    neg     a0, a0              # make b non-negative
    neg     a1, a1
1:
    li      t0, 0               # acc = 0
    beqz    a1, 4f
2:
    andi    t1, a1, 1
    beqz    t1, 3f
    add     t0, t0, a0
3:
    slli    a0, a0, 1
    srli    a1, a1, 1
    bnez    a1, 2b
4:
    mv      a0, t0
    ret
    .size quiz_mul16, .-quiz_mul16

    .globl quiz_net
    .type quiz_net, @function
quiz_net:                       # a0 = the sine of u in Q4.12, u = a0, tables at a1
    addi    sp, sp, -24
    sw      ra, 20(sp)
    sw      s0, 16(sp)
    sw      s1, 12(sp)
    sw      s2, 8(sp)
    sw      s3, 4(sp)
    sw      s4, 0(sp)

    mv      s0, a0              # s0 = u (Q4.12)
    mv      s1, a1              # s1 = p (pointer to 58 halfwords)
    lh      s2, 48(s1)          # s2 = B2
    slli    s2, s2, 12          # s2 = acc = B2 * 4096
    li      s3, 0               # s3 = i = 0..7

net_loop:
    slli    t0, s3, 1           # byte offset = i * 2
    add     t1, s1, t0

    # z = ((W[i] * u) >> 12) + B[i]
    lh      a0, 0(t1)           # W[i]
    mv      a1, s0              # u
    jal     ra, quiz_mul16
    srai    a0, a0, 12
    slli    t0, s3, 1
    add     t1, s1, t0
    lh      t2, 16(t1)          # B[i]
    add     t0, a0, t2          # t0 = z (Q4.12)

    # h = ref_act(z, p + 25)
    li      t1, 16384
    add     t0, t0, t1          # t = z + 16384
    bgez    t0, 1f
    li      t0, 0               # if (t < 0) t = 0
1:
    li      t1, 32767
    ble     t0, t1, 2f
    mv      t0, t1              # if (t > 32767) t = 32767
2:
    srai    t1, t0, 10          # i = t >> 10 (0..31)
    andi    t2, t0, 1023        # f = t & 1023
    slli    t1, t1, 1
    add     t1, s1, t1
    lh      s4, 50(t1)          # s4 = TAB[i]
    lh      t4, 52(t1)          # t4 = TAB[i+1]
    sub     a0, t4, s4          # diff = TAB[i+1] - TAB[i]
    mv      a1, t2              # f
    jal     ra, quiz_mul16      # diff * f
    srai    a0, a0, 10          # (diff * f) >> 10
    add     s4, s4, a0          # h = TAB[i] + ((diff * f) >> 10)

net_accum:
    # acc += V[i] * h (shift >> 12 at the very end)
    slli    t0, s3, 1
    add     t1, s1, t0
    lh      a0, 32(t1)          # V[i]
    mv      a1, s4              # h
    jal     ra, quiz_mul16
    add     s2, s2, a0          # acc += V[i] * h

    addi    s3, s3, 1
    li      t0, 8
    blt     s3, t0, net_loop

    srai    a0, s2, 12          # return acc >> 12

    lw      s4, 0(sp)
    lw      s3, 4(sp)
    lw      s2, 8(sp)
    lw      s1, 12(sp)
    lw      s0, 16(sp)
    lw      ra, 20(sp)
    addi    sp, sp, 24
    ret
    .size quiz_net, .-quiz_net

    .globl quiz_dfs
    .type quiz_dfs, @function
quiz_dfs:                       # a0 = sum over m = n..0 of (x ^ m), n = a0, x = a1
    beqz    a0, dfs_base

    addi    sp, sp, -16
    sw      ra, 12(sp)
    sw      s0, 8(sp)

    xor     s0, a1, a0          # s0 = x ^ n
    addi    a0, a0, -1          # n - 1
    jal     ra, quiz_dfs        # a0 = quiz_dfs(n - 1, x)
    add     a0, a0, s0          # a0 += (x ^ n)

    lw      s0, 8(sp)
    lw      ra, 12(sp)
    addi    sp, sp, 16
    ret
    .size quiz_dfs, .-quiz_dfs

dfs_base:
    mv      a0, a1              # quiz_dfs(0, x) = x
    ret
    .size quiz_dfs, .-quiz_dfs

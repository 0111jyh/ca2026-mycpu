// SPDX-License-Identifier: MIT
// quiz-enc: write the instruction builders of Problem A of the quiz here, in RV32I
// assembly. The contracts are in quiz-enc.h; the checks in main.c say what each
// routine must return, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); the arguments are in a0, a1, ... and the word comes back in a0; s0 to
// s11 and sp must come back as they were; a routine may call another one of this file.
// Every routine below returns zero, so every check fails until you replace it.

    .text

    .globl quiz_mk_i
    .type quiz_mk_i, @function
quiz_mk_i:                      # a0 = opcode, a1 = funct3, a2 = rd, a3 = rs1, a4 = imm (12 bits)
    slli    a1, a1, 12          # w[14:12] = funct3
    slli    a2, a2, 7           # w[11:7]  = rd
    slli    a3, a3, 15          # w[19:15] = rs1
    slli    a4, a4, 20          # w[31:20] = imm[11:0] (drops bits 31:12)
    or      a0, a0, a1
    or      a2, a2, a3
    or      a0, a0, a4
    or      a0, a0, a2
    ret
    .size quiz_mk_i, .-quiz_mk_i

    .globl quiz_mk_s
    .type quiz_mk_s, @function
quiz_mk_s:                      # a0 = funct3, a1 = rs1, a2 = rs2, a3 = imm (-2048 to 2047)
    andi    t0, a3, -32         # t0[31:5] = imm[31:5], t0[4:0] = 0
    andi    a3, a3, 0x1f        # a3 = imm[4:0]
    or      a2, a2, t0          # pack imm[11:5] above rs2
    slli    a0, a0, 12          # w[14:12] = funct3
    slli    a1, a1, 15          # w[19:15] = rs1
    slli    a2, a2, 20          # w[31:25] = imm[11:5], w[24:20] = rs2 (drops bits 31:12)
    slli    a3, a3, 7           # w[11:7]  = imm[4:0]
    or      a0, a0, a1
    or      a2, a2, a3
    or      a0, a0, a2
    ori     a0, a0, 0x23        # w[6:0] = STORE (0x23)
    ret
    .size quiz_mk_s, .-quiz_mk_s

    .globl quiz_mk_b
    .type quiz_mk_b, @function
quiz_mk_b:                      # a0 = funct3, a1 = rs1, a2 = rs2, a3 = off (even, -4096 to 4094)
    andi    t0, a3, 0x7e0       # t0[10:5] = off[10:5]
    or      a2, a2, t0          # pack off[10:5] above rs2
    slli    a2, a2, 20          # w[30:25] = off[10:5], w[24:20] = rs2
    srli    t0, a3, 12          # t0[0] = off[12]
    slli    t0, t0, 31          # w[31] = off[12], rest 0
    srli    t1, a3, 11          # t1[0] = off[11]
    andi    t1, t1, 1           # isolate off[11]
    andi    a3, a3, 0x1e        # a3[4:1] = off[4:1] (drops off[0])
    or      a3, a3, t1          # pack off[4:1] above off[11]
    slli    a3, a3, 7           # w[11:8] = off[4:1], w[7] = off[11]
    slli    a0, a0, 12          # w[14:12] = funct3
    slli    a1, a1, 15          # w[19:15] = rs1
    or      a2, a2, t0
    or      a0, a0, a1
    or      a2, a2, a3
    or      a0, a0, a2
    ori     a0, a0, 0x63        # w[6:0] = BRANCH (0x63)
    ret
    .size quiz_mk_b, .-quiz_mk_b

    .globl quiz_mk_j
    .type quiz_mk_j, @function
quiz_mk_j:                      # a0 = rd, a1 = off (even, -1048576 to 1048574)
    srli    t0, a1, 20          # t0[0] = off[20]
    slli    t0, t0, 31          # w[31] = off[20], rest 0
    andi    t1, a1, 0x7fe       # t1[10:1] = off[10:1] (drops off[0])
    srli    t2, a1, 11          # t2[0] = off[11]
    andi    t2, t2, 1           # isolate off[11]
    or      t1, t1, t2          # pack off[10:1] above off[11]
    slli    t1, t1, 20          # w[30:21] = off[10:1], w[20] = off[11]
    lui     t2, 0xff            # t2 = 0x000ff000
    and     a1, a1, t2          # w[19:12] = off[19:12], rest 0
    slli    a0, a0, 7           # w[11:7] = rd
    or      t0, t0, t1
    or      a0, a0, a1
    or      a0, a0, t0
    ori     a0, a0, 0x6f        # w[6:0] = JAL (0x6F)
    ret
    .size quiz_mk_j, .-quiz_mk_j

    .globl quiz_mk_u
    .type quiz_mk_u, @function
quiz_mk_u:                      # a0 = opcode (lui 0x37, auipc 0x17), a1 = rd, a2 = imm20
    slli    a1, a1, 7           # w[11:7]  = rd
    slli    a2, a2, 12          # w[31:12] = imm20[19:0] (drops bits 31:20)
    or      a0, a0, a1
    or      a0, a0, a2
    ret
    .size quiz_mk_u, .-quiz_mk_u

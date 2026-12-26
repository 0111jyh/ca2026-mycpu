// T4.Q3: Serialization of csrr mcycle in a loop across Stall, Forward,
// EarlyBranch
#include <mmio.h>
#include <stdint.h>
#include <stdio.h>

#define ZICSR_ON ".option push\n.option arch, +zicsr\n"
#define ZICSR_OFF "\n.option pop"
#define CSRR(csr)                                                         \
    ({                                                                    \
        uint32_t v_;                                                      \
        __asm__ volatile(ZICSR_ON "csrr %0, " #csr ZICSR_OFF : "=r"(v_)); \
        v_;                                                               \
    })
#define CSRW(csr, v) \
    __asm__ volatile(ZICSR_ON "csrw " #csr ", %0" ZICSR_OFF : : "r"(v))
#define INHIBIT_ALL 0x7fdu

int main(void)
{
    uint32_t sum = 0;
    uint32_t n = 64;

    CSRW(mcountinhibit, INHIBIT_ALL);
    CSRW(mhpmevent3, HPM_EVENT_DIVIDER_BUSY);
    CSRW(mhpmevent4, HPM_EVENT_TAKEN_BRANCH);
    CSRW(mhpmevent5, HPM_EVENT_TRAP_TAKEN);
    CSRW(mhpmevent6, HPM_EVENT_LOAD_USE_STALL);
    CSRW(mhpmevent7, HPM_EVENT_FLUSH_BUBBLE);
    CSRW(mhpmevent8, HPM_EVENT_INSTRUCTION_WAIT);
    CSRW(mhpmevent9, HPM_EVENT_DATA_WAIT);
    CSRW(mhpmevent10, HPM_EVENT_OTHER);
    CSRW(mcycle, 0);
    CSRW(minstret, 0);
    CSRW(mhpmcounter3, 0);
    CSRW(mhpmcounter4, 0);
    CSRW(mhpmcounter5, 0);
    CSRW(mhpmcounter6, 0);
    CSRW(mhpmcounter7, 0);
    CSRW(mhpmcounter8, 0);
    CSRW(mhpmcounter9, 0);
    CSRW(mhpmcounter10, 0);
    CSRW(mcountinhibit, 0);

    __asm__ volatile(ZICSR_ON
                     "1:\n\t"
                     "csrr a0, mcycle\n\t"
                     "add  %0, %0, a0\n\t"
                     "addi %1, %1, -1\n\t"
                     "bnez %1, 1b\n\t" ZICSR_OFF
                     : "+r"(sum), "+r"(n)
                     :
                     : "a0");

    CSRW(mcountinhibit, INHIBIT_ALL);
    uint32_t cyc = CSRR(mcycle);
    uint32_t ir = CSRR(minstret);
    uint32_t h1 = CSRR(mhpmcounter3);
    uint32_t h2 = CSRR(mhpmcounter4);
    uint32_t h3 = CSRR(mhpmcounter5);
    uint32_t h4 = CSRR(mhpmcounter6);
    uint32_t h5 = CSRR(mhpmcounter7);
    uint32_t h6 = CSRR(mhpmcounter8);
    uint32_t h7 = CSRR(mhpmcounter9);
    uint32_t h8 = CSRR(mhpmcounter10);

    printf("perf: sum=%08x\n", (unsigned) sum);
    printf(
        "perf: mcycle=%u minstret=%u hpm1=%u hpm2=%u hpm3=%u hpm4=%u hpm5=%u "
        "hpm6=%u hpm7=%u hpm8=%u\n",
        (unsigned) cyc, (unsigned) ir, (unsigned) h1, (unsigned) h2,
        (unsigned) h3, (unsigned) h4, (unsigned) h5, (unsigned) h6,
        (unsigned) h7, (unsigned) h8);
    int exact = (cyc - ir) == (h1 + h4 + h5 + h6 + h7 + h8);
    printf("partition: %s\n", exact ? "exact" : "mismatch");
    return exact ? 0 : 1;
}

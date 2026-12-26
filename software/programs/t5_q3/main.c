// T5.Q3: Device register store (VGA palette entry) vs RAM store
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

#define N_STORES 64u

static volatile uint32_t ram_sink = 0;

static void measure_store_loop(const char *name, volatile uint32_t *dst)
{
    uint32_t n = N_STORES;
    uint32_t val = 0x00112233u;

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

    __asm__ volatile(
        "1:\n\t"
        "sw   %1, 0(%2)\n\t"
        "addi %0, %0, -1\n\t"
        "bnez %0, 1b\n\t"
        : "+r"(n)
        : "r"(val), "r"(dst)
        : "memory");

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

    int exact = (cyc - ir) == (h1 + h4 + h5 + h6 + h7 + h8);
    printf(
        "perf: %s n=%u mcycle=%u minstret=%u hpm2=%u hpm4=%u hpm5=%u hpm6=%u "
        "hpm7=%u hpm8=%u\n",
        name, (unsigned) N_STORES, (unsigned) cyc, (unsigned) ir, (unsigned) h2,
        (unsigned) h4, (unsigned) h5, (unsigned) h6, (unsigned) h7,
        (unsigned) h8);
    printf("%s partition: %s\n", name, exact ? "exact" : "mismatch");
}

int main(void)
{
    volatile uint32_t *vga_pal0 =
        (volatile uint32_t *) (uintptr_t) (VGA_BASE + VGA_PALETTE);
    measure_store_loop("vga_palette", vga_pal0);
    measure_store_loop("ram", &ram_sink);

    uint32_t vga_rb = *vga_pal0;
    uint32_t ram_rb = ram_sink;
    printf("readback: vga=%08x ram=%08x\n", (unsigned) vga_rb,
           (unsigned) ram_rb);
    return (vga_rb == 0x00112233u && ram_rb == 0x00112233u) ? 0 : 1;
}

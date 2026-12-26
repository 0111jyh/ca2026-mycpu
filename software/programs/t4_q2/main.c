// T4.Q2: ALU-load (address) hazard sequence across Stall, Forward, EarlyBranch
#include <stdint.h>
#include <stdio.h>

static volatile uint32_t buf[4] = {0x11111111u, 0x22222222u, 0x33333333u,
                                   0x44444444u};

int main(void)
{
    uint32_t base = (uint32_t) (uintptr_t) buf;
    uint32_t acc = 0;

    for (int i = 0; i < 64; i++) {
        uint32_t v;
        __asm__ volatile(
            "add a1, %1, %2\n\t"
            "lw  s0, 0(a1)\n\t"
            "mv  %0, s0\n\t"
            : "=r"(v)
            : "r"(base), "r"(0)
            : "a1", "s0");
        acc += v;
    }
    printf("q2: %08x\n", (unsigned) acc);
    return 0;
}

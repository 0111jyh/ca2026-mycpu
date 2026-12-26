# T3.Q1 — Measurement Results

## 1. Experimental Configuration

- Program: `irqtrap_custom`
- Architecture: `rv32im_zicsr`
- `PERIOD`: `1000`
- `TICKS`: `6`
- Interrupt limit: `8`
- `DIV_LATENCY`: `34`
- `TICK_DIVISOR`: `1`
- Checksum iterations: `3000`
- Prediction commit: `927b069b018b034d2ea7448ed1883b4bae80bc2c`
- Prediction file: `notes/t3-q1.md`

The original prediction was committed and pushed before measurement and remains unchanged.

The checksum loop contains the following unsigned division:

```c
uint32_t d = (x & 0xffu) + 3u;
sum = (sum << 5 | sum >> 27) ^ ((x >> 9) / d);
```

Disassembly:

```text
0x80000250: divu a4, a4, a3
```

## 2. Experimental Commands

```bash
make -C software irqtrap_custom ARCH=rv32im_zicsr

make -C 3-csr-trap sim \
    ELF=../build/sw/mycpu/rv32im_zicsr/irqtrap_custom.elf \
    DIV_LATENCY=34 \
    TICK_DIVISOR=1 \
    SIM_ARGS="+retire-log=$HOME/mycpu_logs/t3/q1-retire.log"

make -C 3-csr-trap sim \
    ELF=../build/sw/mycpu/rv32im_zicsr/irqtrap_custom.elf \
    DIV_LATENCY=34 \
    TICK_DIVISOR=1 \
    SIM_ARGS="+trace=$HOME/mycpu_logs/t3/q1.fst"
```

Both simulations produced identical cycle and instruction counts.

## 3. Measured Results

Program output:

```text
checksum: d82d9b74
ticks: 6
wfi: 2 more ticks, woken at least twice
mie: 00000000, mip.MTIP: 1, bad causes: 0
perf: 6 of 8 ticks landed in the checksum
```

| Metric | Result |
|---|---:|
| Total cycles | 145548 |
| Total instret | 40550 |
| Non-retiring cycles | 104998 |
| Timer interrupts | 8 |
| Interrupts inside checksum | 6 |
| Interrupts after WFI | 2 |
| Completed full-latency divisions | 3030 |
| Interrupted divisions with lost stalls | 5 |
| Lost division stall cycles | 20 |
| WFI waiting cycles | 1950 |
| Trap entry cycles | 8 |
| Exit status | 0 |

## 4. Timer Match and Interrupt Evidence

Raw retire-log records of the first three timer interrupts (`grep 'trap=80000007' ~/mycpu_logs/t3/q1-retire.log | head -n 3`):

```text
pc=80000250 inst=00000000 next=80000044 rd=0 val=00000000 mem=- csr=- trap=80000007:00000000 halt=0 mip=00000080
pc=80000250 inst=00000000 next=80000044 rd=0 val=00000000 mem=- csr=- trap=80000007:00000000 halt=0 mip=00000080
pc=80000250 inst=00000000 next=80000044 rd=0 val=00000000 mem=- csr=- trap=80000007:00000000 halt=0 mip=00000080
```

The recorded CLINT timer reads satisfy:

```text
Read cycle - mtime = 1
mtimecmp = mtime + PERIOD
Timer match cycle = mtimecmp + 1
```

| Interrupt | `mtime` Read Cycle | `mtime` | `mtimecmp` | Match Cycle | Trap Cycle | Interrupted PC |
|---:|---:|---:|---:|---:|---:|---|
| 1 | 56 | 55 | 1055 | 1056 | 1056 | `0x80000250` |
| 2 | 1095 | 1094 | 2094 | 2095 | 2095 | `0x80000250` |
| 3 | 2134 | 2133 | 3133 | 3134 | 3134 | `0x80000250` |
| 4 | 3173 | 3172 | 4172 | 4173 | 4173 | `0x80000250` |
| 5 | 4212 | 4211 | 5211 | 5212 | 5212 | `0x80000250` |
| 6 | 5251 | 5250 | 6250 | 6251 | 6251 | `0x80000250` |
| 7 | 139998 | 139997 | 140997 | 140998 | 141000 | `0x800002ec` |
| 8 | 141036 | 141035 | 142035 | 142036 | 142038 | `0x800002ec` |

The first six interrupts preceded `divu a4, a4, a3`.

The handler reads `mtime` 39 cycles after trap entry during the checksum computation. Therefore, the observed interrupt interval is:

```text
1095 - 1056 = 39
39 + 1000 = 1039 cycles
```

The final two interrupts exhibit a two-cycle match-to-trap delay, consistent with WFI wake-up followed by global interrupt enable.

## 5. Interrupted Division Analysis

Interrupt 2 provides evidence of division cancellation and restart:

```text
cyc=2090: pc=8000024c inst=0097d713 next=80000250 rd=14 val=007568fa
cyc=2091..2094: idle 4
cyc=2095: pc=80000250 inst=00000000 next=80000044 trap=80000007:00000000 mip=00000080
...
cyc=2163: pc=800000d0 inst=30200073 next=80000250
cyc=2164..2197: idle 34
cyc=2198: pc=80000250 inst=02d75733 next=80000254 rd=14 val=000302b1
```

| Event | Cycles |
|---|---:|
| Lost division stalls | 4 |
| Restarted division stalls | 34 |
| Division retirement | 1 |
| Total execution after MRET | 35 |

The return PC and full execution latency indicate that the division restarted instead of resuming its partial state.

The first interrupt at the division PC had no recorded lost stall cycles. Interrupts 2–6 each lost four cycles.

Total lost cycles:

```text
0 + 4 + 4 + 4 + 4 + 4 = 20
```

## 6. Whole-Program Cycle Accounting

| Event | Calculation | Cycles |
|---|---|---:|
| Completed checksum divisions | 3000 × 34 | 102000 |
| Additional printf divisions | 30 × 34 | 1020 |
| Interrupted division stalls | 5 × 4 | 20 |
| WFI wait 1 | 985 | 985 |
| WFI wait 2 | 965 | 965 |
| Trap entries | 8 × 1 | 8 |
| **Total** | | **104998** |

Verification:

```text
cycles - instret
= 145548 - 40550
= 104998

Accounted cycles
= 102000 + 1020 + 20 + 985 + 965 + 8
= 104998

Residual = 0
```

All non-retiring cycles are accounted for. Retired trap handler instructions are already included in `instret`.

## 7. Prediction and Measurement Comparison

Original prediction: `notes/t3-q1.md` at commit `927b069`.

| Metric | Original Prediction | Measurement |
|---|---|---|
| Interrupts inside checksum | 6 | 6 |
| In-progress division interruptions | Approximately 4–5 | 5 with lost stalls |
| Division stalls after MRET | 34 | 34 |
| Total division cycles after MRET | 35 | 35 |
| Checksum division stall cycles | 102000 | 102000 |
| Trap entry cycles | 8 | 8 |
| WFI waiting cycles | Up to 1000 per wait | 985 and 965 |
| Additional printf divisions | Anticipated | 30 |

All six initial interrupts occurred at the division PC, but only five had accumulated stall cycles before preemption.

The measurements demonstrate precise interrupt handling, full division restart after MRET, and exact whole-program cycle accounting.

The original prediction remains unchanged.

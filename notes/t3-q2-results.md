# T3.Q2 — Measurement Results

## 1. Configuration

- Program: original `irqtrap` and `perf`
- `PERIOD`: `1500`
- `TICKS`: `6`
- `DIV_LATENCY`: `34`
- Assigned `TICK_DIVISOR`: `2`
- Prediction commit: `6612aa2152c8cf5f3b65e55edb2c221cd0105f12`

The prediction gate confirmed that `notes/t3-q2.md` was committed and pushed before simulation.

## 2. Experimental Commands

```bash
make -C 3-csr-trap verilator TICK_DIVISOR=2

for p in irqtrap perf; do
  make -C 3-csr-trap sim \
    ELF=../build/sw/mycpu/rv32im_zicsr/$p.elf \
    DIV_LATENCY=34 TICK_DIVISOR=2 \
    SIM_ARGS="+retire-log=$HOME/mycpu_logs/t3/q2-$p-retire.log"
done

make -C 3-csr-trap cosim-programs TICK_DIVISOR=2
```

## 3. Prediction and Measurement

| Metric | `DIV=1` | Prediction | `DIV=2` | Error |
|---|---:|---:|---:|---:|
| `irqtrap` cycles | 35528 | 38528 | 38527 | −1 |
| `irqtrap` instret | 31550 | 31550 | 31550 | 0 |
| Interrupt interval | 1539 | 3039 | 3038 | −1 |
| WFI #1 | 1485 | 2985 | 2984 | −1 |
| WFI #2 | 1465 | 2965 | 2965 | 0 |
| Total WFI waits | 2950 | 5950 | 5949 | −1 |
| Division stalls | 1020 | 1020 | 1020 | 0 |
| Trap entries | 8 | 8 | 8 | 0 |
| `perf` cycles | 17028 | 17028 | 17028 | 0 |
| `perf` instret | 12846 | 12846 | 12846 | 0 |

The prediction error was one cycle (0.0026%), consistent with the predicted prescaler alignment tolerance.

## 4. Program Output and Timer Analysis

The `irqtrap` output remained unchanged:

```text
checksum: 88080046
ticks: 6
wfi: 2 more ticks, woken at least twice
mie: 00000000, mip.MTIP: 1, bad causes: 0
perf: 6 of 8 ticks landed in the checksum
```

The timer tick interval increased from one to two CPU cycles. With `PERIOD` unchanged, the nominal timer period increased from 1500 to 3000 CPU cycles.

The first six interrupts still occurred inside the checksum computation. The observed interrupt interval increased from 1539 to 3038 cycles.

Idle histogram:

```text
 1 idle 2965
 1 idle 2984
30 idle 34
```

WFI waiting cycles increased by 1499 and 1500 cycles, respectively. Division stalls and retired instruction counts remained unchanged.

## 5. Cycle Accounting

```text
cycles - instret = 38527 - 31550 = 6977

Division stalls = 30 × 34 = 1020
WFI waits       = 2984 + 2965 = 5949
Trap entries    = 8

1020 + 5949 + 8 = 6977
Residual = 0
```

The total execution cost increased by 2999 cycles, entirely attributable to additional WFI waiting cycles.

## 6. Golden Model Verification

Command:

```bash
make -C 3-csr-trap cosim-programs TICK_DIVISOR=2
```

Results:

| Program | Records | Cycles | Cycles without a record |
|---|---:|---:|---:|
| `irqtrap` | 31558 | 38527 | 6969 |
| `perf` | 12846 | 17028 | 4182 |

All 16 programs passed with zero reported mismatches. The other 14 programs retained their baseline cycle and record counts.

For `irqtrap`:

```text
31558 - 31550 = 8 trap records
6977 = 6969 + 8
```

The Makefile passes `--tick=$(TICK_DIVISOR)` to `RetireLogCheck`, configuring the golden CLINT model with the same timer divisor as the hardware. The checker also uses the recorded interrupt-pending information.

The fixed co-simulation program list does not include `irqtrap_custom`.

## 7. Conclusion

The measured cycle count differed from the original prediction by only one cycle. Increasing `TICK_DIVISOR` affected timer interrupt timing and WFI latency without changing the retired instruction count or division latency in the tested programs.

Cycle accounting had zero residual, and all 16 co-simulation programs agreed with the golden model.

The original prediction remains unchanged.

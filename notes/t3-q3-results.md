# T3.Q3 — Measurement Results

## 1. Experimental Configuration

- Program: `perf_custom`
- ISA: `rv32im_zicsr`
- `DIV_LATENCY`: `34`
- `TICK_DIVISOR`: `1`
- Prediction commit: `5caa0584a75f0286fb909c5f0d41d6f6637769d0`

The prediction was committed and pushed before simulation.

## 2. Custom Workload

The custom `work` function uses a volatile seed of `0x12345678u`, 16 loop iterations, runtime unsigned division, and conditional branches.

The measurement procedure follows `perf`: freeze counters, configure events, reset counters, release counters, execute `work`, freeze counters, and read results.

## 3. Experimental Commands

```bash
make -C software perf_custom ARCH=rv32im_zicsr

make -C 3-csr-trap verilator \
    DIV_LATENCY=34 TICK_DIVISOR=1

make -C 3-csr-trap sim \
    ELF=../build/sw/mycpu/rv32im_zicsr/perf_custom.elf \
    DIV_LATENCY=34 TICK_DIVISOR=1 \
    SIM_ARGS="+retire-log=$HOME/mycpu_logs/t3/q3-original-retire.log"
```

For Experiment B, insert `__asm__ volatile("nop");` before the final counter freeze, rebuild the program, and repeat the simulation with `q3-delayed-retire.log`.

## 4. Disassembly Comparison

Original:

```text
80000148: csrw mcountinhibit, a5
8000014c: jal  80000044 <work>
80000150: mv   a1, a0
80000154: csrw mcountinhibit, s0
80000158: csrr a5, mcycle
```

Delayed:

```text
80000148: csrw mcountinhibit, a5
8000014c: jal  80000044 <work>
80000150: mv   a1, a0
80000154: nop
80000158: csrw mcountinhibit, s0
8000015c: csrr a5, mcycle
```

The measurement window contains exactly one additional instruction in Experiment B.

## 5. Counter Measurements

| Counter | Predicted A | Measured A | Measured B | `B - A` |
|---|---:|---:|---:|---:|
| `mcycle` | 688 | 688 | 689 | +1 |
| `minstret` | 144 | 144 | 145 | +1 |
| `HPM1` | 544 | 544 | 544 | 0 |
| `HPM2` | 9 | 9 | 9 | 0 |
| `HPM3` | 0 | 0 | 0 | 0 |
| `HPM4` | 0 | 0 | 0 | 0 |
| `HPM5` | 0 | 0 | 0 | 0 |
| `HPM6` | 0 | 0 | 0 | 0 |
| `HPM7` | 0 | 0 | 0 | 0 |
| `HPM8` | 0 | 0 | 0 | 0 |

All ten original counter measurements and the delayed-freeze changes matched the prediction.

Original `work` result: `50e81063`.

## 6. Event 2 Verification

The static prediction counted:

- One function call.
- Seven taken conditional branches.
- One function return.

Total: **9** taken branches or jumps.

Both experiments measured `HPM2 = 9`.

## 7. Counter Partition Verification

The partition identity is:

```text
mcycle - minstret =
HPM1 + HPM4 + HPM5 + HPM6 + HPM7 + HPM8
```

Original:

```text
688 - 144 = 544
16 × 34 = 544
Residual = 0
```

Delayed:

```text
689 - 145 = 544
16 × 34 = 544
Residual = 0
```

`HPM2` and `HPM3` are occurrence events and are excluded from the partition.

## 8. Effect of Delaying the Freeze

The additional `nop` executes while `mcountinhibit` is zero. It retires normally in one cycle.

The final freeze instruction is still counted according to the previous inhibit value.

- `mcycle`: increases by one execution cycle.
- `minstret`: increases by one retired instruction.
- `HPM1`: unchanged because `nop` is not a division.
- `HPM2`: unchanged because `nop` is not a branch or jump.
- `HPM3`: unchanged because no trap occurs.
- `HPM4`–`7`: unchanged because no corresponding pipeline or memory wait occurs.
- `HPM8`: unchanged because `nop` introduces no non-retiring cycle.

## 9. Whole-Program Accounting

| Metric | Original | Delayed |
|---|---:|---:|
| Cycles | 13712 | 13713 |
| Instret | 11468 | 11469 |
| Division operations | 66 | 66 |
| Divider stalls | 2244 | 2244 |

Both retire logs contain 66 idle intervals of 34 cycles.

```text
Original: 13712 - 11468 = 2244
Delayed:  13713 - 11469 = 2244
66 × 34 = 2244
```

The measured `work` function accounts for 16 divisions, while `printf` accounts for the remaining 50 outside the measurement window.

## 10. Conclusion

Both experiments matched the original prediction. The event 2 count was exactly nine, and the partition identity had zero residual.

Delaying the final counter freeze by one `nop` increased `mcycle` and `minstret` by exactly one without changing any HPM event count.

The results demonstrate correct counter classification and measurement-window boundary behavior for the tested workload.

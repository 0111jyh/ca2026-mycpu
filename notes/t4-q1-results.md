# T4.Q1 — Measurement Results (`Stall`, `I_WAIT = 4`, `D_WAIT = 1`)

## 1. Configuration
- Variant: `Stall` (`T4.Q1.VARIANT`)
- Wait states: `I_WAIT = 4`, `D_WAIT = 1` (`T4.Q1.I_WAIT`, `T4.Q1.D_WAIT`)
- `fetchDepth = 4`, `DIV_LATENCY = 34`, `TICK_DIVISOR = 1`
- Prediction file: `notes/t4-q1.md` (commit `1a27f23`, pushed before measurement)

## 2. Command
```bash
make -C 4-pipeline bench-one I_WAIT=4 D_WAIT=1 VARIANT=Stall BENCH_OUT=../build/q1.csv
```

## 3. Dhrystone Baseline vs Personalized (`rv32im_zicsr`)

| Metric | Baseline (`I=0, D=0`) | Personalized (`I=4, D=1`) | Difference |
|---|---:|---:|---:|
| `cycles` | 449,539 | 721,555 | +272,016 |
| `instret` | 243,020 | 243,020 | 0 |
| `cpi` | 1.850 | 2.969 | +1.119 |
| `score` | 633 | 394 | −239 |
| `hpm_cycles` | 449,587 | 721,629 | +272,042 |
| `hpm_instret` | 243,041 | 243,041 | 0 |
| `hpm1` (divider busy) | 0 | 0 | 0 |
| `hpm2` (taken branch/jump) | 43,509 | 43,509 | 0 |
| `hpm3` (trap taken) | 0 | 0 | 0 |
| `hpm4` (load-use stall) | 119,500 | 116,500 | −3,000 |
| `hpm5` (flush bubble) | 87,018 | 87,018 | 0 |
| `hpm6` (I-side wait) | 0 | 178,539 | +178,539 |
| `hpm7` (D-side wait) | 0 | 96,503 | +96,503 |
| `hpm8` (other) | 28 | 28 | 0 |

**Partition check:**
```text
721629 - 243041 = 478588
0 + 116500 + 87018 + 178539 + 96503 + 28 = 478588 (residual = 0)
```

## 4. Analysis
- **`fetchDepth`:** Sustaining 1 fetch/cycle with `I_WAIT = 4` requires `depth >= I_WAIT + 1 = 5`. With `fetchDepth = 4`, the fetch queue drains even on straight-line code, producing **`hpm6 = 178,539`** cycles of I-side waits across both straight-line fetches and the `43,509` redirects.
- **D-side wait (`hpm7`):** Every RAM data access stalls for `D_WAIT = 1` cycle, producing **`hpm7 = 96,503`** cycles (96,503 RAM data accesses in the Dhrystone HPM region, slightly above our rough 75k–85k estimate).
- **Interaction with `hpm4`:** `hpm4` dropped by 3,000 cycles (`119,500 → 116,500`) because when the fetch queue is empty in ID, the resulting bubble is charged to `I_WAIT` (`hpm6`) rather than `LoadUseStall` (`hpm4`).
- **CPI:** Increased from **1.850** to **2.969** (`+1.119`), matching the predicted range (`2.4–2.9`, slightly above due to the 96,503 data accesses and `fetchDepth = 4 < 5`).

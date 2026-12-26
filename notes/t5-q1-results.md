# T5.Q1 — Measurement Results (`duremark`, `Stall` & `Forward`)

## 1. Configuration
- Benchmark: `duremark` (`rv32im_zicsr`, `DIV_LATENCY = 34`, `RAM_WAIT = 0`, `SYNC_READ = 1`)
- Assigned variant: `Stall` (also compared on `Forward` and `EarlyBranch`)
- Prediction commit: `bd0dd2d` (`notes/t5-q1.md`)
- Commands: `make -C 5-soc bench` (output in `build/bench/t5.csv`, copied to `~/mycpu_logs/t5/t5-final.csv`)

## 2. Prediction vs Measurement (`hpm_cycles`, `duremark`, `rv32im_zicsr`)

| Metric | T4 `Stall` | Predicted T5 `Stall` | Measured T5 `Stall` | T4 `Forward` | Predicted T5 `Forward` | Measured T5 `Forward` |
|---|---:|---:|---:|---:|---:|---:|
| `hpm_cycles` | 1,610,768 | 1.90M–2.07M | 2,060,871 | 1,264,448 | 1.54M–1.73M | 1,736,616 |
| `hpm_instret` | 921,147 | 921,147 | 921,147 | 921,147 | 921,147 | 921,147 |
| `hpm1` (Divider busy) | 0 | 0 | 0 | 0 | 0 | 0 |
| `hpm2` (Taken branch/jump) | 142,033 | 142,033 | 142,033 | 142,033 | 142,033 | 142,033 |
| `hpm3` (Trap taken) | 0 | 0 | 0 | 0 | 0 | 0 |
| `hpm4` (Data-hazard stall) | 405,503 | slightly lower | 383,438 | 59,183 | slightly lower | 59,183 |
| `hpm5` (Flush bubble) | 284,066 | 284,066 | 284,066 | 284,066 | 284,066 | 284,066 |
| `hpm6` (I-side wait) | 0 | ~142,033 | 142,033 | 0 | ~142,033 | 142,033 |
| `hpm7` (D-side wait) | 0 | ~275k–320k | 330,135 | 0 | ~275k–320k | 330,135 |
| `hpm8` (Other) | 52 | 52 | 52 | 52 | 52 | 52 |

## 3. Event-by-Event Difference Analysis
- **`Stall` (`+450,103` cycles vs T4):** `hpm6 = +142,033` (exactly `1 × hpm2`), `hpm7 = +330,135` (1 extra AXI cycle per RAM load/store), and `hpm4 = -22,065`. Check: `142,033 + 330,135 - 22,065 = 450,103`. The `hpm4` reduction occurs because in `Stall`, when a producer instruction stalls for 1 cycle on the AXI D-side (`hpm7`), the hazard wait for a dependent instruction in ID is partly absorbed into that `hpm7` cycle instead of adding an extra `hpm4` cycle.
- **`Forward` (`+472,168` cycles vs T4):** `hpm6 = +142,033`, `hpm7 = +330,135`, and `hpm4 = 0`, `hpm5 = 0`, `hpm8 = 0`. Check: `142,033 + 330,135 = 472,168` (exact).
- **`EarlyBranch` (`+460,752` cycles vs T4):** `hpm6 = +142,033`, `hpm7 = +330,135`, `hpm5 = -11,414`, `hpm8 = -2`.
- **HPM partition identity:** Verified exact (error = 0) on all 60/60 rows of `build/bench/t5.csv`.

# T5.Q2 — Measurement Results (`RAM_WAIT = 1`, `dhrystone`)

## 1. Configuration
- Personalized parameters: `RAM_WAIT = 1`, benchmark `dhrystone` (`rv32im_zicsr`, `Forward`, `SYNC_READ = 1`, `DIV_LATENCY = 34`)
- Prediction commit: `bd0dd2d` (`notes/t5-q2.md`)
- Commands:
  - `make -C 5-soc bench-one RAM_WAIT=1 BENCH_OUT=../build/q2.csv`
  - `./build/t5-forward-w1/Vsim +elf=build/sw/mycpu/rv32im_zicsr/dhrystone.elf +obs-trace=~/mycpu_logs/t5/q2-dhrystone-load.obs +obs-task=T5 +obs-variant=Forward+w1 +obs-start=25000 +obs-cycles=15000`
  - `./build/t5-forward-w1/Vsim +elf=build/sw/mycpu/rv32im_zicsr/dhrystone.elf +trace=~/mycpu_logs/t5/q2-dhrystone.fst +trace-start=20000`

## 2. Prediction vs Measurement (`dhrystone`, `Forward`)

| Metric | T5 `RAM_WAIT = 0` | Predicted `RAM_WAIT = 1` | Measured `RAM_WAIT = 1` | Delta (`w1 - w0`) |
|---|---:|---:|---:|---:|
| `cycles` | 481,545 | — | 687,058 | +205,513 |
| `cpi` | 1.982 | 2.7–3.2 | 2.827 | +0.845 |
| `score` (DMIPS/MHz*1000) | 590 | — | 414 | -176 |
| `hpm_cycles` | 481,599 | 650,000–770,000 | 687,128 | +205,529 |
| `hpm_instret` | 243,041 | 243,041 | 243,041 | 0 |
| `hpm1` (Divider busy) | 0 | 0 | 0 | 0 |
| `hpm2` (Taken branch/jump) | 43,509 | 43,509 | 43,509 | 0 |
| `hpm3` (Trap taken) | 0 | 0 | 0 | 0 |
| `hpm4` (Data-hazard stall) | 11,500 | 11,500 | 11,500 | 0 |
| `hpm5` (Flush bubble) | 87,018 | 87,018 | 87,018 | 0 |
| `hpm6` (I-side wait) | 43,509 | 120,000–240,000 | 152,540 | +109,031 |
| `hpm7` (D-side wait) | 96,503 | ~193,000 | 193,006 | +96,503 |
| `hpm8` (Other) | 28 | 28 | 23 | -5 |

## 3. HPM Partition Verification
- `hpm_cycles - hpm_instret = 687,128 - 243,041 = 444,087`
- `hpm1 + hpm4 + hpm5 + hpm6 + hpm7 + hpm8 = 0 + 11,500 + 87,018 + 152,540 + 193,006 + 23 = 444,087` (residual = 0)
- `hpm7` doubled from `96,503` to `193,006` (`2 × 96,503`), matching the prediction that every RAM load/store takes 2 wait cycles instead of 1.
- `hpm6` increased by `109,031` (`43,509 → 152,540`) because the remaining fetch wait states were overlapped behind `hpm7` (D-side waits) and `hpm5` (flush bubbles).

## 4. Cycle-by-Cycle Load AR/R Evidence (`0x800027e0 -> 0x80005170`)

Observed from `q2-dhrystone-load.obs` (`d_master.io.axi`):

| Cycle | AR Valid | AR Ready | AR Addr | R Valid | R Ready | R Data | R Resp | Event |
|---:|---:|---:|---|---:|---:|---|---|---|
| 32031 | 1 | 1 | `0x800027e0` | 0 | 1 | `0x00000000` | 3 | AR handshake |
| 32032 | 0 | 0 | `0x800027e0` | 0 | 1 | `0x80005170` | 0 | RAM wait state (`RAM_WAIT = 1`) |
| 32033 | 0 | 1 | `0x800027e0` | 1 | 1 | `0x80005170` | 0 | R handshake (2 cycles after AR) |

Compare with `RAM_WAIT = 0` (`p5-dhrystone.obs`): the exact same load (`0x800027e0 -> 0x80005170`) completes at cycles 21358–21359 (1 cycle AR to R).

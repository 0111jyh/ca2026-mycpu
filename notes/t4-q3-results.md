# T4.Q3 — Measurement Results (`csrr mcycle` Serialization)

## 1. Program & Setup
- Program: `software/programs/t4_q3/` (registered in `MANIFEST` as `t4_q3 privileged T4`)
- Loop (64 iterations): `csrr a0, mcycle; add sum, sum, a0; addi n, n, -1; bnez n, loop`
- Prediction file: `notes/t4-q3.md` (commit `1a27f23`, pushed before measurement)

## 2. Measured Counter Results Across Variants

| Variant | `mcycle` | `minstret` | CPI | `hpm1` | `hpm2` | `hpm4` (hazard) | `hpm5` (flush) | `hpm8` (other) | Partition Check |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| `Stall` | 646 | 258 | **2.504** | 0 | 63 | 128 | 126 | **134** | `388 == 388` |
| `Forward` | 518 | 258 | **2.008** | 0 | 63 | 0 | 126 | **134** | `260 == 260` |
| `EarlyBranch` | 582 | 258 | **2.256** | 0 | 63 | 64 | 63 | **197** | `324 == 324` |

(`hpm3 = hpm6 = hpm7 = 0` on all three variants.)

## 3. Analysis
- **Serialization (`hpm8`):** In `Stall` and `Forward`, each of the 64 `csrr` instructions (plus the final `csrw mcountinhibit, INHIBIT_ALL`) spends cycles held in ID by `serial_wait` and holding the younger `add` by `behind_serial`, totaling **`hpm8 = 134`**. In `EarlyBranch`, resolving `bnez` in ID adds 1 extra cycle per taken branch (`+63` cycles) to `serial_wait`, raising `hpm8` to **`197`**.
- **Not a load-use stall:** On `Forward`, **`hpm4 = 0`** even though `add` immediately reads `csrr`'s result `a0`. Because `behind_serial` holds `add` until `csrr` commits in MEM and enters WB (write-through), the waiting cycles are charged to `HpmEvents.Other` (`hpm8`), never `HpmEvents.LoadUseStall` (`hpm4`).
- **Branch handling:** `Stall` pays `64×2 = 128` hazard stalls (`addi→bnez`) and `63×2 = 126` flush bubbles (`bnez`). `Forward` eliminates the `128` hazard stalls. `EarlyBranch` halves `hpm5` (`126 → 63`) but adds `64` ID-branch operand stalls (`hpm4 = 64`) and `63` serialization cycles (`hpm8 = 197`).
- **Observed `sum`:** `Stall` `0x00005000`, `Forward` `0x00004040`, `EarlyBranch` `0x00004820` — reflecting the different hardware `mcycle` progression across variants.

## 4. Retire Log Trace (`Forward` vs `EarlyBranch`)

```text
Forward (8 cycles/iteration):
  cyc=146:      pc=800000f4 inst=fe079ae3 next=800000e8  (bnez, taken)
  cyc=147..148: idle 2                                   (2 flush bubbles -> hpm5)
  cyc=149:      pc=800000e8 inst=b0002573 rd=10 val=000d (csrr a0, mcycle)
  cyc=150..151: idle 2                                   (2 behind_serial bubbles -> hpm8)
  cyc=152:      pc=800000ec inst=00a585b3                (add)

EarlyBranch (9 cycles/iteration):
  cyc=150:      pc=800000f0 inst=fff78793                (addi)
  cyc=151:      idle 1                                   (1 ID-branch stall -> hpm4)
  cyc=152:      pc=800000f4 inst=fe079ae3 next=800000e8  (bnez, taken)
  cyc=153..154: idle 2                                   (1 flush bubble -> hpm5, 1 serial_wait bubble -> hpm8)
  cyc=155:      pc=800000e8 inst=b0002573 rd=10 val=0017 (csrr a0, mcycle)
  cyc=156..157: idle 2                                   (2 behind_serial bubbles -> hpm8)
```

*(Note: The `idle` counts and retired PCs/values above are observed directly in the retire logs; the breakdown of `idle 2` into `flush` vs `serial_wait` / `behind_serial` is derived from `CPU.scala` and matches the measured HPM counters exactly.)*

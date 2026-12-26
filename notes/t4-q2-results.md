# T4.Q2 — Measurement Results (`ALU-load (address)`)

## 1. Sequence & Setup
- Program: `software/programs/t4_q2/` (registered in `MANIFEST` as `t4_q2 user T4`)
- Sequence (`T4.Q2.SEQUENCE`): `add a1, a2, a5; lw s0, 0(a1)` inside a 64-iteration loop
- Prediction file: `notes/t4-q2.md` (commit `1a27f23`, pushed before measurement)
- Waveforms saved: `~/mycpu_logs/t4/q2-{Stall,Forward,EarlyBranch}.fst`

## 2. Whole-Program Summary

| Variant | `cycles` | `instret` | Predicted Stall (`add → lw`) | Measured Stall (`add → lw`) | Measured Flush |
|---|---:|---:|---:|---:|---:|
| `Stall` | 2,419 | 931 | 2 | **2** (`idle 2`) | **0** |
| `Forward` | 1,860 | 931 | 0 | **0** (no `idle`) | **0** |
| `EarlyBranch` | 1,737 | 931 | 0 | **0** (no `idle`) | **0** |

Output on all three variants: `q2: 44444440`.

## 3. Retire Log Evidence

**`Stall` (`idle 2` between `add` and `lw`):**
```text
pc=80000064 inst=00f605b3 next=80000068 rd=11 val=80001cc4 mem=- csr=- trap=- halt=0 mip=-
idle 2
pc=80000068 inst=0005a403 next=8000006c rd=8 val=11111111 mem=r:80001cc4:4:11111111 csr=- trap=- halt=0 mip=-
idle 2
pc=8000006c inst=00040793 next=80000070 rd=15 val=11111111 mem=- csr=- trap=- halt=0 mip=-
```

**`Forward` (0 stall between `add` and `lw`; `idle 1` is the subsequent `lw → mv` load-use stall):**
```text
pc=80000064 inst=00f605b3 next=80000068 rd=11 val=80001cc4 mem=- csr=- trap=- halt=0 mip=-
pc=80000068 inst=0005a403 next=8000006c rd=8 val=11111111 mem=r:80001cc4:4:11111111 csr=- trap=- halt=0 mip=-
idle 1
pc=8000006c inst=00040793 next=80000070 rd=15 val=11111111 mem=- csr=- trap=- halt=0 mip=-
```

**`EarlyBranch` (0 stall between `add` and `lw`; `idle 1` is the subsequent `lw → mv` load-use stall):**
```text
pc=80000064 inst=00f605b3 next=80000068 rd=11 val=80001cc4 mem=- csr=- trap=- halt=0 mip=-
pc=80000068 inst=0005a403 next=8000006c rd=8 val=11111111 mem=r:80001cc4:4:11111111 csr=- trap=- halt=0 mip=-
idle 1
pc=8000006c inst=00040793 next=80000070 rd=15 val=11111111 mem=- csr=- trap=- halt=0 mip=-
```

Every stall and flush prediction matched the hardware measurement exactly.

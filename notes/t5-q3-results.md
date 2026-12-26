# T5.Q3 — Measurement Results (VGA Palette Store vs RAM Store)

## 1. Configuration
- Personalized device: VGA palette entry 0 (`VGA_BASE + VGA_PALETTE = 0x20000040`, word write `0x00112233`)
- Test program: `software/programs/t5_q3/main.c` (`N_STORES = 64`, `sw` + `addi` + `bnez` loop)
- Prediction commit: `bd0dd2d` (`notes/t5-q3.md`)
- Model: `Forward`, `DIV_LATENCY = 34`, `SYNC_READ = 1`, `RAM_WAIT = 0` (and compared with `RAM_WAIT = 1`)

## 2. Prediction vs Measurement (`N = 64` stores, `RAM_WAIT = 0`)

| Metric | VGA Palette (`0x20000040`) | RAM (`ram_sink`) | Difference (`VGA - RAM`) |
|---|---:|---:|---:|
| Predicted D-side wait (`hpm7`) | 64 (1/store) | 64 (1/store) | 0 |
| Measured `mcycle` | 517 | 453 | +64 (+1/store) |
| Measured `minstret` | 196 | 196 | 0 |
| Measured `hpm2` (Taken branches) | 63 | 63 | 0 |
| Measured `hpm4` (Hazard stalls) | 0 | 0 | 0 |
| Measured `hpm5` (Flush bubbles) | 126 | 126 | 0 |
| Measured `hpm6` (I-side wait) | 63 | 63 | 0 |
| Measured `hpm7` (D-side wait) | 128 (2/store) | 64 (1/store) | +64 (+1/store) |
| Measured `hpm8` (Other) | 4 | 4 | 0 |
| Partition (`mcycle - minstret`) | 321 (exact) | 257 (exact) | +64 |

Readback verified: `vga=00112233 ram=00112233`.

With `RAM_WAIT = 1`, both loops measured identically: `mcycle = 642`, `minstret = 196`, `hpm6 = 189`, `hpm7 = 128`, `hpm8 = 3` (RAM store now also takes 2 D-side wait cycles per store).

## 3. Why the Prediction Differed (+1 cycle per VGA palette store)
`notes/t5-q3.md` assumed `MemPortSlave` responded in 1 cycle like `Axi4LiteRam` (`RAM_WAIT = 0`). Inspecting `MemPortSlave.scala` shows it places a 1-entry `Queue` on each of `AW`, `W`, and `AR` **in addition to** registering `b_valid`/`r_valid`:
- **Cycle 0:** `AW` and `W` handshake into the `Queue` entries (`aw`/`w`).
- **Cycle 1:** `MemPortSlave` offers the queued request to `Vga` on `io.device.req`, `Vga` writes `palette(0)` and asserts `resp.valid`, and `MemPortSlave` latches `b_valid := true.B`.
- **Cycle 2:** `BVALID` is high and completes the AXI write response.

Thus at `RAM_WAIT = 0`, a VGA palette store takes **3 cycles** (`hpm7 = 2/store`), while a direct `Axi4LiteRam` store takes **2 cycles** (`hpm7 = 1/store`).

## 4. Cycle-by-Cycle `VALID` / `READY` of One VGA Palette Store (`0x20000040`)

Observed from `q3-full.obs` (`d_master.io.axi`):

| Cycle | AWV | AWR | AWADDR | WV | WR | WDATA | WSTRB | BV | BR | BRESP | Phase |
|---:|---:|---:|---|---:|---:|---|---:|---:|---:|---:|---|
| 184 | 1 | 1 | `0x20000040` | 1 | 1 | `0x00112233` | `0xf` | 0 | 1 | 0 | AW and W handshake into `MemPortSlave` queues |
| 185 | 0 | 0 | `0x20000040` | 0 | 0 | `0x00112233` | `0xf` | 0 | 1 | 0 | Queues full (`AWR=0, WR=0`); `Vga` executes write, `b_valid` latched |
| 186 | 0 | 0 | `0x20000040` | 0 | 0 | `0x00112233` | `0xf` | 1 | 1 | 0 | B handshake completes (`BRESP=OKAY`) |

For comparison, a RAM store (`0x80001ed0`) at `RAM_WAIT = 0` observed in the same trace completes in 2 cycles (184->186 equivalent: cycle 28 AW/W handshake -> cycle 29 B handshake).

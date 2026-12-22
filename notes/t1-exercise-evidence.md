# Task 1 — Exercise Evidence

## 1. Experimental Configuration

- **Target Core:** `ca2026-mycpu/1-single-cycle` (T1, `RV32I_Zifencei`)
- **Program / ELF:** `software/benchmarks/dhrystone` (`../build/loops200/sw/mycpu/rv32i/dhrystone.elf`, `LOOPS=200`)
- **Simulation Command** (run from `1-single-cycle/`, default `uartDivider=16`):
  ```bash
  make sim ELF=../build/loops200/sw/mycpu/rv32i/dhrystone.elf \
    SIM_ARGS=+retire-log=q3_loops200.log
  ```
- **Run Stamp:** `head=455b9b81c524+ nonce=67ff97976924`
- **Overall Run Result:** `check: PASS`, `cycles=129518 instret=129518` (`CPI = 1.00`, zero stalls)
- **Verification Method:** Retire log inspection (`1-single-cycle/q3_loops200.log`, lines `10711–10716`) paired with the Chisel RTL source (`Execute.scala`, `MemoryAccess.scala`, and `CPU.scala`). No waveform dump was generated; every table below separates **directly observed log values** from **internal signals derived from the RTL**.
- **Cycle Numbering Convention:** Lines `1–10716` of `q3_loops200.log` consist strictly of `pc=` instruction retire records, with no `idle`, `mark`, or other non-instruction entries. Because this single-cycle core retires one instruction per cycle in this run, **1-based retire record indices** (`10711–10716`) serve as cycle labels throughout this analysis; they may differ from the simulator's internal 0-based cycle counter by 1.

| Summary Item | Exercise 1.4 | Exercise 1.5 |
| :--- | :--- | :--- |
| Cycle (1-based retire index) | `10715` | `10714` |
| PC | `0x80000b9c` | `0x80000b98` |
| Machine Code | `0xfe0718e3` | `0xfee78fa3` |
| Instruction | `bnez` (`bnez a4, 80000b8c`) | `sb` (`sb a4, -1(a5)`) |
| Immediate | `-16` | `-1` |
| Primary Observed Result | `Next PC = 0x80000b8c` | `Store Address = 0x80005591` |
| RTL-Derived Control / Bus Outputs | `redirect.valid = 1`, `commit = 1` | `wstrb = 0010`, `wdata = 0x00004800` |
| Alignment | Legal (4-byte aligned) | Legal (byte store) |

---

## 2. Disassembly of `strcpy`

The confirmed inner loop body of `strcpy` executed during lines `10711–10716` (with encodings verified from `q3_loops200.log`) is:

```asm
80000b8c:  0005c703    lbu   a4, 0(a1)          # load next source byte
80000b90:  00158593    addi  a1, a1, 1          # advance source pointer
80000b94:  00178793    addi  a5, a5, 1          # advance destination pointer
80000b98:  fee78fa3    sb    a4, -1(a5)         # store byte to prior a5 (Exercise 1.5)
80000b9c:  fe0718e3    bnez  a4, 80000b8c       # bne a4, zero, -16 (Exercise 1.4)
```

Notice that the compiler increments the destination pointer `a5` *before* issuing the store, then compensates with a `-1` displacement in `sb a4, -1(a5)`. On the branch instruction, `bnez a4, 80000b8c` is the assembler pseudo-instruction for `bne a4, zero, -16`, targeting the top of the loop at `0x80000b8c`. *(Only the five confirmed loop instructions are shown; function prologue and epilogue are omitted.)*

---

## 3. Exercise 1.4 — Control Transfer

### 3.1 Objective

Verify that `Execute` (`1-single-cycle/src/main/scala/mycpu/singlecycle/Execute.scala`, Exercise 1.4) correctly identifies when an instruction transfers control, checks 4-byte instruction-target alignment, suppresses redirects on misaligned targets, and drives `redirect.valid` / `redirect.bits` so `InstructionFetch` updates the PC to the taken branch target upon commit.

### 3.2 RTL Implementation

```scala
transfers := d.jal || d.jalr || (d.branch && branch_unit.io.taken)

val target = Mux(d.jalr,
  Cat(alu.io.out(31, 1), 0.U(1.W)),
  alu.io.out)

io.target_misaligned := transfers && target(1, 0) =/= 0.U
io.redirect.valid    := transfers && !io.target_misaligned
io.redirect.bits     := target
```

This logic handles three responsibilities:

1. **Transfer detection (`transfers`):** Asserts for unconditional jumps (`jal`, `jalr`) or conditional branches whose comparison succeeds (`d.branch && branch_unit.io.taken`).
2. **Target formation and alignment check:** Preserves `alu.io.out` for branches and `jal` (clearing bit 0 only for `jalr`), then flags `target_misaligned` if either of the two lowest address bits is nonzero.
3. **Redirect generation:** The target is continuously assigned to `io.redirect.bits`, while `io.redirect.valid` is asserted only when a legal, aligned control transfer occurs.

### 3.3 Retire Log Evidence

In `q3_loops200.log`, line `10715` records the execution of the loop-closing branch:

- **Cycle / Line:** `10715` (1-based)
- **PC:** `0x80000b9c`
- **Machine Code:** `0xfe0718e3` — B-type encoding for `bne a4, zero, -16` (`opcode = 0b1100011`, `funct3 = 0b001`, `rs1 = x14/a4`, `rs2 = x0/zero`, `imm = -16` = `-0x10`)
- **Operand State:** `a4` holds `0x00000048` (loaded at cycle `10711`), while `zero` (`x0`) is `0x00000000`
- **Observed Next PC:** `0x80000b8c` (the loop header, rather than the fall-through address `0x80000ba0`)
- **Following Retire Record (line `10716`):** Fetches and executes `lbu a4, 0(a1)` at `0x80000b8c`, loading `a4 = 0x52` (ASCII `'R'`), confirming the branch redirected execution cleanly

### 3.4 Cycle-by-Cycle Analysis

Raw retire log excerpt extracted from `1-single-cycle/q3_loops200.log`:

```bash
sed -n '10711,10716p' q3_loops200.log
```

```text
pc=80000b8c inst=0005c703 next=80000b90 rd=14 val=00000048 mem=r:80002759:1:00000048 csr=- trap=- halt=0 mip=-
pc=80000b90 inst=00158593 next=80000b94 rd=11 val=8000275a mem=- csr=- trap=- halt=0 mip=-
pc=80000b94 inst=00178793 next=80000b98 rd=15 val=80005592 mem=- csr=- trap=- halt=0 mip=-
pc=80000b98 inst=fee78fa3 next=80000b9c rd=0 val=00000000 mem=w:80005591:1:00000048 csr=- trap=- halt=0 mip=-
pc=80000b9c inst=fe0718e3 next=80000b8c rd=0 val=00000000 mem=- csr=- trap=- halt=0 mip=-
pc=80000b8c inst=0005c703 next=80000b90 rd=14 val=00000052 mem=r:8000275a:1:00000052 csr=- trap=- halt=0 mip=-
```

The six consecutive retire records spanning one iteration boundary of `strcpy` progress as follows:

| Relative Cycle | Cycle (1-based) | Log Line | PC | Instruction | Observed / Role |
| :---: | :---: | :---: | :---: | :--- | :--- |
| `N` | `10711` | `10711` | `0x80000b8c` | `lbu a4, 0(a1)` | Loads `a4 = 0x48` (ASCII `'H'`) from `0x80002759` |
| `N + 1` | `10712` | `10712` | `0x80000b90` | `addi a1, a1, 1` | Source pointer updated: `a1 = 0x8000275a` |
| `N + 2` | `10713` | `10713` | `0x80000b94` | `addi a5, a5, 1` | Destination pointer updated: `a5 = 0x80005592` |
| `N + 3` | `10714` | `10714` | `0x80000b98` | `sb a4, -1(a5)` | Stores byte `0x48` to `0x80005591` (**Exercise 1.5**) |
| `N + 4` | `10715` | `10715` | `0x80000b9c` | `bnez a4, 80000b8c` | Branch taken to `0x80000b8c` (**Exercise 1.4**) |
| `N + 5` | `10716` | `10716` | `0x80000b8c` | `lbu a4, 0(a1)` | Target executes; loads `a4 = 0x52` (ASCII `'R'`) from `0x8000275a` |

### 3.5 Redirect and Commit

In Cycle `10715` (`N + 4`), `a4` (`0x48`) is not equal to `x0` (`0`), so `BranchUnit` asserts `taken`. The ALU computes the branch target from the current PC and the sign-extended B-type immediate:

$$\text{target} = \texttt{0x80000b9c} + (-16) = \texttt{0x80000b9c} - \texttt{0x10} = \texttt{0x80000b8c}$$

Because the lowest two bits of `0x80000b8c` are `0b00`, the target is 4-byte aligned and legal (`target_misaligned = 0`), enabling `redirect.valid = 1`. In `CPU.scala`, commit is gated by:

```scala
val commit = completes && !halts
fetch.io.commit := commit
```

With no halt condition raised on this aligned taken branch, `commit` asserts (`1`), allowing `InstructionFetch` to latch `redirect.bits` (`0x80000b8c`) as the next PC.

| Signal | Value | Basis |
| :--- | :---: | :--- |
| `pc` | `0x80000b9c` | Observed (retire log) |
| `branch_unit.io.taken` | `1` | Derived from RTL (`a4 = 0x48 != 0`) |
| `transfers` | `1` | Derived from RTL (`d.branch && taken`) |
| `target` | `0x80000b8c` | Disassembly and RTL (`0x80000b9c - 0x10`) |
| `target_misaligned` | `0` | Derived from RTL (`target(1, 0) == 0b00`) |
| `redirect.valid` | `1` | Derived from RTL (`transfers && !target_misaligned`) |
| `redirect.bits` | `0x80000b8c` | Derived from RTL |
| `commit` | `1` | Derived from normal completion and commit logic |
| `next_pc` | `0x80000b8c` | Observed (retire log, lines `10715` and `10716`) |

### 3.6 Conclusion

The retire log confirms that `bnez a4, 80000b8c` at cycle `10715` (`0x80000b9c`, `0xfe0718e3`, immediate `-16`) transfers control to `0x80000b8c` without halting or dropping a cycle, and cycle `10716` immediately executes the target instruction (`lbu a4, 0(a1)`). The observed transition matches the RTL-derived path `branch_unit.io.taken = 1` → `transfers = 1` → `target_misaligned = 0` → `redirect.valid = 1` → `commit = 1`.

---

## 4. Exercise 1.5 — Alignment and Byte Lanes

### 4.1 Objective

Verify that `MemoryAccess` (`1-single-cycle/src/main/scala/mycpu/singlecycle/MemoryAccess.scala`, Exercise 1.5) evaluates natural alignment accurately, aligns the bus address to a 4-byte word boundary, asserts the correct byte-enable mask (`wstrb`), and shifts store data (`rs2`) into the target byte lane.

### 4.2 RTL Implementation

```scala
val size   = io.funct3(1, 0)
val bytes  = (1.U << size)(2, 0)
val offset = io.addr(1, 0)
```

```scala
for (i <- 0 until 4) {
  lane_strobe(i) := io.store &&
    (i.U >= offset) &&
    (i.U < (offset +& bytes))

  lane_data(i) := rs2_bytes((i.U - offset)(1, 0))
}
```

Here `size` encodes the transfer width (`0` = byte, `1` = halfword, `2` = word), `bytes` gives the access width in bytes (`1`, `2`, or `4`), and `offset` selects the starting byte position inside the 32-bit word (`0` through `3`). The loop independently enables every lane within the half-open interval `[offset, offset + bytes)` and rotates the source bytes of `rs2` upward by `offset` lanes.

### 4.3 Retire Log Evidence

In `q3_loops200.log`, line `10714` captures the byte store inside `strcpy`:

- **Cycle / Line:** `10714` (1-based)
- **PC:** `0x80000b98`
- **Machine Code:** `0xfee78fa3` — S-type encoding for `sb a4, -1(a5)` (`opcode = 0b0100011`, `funct3 = 0b000`, `rs1 = x15/a5`, `rs2 = x14/a4`, `imm = -1`)
- **Operand State (observed from cycles `10711` and `10713`):** `a4 = 0x00000048`, `a5 = 0x80005592`
- **Observed Memory Record:** `mem=w:80005591:1:00000048` (write of `1` byte with value `0x48` to effective address `0x80005591`)

### 4.4 Effective Address Calculation

The store computes its byte address from `a5` (already incremented at cycle `10713`) plus the sign-extended S-type immediate `-1`:

$$\text{addr} = \texttt{0x80005592} + (-1) = \texttt{0x80005591}$$

Splitting `0x80005591` into word-aligned address and intra-word offset yields:

- **Word-aligned bus address:** `0x80005591 & ~0x3 = 0x80005590`
- **Byte offset (`addr(1, 0)`):** `0b01` (`1`)
- **Alignment check:** A byte store (`bytes = 1`, `size = 0`) has no multi-byte alignment requirement, so `addr_misaligned = 0` and `io.misaligned = 0` (legal access).

### 4.5 Byte Lane and Strobe Analysis

Substituting `io.store = 1`, `size = 0`, `bytes = 1`, and `offset = 1` into the RTL yields the following derived signals:

| Signal | Value | Explanation |
| :--- | :---: | :--- |
| `io.store` | `1` | Store instruction (`sb`) |
| `size` | `0` | `funct3(1, 0) = 0b00` (byte) |
| `bytes` | `1` | `1 << 0 = 1` byte accessed |
| `offset` | `1` | `addr(1, 0) = 0b01` |
| `addr_misaligned` | `0` | Single-byte store has no alignment restriction |
| `io.misaligned` | `0` | Legal access |
| `dmem.req.bits.addr` | `0x80005590` | Word-aligned bus address |
| `dmem.req.bits.wstrb` | `0010` (`0b0010`) | Enables byte lane 1 only |
| `lane_data(1)` | `0x48` | Source byte `rs2_bytes(0)` routed to lane 1 |
| `dmem.req.bits.wdata` | `0x00004800` | `0x48` placed in bits `[15:8]` |

Evaluating the strobe condition `lane_strobe(i) = 1 && (i >= 1) && (i < 2)` and the byte rotation `rs2_bytes((i - 1) mod 4)` across all four lanes (with `rs2 = 0x00000048`, so `rs2_bytes(0) = 0x48` and `rs2_bytes(1..3) = 0x00`):

| Lane `i` | Bit Slice | `i >= 1` | `i < 2` | `lane_strobe(i)` | Source Index `(i - 1) mod 4` | `lane_data(i)` | Bus Action |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| `3` | `[31:24]` | True | False | `0` | `2` | `0x00` | Masked |
| `2` | `[23:16]` | True | False | `0` | `1` | `0x00` | Masked |
| `1` | `[15:8]` | True | True | **`1`** | `0` | **`0x48`** | **Write** |
| `0` | `[7:0]` | False | True | `0` | `3` | `0x00` | Masked |

Assembling the four lanes from MSB to LSB gives an expected bus write payload of `wdata = 0x00004800` with strobe `wstrb = 0b0010` targeting word address `0x80005590`. All bus-level fields above are derived from the RTL rather than captured on a waveform.

**Reconciling the retire log with the bus transaction:** The retire log prints `mem=w:80005591:1:00000048`, whereas the derived memory-bus request is `addr = 0x80005590`, `wdata = 0x00004800`, `wstrb = 0b0010`. There is no contradiction: the retire record reports the *architectural, instruction-level* access (exact byte address, access width of `1`, and unshifted store value `0x48`), while the hardware data bus transfers *word-aligned* addresses paired with byte-lane strobes and lane-shifted data.

### 4.6 Conclusion

At cycle `10714`, `sb a4, -1(a5)` (`0x80000b98`, `0xfee78fa3`, immediate `-1`) executes legally with effective address `0x80005591` and byte value `0x48`, matching the observed retire entry `mem=w:80005591:1:00000048`. Under the Exercise 1.5 RTL, this maps cleanly to a word-aligned write at `0x80005590` with `wstrb = 0b0010` and `wdata = 0x00004800`. The derived strobe enables only byte lane 1 (`[15:8]`), so the other three byte lanes are expected to remain unchanged.

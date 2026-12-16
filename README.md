# sync-fifo-verilog

[![test](../../actions/workflows/test.yml/badge.svg)](../../actions/workflows/test.yml)

Parameterized single-clock synchronous FIFO with full, empty, and occupancy flags plus safe overflow/underflow protection, proven by 10 directed test groups, 20,000 random cycles (`DEPTH=16` and `DEPTH=4`), and 4/4 caught RTL mutations.

**Verified 2026-12-16 (`make test` & `make mutate`):**

```text
$ make test
[PASS] T1 Reset state (DEPTH=16 & DEPTH=4)
[PASS] T2 Worked example trace
[PASS] T3 Fill to DEPTH=16
[PASS] T4 Overflow protection and drain
[PASS] T5 Underflow protection
[PASS] T6 Simultaneous R+W (empty/mid/full)
[PASS] T7 Pointer wrap (>2*DEPTH)
[PASS] T8 Mid-operation reset
[PASS] T9 Random 10000 cycles (DEPTH=16)
[PASS] T10 Corner + Random 10000 cycles (DEPTH=4)
TEST PASSED
tb/tb_sync_fifo.v:430: $finish called at 203036000 (1ps)

$ make mutate
=== Mutation: BUG_1 ===
CAUGHT BUG_1: TEST FAILED: 28103 errors (seed=1)
=== Mutation: BUG_2 ===
CAUGHT BUG_2: TEST FAILED: 20902 errors (seed=1)
=== Mutation: BUG_3 ===
CAUGHT BUG_3: TEST FAILED: 76304 errors (seed=1)
=== Mutation: BUG_4 ===
CAUGHT BUG_4: TEST FAILED: 40274 errors (seed=1)
All 4 mutations caught.
```

**Limits:** Single clock domain only (no CDC), synchronous active-low reset only (no async reset or clock enable), power-of-2 `DEPTH >= 2`, and no dedicated overflow/underflow error flags.

**Status:** Done (`make test`, `make mutate`, and `make lint` pass locally).

## Features

- Parameterized word width (`DATA_W`) and power-of-2 depth (`DEPTH >= 2`)
- Synchronous active-low reset (`rst_n`)
- Full, empty, and occupancy `count` outputs using `(ADDR_W + 1)`-bit pointers
- Safe overflow/underflow handling (writes when `full` and reads when `empty` are ignored)
- Simultaneous read and write support when neither `full` nor `empty`
- Self-checking testbench (`tb_sync_fifo.v`) with directed corner cases, 20,000 random cycles (`DEPTH=16` and `DEPTH=4`), and 4 `BUG_x` mutations

## Directory Structure

```text
sync-fifo-verilog/
├── .github/
│   └── workflows/
│       └── test.yml          # CI workflow running make test and make mutate
├── docs/
│   ├── README.md             # Documentation index
│   ├── block_diagram.svg     # RTL block diagram (pointers, memory, status logic)
│   ├── diagram.png           # High-level architecture diagram
│   ├── test_plan.md          # Functional (T1-T10) and mutation (BUG_1-BUG_4) matrix
│   └── waveform.png          # Simulated VCD waveform capture (0 ns - 470 ns)
├── rtl/
│   └── sync_fifo.v           # Parameterized synchronous FIFO RTL
├── tb/
│   └── tb_sync_fifo.v        # Self-checking testbench with scoreboard
├── .gitattributes            # Line-ending rules (LF for Verilog/Makefile/docs)
├── .gitignore                # Ignores build/ and simulation artifacts
├── LICENSE                   # MIT License
├── Makefile                  # sim, test, mutate, lint, wave, clean targets
└── README.md                 # Project datasheet and verification summary
```

## Block Diagram

![sync_fifo block diagram](docs/block_diagram.svg)

### Architecture Overview

![sync_fifo architecture diagram](docs/diagram.png)

## Parameters

| Parameter | Default | Description |
| :--- | :--- | :--- |
| `DATA_W` | `8` | Data word width in bits |
| `DEPTH` | `16` | Number of FIFO entries (power of 2, `>= 2`) |
| `ADDR_W` | `$clog2(DEPTH)` | Derived memory address width |

## Ports

| Port | Direction | Width | Description |
| :--- | :--- | :--- | :--- |
| `clk` | `input` | `1` | Rising-edge clock |
| `rst_n` | `input` | `1` | Synchronous active-low reset |
| `wr_en` | `input` | `1` | Write enable (ignored when `full == 1`) |
| `wr_data` | `input` | `DATA_W` | Data word to write |
| `rd_en` | `input` | `1` | Read enable (ignored when `empty == 1`) |
| `rd_data` | `output reg` | `DATA_W` | Registered read output (valid 1 cycle after accepted `rd_en`) |
| `full` | `output` | `1` | High when `count == DEPTH` |
| `empty` | `output` | `1` | High when `count == 0` |
| `count` | `output` | `ADDR_W+1` | Current number of stored entries (`0` to `DEPTH`) |

## Behavior

- **Reset:** Sampled on `posedge clk` when `rst_n == 0`. Clears `wr_ptr`, `rd_ptr`, and `rd_data` to `0`, giving `empty = 1`, `full = 0`, `count = 0`. Memory contents are not cleared.
- **Write latency:** A write (`wr_en && !full`) takes effect on the rising edge of `clk`; `full`, `empty`, and `count` update immediately after that edge.
- **Read latency (1 cycle):** When `rd_en && !empty` is sampled at `posedge clk`, `rd_data` updates immediately after that edge and holds its value on cycles without an accepted read.
- **Simultaneous `wr_en` and `rd_en`:**
  - Neither `full` nor `empty`: both write and read execute; `count` stays constant.
  - `empty == 1`: only the write executes; `rd_data` holds its value.
  - `full == 1`: only the read executes; `wr_data` is ignored.

## Commands

Works in MSYS2/Git Bash/WSL (and PowerShell once `iverilog`, `vvp`, and `make` are on `PATH`):

```sh
make test      # Compile with iverilog -g2012 -Wall, run under 60s timeout, verify TEST PASSED
make mutate    # Run make test with BUG_1..BUG_4 enabled individually; require TEST FAILED
make lint      # Run Verilator lint (skips cleanly if verilator is not installed)
make sim       # Compile and run simulation, dumping build/dump.vcd
make wave      # Open build/dump.vcd in GTKWave
make clean     # Remove build/
```

## Test Results

Verified locally with Icarus Verilog `13.0`, GNU Make `4.4.1`, and Verilator `5.054`:

- `make lint`: passed with 0 warnings/errors.
- `make test`: exited `0`, printing `TEST PASSED` across all 10 test groups:
  - `[PASS] T1 Reset state (DEPTH=16 & DEPTH=4)`
  - `[PASS] T2 Worked example trace`
  - `[PASS] T3 Fill to DEPTH=16`
  - `[PASS] T4 Overflow protection and drain`
  - `[PASS] T5 Underflow protection`
  - `[PASS] T6 Simultaneous R+W (empty/mid/full)`
  - `[PASS] T7 Pointer wrap (>2*DEPTH)`
  - `[PASS] T8 Mid-operation reset`
  - `[PASS] T9 Random 10000 cycles (DEPTH=16)`
  - `[PASS] T10 Corner + Random 10000 cycles (DEPTH=4)`
- `make mutate`: all 4 injected bugs exited non-zero with `TEST FAILED`:
  - `BUG_1` (write ignores `full`): `28103` errors (`seed=1`)
  - `BUG_2` (read ignores `empty`): `20902` errors (`seed=1`)
  - `BUG_3` (inverted `full` MSB check): `76304` errors (`seed=1`)
  - `BUG_4` (simultaneous R+W drops read): `40274` errors (`seed=1`)

See [docs/test_plan.md](docs/test_plan.md) for the full test and mutation matrix.

## Waveform

Simulated VCD trace (`0 ns` to `470 ns`) rendered from `build/dump.vcd` (`iverilog` + `vvp`):

![sync_fifo waveform](docs/waveform.png)

## Known Limitations

- Single clock domain only (no CDC synchronization).
- `DEPTH` must be a power of 2 and `>= 2`.
- No dedicated `overflow` or `underflow` error outputs; invalid writes/reads are ignored.
- Synthesis PPA (area, Fmax, power) not measured (`TODO`).

## Hardest Bug

The bug I found in the testbench was that my fill and drain loops were depending on the DUT's own outputs, like `empty` and `count`. That's a problem because if even one status flag like `empty` or `full` is broken, the loop condition never finishes, so the testbench just keeps running until it hits the 100,000-cycle watchdog timeout and fails there. To fix it, I switched those `while` loops to bounded `for` loops using the testbench's own expected count (up to the FIFO `DEPTH`, like 16), so it always stops after a fixed number of cycles and reports the actual mismatch right away.

## License

[MIT](LICENSE)

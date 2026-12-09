# Synchronous FIFO (`sync_fifo`)

Single-clock parameterized FIFO (`DATA_W`, `DEPTH`) with synchronous active-low reset, registered read output, `full`/`empty` status flags, and word `count`. Built on the M0 reusable test harness.

## Block Diagram

```mermaid
flowchart LR
    WR["wr_en / wr_data[DATA_W-1:0]"] --> CTRL["Control & Pointers<br/>wr_ptr[ADDR_W:0], rd_ptr[ADDR_W:0]"]
    RD["rd_en"] --> CTRL
    CLK["clk, rst_n"] --> CTRL
    CTRL --> MEM["mem[0:DEPTH-1]<br/>(DATA_W x DEPTH)"]
    MEM --> RDATA["rd_data[DATA_W-1:0] (registered)"]
    CTRL --> FLAGS["empty, full, count[ADDR_W:0]"]
```

## Parameters

| Parameter | Default | Description |
| :--- | :--- | :--- |
| `DATA_W` | `8` | Width of each word in bits |
| `DEPTH` | `16` | Number of entries (must be a power of 2, `>= 2`) |
| `ADDR_W` | `$clog2(DEPTH)` | Derived memory index width |

## Ports

| Port | Dir | Width | Description |
| :--- | :--- | :--- | :--- |
| `clk` | `input` | `1` | System clock (rising edge) |
| `rst_n` | `input` | `1` | Synchronous active-low reset |
| `wr_en` | `input` | `1` | Write request (ignored when `full == 1`) |
| `wr_data` | `input` | `DATA_W` | Word to push |
| `rd_en` | `input` | `1` | Read request (ignored when `empty == 1`) |
| `rd_data` | `output reg` | `DATA_W` | Word popped (valid 1 cycle after accepted `rd_en`) |
| `full` | `output` | `1` | `1` when `(wr_ptr[ADDR_W-1:0] == rd_ptr[ADDR_W-1:0]) && (wr_ptr[ADDR_W] != rd_ptr[ADDR_W])` |
| `empty` | `output` | `1` | `1` when `wr_ptr == rd_ptr` |
| `count` | `output` | `ADDR_W+1` | Number of stored words (`0` to `DEPTH`) |

## Behavior & Timing

- **Reset (`!rst_n`):** Sampled on `posedge clk`; clears `wr_ptr`, `rd_ptr`, and `rd_data` to `0` (`empty=1`, `full=0`, `count=0`). Memory array contents are not cleared.
- **Write latency:** Accepted on the `posedge clk` where `wr_en && !full`; `full`, `empty`, and `count` update immediately after that clock edge.
- **Read latency (1 cycle):** When `rd_en && !empty` at `posedge clk`, `rd_data` updates right after that clock edge and holds its value if subsequent cycles have no accepted read.
- **Simultaneous read & write:**
  - Neither full nor empty: both read and write execute (`count` unchanged).
  - When empty: only the write executes (`rd_data` unchanged).
  - When full: only the read executes (write ignored).

### Fill and Drain Waveform (Worked Example)

```text
Cycle  :   0 (rst) |   1    |   2    |   3    |   4    |   5
wr_en  :     0     |   1    |   1    |   0    |   0    |   0
wr_data:     -     |  0xA1  |  0xB2  |   -    |   -    |   -
rd_en  :     0     |   0    |   0    |   1    |   1    |   1
rd_data:   0x00    |  0x00  |  0x00  |  0xA1  |  0xB2  |  0xB2 (hold)
count  :     0     |   1    |   2    |   1    |   0    |   0
empty  :     1     |   0    |   0    |   0    |   1    |   1
full   :     0     |   0    |   0    |   0    |   0    |   0
```

## Run Commands

```sh
make test          # Compile with iverilog -g2012, run timeout-guarded sim, check TEST PASSED
make sim           # Compile and run, generating build/dump.vcd
make wave          # Open build/dump.vcd in GTKWave
make clean         # Delete build/
```

See [docs/test_plan.md](docs/test_plan.md) for the complete verification matrix.

## Known Limitations

- `DEPTH` must be a power of 2 and at least `2` (`ADDR_W = $clog2(DEPTH)`).
- Single clock domain only (for CDC across clock domains, use an async FIFO).

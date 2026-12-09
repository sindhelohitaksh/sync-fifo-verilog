# Sync FIFO Test Plan

| Test ID | What Is Checked | Method | Target / Scenario |
| :--- | :--- | :--- | :--- |
| `T1` | Synchronous reset state (`empty=1`, `full=0`, `count=0`, `rd_data=0`) | Directed | `DEPTH=16` and `DEPTH=4` |
| `T2` | M1 worked example trace (`0xA1`, `0xB2`, read, read, read-on-empty) | Directed | `DEPTH=16` |
| `T3` | Fill to capacity (`full` rises on exact `DEPTH`-th write) | Directed | `DEPTH=16` |
| `T4` | Overflow write when full ignored; all `DEPTH` stored words intact | Directed | `DEPTH=16` |
| `T5` | Underflow read when empty leaves `count` and `rd_data` unchanged | Directed | `DEPTH=16` |
| `T6` | Simultaneous `wr_en` & `rd_en` at empty, middle, and full | Directed | `DEPTH=16` |
| `T7` | Pointer wrap-around (`> 2*DEPTH` single and burst transfers) | Directed + PRNG | `DEPTH=16` |
| `T8` | Reset mid-operation (partially full and full + wrapped) | Directed + PRNG | `DEPTH=16` |
| `T9` | 10,000 random cycles vs. software shift-array queue model | Constrained-random (`+seed`) | `DEPTH=16` |
| `T10` | Boundary corners + 10,000 random cycles at small depth | Directed + Random (`+seed`) | `DEPTH=4` |

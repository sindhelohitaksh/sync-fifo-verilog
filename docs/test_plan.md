# Sync FIFO Test Plan

## Functional Verification Matrix

| Test ID | What Is Checked | Method | Scope |
| :--- | :--- | :--- | :--- |
| `T1` | Synchronous reset (`empty=1`, `full=0`, `count=0`, `rd_data=0`) | Directed | `DEPTH=16`, `DEPTH=4` |
| `T2` | Worked example trace (`0xA1`, `0xB2`, read, read, read-on-empty) | Directed | `DEPTH=16` |
| `T3` | Fill to `DEPTH` (`full` rises on the `DEPTH`-th write) | Directed | `DEPTH=16` |
| `T4` | Overflow write ignored; all `DEPTH` stored entries read intact | Directed | `DEPTH=16` |
| `T5` | Underflow read leaves `count` and `rd_data` unchanged | Directed | `DEPTH=16` |
| `T6` | Simultaneous `wr_en` & `rd_en` at empty, middle, and full | Directed | `DEPTH=16` |
| `T7` | Pointer wrap-around (`> 2*DEPTH` single and burst transfers) | Directed + PRNG | `DEPTH=16` |
| `T8` | Mid-operation reset (partially full and full + wrapped) | Directed + PRNG | `DEPTH=16` |
| `T9` | 10,000 random cycles vs. software queue scoreboard | Random (`+seed`) | `DEPTH=16` |
| `T10` | Boundary corners + 10,000 random cycles at small depth | Directed + Random (`+seed`) | `DEPTH=4` |

## Mutation Matrix (`make mutate`)

| Macro | Injected Bug | Expected Result |
| :--- | :--- | :--- |
| `BUG_1` | Write ignores `!full` (overflow overwrites) | `TEST FAILED`, non-zero exit |
| `BUG_2` | Read ignores `!empty` (underflow corrupts `rd_ptr` / `rd_data`) | `TEST FAILED`, non-zero exit |
| `BUG_3` | `full` checks `wr_ptr[ADDR_W] == rd_ptr[ADDR_W]` | `TEST FAILED`, non-zero exit |
| `BUG_4` | Simultaneous `wr_en` & `rd_en` skips the read | `TEST FAILED`, non-zero exit |

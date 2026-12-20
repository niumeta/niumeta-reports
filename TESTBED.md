# Test-bed history

[简体中文](TESTBED.zh-CN.md)

Every rebuild of the internal test bed since block-by-block records began on 2026-10-30, including the ones that failed. Each run starts a new chain.
The bed has 19 validator and 24 storage seats on machines operated by the project: one chain, one bucket.

**Seven runs ended in a halted chain.** The causes are in the [incident archive](INCIDENTS.md); the entry for v37 is still being prepared.

<!-- generated:begin -->

31 runs, 588,191 blocks, 991 hours of observation.

| Run | Started (UTC) | Hours | Blocks | Longest pause | Pauses > 12 s | What we did | Ended |
|---|---|---:|---:|---:|---:|---|---|
| v37 | 2026-12-08 02:10 | 226.1 | 135,155 | 24 s | 233 | no external load | **chain halted** |
| v36 | 2026-12-07 15:48 | 9.6 | 5,778 | 8 s | 0 | no external load | replaced |
| v35 | 2026-12-07 12:26 | 2.1 | 1,289 | 8 s | 0 | no external load | replaced |
| v34 | 2026-12-07 07:10 | 4.4 | 2,661 | 8 s | 0 | no external load | replaced |
| v33 | 2026-12-06 02:22 | 27.9 | 16,752 | 11 s | 0 | no external load | replaced |
| v32 | 2026-12-02 07:57 | 38.9 | 23,342 | 9 s | 0 | no external load | replaced |
| v31e | 2026-11-30 02:34 | 52.6 | 31,539 | 13 s | 1 | no external load | replaced |
| v31d | 2026-11-23 00:48 | 148.0 | 87,671 | 83 s | 480 | load steps | replaced |
| v31c | 2026-11-22 15:39 | 8.4 | 4,849 | 54 s | 75 | no external load | replaced |
| v31b | 2026-11-22 07:28 | 7.4 | 4,431 | 16 s | 1 | load steps | replaced |
| v31 | 2026-11-22 01:05 | 2.5 | 1,513 | 6 s | 0 | no external load | **chain halted** |
| v30-g4 | 2026-11-21 10:14 | 12.6 | 7,429 | 36 s | 80 | load steps | replaced |
| v30-g3 | 2026-11-21 04:03 | 4.5 | 2,704 | 6 s | 0 | load steps | **chain halted** |
| v30-g2 | 2026-11-21 01:37 | 0.1 | 61 | 6 s | 0 | no external load | **chain halted** |
| v30 | 2026-11-20 20:14 | 3.6 | 2,171 | 6 s | 0 | no external load | replaced |
| v29 | 2026-11-19 07:31 | 35.9 | 21,404 | 36 s | 64 | load steps | replaced |
| v28 | 2026-11-18 15:03 | 15.6 | 9,367 | 15 s | 1 | load steps | replaced |
| v27 | 2026-11-18 01:51 | 12.1 | 7,284 | 22 s | 1 | no external load | replaced |
| v26 | 2026-11-15 03:52 | 64.8 | 38,663 | 672 s | 14 | fault drills | replaced |
| v25 | 2026-11-14 03:41 | 23.5 | 13,069 | 162 s | 505 | fault drills | replaced |
| v24 | 2026-11-13 16:18 | 10.6 | 6,346 | 168 s | 7 | fault drills | replaced |
| v23 | 2026-11-13 11:39 | 3.9 | 1,492 | 72 s | 162 | fault drills | **serious defect** |
| v22 | 2026-11-12 02:14 | 32.6 | 19,546 | 150 s | 3 | fault drills | replaced |
| v21 | 2026-11-11 12:30 | 11.1 | 6,581 | 156 s | 4 | fault drills | **chain halted** |
| v20 | 2026-11-11 04:20 | 2.8 | 1,582 | 642 s | 1 | fault drills | **chain halted** |
| v19 | 2026-11-11 00:48 | 2.8 | 66 | 386 s | 43 | no external load | **serious defect** |
| v18 | 2026-11-07 05:23 | 75.9 | 45,325 | 1218 s | 9 | fault drills | replaced |
| v17 | 2026-11-06 09:00 | 1.9 | 1,166 | 6 s | 0 | no external load | **chain halted** |
| v16 | 2026-11-02 14:11 | 90.1 | 54,021 | 48 s | 20 | no external load | replaced |
| v15 | 2026-11-01 08:08 | 29.5 | 17,648 | 13 s | 15 | no external load | replaced |
| v14 | 2026-10-30 15:31 | 28.9 | 17,286 | 18 s | 15 | no external load | replaced |

<!-- generated:end -->

## How to read this

- A block is due every 6 seconds. A pause is the time between two consecutive blocks.
- **Long pauses in runs with fault drills were often caused on purpose:** we killed nodes, restarted the whole network, or froze 3 of 7 voting seats. With 3 of 7 gone
  the chain is meant to stop rather than go on without enough signatures.
- The runs since v31e look clean, but **they had no fault drills and no external load**. They show that the chain runs steadily when left alone. They do not show that it
  copes with stress better than before. That needs the drills and load tests to be repeated on the current version.
- For a halted run, the table counts time up to the last block, not how long the chain then stood still.
- **v31d, the longest run, failed silently after about 104 hours:** blocks kept coming but the committee stopped rotating. Its calm last two days are a symptom, not health. See the [report](reports/2026/2026-11-23-six-day-run-silent-failure.md).
- "Replaced" means we stopped the run to install a new version and have no halt on record for it.
- The first attempt at v15 never produced a block and is not in the table.

Data: [`history/testbed-runs.json`](history/testbed-runs.json). Rows of finished runs do not change. Every block of every finished run, drill results and memory samples are in [`evidence/`](evidence/README.md).

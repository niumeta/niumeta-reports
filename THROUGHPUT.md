# Throughput: what we measure, and why stability comes first

[简体中文](THROUGHPUT.zh-CN.md)

**What we test today is the smallest unit: one chain with one bucket.**

NiuMeta is designed to grow in two ways. There are to be 40 chains, and each chain can be divided into several buckets that work in parallel. Every account belongs to one
chain and one bucket. Buckets can therefore process transactions at the same time, and the same money cannot be spent twice.

We do not plan to push a single bucket to its limit. In the design, each bucket carries only about two thirds of the load it has been shown to sustain, and capacity comes from adding
buckets and chains. So stability and safety come first. If the basic unit is not stable, adding more of them does not help.

Several buckets and several chains have not been built out and tested yet. How many buckets a chain can carry depends on data distribution, multi-core verification, hardware and parallel
ledger writes. We will publish that number when we have measured it. **We do not multiply a single-bucket figure to estimate the whole network.**

## Measured so far, one chain and one bucket

| Date | Run | Seats | Offered | Result |
|---|---|---:|---|---|
| 2026-09-05 | earlier test bed | 11 | 3,280 tx/s for 6 hours | [All applied](reports/2026/2026-09-05-soak-3280tps-6h.md), on the fourth attempt. Earlier code version |
| 2026-11-19 | v29 | 19 | 30 tx/s | Only about 2.4 tx/s included in the first hour |
| 2026-11-21 | v30-g4 | 19 | 30 tx/s | About 29 tx/s included in the first 27 minutes |
| 2026-11-21 | v30-g4 | 19 | 45 tx/s | About 36 tx/s included, 22% of accepted transfers lost |
| 2026-11-23 | v31d | 19 | 30 tx/s | Sustained in this load step |
| 2026-11-23 | v31d | 19 | 60 tx/s | [Included for five minutes, then transfers stopped](reports/2026/2026-11-23-load-60tps-failed.md) |

"Lost" means accepted but never included in a block. The sender's balance was not debited.

The September result and the November ones are not comparable. The November runs had more seats and went through a longer path with more checks, and the system had been changed substantially in between.

## Not done yet

- A repeat load test after the fixes of 23 November.
- A dedicated throughput optimisation phase.
- Any measurement with post-quantum signatures, which are much larger.
- Any measurement with 129 validators, several buckets or several chains.

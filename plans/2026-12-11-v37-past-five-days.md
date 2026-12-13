# Run v37: pass criteria for hour 84 to hour 120

Written on 2026-12-11 at about hour 84 of the run, so this is **not** a plan made before the start. It fixes the criteria for the hours that are still ahead, and says what we already know. It will not be edited. [中文](2026-12-11-v37-past-five-days.zh-CN.md)

**We expect this run to fail criterion 4, at about hour 95.** Criteria 1 to 3 are open questions.

## Why these hours matter

Our [longest run](../reports/2026/2026-11-23-six-day-run-silent-failure.md) kept producing blocks for 148 hours but stopped working properly at about hour 104. The cause was fixed on 2026-11-29. No run since then has reached hour 104, so the fix is unproven. v37 gets there on 2026-12-12 at 10:10 UTC, and reaches five days on 2026-12-13 at 02:10 UTC.

## Set-up

19 validator seats and 24 storage seats on machines run by the project, one chain, one bucket, started 2026-12-08T02:10:47Z. Commit and binary digests are in the [daily records](../data/README.md). Light background load only: this is not a capacity test.

## Criteria

| # | Criterion, hour 84 to hour 120 | How it is measured |
|---|---|---|
| 1 | No pause between blocks longer than 12 s | Block times, published in `evidence/blocks/` |
| 2 | The voting committee keeps rotating: in every 600-block window at least 8 different seats are swapped in | Rule F11, derived from a counter that only moves on seats that are voting |
| 3 | No seat stops getting its own transactions into blocks | Rule F4, per seat, over 10-minute windows |
| 4 | The fast-sync snapshot stays below its size limit, so a validator that falls behind can still catch up | Rule F5; the rule already fails at 80% of the limit |

The run passes only if all four hold. A loss of seats, a halt or a replacement by a new build before hour 120 is reported as "not completed".

## What we already know at hour 84

- **Criterion 4.** The snapshot crossed 80% of its limit at 2026-12-11T04:25Z and stood at 88.7% at 13:36Z. At that rate it reaches 100% at about 01:40 UTC on 2026-12-12. This is the unfixed storage problem listed in the six-day report: deleted records stay in the state, so it keeps growing. The chain is expected to go on, but a validator that falls behind would then not be able to catch up this way.
- Blocks so far: longest interval about 8 s.
- **One acceptance rule of this build has already been broken.** It required zero rejections when a resting seat refreshes its view of the committee. On 2026-12-11 at 11:48 UTC one seat had such rejections. The alarm cleared by itself at 12:01 UTC. The cause is not yet known.
- Since hour 60 every sample is also marked as failed by rule F17, which limits runs without the storage fix to 60 hours. We let the run continue past that limit on purpose.

## What this will not show

Nothing about throughput, more seats, several chains, outside operators or post-quantum signatures.

The outcome will be added to the [reports](../README.md#reports), whatever it is.

Result (added 2026-12-13): [Run v37 reached five days, but only two of four criteria held](../reports/2026/2026-12-08-v37-hours-84-to-120.md).

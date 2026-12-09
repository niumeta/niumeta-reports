# Load step at 60 tx/s with production parameters: failed

Test: 2026-11-23. Published: 2026-12-09, from the internal root-cause analysis. Drafted by an AI model.
[简体中文](2026-11-23-load-60tps-failed.zh-CN.md)

**Outcome: 30 tx/s was sustained. At 60 tx/s, transfers stopped being included after about five minutes.**

## Set-up

Test-bed run v31d: 19 expert (validator) seats, one shard, production tuning parameters, private network operated by the project. Load was raised in steps.

## What happened

| Phase | Observation |
|---|---|
| 30 tx/s | Passed; 30.1 tx/s included |
| 60 tx/s, first 5 minutes | About 58.6 tx/s offered by the tool and included |
| Then | All 19 seats entered durability back-pressure on the same tick; no further transfers were included |
| Whole step | 17,980 transfers included, all before that moment |

Blocks continued to be produced throughout. Only transfers were affected.

## Cause

1. One large block of 982 transactions reached some seats before its transaction bodies did. Confirmation of durable storage fell behind for about 8 blocks.
2. That triggered a safety brake that stops transfers when storage lags. Because of how the lag is averaged, the brake stays on for at least
   57 ticks (342 s), longer than the 32 ticks for which an accepted transfer remains valid.
3. The entry point did not check the brake. It went on accepting transfers that were bound to expire.
4. After the brake was released, expired transfers still occupied the pool and filled every block candidate, so nothing valid got through.

So this was not a steady rate limit, but a sudden stop followed by a live-lock.

## Follow-up

A fix for points 3 and 4 was merged the same day: the entry point now refuses transfers explicitly while the brake is on, and
dead entries leave the pool at once. **We have no record of a repeat load test since**, so the fix is not confirmed under load. Later
test-bed runs were light-load endurance runs.

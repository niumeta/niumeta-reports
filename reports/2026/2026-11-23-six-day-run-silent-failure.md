# Six days without a stop, but not without a failure

Test: 2026-11-23 to 11-29, run v31d. Published: 2026-12-09, from the internal analyses. Drafted by an AI model.
[简体中文](2026-11-23-six-day-run-silent-failure.zh-CN.md)

**Outcome: the chain produced a block every 6 seconds for 148 hours (87,671 blocks), but after about 104 hours it had stopped working properly, and none of our alerts noticed.**

This is our longest run so far. We publish it because the way it failed matters more than its length.

## Set-up

19 validator and 24 storage seats on machines operated by the project, one chain and one bucket, production tuning. Load steps on the first day (see the
[60 tx/s report](2026-11-23-load-60tps-failed.md)), no external load afterwards. Every block is in
[`evidence/blocks/v31d.csv`](../../evidence/blocks/v31d.csv).

## What the block times show

| Hours | Pauses over 12 s | Longest pause |
|---|---:|---:|
| 0–24 | 66 | 42 s |
| 24–48 | 134 | 55 s |
| 48–72 | 124 | 65 s |
| 72–96 | 101 | 83 s |
| 96–120 | 9 | 60 s |
| 120–148 | 46 | 13 s |

The last two days look the calmest. They were not healthy.

## What actually happened

- **From about hour 104**, the voting committee stopped rotating. The same 7 seats signed every block for the remaining 44 hours.
- **Transactions submitted by the seats themselves**, such as readiness pulses and daily hardware attestations, expired without being included. Blocks carried only system transactions.
- **Blocks kept coming every 6 seconds**, so none of the alerts based on block times, storage lag or crashed processes fired. Fewer pauses appeared because fewer committee changes happened.
- We found it on day 6, when we looked at why attestations were expiring.

**Cause.** Each node counts the confirmations it holds and refuses new ones above a limit, to cap memory use. The count went up on every new confirmation but did not come down
when old ones were removed. After roughly four days each node reached the limit and then silently dropped every new confirmation. Without confirmations, resting seats could not
show that they were ready, so nobody could be rotated in.
The full analysis is in Chinese among the [original analyses](../../rca/README.md); a summary of the cause is above.

**Fix.** Every removal now lowers the count, and each silent rejection is counted and logged (merged 2026-11-29). We also added watchdogs for a frozen committee and for seat
transactions that stop being included.

## Five storage problems found in the same run

| Problem | State |
|---|---|
| Storage nodes kept a full snapshot every 720 blocks forever, so disk use grew quadratically | Fixed: snapshots are pruned to the specified set |
| A marker in the validators' write-ahead log was never cleared | Fixed |
| No measurements of record writes and deletions; one history file grew without limit | Fixed |
| Deleted records stay in the state as empty entries, so the state keeps growing | **Not fixed yet** |
| The fast-sync snapshot passed its 64 MB limit on day 3, after which lagging validators could no longer catch up that way | **Not fixed yet** (a segmented transfer is planned) |

## Where this leaves us

- The 148 hours show that block production itself kept going. They do not show that the system was healthy for 148 hours.
- **Since the fix, no run has lasted longer than about 53 hours.** Until the two remaining storage problems are fixed, we stop runs at about 60 hours. So the fix has not yet been tested past the
  point where the failure appeared.
- Alerts that only watch block times are not enough. A chain can look alive and still not process transactions.
- We saw no sign of a risk to funds. Security was degraded, though: the same 7 seats signed for 44 hours, and their hardware attestations could not be renewed.

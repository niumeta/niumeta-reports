# Root-cause analyses

[简体中文](README.zh-CN.md)

The original internal analyses behind the [incident archive](../INCIDENTS.md), mostly in Chinese. Each was written by an AI model during the incident, before the fix.
Internal addresses, paths, host numbers and account names were removed. Three passages describing possible issues we have not confirmed as fixed were removed and are marked in the text.

| Date | Run | Subject | In archive |
|---|---|---|---|
| 2026-11-08 | v18 | [Twenty minutes without a block after a full restart](2026-11-08-v18-full-restart-stall.md) | yes |
| 2026-11-08 | v18 | [Storage nodes could not choose a route to validators](2026-11-08-v18-route-table.md) |  |
| 2026-11-09 | v18 | [A block-header extension seen by storage nodes](2026-11-09-v18-guardian-005a.md) |  |
| 2026-11-09 | v18 | [Readiness pulses expiring during seat rotation](2026-11-09-v18-churn-pulse.md) |  |
| 2026-11-09 | v18 | [Handoff results that never reached a block](2026-11-09-v18-handoff-expired.md) |  |
| 2026-11-09 | v18 | [Validator memory growth over 24 hours](2026-11-09-v18-expert-rss.md) | yes |
| 2026-11-09 | v18 | [A seat could not include its own batches](2026-11-09-v18-seat-batch-inclusion.md) |  |
| 2026-11-10 | v18 | [Storage node memory growth without load](2026-11-10-v18-guardian-memory.md) | yes |
| 2026-11-11 | v19 | [Nodes stuck at the start, and a self-deadlock](2026-11-11-v19-start-and-deadlock.md) | yes |
| 2026-11-11 | v20 | [Chain halted at block 1,582 after a full restart](2026-11-11-v20-halt-1582.md) | yes |
| 2026-11-12 | v21 | [Chain halted at block 6,581](2026-11-12-v21-halt-6581.md) | yes |
| 2026-11-12 | v22 | [A validator could not return after a long outage](2026-11-12-v22-long-outage-rejoin.md) | yes |
| 2026-11-13 | v24 | [Catch-up poisoned by two valid signatures for one block](2026-11-13-v24-drill-d2-s1.md) |  |
| 2026-11-13 | v24 | [A storage node that fell 512 blocks behind](2026-11-13-v24-drill-d3a-guardian.md) |  |
| 2026-11-16 | v26 | [Pace after freezing two voting seats for 30 minutes](2026-11-16-v26-drill7a-liveness.md) |  |
| 2026-11-22 | v31 | [Chain halted at block 1,513](2026-11-22-v31-halt-1513.md) | yes |
| 2026-11-23 | v31c | [Slow decay without any load](2026-11-23-v31c-decay.md) | yes |
| 2026-11-23 | v31d | [A 42-second pause at a committee change](2026-11-23-v31d-stall-42s.md) |  |
| 2026-11-23 | v31d | [Transfers stopped at 60 tx/s](2026-11-23-v31d-60tps-cliff.md) | yes |
| 2026-12-06 | v33 | [Resting validators rejected valid certificates](2026-12-06-v33-certificate-clock.md) | yes |

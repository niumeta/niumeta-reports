# Incident archive

[简体中文](INCIDENTS.zh-CN.md)

What went wrong on the internal test bed, why, and whether the fix was tested again. No real funds were involved. Run numbers refer to the
[test-bed history](TESTBED.md). Unfixed security holes are not listed until they are fixed. The original analyses are in [`rca/`](rca/README.md).

## Open

| Found | Problem | Where it stands |
|---|---|---|
| v37, 2026-12-17 | The chain halted after 226 hours. On 15 of the 24 storage nodes, the ledger in memory fell back to an older height than the one on the node's own disk, and from then on they could not accept new blocks. Confirming a block takes 15 nodes and only 9 were usable. Once confirmation was 512 blocks behind, the validators stopped producing blocks, as designed | **Not fixed yet.** The first 4 nodes had been stuck for hours and no alert noticed. The cause is inferred from the code, the recorded values and a model; the node logs from the time of the halt had been overwritten, so there is no line-by-line evidence. [Block record](evidence/blocks/v37.csv) |
| v18, 2026-11-10 | Memory of storage nodes keeps growing | [Analyses](rca/2026-11-10-v18-guardian-memory.md). Several causes fixed. In v37 the average still rose from 1,150 MB to 1,588 MB in 18 hours without external load, more slowly towards the end. [Data](evidence/storage-node-memory.csv) |
| v31d, 2026-11-23 | Transfers stop after five minutes at 60 tx/s | Partly fixed, [not yet tested again under load](reports/2026/2026-11-23-load-60tps-failed.md) |
| v31d, 2026-11-27 | After about four days the committee stopped rotating while blocks kept coming; no alert noticed | Cause fixed. Two storage problems from the same run remain, so runs stop at about 60 hours and the fix is untested past day four. [Report](reports/2026/2026-11-23-six-day-run-silent-failure.md) |
| v24, 2026-11-14 | A validator that was down for 7 hours needs 21 minutes to catch up; our target is 5 | Faster catch-up merged; we have no record of a repeat test |

## Closed

### The chain halted at block 1,170 (v17, 2026-11-06)
**Cause.** Block headers had moved to a new hash format, but three places in the catch-up code still used the old one. Nodes that fell behind rejected valid blocks.
**Fix.** One shared function now chooses the format, and a release gate blocks any other use.
**Tested again.** v18 passed that height with no such rejection.

### Twenty minutes without a block after a full restart (v18, 2026-11-08)
**Cause.** When storage confirmation stalls, a safety brake pauses settlement. The same brake also stopped validators from proposing blocks, and storage could only recover
if blocks kept coming.
**Fix.** The restart path was repaired, and pausing settlement no longer stops block production.
**Tested again.** Full-restart drills passed in v21, v22, v25 and v26. In v24 one failed for a different reason: a storage node did not catch up. [Original analysis](rca/2026-11-08-v18-full-restart-stall.md)

### The fix made it worse (v19, 2026-11-11)
**Cause.** The repair for the previous incident took the same lock twice. Every validator froze when it closed its own block, until a watchdog restarted it six minutes later. A second,
older bug left ten nodes stuck at the start because they had been launched before the official start time.
**Fix.** Both corrected the same day.
**Tested again.** v20 ran 1,577 blocks at the normal pace, until the next incident. [Original analysis](rca/2026-11-11-v19-start-and-deadlock.md)

### The chain halted at block 1,582 after a full restart (v20, 2026-11-11)
**Cause.** Five validators were shut down one block behind. The missing block had been kept only in memory, so after the restart nobody had it. The fallback, importing certified state,
had never worked: it expected a checksum that was always zero. Two of the five were then rotated into the voting committee, which could no longer reach its threshold.
**Fix.** The import was repaired, and the committee can now back out of a rotation that blocks it.
**Tested again.** Full-restart drills passed in v21, v22, v25 and v26. [Original analysis](rca/2026-11-11-v20-halt-1582.md)

### The chain halted at block 6,581 (v21, 2026-11-11)
**Cause.** A cache sometimes handed out the next block's committee list instead of the current one. Storage nodes noticed the mismatch with the signed header and refused to confirm, as they should.
**Fix.** The cache was corrected, and validators check each package before sending it.
**Tested again.** v22 ran 19,546 blocks and v26 ran 38,663 without this fault on record. [Original analysis](rca/2026-11-12-v21-halt-6581.md)

### A validator could not return after 13 minutes offline (until v22, fixed in v24)
**Cause.** Other validators keep recent blocks for about 13 minutes. Beyond that, a returning node depended on an import path that did not work in practice.
**Fix.** Import of certified state over many steps, checked at each height.
**Tested again.** In v24 and v26 a validator was frozen for 7 hours and more than 4,200 blocks, and came back by itself. It took 21 minutes, see above. [Original analysis](rca/2026-11-12-v22-long-outage-rejoin.md)

### The chain halted at block 61 (v30-g2, 2026-11-21)
**Cause.** Validators did not all put the same committee number into block headers. Storage nodes saw the number go backwards, refused to confirm, and the chain stopped.
**Fix.** The number is now derived the same way everywhere.
**Tested again.** v30-g3 passed that height with no mismatch.

### Storage nodes froze 20 seconds into a load test (v30-g3, 2026-11-21)
**Cause.** A request handler held a configuration lock while waiting. When the configuration was updated at that moment, 8 of 24 storage nodes locked up. The chain halted later, at block 2,704.
**Fix.** The lock is no longer held while waiting.
**Tested again.** v30-g4 took the same load without a single frozen node during the observed test window.

### The chain halted at block 1,513 (v31, 2026-11-22)
**Cause.** The test set-up left too few resting validators to confirm storage, so confirmation fell further behind until the safety limit stopped the chain.
**Fix.** The minimum is now a hard rule, and three related defects were repaired.
**Tested again.** v31b, v31d and later runs passed that height. [Original analysis](rca/2026-11-22-v31-halt-1513.md)

### Slow decay without any load (v31c, 2026-11-22)
**Cause.** Expired messages were put back at the front of a queue and blocked valid ones. The bug was three months old. Test settings had hidden it, and it appeared when we switched to production settings.
**Fix.** Expired messages are dropped, and signature checks no longer hold the lock. We did not go back to the old settings.
**Tested again.** Over the comparable stretch, pauses above 12 seconds fell from 75 in v31c to 1 in v31d. [Original analysis](rca/2026-11-23-v31c-decay.md)

### Resting validators rejected valid certificates (v32 to v35, December 2026)
**Cause.** An internal clock moved only when a node handled one kind of message. Resting validators did not handle it, so their clock stood still and new certificates looked as if they came from the future.
**Fix.** The clock now advances in one place for every node. The first attempt, in v33, reduced the errors but did not remove them.
**Tested again.** Zero in v36, and zero in v37 when last reviewed. [Original analysis](rca/2026-12-06-v33-certificate-clock.md)

## What we take from this

- Several bugs were months old and showed only after a full restart or with production settings. Passing tests on a comfortable set-up proves little.
- A fix can cause the next incident. That is why each entry says whether it was tested again.
- Where the analysis checked for it (the 20-minute stop in v18 and the decay in v31c), all validators had the same ledger. The chain stopped or slowed down rather than splitting.

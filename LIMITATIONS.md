# Known limitations

Last reviewed: 2026-12-11. [简体中文](LIMITATIONS.zh-CN.md)

**Network**
- There is no public network, and no outside operator has taken part in the tests reported here.
- The test bed runs 19 expert (validator) and 24 guardian (storage) seats on a few machines in one private
  network; 7 validators vote at a time, with a threshold of 5. The design
  calls for 129 active validators per shard; behaviour at that size has not been demonstrated.
- One shard is active. Cross-shard value transfer is not enabled.

**Throughput** ([details](THROUGHPUT.md))
- All figures are for one chain with one bucket. Several buckets and several chains have not been tested.
- In the most recent load test on record (2026-11-23, production parameters), 30 tx/s was sustained and 60 tx/s failed after about
  five minutes. Fixes were merged; we have no record of a repeat load test since.
- The 3,280 tx/s run of September 2026 used an earlier code version and 11 validator seats.
- The current version has not yet had a dedicated throughput optimisation phase.
- Post-quantum signatures are much larger than the current ones. Throughput with them has not been measured.

**Stability**
- The longest run, 148 hours, failed silently after about 104 hours. In run v37 the committee kept rotating and seat transactions kept being included up to hour 120, the end of the judged window; v37 still failed two other criteria. See the [report](reports/2026/2026-11-23-six-day-run-silent-failure.md) and the [v37 result](reports/2026/2026-12-08-v37-hours-84-to-120.md).
- Deleted records stay in the state, so it keeps growing. After about four days the fast-sync snapshot passes its size limit, and a validator that falls behind can then no longer catch up that way. Not fixed yet.
- Fault drills were last run in mid-November 2026, on v26. The current version has not been through them.
- Memory of storage nodes still grows over time, see the [incident archive](INCIDENTS.md).

**Post-quantum migration**
- In progress. The first batch of code is merged but not in use: the running test bed still relies on classical signatures.
- The published account models cover state machines, not byte encodings, multiple shards or hardware attestation.

**Bridge**
- Not deployed on any network, and not audited by an outside firm.
- The design is still being revised. The published contracts are a snapshot, not the final version.
- The outbound proofs show that the registered committee signed a root. They do not prove that the committee was honest.

**Release gates**
- There is no run on record in which every gate passed. Many gates have no recorded execution in the archive used here, which starts
  in October 2026 and leaves out checks run outside the gate runner.

**Confidential computing**
- SEV-SNP attestation identifies the software that booted. It does not protect against an operator with physical access and
  the equipment to tamper with the memory bus.
- On the test bed the lock-down mode of the validator nodes is not engaged, because maintenance access is still configured.

**These reports**
- They are self-published. Until the node source is open, readers cannot reproduce the test-bed results.

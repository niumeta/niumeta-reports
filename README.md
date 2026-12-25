# NiuMeta engineering reports

Test records, failures and reproducible material from the development of NiuMeta, a permissioned, sharded ledger network
whose validator nodes run in AMD SEV-SNP confidential VMs.

**Status: pre-launch.** There is no public network yet. Everything measured here ran on a small internal test bed operated
by the project itself. The node source code is still private; the parts in [`reproduce/`](reproduce/README.md) are public now.

[简体中文](README.zh-CN.md)

## Start here

- [Incident archive](INCIDENTS.md): what broke, why, and whether the fix was tested again
- [Test-bed history](TESTBED.md): every rebuild since 30 October 2026, including six halted chains
- [Throughput](THROUGHPUT.md): what we measure, and why stability comes first
- [Fair questions](FAQ.md): audit, source code, decentralisation, and what would prove us wrong
- [Evidence](evidence/README.md): every block of every run, drill results, memory data, fingerprints of the raw files
- [Formal models](formal/README.md): bridge rules checked in 14 rounds, post-quantum and supervision designs
- [Root-cause analyses](rca/README.md): 20 original internal investigations
- [Known limitations](LIMITATIONS.md)

## Latest numbers

<!-- generated:begin -->

**Latest daily record: [2026-12-24 (UTC)](data/2026/2026-12-24.json)**

| Item | Value |
|---|---|
| Source commit (private repository) | `36b30217a58e` |
| Release gates defined | 443 |
| Latest result was on this commit: pass / fail / warn | 56 / 10 / 2 |
| Latest result was on an older commit: pass / fail / warn | 92 / 34 / 5 |
| No recorded execution | 244 |
| Static gates run that day | `36b30217a58e`: pass 56, fail 10, warn 2 |
| Last broad gate run | 2026-12-09, `552520447ac6`: pass 89, fail 4, warn 6, blocked 0, not applicable 22, skipped 1, not evaluated 0, truncated 0 |
| Internal test bed | no observation |

<!-- generated:end -->

A failed monitoring sample means that one of the [monitoring rules](data/README.md#monitoring-rules) fired, not that the chain stopped. On 2026-12-10 all 589 came from
our own 60-hour limit for builds without the storage fix.

A gate result only counts for the commit it ran on. The code base is in the middle of a post-quantum signature migration, so
older results are listed separately and gates will fail, be rewritten or be retired along the way. Field definitions:
[`data/README.md`](data/README.md).

**Latest result:** run v37 reached five days without a halt, but [failed two of the four criteria](reports/2026/2026-12-08-v37-hours-84-to-120.md) published for hours 84 to 120. The chain halted on 2026-12-17 at 12:14 UTC, at block 135,155, after 226 hours.

## What you can check yourself

| Material | What it shows | Time |
|---|---|---|
| [Ethereum bridge contracts and tests](reproduce/README.md#1-bridge-contracts) | Contract behaviour on a local EVM, including real BLS12-381 precompiles | about 20 minutes, mostly compilation |
| [Zero-knowledge guest programs](reproduce/README.md#2-zero-knowledge-guest-programs) | Two separately written implementations (SP1 and RISC Zero) of each statement | not re-timed here |
| [Cross-shard protocol model](reproduce/README.md#3-cross-shard-model) | Three safety invariants, exhaustively checked on a very small model | seconds |
| [Post-quantum account models](reproduce/README.md#4-post-quantum-account-models) | 46 configurations that must hold and 38 that must fail | about 3 minutes |
| [Post-quantum signature cross-check](reproduce/README.md#5-post-quantum-signature-cross-check) | Our reference vectors against independent Rust libraries | about 1 minute |

## Reports

| Test date | Report | Outcome |
|---|---|---|
| 2026-12-08 | [Run v37, hours 84 to 120: no halt, committee kept rotating](reports/2026/2026-12-08-v37-hours-84-to-120.md) | **Failed** two of four criteria |
| 2026-11-23 | [Six days without a stop, but not without a failure](reports/2026/2026-11-23-six-day-run-silent-failure.md) | **Silent failure after about 104 hours** |
| 2026-11-23 | [Load step at 60 tx/s with production parameters](reports/2026/2026-11-23-load-60tps-failed.md) | **Failed** |
| 2026-09-05 | [3,280 tx/s for 6 hours, 11 validator seats](reports/2026/2026-09-05-soak-3280tps-6h.md) | Passed on the fourth attempt |

Both were measured on the smallest unit, one chain with one bucket. [Throughput](THROUGHPUT.md) explains what that means and what has not been measured.

## How this repository is kept honest

- Numbers in `data/` and in the table above are computed by a script from raw records. Nobody edits them by hand.
- Published daily files are never changed. Mistakes are corrected by a new entry in [`corrections/`](corrections/README.md).
- Failed tests are published too. Names of gates that currently fail are withheld until fixed; their count is not.
- Pass criteria for major tests are to be published in [`plans/`](plans/README.md) before the test starts. The two reports above
  predate this repository, so that was not done for them.
- Each daily file carries a digest of the private source tree, so that the code can be matched against these records once it
  is opened.
- Report text is drafted by an AI model from internal records. This is self-reported material, not an independent audit.

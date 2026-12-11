# Daily data

One JSON file per UTC day, written by a script after the day has ended. Files are added, never changed.

| Field | Meaning |
|---|---|
| `source.commit` | Last commit on the private main branch before the end of the day |
| `source.digest`, `testbed.build_source_digest` | `source-digest-v1`, see below |
| `release_gates.defined` | Gates in the manifest at that commit, without those marked for retirement |
| `latest_result_per_gate` | Most recent PASS / FAIL / WARN of each gate in the archive of the gate runner, split by whether it ran on exactly `source.commit`. Runs made while developing a gate are included, so some failures may be deliberate negative tests |
| `runs_today` | Every gate run started that day. `passed_gates` lists passes only; names of failing gates are withheld until fixed |
| `last_broad_run` | Latest run with at least 100 gates concluded and at least 50 actually executed |
| `BLOCKED` | Could not run because something it depends on failed or was missing |
| `testbed.window` | Part of the day in which blocks were observed |
| `block_interval_s` | Time between first sightings of consecutive blocks by the monitor |
| `transactions_applied` | Growth of the median seat's counter, system transactions included |
| `view_changes` | Growth of the counter summed over all seats, between the first and last sample of the day |
| `min_seats_reachable` | Lowest number of seats that answered a monitoring round after start-up |
| `sev_snp_attestation_at_deploy` | Attestation round trips when the run was deployed, not repeated daily |
| `monitor_samples` | One-minute monitoring rounds. A round counts as failed if any failure rule fires. `failure_rules` and `warning_rules` (from 2026-12-11) count the rounds per rule, see below |

## Monitoring rules

Rules judge a sliding 10-minute window unless stated otherwise. A failed sample is not the same as a stopped chain.

| Rule | Fires when |
|---|---|
| F4 | A seat submits no ready pulses, or none of them reach a block |
| F4b, F4c | Warning: more than 20% of a seat's ready pulses expire on one path (F4b), or two in a row expire (F4c) |
| F5 | The fast-sync snapshot is above 80% of its size limit, or was refused as too large |
| F8 | Blocks are almost empty. Expected without load |
| F9, F9b | Warning: the state grows too fast per block (F9), or more than half of it is records that were deleted (F9b). Known storage problem, not fixed yet |
| F10 | A seat has to resubmit its daily hardware attestation too often |
| F11 | Warning: fewer than 8 different seats were swapped into the committee in 600 blocks |
| F12 | Warning: snapshot storage on the storage nodes grows faster every day |
| F17 | The run is longer than 60 hours on a build without the storage fix. A time limit we set ourselves, not a fault seen in that sample |
| F18, F18b | A resting seat cannot keep its view of the committee up to date, or rejects an update to it |

Other rules are described here when they first appear in a daily record.

**2026-12-10:** all 589 failed samples of that day come from rule F17, which started at hour 60 of run v37 (14:11 UTC).

## source-digest-v1

Take every regular file in the commit whose name ends in `.rs`, `.sol`, `.c`, `.h`, `.proto`, `.dart`, `.kt` or `.swift`, or is
`Cargo.toml`, `Cargo.lock` or `rust-toolchain.toml`. Skip the top-level directories `docs`, `deploy`, `vercel`, `newdesktop`, `ppt` and
`records`. Sort by path (bytes). For each file write `<sha256 of content, hex>`, two spaces, the path and a newline. The digest is the SHA-256
of that text.

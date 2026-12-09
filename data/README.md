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
| `monitor_samples` | One-minute monitoring rounds. One failure rule fires when blocks are almost empty, which is expected without load |

## source-digest-v1

Take every regular file in the commit whose name ends in `.rs`, `.sol`, `.c`, `.h`, `.proto`, `.dart`, `.kt` or `.swift`, or is
`Cargo.toml`, `Cargo.lock` or `rust-toolchain.toml`. Skip the top-level directories `docs`, `deploy`, `vercel`, `newdesktop`, `ppt` and
`records`. Sort by path (bytes). For each file write `<sha256 of content, hex>`, two spaces, the path and a newline. The digest is the SHA-256
of that text.

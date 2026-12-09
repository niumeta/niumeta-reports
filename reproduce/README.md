# Reproduce

`src/` is an unmodified export of selected files from the private repository. [`SOURCE.json`](SOURCE.json) names the commit;
`sha256sum -c SHA256SUMS` in this directory checks the files. Comments and some file names are in Chinese, and some comments refer to internal
documents that are not published. Commands below start in this directory.

Own code is under Apache-2.0 ([`LICENSE`](../LICENSE)). Vendored verifier sources under `src/bridge/contracts/vendor/` keep their own licences,
one of them GPL-3.0.

## 1. Bridge contracts

Not deployed, no outside audit, design still being revised. Needs Foundry 1.7.1, Python 3 and network access for the first command.

```sh
cd src/bridge/contracts
./provision_deps.sh        # fetches pinned dependencies and checks their hashes
audit/run_tests.sh         # two profiles; the second uses the real BLS12-381 precompiles
```

Checked 2026-12-09 from a clean export:

| Profile | Suites | Passed | Failed | Skipped | Time |
|---|---:|---:|---:|---:|---:|
| cancun | 32 | 365 | 0 | 8 | 13 min |
| prague | 11 | 146 | 0 | 0 | 6 min |

The 8 skipped tests need the real precompiles, which only the second profile provides. The profiles overlap, so the totals should not be added up.
Almost all of the time is compilation.

Scope, invariants, accepted risks and the points the authors are least sure about are in `audit/README.md`.

## 2. Zero-knowledge guest programs

`src/bridge/niumeta-zk-public/README.md` describes the programs and what they do and do not prove. Each workspace has its own build instructions.
The `repro-build.sh` scripts expect the layout and git history of the private repository and do not run unchanged here. We did not rebuild these programs
for this publication.

## 3. Cross-shard model

Needs Java 17. Fetch the fixed TLC release once (SHA-256 `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`):

```sh
curl -fLO https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar
cd src/cross-shard
java -cp ../../tla2tools.jar tlc2.TLC -workers 4 -config CrossShardProtocol.cfg CrossShardProtocol.tla
```

Checked 2026-12-09: no error, 2,508 distinct states, complete search. The model is very small (3 shards, 1 account, 2 messages) and checks
safety only, not liveness. It says nothing about the implementation.

## 4. Post-quantum account models

Key rotation, recovery and guardian approval as state machines. With the jar from section 3:

```sh
cp tla2tools.jar src/pq/account-models/
cd src/pq/account-models
bash run.sh > got.txt      # compare with tlc_results.txt
```

Checked 2026-12-09: 46 configurations hold and 38 give a counterexample, the same ones as in `tlc_results.txt`. State counts of the
counterexamples vary between runs. The 38 are intended: some remove a rule to show that it is needed, others record situations in which the
design does lose, such as a lost phone without guardians.

## 5. Post-quantum signature cross-check

Compares reference vectors for ML-DSA, ML-KEM and SLH-DSA with independent Rust libraries. Needs a Rust toolchain.

```sh
cd src/pq/signature-crosscheck
cargo run --release --locked
```

Checked 2026-12-09: 10 of 10 lines `true`, and 272 of 272 SLH-DSA-SHA2-128s comparisons between two libraries agree (last line, in Chinese: passed 272, failed 0).

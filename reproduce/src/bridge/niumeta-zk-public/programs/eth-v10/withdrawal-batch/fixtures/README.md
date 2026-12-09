# Golden vectors — withdrawal-batch / keepalive guests (P3-A)

Produced by the **guest executor** (SP1 `=6.10.0`, `sp1-sdk` `execute`, no proof) on
deterministic fixtures (`../../host`, seeds fixed in `host/src/main.rs`). The host re-derives
the same bytes from `niumeta-zk-eth-batch::abi` and asserts equality before writing.

**Keep-alive vectors regenerated 2026-11-09 (§10.4 in-place revision, 12 words / entry: +10 `status_time`,
+11 `committee_unchanged`)** — the 6 `../../keepalive/fixtures/keepalive_*` files changed (JSON adds per-entry
`committeeUnchanged`); every batch / activation vector is byte-identical to the previous v3 run. All 19 vectors, the
41 negative fixtures and a 300-case byte-mutation corpus are replayed through the independent RISC Zero guests
(`../../../eth-r0/diff-sp1-r0.sh`): identical journal on accept, both reject otherwise. vkeys / image ids: P3-A §10.13.

**Regenerated 2026-11-09 (public values v3, P3-A §10)** — supersedes everything below about v2: batch PV 23 words
(736 B, tag `NiuMeta_EthWithdrawBatch_v3`, word 1 = `0x0301`), keep-alive 6 + 10 words / entry (tag
`NiuMeta_EthAnchorKeepAlive_v3`, `0x0302`), activation 14 words (tag `NiuMeta_EthShardActivate_v2`, `0x0303`, files
`../../keepalive/fixtures/activation_h{0,1}.*`); endpoints carry `pkRoot`, anchor commit v2, leaf v2 (78 B, `claimNotAfter`),
status leaf (`sealedTotal`, `flags` bit 0 = halt), `policyDigest` over the C-8 policy (fixture `deployedAt` = 1 789 000 000).
New cases: `*_sameroot` (G-5 static-committee hand-off), `*_halt` (R2-b), `keepalive_s1_h0*` (0-hop status-only).
JSON adds `endCommittee` / `newCommittee` (`eip2537Keys`, `pkRoot`, `pkPath0`, `pkPath128`) for pause-authority tests.
`negative.txt` has the v3 negative set; `cycles.csv` the v3 executor counts. The v2 `*.pv.hex` / `*.json` are replaced.
vkeys (local `cargo prove build`, non-reproducible): batch `0x0027dbe711f930cf178a5603056de44539238e562d907b6af03feb19c6445eff` (ELF sha256 `337dfce5…bb106`), keep-alive/activation `0x0001d7a31a376fb0ffc32f46d1b465abe5283d139e91e88a7cc627286c98e83f` (ELF sha256 `183c879f…671b`).
Canonical §10.11 witnesses for the RISC Zero differential run are written to a scratch dir (`matrix … <wit_dir>`), not committed.

Previously regenerated 2026-11-09 (P1 C-12, public values v2): batch tag `NiuMeta_EthWithdrawBatch_v2`, 16 words
(word 7 = `prev_start_height` = chain-start endpoint height); keep-alive tag `NiuMeta_EthAnchorKeepAlive_v2`,
7 words / entry (word 2 = `prev_start_height`). Encoding only — guest judgement logic unchanged; matrix 12/12
`pv_matches_host`, negative 16/16 still rejected. ELF vkeys (local build, non-reproducible): withdrawal-batch
`0x00a060853a9212d974ab4c5accbe6ad4d8717d82124f908bfa039d8c45e24379`, keep-alive
`0x0000bb798616d8f8843fec395f71a80cc9f320a9e891f55e22bf65f15e83aa2c`.

Previously regenerated 2026-11-08 (E-2/E-4): `networkId = keccak256(abi.encodePacked("NiuMeta", genesis_hash))`,
fixture `genesis_hash` = `0x42`×32 (stdin input of both guests); build constant `NIUMETA_ZK_CHAIN_ID=1`.
`batch_b10_h0.plonk.pre-e24.*` belong to the pre-E-4 ELF (480-byte v1 public values) and are stale. A copy of every `*.json` / `*.pv.hex`
lives in `contracts/test/Ethereum/fixtures/guest/` and is replayed by `BatchAtmGolden.t.sol`; re-copy after regenerating. `atm` =
`0x5FbDB2315678afecb367f032d93F642f64180aa3`, shard 3, `batch_seq` 7, `fee_recipient` = `0xfe…fe`.

| File | Content |
|---|---|
| `batch_b{1,10,50}_h{0,1,3}.pv.hex` | 512-byte (v2) batch public values (one hex line), B leaves, 0/1/3 committee hand-offs |
| `batch_*.json` | everything the Solidity side needs: `prev` / `end` endpoints, `prevAnchor` / `endAnchor`, `leafRoot`, `totalAmount`, every leaf (`index, withdrawalId, recipient, amount, maxFee, leafHash, path`) |
| `../../keepalive/fixtures/keepalive_s{1,3}_h{1,3}.pv.hex` / `.json` | keep-alive PV (1 or 3 shards: 0, 3, 39) and per-shard `prev` / `end` |
| `cycles.csv` | executor cycle counts of the same runs |
| `negative.txt` | 16 negative cases (guest exit_code = 1, no public values) |
| `batch_b10_h0.plonk.calldata.hex` / `.plonk.vkey.txt` | a **real** SP1 6.10.0 PLONK proof of `batch_b10_h0` (964 B + 4 B selector) and its vkey; verifies on sp1-contracts v6.1.1 `v6.1.0/SP1VerifierPlonk` (281 772 gas) and through `submitBatch`. The vkey is tied to the locally built (non-reproducible) ELF |

## How P1-B contract tests should use them (not wired in by P3-A — the contracts tree is owned by another task)

For each `batch_*` fixture:
1. `vm.chainId(1)`; `vm.warp(prev.startTime)`; deploy `NiuMetaBatchAtm` at `atm` (`deployCodeTo`) with
   `networkId` from the JSON and genesis shard = `shard`, genesis endpoint = `prev`.
2. Assert `anchorCommitOf(shard, prev) == prevAnchor`, `anchorCommitOf(shard, end) == endAnchor`,
   `leafHashOf(shard, batchSeq, leaf_i) == leaves[i].leafHash`.
3. `vm.warp(end.startTime + 600)`; mock SP1 approves `(vkey, pv)`; `submitBatch(proof, pv, st)`
   with `st = {effCommit: prevAnchor, effEpoch: prev.epoch, effTime: prev.startTime, 0…}` must succeed.
4. After the delay, `claim(meta, leaf_i, 0, path_i)` must succeed for every leaf.

Keep-alive: same deployment with all listed shards; `keepAlive(proof, pv, sts)` must succeed.

This exact flow was run once against the current `NiuMetaBatchAtm.sol` from a scratch Foundry
project outside the contracts tree (12/12 pass, 2026-11-08; see the P3-A report). Note the
genesis anchor's `effTime` is the deployment time, so a fixture's hand-off end `startTime` must
be ≥ deployment time (else `BA_AnchorTimeRegress`) — hence `warp(prev.startTime)` before deploy.

## Regenerate

```bash
cd NiuMeta-Open-Source-Gateway/niumeta-zk-public/programs/eth-v10
(cd withdrawal-batch && cargo prove build) ; (cd keepalive && cargo prove build)
cargo run --release -p niumeta-eth-batch-host -- matrix <withdrawal-batch.elf> <keepalive.elf> <out_dir> [<wit_dir>]
cargo run --release -p niumeta-eth-batch-host -- negative <withdrawal-batch.elf> <keepalive.elf> [<wit_dir>]
cargo run --release -p niumeta-eth-batch-host -- mutate <withdrawal-batch.elf> <keepalive.elf> <wit_dir> <per_case>
```
Output must be byte-identical to the files here (any difference = encoding drift).

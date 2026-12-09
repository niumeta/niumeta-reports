# Formal models (TLA+)

[简体中文](README.zh-CN.md)

Design rules checked with the TLC model checker, including the runs where a rule was shown to be wrong. These models check **designs, not the implementation**:
a rule that holds here can still be coded incorrectly. Most comments and reports are in Chinese.

| Folder | What is modelled | What is published |
|---|---|---|
| [`bridge-core/`](https://github.com/niumeta/niumeta-reports/tree/main/formal/bridge-core) | Rules of the Ethereum bridge: halts, vetoes, committee terms, deposits and exits under dishonest minorities and bribery | Rounds 1–14 (2026-11-27 to 12-06): every module, every run with its state count and verdict, counterexamples, the report of each round, and the summary reports of rounds 13 and 14 |
| [`pq-design/`](https://github.com/niumeta/niumeta-reports/tree/main/formal/pq-design) | Parts of the post-quantum design: key custody (06), consensus certificates, beacon and storage audits (08, 21), genesis and quantum emergency (10), TEE pinning and node registration (12), guardian dispersed storage (15) | Modules, configurations, run scripts and recorded results |
| [`supervision/`](https://github.com/niumeta/niumeta-reports/tree/main/formal/supervision) | The supervision state machine that decides when storage is confirmed | Module, configuration and the recorded run |
| [`../reproduce/src/cross-shard`](../reproduce/README.md#3-cross-shard-model), [`../reproduce/src/pq/account-models`](../reproduce/README.md#4-post-quantum-account-models) | Cross-shard transfers; key rotation and recovery | Already published, with instructions |

## How to read the results

- **Holds (exhaustive):** TLC visited every reachable state of that configuration and the property held. **Bounded:** it stopped before the end; only the part visited is covered.
- **Violation** is often intended: each property is paired with a deliberately broken variant (a negative control) that must be caught. Otherwise a passing check could mean the model cannot see the problem at all.
- The models are small: few accounts, shards and days. Larger cases are argued in the reports, not checked.

## What is held back

Round 15 of the bridge models (2026-12-07) found two gaps that matter once several shards are active. The design text that closes them has not been written yet. We will publish round 15
when it has. Running with one shard, as today, is not affected.

## Rerunning

Each round folder contains the generator and run scripts it used. The rounds used TLC 2.19 from the v1.7.4 release (SHA-256 `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`).
Paths to our machines were replaced by placeholders such as `〈模型目录〉`; adjust them to run locally. Some configurations need tens of gigabytes of memory and hours.

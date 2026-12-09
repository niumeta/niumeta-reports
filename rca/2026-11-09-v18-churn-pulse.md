> 内部原始记录，台架 v18，2026-11-09。由 AI 模型（档位见正文）做只读分析，写于修复之前，所以文中的“未修复”“建议”反映的是当时的状态，后续结果见[故障档案](../INCIDENTS.zh-CN.md)。发布时只删去了内网地址、机器路径、主机编号和账号名，主机编号改为主机 A–D；另有少数尚未确认已修复的潜在问题段落已删去并注明。其余内容原样保留，包括当时的错误判断和更正。
> Internal original record, test bed v18, 2026-11-09. Read-only analysis by an AI model, written before the fix: "not fixed" and proposals reflect that moment. See the [incident archive](../INCIDENTS.md) for what happened next. Only internal addresses, paths, host numbers and account names were removed; a few passages on possible issues not yet confirmed fixed were removed and marked. Everything else is unchanged, including mistaken guesses and corrections.

# v18 RCA: beacon host-assignment churn / self-sent pulse expiry / wrong-endpoint hints
Read-only analysis, 2026-11-07 ~06:30-06:47Z (h~650..832), deployed c598bdc7e. Sources: v18/samples t000..t006, minute18.tsv, live /metrics scrapes
(scratchpad only), code in 〈仓库〉/. No node touched. Confidence tags: [H] high, [M] medium, [L] low.

## 0. Corrections to the interim numbers
- `l2_expert_beacon_host_assignment_changed_total` is incremented on EVERY node for the same block
  (client-expert/src/adapters/runtime_adapter/adapter/finalize_apply/wp2_block_end/wp2_beacon_host.rs:128-129; condition
  `sum.initialized || !sum.failed.is_empty() || !sum.started.is_empty()`). All 19 nodes show the identical value (t006: 181 on each).
  The interim "sum over nodes" (3439, +475/10min) is therefore 19x the chain value. Chain value: 181 blocks with planner activity in
  h0..646, 207 at h832; = ~25 blocks per 100 blocks while rotating, ~11 per 100 blocks while the Working set is static. [H]
- The metric counts "blocks with started/failed handoffs", NOT buckets moved and NOT cutovers (Op 0xB7 Success writes owners in the tx path,
  beacon_handoff_outcome_committed.rs:~395-405, and is not counted). Real bucket moves: handoff_committed_end is per-involved-node, so
  500 success events = ~250 completed handoffs + 38 expired + 11 abandon over h250..646 (129 buckets => ~2 moves per bucket). [H]

## 1. Beacon host-assignment churn
### 1a. Is feature 109 active? YES [H]
deployed params/genesis/beacon_host_planner_hysteresis.toml = `activation_height = 0`; boot reader
client-expert/src/beacon_host_planner_hysteresis_boot.rs:33 feeds `planner_hysteresis` into `CommittedBeaconHostFactsAdapter`
(wp2_beacon_host.rs:89-101); `materialize_with` computes `hyst_on = height >= a` (beacon_handoff_outcome_committed.rs:922).
The planner runs the hysteresis branch; it just does not cover the churn source below.

### 1b. Root cause [M-H]: churn is orphan-bucket handoff, and orphans are exempt from 109 by design
- Candidates for E_beacon are ONLY the committed Working roster at that height (wp2_beacon_host.rs:60-62 `committed_roster_covering`,
  `in_rest_zone: false`), then filtered by committed pulse liveness (600 blocks; holders 600+100 via
  derive_e_beacon_with_grace, beacon_handoff_outcome_committed.rs:697-718), seat Active, caps host_capable, not cooling (e_beacon_in_txn:720-739).
- Orphan bucket = owner not in E: `cands` filter `!caps_of.contains_key(&owners[b])` (plan_beacon_host_handoffs_with:~826). Orphans bypass
  `rebalance_allowed` and `return_ban` (code comment at :826 and module doc lines 40-52, "孤儿桶不受限（可用性优先）"). The 109 grace window
  explicitly does NOT cover a holder that leaves the Working roster (module doc lines 44-48).
- Lab Working roster = 7 (`consensus_roster_target 7`) out of 19 experts, and turbulence does Pop1/Push1 EVERY block while it runs
  (live 1 s poll of working_set_root on 主机C:席4, h804-821: ws changed at 17 of 18 consecutive heights). Mean Working tenure ~7 blocks.
  Every Pop of an E member that holds buckets orphans all its buckets (cap = ceil(129/|E|), so 20-40+ buckets) and every orphan needs a
  100-block handoff window (BEACON_HANDOFF_OUTCOME_WINDOW_BLOCKS).
- Timeline fits: changed_total = 0 until h226 (E empty: no committed pulse yet, assignment stays genesis seed), jumps to 48/node by h331
  (turbulence rotation starts ~h250 and first pulses land; initial mass-orphaning of the genesis-seed owners), then +50, +58, +25 per ~105
  blocks while rotating; during the static Working set h685..~795 (ws root 1855897144 unchanged for ~110 blocks) the rate drops to ~11/100 blocks
  (192 -> 203 over h729-795) and rotation resumed at ~h797 (ws changes every block again).
- Hysteresis behaves as designed: Pop1/Push1 keeps |E| (and cap) constant, so rebalance_allowed is true all the time (stable_since is old), but the
  planner only rebalances when a host's load > cap, which orphan handoffs alone do not cause. So the 100-block cap-stability gate is not the lever.
- Secondary amplifier [M]: failed handoffs (expired 38 + abandon 11 of ~300) -> `set_bucket_not_before` + `record_host_failure` ->
  a cooled host is dropped from E for 600 blocks (host_cooling in e_beacon_in_txn) even if it is a current holder => its whole bucket set becomes
  orphan again. The failures themselves are inflated by the Working turnover (new owner popped to Rest mid-handoff) and by seat-tx inclusion
  problems (section 2: 0xB7 reports are seat txs).
- Static-era residual (+11/100 blocks with no roster change) is the tail of expiries/restarts from handoffs started before the pause; could not
  be separated further because the `WP2: beacon host assignment materialized` INFO line is not emitted in expert logs (log filter shows only
  `consensus:` INFO), so no per-block (initialized/failed/forced/started) breakdown exists. [L for the residual]

### 1c. Lab-scale artifact [M]
With |Working| = 7 and 1 pop/block, P(pop hits a holder) ~ 1/7 per holder per block. In the production envelope (|Working| 5160, 129 holders)
it is 129/5160 = 2.5% per block (~1 handoff event / 40 blocks). So absolute lab numbers over-state production churn by ~two orders; the structural
question is whether leaving Working should orphan buckets at all.

### 1d. Proposed fix (design only)
Root cause fix = decouple "holder keeps its buckets" from "holder is in this block's Working roster":
- Add committed fact `beacon_host_left_working_v1` (kind 0x33, key principal -> height it first left the committed Working roster), written by the
  same block-end step (it already reads the committed roster each block). In `derive_e_beacon_with_grace`, a CURRENT holder that left Working stays
  in E for `BEACON_HOST_HOLDER_WORKING_EXIT_GRACE_BLOCKS` (suggest = 3 x handoff window = 300) as long as seat Active + liveness + caps hold.
  It still cannot receive new buckets (only non-holder candidates must be in Working), so the Rest-never-hosts rule for NEW assignments is intact;
  buckets drain gradually through normal (non-orphan) rebalance, which 109 already rate-limits.
- This changes committed bytes / block validity => new ConsensusFeature (next free after 110; activation plan from genesis only, dev 0, prod unset).
  Needs user sign-off because it softens "Rest never hosts" (§7 Q4) for existing holders only. No operator config, no fallback, no new signature.
- Do NOT "fix" by exempting orphans from MAX_START_PER_BLOCK or raising the liveness window further; and do not add a per-node/log suppression.
- Metric hygiene (no consensus impact): emit once, label by event (started/failed/forced) and add buckets_moved; emit INFO per block at a log
  level the bench actually captures.

## 2. Self-sent pulse expiry (48%, v17 49%)
### 2a. Real liveness bug, not a metric artifact [H]
- expert_self_tx_fate_total semantics are right: sweep_awaiting (client-expert/src/network/seat_tx_handoff.rs:~870-889) calls
  mc-ranking rt_rules::awaiting_decision: Included iff the account nonce is consumed in the committed head, Expired iff head header time > tx.deadline
  and nonce unconsumed. Removal from `awaiting` is single-shot, no double count.
- Independent confirmation: committed pulses (l2_expert_node_liveness_pulse_total{accepted}, all roles, same on every node) = 35 (h16), 41 (h226),
  107 (h331), 178, 237, 265 (h646), 272 (h757), 308 (h832). Expected on-schedule ~19 experts/25 blocks (+guardians) ~0.8/block. Observed 0.68, 0.56,
  0.27 per block (t3->t6 windows), then 0.06/block during h646-757 and 0.48/block after h757.
- Rest nodes are worst: 主机A-席1 sent 76 handoffs, included 12 / expired 35 at h646 (74% expiry); from h646 to h832: included 12 -> 13,
  expired 35 -> 53. Cluster-wide pulse fates: t2 inc 8/exp 273 (everything expired before h226), t6 inc 167/exp 408.
- Receiver side accepts them: receipts queued 55 + already_known 8 of 63 sent (no reject), rehandoff accepted 15. Loss is AFTER the handoff.

### 2b. Where they die [M]
Pulse deadline = as_of header time + 42 s (node_liveness_runtime.rs:254, mc-node-types NODE_LIVENESS_PULSE_DEADLINE_SPAN_MS) ~ 7 blocks; the receiver
stales a leaf at deadline + 12 s (SEAT_LEAF_STALE_SLACK) and the sealer prunes it 2 blocks earlier (SEAT_LEAF_PRUNE_MARGIN_BLOCKS=2,
mc-consensus/src/seat_leaf.rs:35-40,125-160). The whole path (handoff RPC -> seal tick -> dissemination -> cert (thr 5 of 7) -> a proposer references
it -> block) must fit in ~5 blocks.
- Seat-only batches almost never reach a block: batch_dag_seat_batch_fate_total cluster sum sealed 3961, included 60 (1.5%), pruned_unreferenced
  ~1300 growing (主机C:席4 +180 in 100 blocks), reseal_stale_drop 2805, outstanding ~250-400 per Working node. Same leaf is resealed again and
  again (851 leaves -> 528 batches on 主机C:席4; fate != Included releases the instance key, seat_leaf.rs `seat_batch_fate`), i.e. thrash.
- The bench packs on the LEGACY path: params/genesis/block_packing_plane.toml (deployed copy identical) `packing_path = "legacy"`,
  `main_track_activation_height = -1`, `quorum_batch_plane = -1`; start-host-experts.sh only switches to the lab-arm plane when
  M2_FOUR_RING_LAB_ARM=1. On the legacy path a proposal's block body is its own `tx_ids`; batch refs are attached only when certified batches EXACTLY
  cover tx_ids (mc-consensus/src/batch_store/cert.rs `certified_batch_ids_exactly_covering`, `legacy_refs_coverage`). Observed:
  l2_expert_finalize_apply_body_source_total refs_attached=1 only 16 of ~790 blocks (主机C:席4), `tx_ids` source 633, while batch_dag_promote_batches=862.
  A sealed seat leaf is drained out of the unsealed queue (batch_dag_tick_tx_drained_on_seal_total), so in legacy packing it lands only when the
  leaf's holder seat happens to propose within the window AND its batch is already certified. The F2/SeatTxHandoff design (ADR-Turbulence-BatchDAG-001
  s2.3 item 7) assumes refs-first packing where any proposer can reference any certified seat batch; that is not what this bench runs.
  => v17 and v18 give the same ~49% because the transport changed (handoff fixed) but the inclusion path did not.
- Contributing: Working-set turnover (1 pop/block) removes the holder before it proposes or certifies (receivers drop `origin_not_in_roster`
  1100-1400 per node and `seat_leaf_stale` 100-220 per node; "self-ack skip: local not in sealed batch roster" WARN on newly pushed seats).
- Observation not explained [L]: pulse landing is bursty and anti-correlated with a static Working set (7 accepted in ~110 blocks while ws static
  h685-795, ~0.5/block once rotation resumed). Worth one more probe (proposer rotation vs. leaf holder) before choosing the fix.
- Knock-on: expert pulses gate Push-In (100-block liveness window) and E_beacon (600), so pulse starvation both stalls turbulence (ws frozen ~110
  blocks) and shrinks E, feeding section 1.

### 2c. Proposed fix (design only)
Make inclusion independent of "holder proposes next": 
- Preferred: run the bench with the main-track/refs-first plane for the F2 validation (existing lab-arm switch M2_FOUR_RING_LAB_ARM; no code change,
  no committed-byte change) and treat "legacy + peer_da seat batches" as an unsupported combination; add a start-time lint that refuses seat-only
  sealing when `packing_path = legacy` (config consistency check only).
- If legacy packing must carry seat leaves: on the legacy path the receiving Working seat must keep the leaf in the proposer-visible tx pool until
  consumed/stale (not drain it into a seat batch), OR every Working seat must be able to propose a certified foreign seat batch. Either changes
  which txs a proposer may pack => block validity / cross-seat agreement; needs a new ConsensusFeature and a new T3 review. No deadline widening
  (the 42 s span is a block-rule look-back bound; widening reduces freshness security) and no config fallback.
- Metrics: add `seat_tx_handoff_inclusion_latency_blocks` (as_of -> consumed height) and a per-stage drop counter (sealed / cert / referenced / included)
  so the loss stage is observable without log archaeology.

## 3. wrong-endpoint hints (~4.7/min, 45% owner_endpoint_missing)
Mostly a consequence of #1 [M-H]. Counters (sum of 19): hints 182 (h331), 266, 336, 364 (h646); owner_endpoint_missing 132, 152, 152, 152.
The missing component is frozen since h436 (committed expert_beacon_endpoint_v1 count flat 247 = 13 per node), so every hint after h436
(98 of 98) is "owner known, client still used the previous owner": each completed cutover (about 250 in the run) redirects every client slot of
that bucket once. The early 45% "missing" was new owners whose 0x1C v2 endpoint was not yet committed (needs 7 distinct ring reports). Live rate now:
node 主机A:席1 hints 17 (12 missing) vs 39 on 主机A:席0 -> still tracks handoff completions. It will fall with the churn fix in 1d and is not an
independent bug. The residual `owner_endpoint_missing` share only matters after a NEW host joins E; 0x1C v2 reports are guardian txs (not the seat path).

## Confidence summary
1: orphan-driven churn [M-H] (code + timeline; per-block breakdown unavailable); counter 19x [H]; 109 active [H].
2: real, not artifact [H]; legacy packing + seat-only batches unreferenced as dominant cause [M]; burst anti-correlation unexplained [L].
3: consequence of 1 [M-H].
Evidence files used: v18/samples/v18-t00{0..6}/e-*.m, minute18.tsv, RESULT-interim.md; live scrapes not stored in the evidence dir.

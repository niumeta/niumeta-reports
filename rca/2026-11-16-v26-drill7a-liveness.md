> 内部原始记录，台架 v26，2026-11-16。由 AI 模型（档位见正文）做只读分析，写于修复之前，所以文中的“未修复”“建议”反映的是当时的状态，后续结果见[故障档案](../INCIDENTS.zh-CN.md)。发布时只删去了内网地址、机器路径、主机编号和账号名，主机编号改为主机 A–D；另有少数尚未确认已修复的潜在问题段落已删去并注明。其余内容原样保留，包括当时的错误判断和更正。
> Internal original record, test bed v26, 2026-11-16. Read-only analysis by an AI model, written before the fix: "not fixed" and proposals reflect that moment. See the [incident archive](../INCIDENTS.md) for what happened next. Only internal addresses, paths, host numbers and account names were removed; a few passages on possible issues not yet confirmed fixed were removed and marked. Everything else is unchanged, including mistaken guesses and corrections.

# RCA — v26 drill 7a (SIGSTOP 2 Working seats 30 min, SIGCONT) — FAIL

- Analyst: T4 (Fable 5.2, high effort), read-only; date 2026-11-15
- Bed build: `bed/v26` `fcfb3417b`, source `〈构建树 v26-src〉`
- Status: DONE (2026-11-15)


## Q1. `cadence_recover_min_le8=0` — what it measures, and whether cadence recovered

**Definition** (`d7_tools.py` `cmd_cadence`, inner `rec(th)`): rows are per-minute buckets from the window start;
a minute is "good" when it has >= 3 blocks and median block interval <= `th` s. `recover_min_leN` is the index `k`
of the first minute from which **every** later minute is good; `-1` means never. So:

- `0`  = cadence was good from minute 0 of the window, i.e. **it never degraded** (best possible value);
- `-1` = genuine non-recovery.

The pass rule in `run-d7-from2.sh` is `0 <= rec8 <= 10`. `rec8=0` therefore **passes**. The value 0 is not the cause
of the FAIL and the metric is not mis-specified for 13-of-19 Working with 2 seats stopped.

**Cadence evidence** (`v26/heights26.txt`, `d7a-cadence.tsv`, `d7a-cadence-after.tsv`):

| window | blocks | blocks/min | median dt | max dt | gaps > 7 s |
|---|---|---|---|---|---|
| 30 min before SIGSTOP (08:57–09:27Z) | 300 | 10 | 6.002 s | 6.28 s | 0 |
| hold, SIGSTOP 09:27:07Z -> SIGCONT 09:58:02Z | 297 | 9–10 | 6.002 s | 12.00 s | 3 |
| 22 min after SIGCONT | 220 | 10 | 6.001 s | 6.27 s | 0 |

The only disturbance: three single missed slots (12 s) at h=3320 (09:28:39Z, +91 s), h=3332 (09:29:57Z, +169 s),
h=3349 (09:31:45Z, +277 s). `gap_gt12s_blocks=0`, `max_dt_s=12.0`, `chain_stalled=0`. Compared with v25 (18 s gap,
exit88 +6, InvalidProposal +50) liveness under 2-of-13 loss is now good.

**Actual FAIL causes** (from the pass logic, all other criteria met): (a) `logchk_fatal_delta_ok=0` because
`delta_exit88=2` with `exit88_exempt_stopped_seat=0`; (b) `reentered_self_invalid_proposal=2`
(`[ "$si_inv" = 0 ]` fails). See Q2 / Q3.

## Q2. The two exit-88 events

**Which processes.** Exactly the two SIGSTOPped seats, at the instant of SIGCONT; no third process exited.

| seat | host / unit / log | old pid | SIGCONT (run-d7.out) | exit-88 line (UTC) | log line no. |
|---|---|---|---|---|---|
| `主机D:席1` principal `6f799deb…5622` | 客机4 / `〈systemd 单元〉` / `expert-14.log` | 237438 | 09:58:02Z | 09:58:02.576121Z | 45556 |
| `主机C:席3` principal `b63b45f5…0056` | 客机3 / `〈systemd 单元〉` / `expert-10.log` | 246567 | 09:58:04Z | 09:58:04.102114Z | 45035 |

Log excerpts (客机4 `expert-14.log` 45555-45556; 客机3 `expert-10.log` 45034-45035 are identical apart from time and `elapsed_ns=1855501201089`):

```
09:58:02.576047Z ERROR watchdog.rs:511: [watchdog] harness relaxed 豁免窗已关闭，恢复 exit 88 / exit 89 升级路径 shard_id=0 elapsed_ns=1855475088450 reason="window_elapsed" episodes_used=0
09:58:02.576121Z ERROR watchdog.rs:550: [watchdog] 调度冻结，exit 88
09:58:02.576513Z       watchdog.rs:1433: [watchdog] 退出前冻结现场 shard_id=0 exit_code=88 elapsed_ns=1855475088450
```

`elapsed_ns` = 1855 s = the SIGSTOP duration (09:27:07Z -> 09:58:02Z).

**Code path.** `〈构建树 v26-src〉/client-expert/src/core/runtime/watchdog.rs`
(`EXIT_WATCHDOG_FAILCLOSED = 88`, line 15; `EXIT_WATCHDOG_PERSISTENT = 89`, line 17). The watchdog thread
sees the main-loop iteration stamp stale; with the harness "relaxed" mode it calls
`classify_relax_exemption(now_ns, last_ns)` (lines ~436-449). A 1855 s freeze is far beyond the relaxed
window, so the result is `RelaxExemption::Closed{reason="window_elapsed", episodes_used=0}` (line 511),
`arm_exit_failsafe(88)` is armed, `count_recent_exit_88_in_window` is below `PERSISTENT_THRESHOLD = 3`
(so not exit 89), and the process logs line 550, appends the exit record, dumps stall diagnostics and exits 88.

**Trigger.** The drill's own SIGSTOP/SIGCONT. From inside the process a 30-minute SIGSTOP is
indistinguishable from a 30-minute scheduler freeze.

**Aftermath.** systemd (`Restart=on-failure`, `RestartUSec=10s`) restarted both units:
`ExecMainStartTimestamp` = 09:58:13Z (客机4 seat 14) and 09:58:14Z (客机3 seat 10). The fresh processes
replayed 3306 -> tip and were caught up by 09:59:47Z / 09:59:57Z (`d7-recover.txt`, rejoin_s=103,113).

**Verdict: deliberate fail-closed, working as designed; not a correctness bug.** A seat whose scheduler
was frozen for 30 minutes holds stale in-memory consensus state (view, timers, tick clock, peer sessions);
discarding it and restarting from committed state is the conservative behaviour. The drill script itself
says so (`run-d7-from2.sh` header lines 4-5: stopped seats' own exit-88 inside `EXEMPT_S` after SIGCONT is
expected and exempt).

**Why the drill still counted them (drill-tool artefact).** The exemption never matched:

- `logchk26.py` globs `〈用户目录〉/logs/expert-*.log`, so it emits
  `客机4 10:21:07 EXIT88 〈用户目录〉 1794736682` and
  `客机3 10:21:00 EXIT88 〈用户目录〉 1794736684` (`logchk-d7a-post.txt`).
- `run-d7-from2.sh:111` `exempt_args()` builds the window from `STOP_LOG`, i.e.
  `客机4:〈数据目录〉/logs/expert-14.log:<tc>:<tc+900>`.
- `d7_tools.py` `cmd_logdelta` exempts only when `x[0] == h and x[1] == f and lo <= x[2] <= hi` -
  exact string equality on the path.
- On both hosts `〈用户目录〉 -> 〈数据目录〉` (symlink, verified with
  `readlink`). Same file, two spellings, so `exit88_exempt_stopped_seat=0`.

Second, independent tool defect (window lower bound). `run-d7-from2.sh:147` is `cont_all; tc=$(date +%s)`:
`tc` is read only after `cont_all` (line 40) has SIGCONTed both seats one after the other (ssh + `hnow` per seat).
The run log shows SIGCONT at 09:58:02Z (客机4) and 09:58:04Z (客机3); the first `rejoin_wait` sample in
`d7-recover.txt` is stamped 09:58:04Z, so `tc` is 1794736684 or 1794736685 (not printed by the script; inferred).
The exit-88 event epochs are 1794736682 (客机4) and 1794736684 (客机3) because the watchdog fires within
~0.5 s of SIGCONT. The 客机4 event is therefore *before* `tc` and falls outside `[tc, tc+900]` even with a
path-normalised comparison; the 客机3 event is on the boundary. Both defects must be fixed for the exemption
to work: (a) compare real paths (or basenames) in `cmd_logdelta`; (b) take the lower bound per seat *before*
sending `kill -CONT` (the script comment at line 110 already says "[SIGCONT, SIGCONT + EXEMPT_S]"; the code
does not implement it).

`watchdog.rs` is byte-identical on main (`diff -q` v26-src vs `〈仓库〉/`).

## Q3. `reentered_self_invalid_proposal=2` — did the resumed seats propose invalid blocks?

**No. The metric is a false positive; no proposal by either resumed seat was judged invalid.**

How the metric is computed: `run-d7-from2.sh:118-123` (`selfinv_all`) runs `d7_tools.py:281` `cmd_selfinv` on each
stopped seat's own log and counts every line in `[tc, t2]` that merely *contains* the substring `InvalidProposal`
(or `domain_state_root_absent`). It does not check the log site, the proposer, or that a rejection happened.

What the two hits are (`d7-selfinv.txt`: `selfinv_invalid_proposal=1` for each seat, `domain_state_root_absent=0`):

| host | log | UTC | source site | line |
|---|---|---|---|---|
| 客机4 | expert-14.log | 2026-11-15T09:58:14.543177Z | `client-expert/src/adapters/runtime_adapter/build_helpers.rs:3290` | startup banner: "修正 X3: DomainStateRoot 拒块校验**已武装** —— 自该高度起，域根与本机重算不一致的提案将被判 InvalidProposal（拒因 domain_state_root_mismatch）… enforce_height=1" |
| 客机3 | expert-10.log | 2026-11-15T09:58:16.304084Z | same site | same banner |

That banner is printed once per process start. It appears in the window only because both seats were restarted by
systemd after the watchdog exit 88 (Q2: restart at 09:58:13Z / 09:58:14Z). It is the only line containing
`InvalidProposal` in either log after the exit. Cross-check from `logchk`: `invalid_proposal` delta is +1 on 客机3,
+1 on 客机4 (the two banners) and 0 on 客机1 / 客机2 — no healthy seat rejected anything from the resumed seats.

What the resumed seats actually did on SIGCONT:
- Old process, 客机4 seat 14, 09:58:02.577502Z: `mc-consensus .../tick.rs:779 [Consensus] clock drift exceeded
  (shard=0), abandoning proposal this Tick shard_id=0 drift_ms=1853376` — it refused to propose, then exited 88
  within the same millisecond range (09:58:02.576121Z watchdog line, Q2).
- New process (both seats): replayed committed blocks 3307 → head (09:58:23Z .. 09:59:49Z), reported caught up
  at 09:59:47Z (主机D:席1) / 09:59:57Z (主机C:席3) per `d7-recover.txt`.

**Should a resumed seat be prevented from proposing until caught up?** It already is, by three independent
mechanisms, none of which needs changing: (1) the clock-drift guard at `tick.rs:779` abandons the proposal slot;
(2) the watchdog fail-closed exit 88 kills the stale process before it can act on a stale view; (3) the restarted
process is not in the committed Working set until it is pushed in again by the committed-state derivation, and
B-0 (feature 68) makes a seat that has not applied `h-1` unable to judge / vote. A stale seat cannot produce a
block that 99/129 (bed: quorum of n=7) would sign. No consensus change is warranted.

**Root fix is in the tool**: `cmd_selfinv` must count only real rejection events whose proposer is the seat itself
(match the rejecting log site and the proposer principal, in *other* seats' logs or in the seat's own vote-gate
lines), and must not match the `build_helpers.rs:3290` arming banner. This is not a threshold relaxation: the
threshold stays 0; the predicate is corrected to measure what its name says.

### Related artefact: `pushback_s_after_cont=19,NA`, after-window `evict0_s=23 / push0_s=19`

`cmd_logscan` (`d7_tools.py:69`) takes the first `[W] derived ... push=Some(P)` / `pop=Some(P)` line in the time
window from *any* expert log on the host. In `d7a-scan-after-e4.json` the hits for principal `6f799deb…`
(`111,121,157,235`) are at epoch 1794736703 / 1794736707 = 09:58:23Z / 09:58:27Z, the same instants as that
host's replayed `stall` entries for heights 3307 / 3308. They are the restarted seat 14 re-logging, during replay,
the hold-period derivation of heights 3307 (push) and 3308 (pop) — the original lines on a healthy host are
`客机1 expert-0.log 09:27:09.536279Z working_set_derived.rs:1169 [W] derived height=3307 n=7 ... push=Some(Principal([111, 121, 157, 235, …`
and `09:27:15.449890Z ... height=3308 ... pop=Some(Principal([111, 121, 157, 235, …`.
So "pushed back 19 s after SIGCONT" is a replay echo, not a live re-entry; the push/pop scan has no replay
exclusion (only the `stall` map does).

The same table of `[W] derived` lines (full table in "Open observations") shows that the hold-window
`evict_s=7,67` are each the first Pop after t0 of a seat that had been pushed **one block earlier**
(s14 push 3307 / pop 3308; s10 push 3317 / pop 3318). With `WS_VOTE_ABSENCE_JOIN_GRACE_BLOCKS = 16` and
`WS_VOTE_ABSENCE_POP_RUN = 8` (`mc-consensus/src/vote_absence.rs:44,54`) a seat cannot be absence-flagged one block
after joining, so these two numbers measure ordinary 6 s turbulence rotation (n=7), not a vote-absence eviction
(bed feature 132). `evict_s` as defined (first pop after t0) cannot distinguish the two; whether feature 132 fired
at all during the hold is not provable from the logs (no dedicated log line). See "Open observations".

## Q4. `delta_stall_fallback=637` vs `stall_fallback_blocks=0`

They count different things; `stall_fallback_blocks=0` is the correct live figure.

- `delta_stall_fallback` (`cmd_logdelta`) = raw difference in the number of log lines matching
  `\[W\] stall-fallback height=` between `logchk-d7-pre.txt` and `logchk-d7a-post.txt`, summed over all hosts:
  客机3 12 → 331 (+319), 客机4 6 → 324 (+318), 客机1 10 → 10, 客机2 unchanged. 319 + 318 = 637.
- All 637 lines are in the two stopped seats' own logs, all from
  `mc-consensus/src/engine/working_set_derived.rs:1095`, all `via=tick`, exactly one per height:
  - 客机4 expert-14.log: `09:58:02.577756Z WARN ThreadId(34) … [W] stall-fallback height=3306 head_tick=3347 n=7 via=tick (committee reverts to parent roster R_h, no rotation)`
    (old process, the instant it was resumed), then the restarted process: `09:58:23.927033Z ThreadId(104) height=3307 head_tick=3348` …
    last `09:59:42.873313Z height=3623 head_tick=3667`.
  - 客机3 expert-10.log: `09:58:04.104247Z ThreadId(36) height=3306 head_tick=3347`, `09:58:23.787832Z height=3307` …
    last `09:59:48.864064Z height=3624 head_tick=3668`.
  `head_tick − height` stays ≈ 41–44: the replaying seat evaluates each historical height against a wall-clock
  tick far ahead of that height's own tick, so its *local, pre-commit* derivation takes the stall-fallback branch
  for every replayed height. These are local replay-time log lines of a seat that is not voting; the chain itself
  (healthy hosts) logged zero new stall-fallback lines and its committed rosters kept rotating
  (`[W] derived … pop=/push=` on 客机1 throughout).
- `stall_fallback_blocks` (`cmd_merge`) counts distinct heights whose stall-fallback line was logged while the
  logging seat was within `REPLAY_LAG_BLOCKS = 3` of the chain head; heights logged further behind are classed
  as replay: `d7a-scan-after.txt` → `stall_fallback_blocks=0 stall_fallback_replay_excluded=319 stall_fallback_undone=0`.
  The seats were ~300 blocks behind (3306.. vs head 3611+) when the lines were written.

Conclusion: no live stall-fallback block occurred in hold or after SIGCONT. `delta_stall_fallback` is not one of
the fatal keys and does not contribute to the FAIL; it is merely alarming-looking. Recommended tool hygiene:
print the replay-excluded line count next to the raw delta, or compute the raw delta with the same exclusion.
Code hygiene (optional, non-consensus): the replay path could log this at DEBUG or tag it `replay=true`, since a
WARN per replayed height (318 lines in 80 s) obscures real stall-fallbacks.

## Q5. What else fails `logchk_fatal_delta_ok`?

Nothing. The fatal test is `run-d7-from2.sh:115`: `^delta_(panic|exit88|exit90|cert_not_self)=[1-9]` on
`d7-logdelta-d7a-post.txt`, whose content is:

```
delta_cert_not_self=0  delta_error=73  delta_exit90=0  delta_invalid_proposal=2  delta_panic=0
delta_stall_fallback=637  delta_weak_subj=0  delta_exit88=2  exit88_events_new=2  exit88_exempt_stopped_seat=0
```

Only `delta_exit88=2` matches — the two deliberately frozen seats (Q2). Non-fatal deltas, for completeness:
- `delta_error=73`: 客机1 +6, 客机3 +31, 客机4 +36, 客机2 0, guardians 0. On 客机3 / 客机4 these are the
  watchdog ERROR lines at the exit and restart / catch-up noise of the two restarted seats (e.g. "U2-L supervision
  frame submit failed … 读 Ack 长度失败"). Not individually classified beyond that.
- `delta_invalid_proposal=2`: the two startup banners (Q3).
- `delta_stall_fallback=637`: replay lines (Q4).

## Root causes

The drill-7a FAIL verdict has exactly two contributors, and both are defects of the drill tooling, not of the node:

- **RC-1 — exit-88 of the two frozen seats was not exempted** (`logchk_fatal_delta_ok=0`, `delta_exit88=2`,
  `exit88_exempt_stopped_seat=0`). The exits themselves are the expected watchdog fail-closed on resume (Q2). The
  exemption did not apply for two independent reasons, either of which is sufficient:
  - RC-1a: `cmd_logdelta` (`d7_tools.py:264-280`) compares the log path string from `logchk26.py`
    (`〈用户目录〉`) with the path passed by the script
    (`〈数据目录〉/logs/expert-NN.log`); `〈用户目录〉` is a symlink to
    `〈数据目录〉`, so the same file never matches.
  - RC-1b: the exempt window is `[tc, tc+900]` with `tc=$(date +%s)` taken after `cont_all` returns
    (`run-d7-from2.sh:147`). The watchdog fires within about one second of SIGCONT (客机4 09:58:02Z,
    客机3 09:58:04Z), i.e. at or before `tc`, so the event can fall outside the window even with RC-1a fixed.
- **RC-2 — `reentered_self_invalid_proposal=2` is a substring false positive.** `selfinv_all`
  (`run-d7-from2.sh:118-123`) / `cmd_selfinv` (`d7_tools.py:281`) count every line containing `InvalidProposal`
  in the stopped seats' logs after SIGCONT. The only two hits are the startup banner of the restarted process
  ("修正 X3: DomainStateRoot 拒块校验已武装 … InvalidProposal（拒因 domain_state_root_mismatch）…"), one per seat
  (Q3). No resumed seat proposed anything; no peer rejected a proposal from either seat.

No consensus or liveness defect was found in the node: cadence stayed at a 6.0 s median before, during and after
the hold, with three single missed slots (12 s) in the first 277 s of the hold and none afterwards;
`chain_stalled=0`, `gap_gt12s_blocks=0`, gate OK; both seats caught up 103 s / 113 s after SIGCONT.

## Classification

| Item | Class | Fatal for 7a |
|---|---|---|
| RC-1a path-string mismatch in exit-88 exemption | drill-tool artefact | yes |
| RC-1b exempt window starts after the SIGCONT loop | drill-tool artefact | yes (independently) |
| RC-2 `selfinv` counts the startup banner | drill-tool artefact | yes |
| Watchdog exit 88 after SIGCONT, systemd restart 10 s later | deliberate fail-closed, working as designed | no |
| `delta_stall_fallback=637` vs `stall_fallback_blocks=0` | tool reporting inconsistency (raw count includes replay) plus node log noise (WARN per replayed height) | no |
| `pushback_s_after_cont=19,NA`, after-scan `evict0_s=23 push0_s=19` | drill-tool artefact (replay echo of heights 3307 / 3308; push/pop scan lacks replay exclusion) | no |
| `evict_s=7,67` read as "eviction by absence" | drill-tool metric defect (first Pop after t0 = ordinary rotation) | no, but the drill does not prove what it claims |
| Frozen seats pushed back into Working six times in the first 259 s of the hold; three 12 s slots | design observation, bounded; candidate design gap (see O-1) | no |

No item is classified as a code bug in consensus.

## Root-fix proposals

None of these relaxes a threshold. The `selfinv` limit stays 0 and exit 88 stays fatal for every process that was
not deliberately frozen.

1. RC-1a: in `cmd_logdelta` compare canonical identities, not strings: either have `logchk26.py` emit
   `os.path.realpath()` of each log, or key the exemption on `(host, basename)`; the script already knows
   `STOP_HN` / `STOP_LOG` (`run-d7-from2.sh:87`).
2. RC-1b: record the epoch per seat immediately **before** its `kill -CONT` inside `cont_all`
   (`run-d7-from2.sh:40`) and use that as the lower bound of that seat's exempt window, which is what the comment
   at line 110 describes. Keep the upper bound (`EXEMPT_S=900`) and keep the exemption limited to the frozen
   seats' own logs, so an exit 88 anywhere else still fails the drill.
3. RC-2: make `cmd_selfinv` match real rejection events only: a peer-side or self-side rejection whose proposer is
   the frozen seat's Principal, at a height after its SIGCONT. Exclude the armed-banner line emitted by
   `client-expert/src/adapters/runtime_adapter/build_helpers.rs` (line 3292 in v26-src, 3323 on main). The
   authoritative signal is on the **other** seats' logs (they are the ones that would reject), so scan all hosts
   for rejections attributed to the two Principals rather than only the frozen seats' own logs.
4. Replay echoes: apply the same replay exclusion that `cmd_merge` uses for the `stall` map
   (`REPLAY_LAG_BLOCKS = 3`) to the push/pop scan in `cmd_logscan` / `cmd_merge` (`d7_tools.py:69-95, 143-185`), or
   read push/pop only from a seat that never restarted (客机1 / 客机2).
5. `delta_stall_fallback`: compute the raw delta with the replay exclusion, or print both numbers side by side.
   Optional node log hygiene (non-consensus): log the replay-time `[W] stall-fallback … via=tick` line
   (`mc-consensus/src/engine/working_set_derived.rs:1097`) at DEBUG or tag it as replay.
6. Eviction metric: replace "first Pop after t0" by two measures taken from a non-frozen seat: (a) the last
   height at which a frozen seat was still in the derived Working set (7a: h=3350, t0+277 s), and (b) the number
   and length of its Working stints during the hold. To attribute a Pop to feature 132 the tool needs either a
   log line at the priority-Pop site (`evidence_priority_pop`, `working_set_derived.rs:81-85`; none exists today)
   or a read of the committed absence record. Adding an INFO line there is non-consensus.
7. O-1 (frozen seat still pushed in): no change proposed from this drill alone. If the bed owner wants it closed,
   the fix must be a committed-evidence rule under a new `ConsensusFeature` (the constants are consensus-frozen),
   not a shorter local timeout and not a proposer-side skip list. See O-1 for what must be measured first.

## Files / functions and comparison with main

Node source (`〈构建树 v26-src〉` vs `〈仓库〉/`):

| File | Relevant site | vs main |
|---|---|---|
| `client-expert/src/core/runtime/watchdog.rs` | stamp-staleness check, `arm_exit_failsafe(EXIT_WATCHDOG_FAILCLOSED=88)`, `PERSISTENT_THRESHOLD = 3` → exit 89 | identical |
| `mc-consensus/src/engine/tick.rs` | clock-drift guard, "clock drift exceeded … abandoning proposal this Tick" (line 784) | identical |
| `client-expert/src/adapters/runtime_adapter/build_helpers.rs` | DomainStateRoot armed banner containing `InvalidProposal` (3292 v26 / 3323 main) | differs (112 lines); banner still present on main |
| `mc-consensus/src/engine/working_set_derived.rs` | `[W] derived` (1169), `[W] stall-fallback` (1097), `install_committee` / `install_committee_for_proposal` (1067-1094), absence hooks (81-85, 302-314, 1006-1011) | differs (98 lines); stall-fallback site at 1097 in both |
| `mc-consensus/src/push_in_committed.rs` | `PUSH_IN_READY_FRESH_BLOCKS = 40`, `PUSH_IN_LIVENESS_WINDOW_BLOCKS = 100`, `committed_live` | differs (129 lines; feature renumbering among them, not reviewed line by line) |
| `mc-consensus/src/vote_absence.rs` | `WS_VOTE_ABSENCE_POP_RUN = 8`, `WS_VOTE_ABSENCE_JOIN_GRACE_BLOCKS = 16`, cooldown 16 / cap 14 400 (lines 44-62) | differs (8 lines) |

Drill tooling exists only in the evidence directory (not in either source tree):
`〈证据目录〉/v26/drill7-liveness/run-d7-from2.sh`,
`〈证据目录〉/v26/drill7-liveness/d7_tools.py`,
`〈证据目录〉/v26/logchk26.py`.

## Can drills 6 (WAN) and 5 (long stop) run on the current bed before a fix?

- **Bed safety: yes.** Nothing found in 7a argues against running them; the chain is at normal cadence with all
  19 experts caught up, and no node code fix is pending from this RCA.
- **Verdict validity: fix the tooling first for drill 5.** Any drill that freezes or stops a seat and lets it
  resume goes through the same exit-88 + systemd-restart path and will false-FAIL on RC-1 and RC-2 exactly as 7a
  did. If drill 5 reuses `d7_tools.py` checks, apply proposals 1-4 first; they are evidence-directory script
  changes and need no rebuild or redeploy.
- **Seat choice for drill 5.** `〈systemd 单元〉` (客机4 seat 14) and `〈systemd 单元〉` (客机3 seat 10) both show
  `NRestarts=2`. The watchdog escalates to exit 89 after `PERSISTENT_THRESHOLD = 3` recent exit-88s
  (`watchdog.rs`). I did not verify how "recent" is bounded or how many of the two restarts were exit 88, so
  either pick different seats or check that counter before reusing these two.
- **Drill 6.** It does not SIGSTOP, so RC-1 matters only if WAN impairment starves a main loop long enough to trip
  the watchdog; in that case an exit 88 is a real finding and must not be exempted. RC-2 and the replay echoes
  apply to any seat that restarts during the drill.
- 7a itself should be re-scored after the tool fix rather than re-run only if the owner accepts re-evaluation of
  the existing logs; a re-run is the cleaner evidence.

## Open observations

**O-1. Frozen seats kept being pushed into Working for 4.3 min.** `[W] derived` lines on 客机1
`expert-0.log` (never frozen), s14 = Principal `[111,121,157,235…]` (客机4 seat 14), s10 = `[182,59,69,245…]`
(客机3 seat 10), t0 = 09:27:08Z:

```
09:27:09 h3307 s14 PUSH (t0+1)    09:27:15 h3308 s14 POP (t0+7)
09:28:09 h3317 s10 PUSH (t0+61)   09:28:15 h3318 s10 POP, s14 PUSH (t0+67)
09:28:39 h3321 s14 POP            09:28:51 h3323 s14 PUSH (t0+103)
09:29:09 h3326 s14 POP            09:29:15 h3327 s14 PUSH (t0+127)
09:30:51 h3342 s14 POP            09:31:27 h3348 s10 PUSH (t0+259)
09:31:45 h3350 s10 POP            (no PUSH/POP of either seat from here through 10:06)
```

- Six stints of 1, 1, 3, 3, 15 and 2 blocks. All are shorter than the feature-132 join grace of 16 blocks, so by
  the constants none of these Pops can have been an absence priority Pop; they are ordinary rotation. This is an
  inference from the constants and the module header, not a logged fact.
- Pushes stopped after h=3348, about 42 blocks after the freeze (around h=3306). That fits the feature-131
  readiness window (`PUSH_IN_READY_FRESH_BLOCKS = 40` plus reference lag 8) running out after the seats' last
  committed pulse. I did not look up the pulse heights, so this is the best-fitting explanation, not a verified one.
- Consequence: drill 7a did not exercise vote-absence eviction. What removed the frozen seats for good was pulse
  staleness. To exercise feature 132 a seat must sit in Working past the 16-block grace and then miss 8 blocks,
  which with n=7 and one Pop per block is unlikely to happen by chance.
- Cost was bounded: the three 12 s slots (below) all fall inside these stints. Not a safety issue.
- What to measure before proposing any change: whether `miss_run` / `joined_at` carry across short stints, and
  the distribution of stint lengths at the bed's n. Not verified here.

**O-2. The three 12 s slots.** `heights26.txt` labels them h=3320 (09:28:39Z), 3332 (09:29:57Z), 3349
(09:31:45Z); the `[W] derived` lines at the same instants are for h=3321, 3333, 3350, because the derived line
for h is logged when h−1 commits. Same events, off-by-one labelling. All three fall while a frozen seat was in
Working (s14 in 3318-3321 and 3327-3342, s10 in 3348-3350). A frozen seat being the designated proposer for that
tick is the plausible cause; `d7a-proposers.txt` only covers h=3270-3299, so this is not confirmed.

**O-3. Working-set size.** The assignment text and Q1 of this report say 13 Working seats ("13-of-19",
"2-of-13"). Every `[W] derived` line on the bed says `n=7`, and the drill script comment says "2/7 stopped".
The bed runs n=7; read Q1's "13" as 7. With n=7 the vote threshold leaves less slack for two frozen members than
with 13, which makes the clean cadence result stronger, not weaker.

**O-4. `rejoin_s=103,113` is height catch-up, not Working re-entry.** Neither seat was pushed back into Working
between catch-up (09:59:47Z / 09:59:57Z) and the end of the after-window (10:06Z). Whether that is the absence
cooldown, pulse freshness after restart, or chance was not determined.

**O-5. Replay log noise.** 318 / 319 WARN `[W] stall-fallback … via=tick` lines in about 80 s per restarted seat.
Why replay takes the `tick` branch was not traced in source.

**O-6. Disclosure.** During evidence gathering one ssh command wrote a scratch file
`〈临时目录〉/d7rca_derived.txt` on 客机1; it was deleted in the same session. No node state, config or process was
touched. All other access was read-only.

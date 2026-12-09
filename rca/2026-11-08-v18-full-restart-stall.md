> 内部原始记录，台架 v18，2026-11-08。由 AI 模型（档位见正文）做只读分析，写于修复之前，所以文中的“未修复”“建议”反映的是当时的状态，后续结果见[故障档案](../INCIDENTS.zh-CN.md)。发布时只删去了内网地址、机器路径、主机编号和账号名，主机编号改为主机 A–D；另有少数尚未确认已修复的潜在问题段落已删去并注明。其余内容原样保留，包括当时的错误判断和更正。
> Internal original record, test bed v18, 2026-11-08. Read-only analysis by an AI model, written before the fix: "not fixed" and proposals reflect that moment. See the [incident archive](../INCIDENTS.md) for what happened next. Only internal addresses, paths, host numbers and account names were removed; a few passages on possible issues not yet confirmed fixed were removed and marked. Everything else is unchanged, including mistaken guesses and corrections.

# RCA — v18 全重启演练后停链 20 min 18 s（高度 16266，2026-11-08 08:31:30 → 08:51:48 UTC）

- 作者 / 档位：T4 fable high（只读取证；台架未动、仓库未改）
- 证据根：`E=〈证据目录〉/v18`；本目录 `E/drills-20261108T0757Z/stall-16266/rca/`
- 标注：〔测〕台架日志 / 指标实测；〔核〕仓库代码核对（file:line 以 `chore/records-archive-2026-08` 工作树为准）；〔推〕推断（给出依据与置信度）
- 台架时区：客体日志为 UTC；`drill3-S4.out` 与文件 mtime 为本地（UTC+11）。本文一律 UTC。

---

## 0. 结论（先读）

1. **卡住 16266 的谓词**〔核〕〔测〕：专家侧 S1 自动停盖章 `DurableHeadStalled`（`durable_head_stall_ticks > N`，N = `S1_DURABLE_HEAD_STALL_TICKS_N` = 10，`mc-primitives/src/s1_settlement_pause.rs:15`；判定 `mc-consensus/src/s1_auto_pause.rs:141-143`）被 L4 注入引擎 `set_s1_settlement_paused(true)`（`client-expert/src/adapters/s1_settlement_runtime.rs:552-559`），使 `is_write_blocked_for_proposal()` 恒真（`mc-consensus/src/engine/tick.rs:384-396`，`is_soft_paused` 定义 `:291`），于是 **全部 7 个 Working 席在轮到自己当提议者时 `submit_proposal` 被 `SoftPauseActive` 拒绝**（`mc-consensus/src/engine/mod.rs:3612-3614`；投票 `:4468-4471`、阈值标记 `:4430`；Tick 主路径 `tick.rs:448`）。19 席一致、视图每拍 +1、无分叉；台架日志逐拍可见 `[Holo simnet] submit_proposal failed (RC-ProposalFail-B) … error=SoftPauseActive`（expert-6 56 次、-7 66、-9 60、-10 28、-13 54、-14 70、-17 62 = 7 个 Working 席；非 Working 席 0 次）。
2. **为什么 durable_head 停滞**〔测〕〔核〕：守卫者重放停点卡在 **16244，盘上 D1 缺失**（`drill3-S4.out` 诊断：24/24 守卫者 `停点=16244 d1=0 d2=0 cert=0`；guardian 日志 `LocalSmtCatchUp RepairExhausted stalled_at_height=16244`）。16244 的提议者 expert-6 在 **08:29:18 把本块 D1/D2 "deferred to backup fanout"**（`finalize_apply.rs:4094`，原因 `finalize_apply_seat_caught_up()==false`，日志显示 `applied=16244 tip=16244`，即并非真落后，而是重启后 catch-up 跟踪器仍判 `catching_up`，`finalize_apply.rs:2835-2848` / `finalize_apply/catchup.rs:54`）。此后 16245…16266 的 D1 被守卫者以 `catchup_in_progress local_last_applied_height=16243` / `BootstrapPending: slot undeterminable` 拒收（`client-guard/src/network/partition_d_ingest.rs:8158-8175`、`:4038-4060`；专家侧 `mc-ledger-ultimate/src/expert/gor.rs:678`），守卫者签不出任何新 cert，专家 `max_certified_height_observed()` 不前进（`s1_settlement_runtime.rs:170-186`，tracker `Lagging` 累加 `:109-140`）→ 第 11 拍起 Soft Pause。
3. **放行路径与 20 min 常量**〔测〕〔核〕〔推〕：放行不是定时器、不是升级阶梯、不是冷重启、不是守卫者重连，而是 **专家备援扇出（L3 `backup_fanout_due`）第一次把 16244 选进扫描名额**：08:51:06 `[ledger-backup] 备援扇出 height=16244 rank=Some(4) finalize_tick=299021093 now=299021311`（相距 **218 拍**）→ 08:51:12 D1/D2 投递 → 守卫者 08:51:12–13 `LocalSmtCatchUp 追平成功 16243→16251/16261` → cert 签出 → 专家观测到 cert、stall 清零（最后一条 Soft Pause 日志：5 席 08:51:30、其余 08:51:36）→ 08:51:48 视图 16468 的提议者 expert-6 出块 16267。
   **约 20 min 的来源不是任何显式常量，而是备援扫描簿的涌现行为**：专家重启后 `available_ledger_height` 归 0 并卡在 1（指标 `niumeta_ledger_available_height=1`，重启前为 16199），扫描窗因此退化为 `[tip−1023, tip]` = 1024 个高度（`write_service.rs:1004-1020`、`backup_scan_window :1763`、`BACKUP_SCAN_WINDOW=1024 :1740`）；每拍只取最低 32 个未跳过高度（`BACKUP_SCAN_PER_TICK=32 :1743`、`backup_scan_select :1776`）；重启后块头缓存只有最近 64 个（`FINALIZED_HEADER_LIMIT=64`，`client-expert/src/adapters/runtime_adapter/types.rs:361`），旧高度取不到块头被 `park` 指数退避 1,2,4,…,256 拍（`:1819-1824`、`:1880-1888`；L4 `ledger_backup_fanout.rs:102-110`）。按这套规则逐拍模拟，**窗深 1001 时第一个真缺口高度在第 211 拍被选中、tip 随出块增长时为 220 拍 ≈ 21–22 min**（`backup-scan-walk-sim.py` / `.out`），与实测 218 拍吻合。
4. **是否产品缺陷**：**是**。触发链三环——① 专家重启后提议者把 D1/D2 "交给备援"；② 守卫者重放停点缺该 D1 → 拒收后续全部 D1 → 无 cert；③ 备援扫描因 `available` 归零 + 1024 窗 + 指数 park 需约 210 拍才扫到缺口——**都与守卫者被连杀两次无关**（批 1 守卫者也从未拿到 16244 的 D1；它们在 08:29–08:31 一直 `BootstrapPending`）。干净的"同时断电再上电"会走同一条链〔推，置信度高〕。
5. **安全**：无分叉、无错误终局、无已提交状态丢失〔测〕：停链期间与恢复后 19 席 `height / view / prior_block_hash / roster_commitment` 逐席相同（`live-*/cp-*.json` 各 19 份一致）；守卫者委员会链 24 席同为 16266；`durable_head` 只升不降（16240 → 16247 → …）；`logchk-a.out` 空（无 FATAL/PANIC 命中）。**但有一个独立隐患**：守卫者在 08:34:56 判 `DeadBft` 进入冷重启凑证，08:51:32 以 **tip=16241**（低于已 BFS 终局的 16266）完成门限共签 finalize 并解除守卫者侧 Soft Pause；专家复核通过交 handoff，apply 因无关的 fail-closed（`0x6003 supercompute committed write outside block window`）失败、`open_escrow=0`，故本次无资金效应——但"链只是被 S1 停盖章，并非死亡"时冷重启判死 + 在低于终局头的 tip 上 finalize，是须单独修的设计缺口（§5.2）。
6. **S3_MODE=kill 的下一次全重启**：**预期仍会停链 ~20 min，且脚本会先按 `T_RECOVER=900 s` 判 FAIL**（`m2-restart-drill.sh:156`、`:1058-1060`）。SIGKILL 还可能让守卫者停点落到专家重启边界之前（盘上未落的 D1），此时备援无法构建（块头缓存为空）→ **可能不自愈**。先采集的证据见 §7。

---

## 1. 时间线（UTC；〔测〕除标注外均来自客体日志 / `heights18.txt` / `drill3-S4.out`）

| 时刻 | 事件 |
|---|---|
| 08:27:42 | 脚本 TERM 19 专家 + 24 守卫者；最后一块 **16243** 恰在 08:27:42 出。守卫者 `durable_head=16240`、`available=16243`。 |
| 08:27:54 | `start-all.sh` 拉起专家（**也拉起守卫者**，脚本 bug）。 |
| 08:28:28–08:29:05 | 19 专家启动；`available_ledger_height` 归 0（expert-6 `Backpressure Normal → DurabilityHaltFundBlocks (… available=0, consensus=16243)` 08:28:45）。 |
| 08:29:12 | **16244 终局**（提议者 expert-6）。08:29:18 expert-6：`finalize-apply: seat lags consensus — proposer D1/D2 deferred to backup fanout height=16244 applied=16244 tip=16244`（`finalize_apply.rs:4094`）。**16244 的 D1 从此无人投递。** |
| 08:29:24–08:30:48 | 16245（expert-7）、16246（expert-9）… D1 扇出，守卫者批 1 回 `BootstrapPending: slot undeterminable ×12/×9`（环期未安装，`partition_d_ingest.rs:4038`）→ 之后 `catchup_in_progress local_last_applied_height=16243`（`:8158`）。 |
| ~08:29:30 | 脚本误判守卫者"停不下来"，SIGKILL 24 守卫者（脚本 bug）。 |
| 08:31:14 | systemd 拉起守卫者批 2。08:31:20 `重启回灌 … lo=15732 hi=16243 … cert_deferred_ring_unready=512`；08:31:39 `环就绪后同规复验 adopted=501`；停点 16244 `d1=0`，`RepairExhausted` 循环。 |
| 08:31:12–08:32:00 | 各专家第 11 个 Lagging 拍 → `S1: Soft Pause / 停盖章自动触发 … stall=11 reasons=[DurableHeadStalled] halt_stamping=true`（expert-15 最早 08:31:12，expert-6 08:31:24，…）。 |
| 08:31:30 | **16266 终局**（最后一块；5 席投票凑齐发生在各自停盖章之前）。expert-0 第二次重启。 |
| 08:34:56 | 守卫者 `ColdRestart 凑证模式已触发 + Soft Pause 强制披露 reason=DeadBft session=1`；此后每拍 `收敛 Soft Pause（禁择优） reason=NoneValid`。 |
| 08:31:36 → 08:51:42 | 200 个视图：每拍 `Branch D tick_no_consensus … cause="no_arrival"`（`mc-consensus/src/engine/tick.rs:1286`）；轮到的提议者 `submit_proposal failed … SoftPauseActive`；`G3 Phase0 outage playbook escalation=HumanInterventionStewardWindow`（`s1_settlement_runtime.rs:592`，仅告警）；每 10 拍 `emergency CatchupSyncRequest from_height=16267`（`turbulence/tick.rs:1021`，无人能答）。 |
| 08:51:06 | **expert-10 `[ledger-backup] 备援扇出 height=16244 rank=Some(4) finalize_tick=299021093 now=299021311`**；同拍 expert-6 对 16245…16252/16256；下一拍 expert-6/-3 对 16258…16266。这是整个停链期间**第一条**备援相关日志。 |
| 08:51:12–13 | 备援 D1/D2 提交；guardian-1 `LocalSmtCatchUp 追平成功 start_height=16243 new_height=16251`，guardian-10 `→16261`；08:51:15/28 继续追平至 16265。 |
| 08:51:26–38 | 守卫者 `supervision tick re-anchored: certified tip jumped >2 ticks`（cert 已重新签出）。 |
| 08:51:30 / 08:51:36 | 各专家最后一条 Soft Pause 日志（stall=206–211）；下一拍起 `observe_durable` 判 `Advanced`，stall 清零，`set_s1_settlement_paused(false)`。 |
| 08:51:32–39 | 守卫者 `ColdRestart 门限共签终验通过，Soft Pause 解除（W27 技术档）height=16241`（`cold_restart_runtime.rs:1089`）；专家 `ColdRestart Guard finalize 应答已复核 … height=16241`（`cold_restart_steward_cosign.rs:466`）→ `Escrow apply（pending）失败 … 0x6003`（`shard_lifecycle_production.rs:477`）。**晚于备援扇出 26 s，是结果不是原因。** |
| 08:51:36 | 视图 16466 提议者 expert-9 仍停盖章 → `SoftPauseActive`（其最后一条 Soft Pause 正是 08:51:36）。 |
| 08:51:48 | 视图 16468 提议者 expert-6（T6 `idx=Some(0)`）出 **16267**；`replayed early votes … accepted=2`；此后 6 s 一块。 |
| 08:51:57 | 守卫者 `durable_head=16247`（开始续进）。08:52:49 19 席同在 16277、同哈希。 |

停链时长 16266→16267：1794127908.705 − 1794126690.955 = **1217.75 s**。

---

## 2. 谓词与因果链（含 file:line）

### 2.1 持住 16266 的谓词〔核〕

```
stall_ticks > 10                                  s1_auto_pause.rs:141  (N: mc-primitives/src/s1_settlement_pause.rs:15)
  ⇒ reasons ∋ DurableHeadStalled, halt_stamping = true
  ⇒ cs.set_s1_settlement_paused(true)            client-expert/src/adapters/s1_settlement_runtime.rs:552-559
  ⇒ engine.is_soft_paused()/is_write_blocked_*   mc-consensus/src/engine/tick.rs:291, :358, :384-396
  ⇒ submit_proposal → Err(SoftPauseActive)       mc-consensus/src/engine/mod.rs:3612-3614
     process_vote   → Err(SoftPauseActive)       mc-consensus/src/engine/mod.rs:4468-4471
     threshold mark → None                        mc-consensus/src/engine/mod.rs:4430
     tick 主路径早退                              mc-consensus/src/engine/tick.rs:448
```

`stall_ticks` 的喂数（`s1_settlement_runtime.rs:170-186`）= `LedgerDurabilityWriteService::max_certified_height_observed()`（`mc-ledger-ultimate/src/expert/write_service.rs:462-465` = max(自写已确认 cert, 读 quorum 观测到的别席 cert)）。只有 `Advanced`（cert 高度上升）或 `VerifiableOk`（cert ≥ 本席终局高）能清零（`:109-140`）。**没有任何时间性放行**——停多久完全取决于守卫者何时能签出一个新 cert。

### 2.2 为什么守卫者签不出 cert〔测〕〔核〕

- 守卫者 D 层以链式重放推进 SMT；停点 = 重放已验 + 1 = **16244**。盘上 `d1=0`（`drill3-S4.out` 24/24）。
- 停点之上的任何 D1/D2 入站一律 `GuardianSmtLagging` → 回执 `catchup_in_progress local_last_applied_height=16243`（`partition_d_ingest.rs:8158-8175`；拒因串 `mc-ledger-ultimate/src/ingest.rs:2289`），对象落盘不签；`LocalSmtCatchUp` 因缺 16244 恒 `RepairExhausted`（`:8560-8570`，文案"待下次触发/运维介入"）。
- 环期未安装时另一拒因 `BootstrapPending: slot undeterminable`（`:4038`、`:4055`，常量 `:6896`）——批 1 守卫者 08:29–08:31 全程如此；批 2 守卫者 08:31:20–08:31:39 如此。
- 因此 16244…16266 **23 个高度无一获 cert**；专家 `U2-L 对象身份读 quorum 未达标 … not_found=24`（`u2_l_client.rs:1565`）持续 20 min。

### 2.3 为什么 16244 的 D1 没人投递〔测〕〔核〕

- 提议者 expert-6 在 08:29:18（重启后 36 s）`finalize_apply_seat_caught_up()==false` → 把 D1/D2 从 `deferred_fanout` 中 **移除并放弃**，只记一条 WARN 与计数 `skip_lagging`（`finalize_apply.rs:4078-4097`）。该谓词 = `seat_may_fanout(applied, tip) && !finalize_apply_catching_up() && !close_claim_halted()`（`:2835-2848`）；日志 `applied=16244 tip=16244` 说明不是执行落后，而是重启后 catch-up 跟踪器仍为 `catching_up`（`finalize_apply/catchup.rs:54`；指标 `finalize_apply_catchup_decision_total{keep_pulling}=5`）〔推：跟踪器状态未直接打印，由两处证据交叉推出〕。
- 放弃后**没有重试**：`deferred_fanout.remove(&height)` 后作业即丢，只能靠备援扇出（§2.4）。
- 对比：16245/16246 的提议者（expert-7/-9）正常扇出并进了 WAL（GOR 永久重试），所以守卫者一旦跨过 16244 就立即追平到 16251/16261。

### 2.4 为什么备援扇出要 ~218 拍〔核〕〔推〕

备援规则全在 L3 `mc-ledger-ultimate/src/expert/{write_service.rs,backup_fanout.rs}`，L4 壳 `client-expert/src/adapters/runtime_adapter/adapter/turbulence/ledger_backup_fanout.rs:66-128`：

1. 扫描窗 `backup_scan_window(available, tip, 1024) = [max(1, tip−1023, available+1) ..= tip]`（`write_service.rs:1004-1020`、`:1763-1772`）。注释自述：“`available` 只在内存、重启归 0”。实测重启后 `niumeta_ledger_available_height{shard_id="0"} = 1` 并一直为 1（08:37、08:52 两次采样；重启前 16199）。原因：前缀修复 `repair_available_prefix`（`:1495+`）从 `available+1 = 2` 起逐高连续读 quorum，而高度 2 的 cert 读 quorum 判 `Inconclusive`（`u2_l_client.rs:1516-1536`：24 份样本、身份达标、但“无结构自洽 ∧ 组成员合法的代表”，`cert_agg.rs:1855-1862`），fail-closed 停在 1。⇒ **窗口恒为 1024 深**。
2. 每拍只把窗内最低 32 个“未跳过”高度交给判定（`backup_scan_select`，`:1776-1793`；`BACKUP_SCAN_PER_TICK=32`）。
3. L4 对每个候选先取已终局块头（`ledger_backup_fanout.rs:102-106` → `block_cache.rs:876-881`）。块头缓存为内存 LRU **64**（`types.rs:361`，重启后只含重启后新终局的头），故 15243…16243 全部 `None` → `core.park_backup_scan_height(h)`（指数退避 `backup_scan_park_ticks`：1,2,4,…,256 拍，`:1819-1824`、`BackupScanBook::park :1880-1888`）。park 是静默的，无日志——与“停链期间 08:31–08:51 专家日志里没有任何 `[ledger-backup]` 行”一致。
4. 逐拍模拟（`backup-scan-walk-sim.py`，规则照抄上述三条）：窗深 1001 时第一个真缺口（16244）在第 **211** 拍被选中，tip 在前 23 拍从 16243 涨到 16266 时为 **220** 拍。实测：expert-10 的写服务约 08:28:55–08:29:10 开始 tick，到 08:51:06 共 ≈ 216–222 拍；日志 `now − finalize_tick = 218`。**吻合**。
5. 一旦被选中，窗口早已开启（`finalize + delay_eff + stagger×rank`，delay 默认 8、stagger 4，`ring_governance.rs:25,32`），且组内 0 持有 → 立即 due（`backup_fanout.rs:291-317`）。

> 对照：用户给出的候选常量（200 拍 / 1200 s / 退避阶梯）均不是显式存在的放行常量；真正起作用的是 `1024`（窗）× `32`（每拍名额）× `park 2^k, ≤256` 的组合，再加 `FINALIZED_HEADER_LIMIT=64` 使旧高度必 park。改任一项都会改变停链时长（模拟：窗深 512 → 9.6 min；256 → 3.9 min；64 → 0.5 min）。

### 2.5 环形依赖（问题 2 的回答）

```
专家出块 ──需要──> s1_settlement_paused == false ──需要──> 守卫者新 cert
守卫者 cert ──需要──> 重放跨过停点 16244 ──需要──> D1(16244)
D1(16244) ──提议者已放弃──> 只能靠备援扇出 ──需要──> 扫描簿走完 ~210 拍
```

是的，存在环：**提议路径等 durable_head，durable_head 等守卫者重放，守卫者重放等一个只有专家才能给的 D1，而给 D1 的提议者恰好因“刚重启”把它交给了一条 ~20 min 才轮到的备援路径**。S1 的本意（结算终局落后就停盖章，防止资金效应脱离 durable 锚）没有错；错在 (a) 停盖章被实现成了**停 BFT 写（propose/vote）**而非只停资金效应/盖章，令补洞所需的新块也出不了（`s1_auto_pause.rs:157-158` 注释已自述 simnet 曾因此锁死在 height≈60）；(b) 守卫者缺口的自愈被写成“待运维介入”（无运营者网络不可接受）；(c) 备援扫描在重启后退化成 1024 深的线性走窗。

---

## 3. 触发归因：脚本 bug 还是干净重启也会停？（问题 3）

- 脚本 bug〔测〕：`start-all.sh` 同时拉起守卫者；90 s 后脚本把这批守卫者 SIGKILL；systemd 08:31:14 再拉起。这造成 (i) 批 1 守卫者 08:28:28–~08:29:30 存活期间全程 `BootstrapPending`（环期未安装）、(ii) 批 2 守卫者从盘上回灌到 16243。
- 但停链的三个必要环节都**不依赖**这两点：
  1. 16244 的 D1 **从未被任何守卫者收到**——提议者在 08:29:18 就放弃了扇出（§2.3），与守卫者状态无关。
  2. 任何一组守卫者（批 1 或批 2）只要盘上停点是 16244 且缺 D1，都会 `RepairExhausted`；批 1 若未被杀，它们在 08:31:3x 环就绪后同样会停在 16244。
  3. 备援 ~210 拍是专家侧重启后的确定性行为（§2.4），与守卫者无关。
- 因此**干净的全重启（含真实同时断电）也会停**〔推，高置信〕：条件只是“专家重启后前几块的提议者处于 catch-up 态”（本次重启后 36 s 即发生），这在 19 席同时冷启动时几乎必然。**按产品缺陷处理**。脚本 bug 需另修（§6），但它不是根因。

---

## 4. 安全判定（问题 4）〔测〕

| 项 | 结果 | 证据 |
|---|---|---|
| 分叉 | 无 | `live-20261108T083744Z/cp-*.json` 19 份：height=16266 view=16327 prior=`bb2de52f…` roster=`5f3c38bf…` 全同；`live-postresume-…/cp-*.json` 19 份：16277 / `baca715c…` / `737c253b…` 全同；每拍 T6 `local_order_is_canonical=true`、`members_root` 同 |
| 高度回退 | 无 | `heights18.txt` 单调；守卫者 24 席委员会链 16266 → 续进；`chain_restored` 判据未报回退 |
| 终局错误 | 无 | 16267 由 ≥5/7 真签终局（`replayed early votes … accepted=2` + 提议者票），视图 16468 → 下一块 view 回到 16267 |
| 已提交状态丢失 | 无 | 守卫者 `durable_head` 16240 → 16247 →…只升；`available` 16243 不变后续进；专家 `exec_applied_height=16266` 停链期间恒等于共识高 |
| FATAL / PANIC | 无 | `stall-16266/logchk-a.out` 0 字节；`drills-…/logchk-drill3-*.out` 0 字节 |
| 资金效应 | 无 | 停链期间 `halt_stamping=true`、`funds_accept` 关；冷重启 apply 失败且 `open_escrow=0` |

**隐患（非本次损失，但须修）**：守卫者 `DeadBft` 判据（`cold_restart.rs:1103-1110`：本席 `durable_head` 与 cert 头均连续未前进 ≥ 16 / 32 拍；常量 `SUPERVISION_OK_BACKFILL_TICKS=16`、`COLD_RESTART_DEADBFT_RETRACT_POLLS=32`）在 S1 自停盖章造成的停滞上成立，进入凑证并最终在 **tip=16241 < 已终局 16266** 上 finalize（guardian-10 08:51:32，`cold_restart_runtime.rs:1089`）；专家侧 L3 复核通过（`verify_cold_restart_finalize_for_apply` 只要求 tip ≥ 本席 durable 信号，专家此刻 `durable=None`），apply 被另一处 fail-closed 挡下。设计上冷重启不得在“链仍有已验终局头高于 tip”时 finalize。

---

## 5. 恢复分析（问题 5）

### 5.1 20 min 自愈有保证吗？——**没有。**

自愈成立的必要条件（全部 L3/L4 既有规则）：

1. 至少一个非提议者、在该高度工作集内的席（备援名次，`backup_fanout.rs:123`）**在本进程内持有该高度的已终局块头**（64 项 LRU，`types.rs:361`）且能读到 dpatch / 关账根（`ledger_backup_fanout.rs:338-420`）；否则 `park`/`release` 并指数退避，**永不扇出**（仓内注释已记录“非空块 dpatch 已裁剪，床上 expert-6 反复备援 175 轮”的先例）。本次缺口 16244 是重启后第一块、距 tip 仅 22，所以恰好可构建。
2. 该备援席自身 `finalize_apply_seat_caught_up()` 为真（否则 `lagging` 撤销记账再 park）。
3. 扫描簿在 ≤ 256 拍退避上限内轮到它。

### 5.2 什么会让它更长 / 不恢复

- **缺口在重启边界之前**（例如 SIGKILL 守卫者丢掉未落盘的 D1，停点落到 ≤ 重启前高度）：所有专家重启后块头缓存都没有该高度 → 全部 park → **不自愈**，只能人工。
- 缺口距 tip > 64：同上。
- dpatch 已裁剪 / 关账根不可得：`no_dpatch`/`not_closed` 释放 + park，退避封顶 256 拍后周期性重试但永远失败。
- `available` 修复仍卡在高度 2（`Inconclusive`）：每次重启都重现 1024 深窗；若将来台架高度 ≫，窗深恒 1024，时长固定 ≈ 21 min；若 `BACKUP_SCAN_WINDOW`、`BACKUP_SCAN_PER_TICK` 调小/调大会线性改变。
- 写集就绪抑制（`presence_suppression_holds`，`backup_fanout.rs:224-242`）：若守卫者盘上有该高度未签的 D1 ≥ 15 份，再加 `2 × stall_resume`（本床 12 拍）等待。
- 守卫者 `BootstrapPending`（环期未安装）窗口重叠：本次 ~3 min。
- 守卫者冷重启若在更低 tip 上 finalize 并被 apply（本次被无关检查挡下），后果另议。

### 5.3 冷重启 finalize 为何恰在 08:51:32

`NoneValid` 持续到 08:51:26 的 `re-anchored`（cert 头跳进）之后 6 s 转为终验通过〔测〕；具体收敛条件未逐行核（`cold_restart.rs:783 try_converge / :2032 poll_convergence`）。可以确定的是它**晚于**备援扇出（08:51:06）与守卫者追平（08:51:12），不是放行原因〔测〕。

---

## 6. 对 S3_MODE=kill 全重启的预期与建议（问题 6）

**预期**：会停链。理由：§3 的三环都与信号种类无关；此外 SIGKILL 专家会让 `deferred_fanout`/内存 catch-up 状态全丢，与 TERM 相同；SIGKILL 守卫者多一个风险——停点可能落到重启前高度（§5.2 第一条），届时**不自愈**。脚本侧：`experts_recovery_checks "$T_RECOVER"`（`m2-restart-drill.sh:1058-1060`，`T_RECOVER=900`）会在 15 min 判 `FAIL … 链未恢复出块`，并开始诊断/复位流程；若复位路径再次拉起进程，会把本次 RCA 的关键现场（扫描簿、停点、available）覆盖掉。

**建议（描述，不执行）**：
1. 先不要用 kill 档重跑 S4；若必须跑，把 `T_RECOVER` 调到 ≥ 1800 并在脚本判 FAIL 后**禁止自动复位**（只诊断、不重启）。
2. 先修 `start-all.sh` 双拉起（否则 S4 的 stop 档永远 FAIL，掩盖真实结果）。
3. 演练前把专家 RUST_LOG 加 `mc_ledger_ultimate::expert::write_service=debug,expert_node::adapters::runtime_adapter::adapter::turbulence::ledger_backup_fanout=debug`（`park` 无日志；debug 级可见“抑制备援”“no_header”），并保留 `consensus=info`（ENABLE_T4W_LOG=1 只对 systemd 拉起有效）。

### 6.1 下次演练前应先采集的证据

| 证据 | 目的 |
|---|---|
| 每专家 `niumeta_ledger_available_height`、`niumeta_l2_expert_finalize_apply_catchup_active`、`..._fanout_total{result="skip_lagging"}`、`..._ledger_backup_fanout_total`、`..._released_total{reason}`、`..._backup_suppressed_total` —— 重启前 1 份、重启后每分钟 1 份 | 直接证实 §2.3/§2.4（不再靠日志反推） |
| 守卫者 `停点 / d1 / d2 / cert`（脚本已有 W30 检查）在**重启后 30 s 内**与之后每 2 min | 判断缺口是否落在重启边界之前（§5.2） |
| 每守卫者 `durable_head`、`available`、`local_last_applied_height`、`BootstrapPending` 计数（`niumeta_guardian_u2l_bootstrap_pending_total`、`…ack_not_in_ring_group_total`） | 环期就绪窗口与拒收分布 |
| 重启前最后 3 块的提议者与其 D1/D2 `sent` 计数；重启后首 5 块的提议者及 `skip_lagging` | 定位“谁放弃了哪一高度” |
| 守卫者 `guardian_cold_restart_gathering`、`DeadBft` 触发时刻、finalize tip | §4 隐患复现 |
| 专家侧 `U2-L 读 quorum … block_height=2 … Inconclusive` 是否每次重启都出现 | §2.4 第 1 条的稳定性 |

---

## 7. 修复设计（三原则：不降安全、不中心化、治本；逻辑归 L3）

> 编号不选；凡改变块有效性 / 块头扩展语义者标注“须 ConsensusFeature”。

### F1（治本·L3 `mc-ledger-ultimate` + L4 壳）：提议者不得“放弃”D1/D2
- `finalize_apply.rs:4078-4097` 把 `skip_lagging` 的作业从 `deferred_fanout` 移除即丢。改为：**作业保留并进本席 WAL（与正常扇出同一 `pending_store`），由 GOR 永久重试**；“席位落后”只决定本拍不发，不决定永不发。判定函数下沉 L3（`mc_ledger::close_gate::backup_candidate_buildable` 已在 L3，补一个 `proposer_fanout_decision(applied, tip, catching_up, locally_closed)`，当 `applied == tip ∧ locally_closed(h)` 时不得判 lagging）。
- 不涉及共识字节，无需 ConsensusFeature。安全不降：D1/D2 仍由块头 BLS 终局约束，守卫者照常完整验收。

### F2（治本·L3 `mc-ledger-ultimate/expert/write_service.rs`）：备援扫描不得在重启后退化成 1024 深线性走窗
- `available_ledger_height` 重启归 0 且前缀修复卡在高度 2 `Inconclusive`，是两个独立缺陷：
  - (a) `available` 应从**持久化事实**重建：本席 WAL 中已 `mark_cert` 的最高连续高度 ∪ 守卫者读 quorum 可验的最新 cert 前缀（后者已是 `max_certified_height_observed` 的口径），而不是从 1 重扫。
  - (b) 高度 2 `Inconclusive` 的根因（历史环期 cert 的 `group_valid` 判定）单独核：若是创世环期组校验缺口，应修 `storage_cert_group_is_valid_in` 对历史 `placement_epoch` 的取值；**不得**把 Inconclusive 改成放行（保持 fail-closed）。
- 扫描顺序改为**缺口优先**：守卫者 `catchup_in_progress` 回执已携带 `local_last_applied_height`（`ingest.rs:2289`，专家 `gor.rs:678` 已收到），L3 应把 `min(local_last_applied_height)+1` 作为扫描窗下界/首选候选（“守卫者停点驱动的定向备援”），而不是从 `tip−1023` 升序走；`park` 不应占用名额之外的“视野”——至少 park 时应 `debug!` 留痕并计数。
- 无共识字节变化，无需 ConsensusFeature。

### F3（治本·L3 `mc-ledger-ultimate` 守卫者 ingest/catch-up）：停点缺 D1 时主动向专家拉取
- `RepairExhausted` 文案“待运维介入”在无运营者网络不成立。守卫者应按停点高度向 **已提交 Active 专家席**（名册只取已提交 kind 0x19）发起 D1/D2 定向拉取（L1-L 同组互补已有，再补 U2-L 向专家的按高拉取），拉回对象照常完整验签（块头 BLS、根、身份）。
- 若该读口需要免票，属守卫者读专家的 G 类只读新增，**须用户批准后登记到 CLAUDE.md 例外 18 范围扩展 7 的精确集合**（本报告不自行扩）。应答不被信任、按根复核，口径同既有 G 类读。

### F4（治本·共识语义，**须 ConsensusFeature**）：S1 `DurableHeadStalled` 停的是“资金效应与盖章”，不是“BFT 写”
- 现状：`s1_settlement_paused` 直接令 `is_write_blocked()` 真（`tick.rs:291/384`），propose/vote 全停。这使“补洞所需的新块”也出不了，形成 §2.5 的环；而 S1 的安全目标（无 durable 锚不得产生资金效应）由 `halt_stamping`/`funds_accept=false` 与 FundPath backpressure（`DurabilityHaltFundBlocks` 已存在）已能表达。
- 设计：`DurableHeadStalled` 单独成立时，引擎继续 propose/vote，但 (i) 块头 S1 扩展照写 `halt_stamping=true`（跟随者 `s1_signal_halt_direction_conflict` 校验不变）；(ii) 区块内只允许“纯豁免类”交易（复用 `WriteBlockExemptionClassifier` 的窄放行机制，`tick.rs:360-396` 已有骨架，但现把 S1 列为“无豁免”）；(iii) 设硬上限：`consensus_height − max_certified_height_observed > L_max` 时回到全停（L_max 取已提交治理参数，不读本机配置）。`ViewChangeStorm`、`OnlineBelowThreshold`、Mass FATAL、NETWORK_FREEZE 行为不变。
- 这是块有效性变化（跟随者对“停盖章期间的非空块”的接受集合改变）⇒ **须新 ConsensusFeature**，激活计划只取创世。不降安全：资金效应仍被 durable 锚约束，只是把“停盖章”与“停链”解耦；不中心化：无开关、无运营者介入。

### F5（治本·L3 `mc-ledger-ultimate/cold_restart.rs`）：冷重启不得在低于已验终局头的 tip 上 finalize
- `DeadBft` 判据加一条否定条件：守卫者本席已验委员会链头（本次 08:31:43 已是 16266）**高于**候选 tip 时，不得进入凑证 / 收敛一律 `NoneValid`；专家侧 `verify_cold_restart_finalize_for_apply` 增加 `tip ≥ 本席已终局头` 校验（现只比对 durable 信号，专家此刻 `durable=None` 即放过）。
- 另：区分“S1 自停盖章造成的停滞”与“BFT 死亡”——守卫者可从最近块头 S1 扩展（`halt_stamping`/reasons）读到前者；在能读到的情况下不应判死。
- 只收紧接受集合，无共识字节变化；若涉及块外验签口径变化，按既有例外 19 ④ 同类处理，不新增块内验签。

### F6（台架 / 脚本，非产品）
- `start-all.sh`：S4 不得拉起守卫者；`m2-restart-drill.sh` S4 判守卫者“停不下来”前先区分“新 pid（被床脚本拉起）”与“旧 pid 残留”。
- `T_RECOVER` 与“恢复但有缺陷”的判据：手册应把 “>2 min 停链” 直接判 FAIL 并保留现场。

---

## 8. 附：关键代码位置索引

| 主题 | 位置 |
|---|---|
| S1 N=10 | `mc-primitives/src/s1_settlement_pause.rs:15` |
| S1 判定 | `mc-consensus/src/s1_auto_pause.rs:131-178`（`:141` durable_stalled；`:157-158` 自述 simnet 锁死） |
| S1 喂数 / tracker / 注入 | `client-expert/src/adapters/s1_settlement_runtime.rs:60-140, 170-186, 437-559` |
| 写闸 | `mc-consensus/src/engine/tick.rs:291, 358, 384-396, 448`；`mc-consensus/src/engine/mod.rs:3612, 4430, 4468` |
| 提议者放弃 D1/D2 | `client-expert/src/adapters/runtime_adapter/adapter/finalize_apply.rs:4078-4097, 2835-2848`；`finalize_apply/catchup.rs:54` |
| 备援扫描 | `niumeta-core/domains/data-reliability/crates/mc-ledger-ultimate/src/expert/write_service.rs:1004-1031, 1037-1180, 1740-1750, 1763-1793, 1819-1824, 1836-1900`；`expert/backup_fanout.rs:60-80, 224-317`；L4 `client-expert/src/adapters/runtime_adapter/adapter/turbulence/ledger_backup_fanout.rs:66-128, 320-430` |
| 块头缓存 64 | `client-expert/src/adapters/runtime_adapter/types.rs:361, 396-415`；`adapter/block_cache.rs:876-881` |
| available 前缀修复 | `write_service.rs:946-948, 1495-1530, 1423`；`client-expert/src/network/u2_l_client.rs:1500-1545`；`mc-ledger-ultimate/src/cert_agg.rs:1848-1862` |
| cert 观测 | `write_service.rs:440-465, 1626-1711` |
| 守卫者拒收 / 停点 | `client-guard/src/network/partition_d_ingest.rs:3470-3540, 4020-4070, 6896, 8155-8175, 8509-8585`；`mc-ledger-ultimate/src/ingest.rs:2286-2289`；`mc-ledger-ultimate/src/expert/gor.rs:640-690` |
| 冷重启 | `mc-ledger-ultimate/src/cold_restart.rs:1025-1110, 2183-2197`；`client-guard/src/storage/cold_restart_runtime.rs:400-460, 990-1100`；`client-expert/src/cold_restart_steward_cosign.rs:380-520`；`client-expert/src/adapters/governance_adapter/shard_lifecycle_production.rs:440-560`；常量 `mc-supervision-types/src/constants.rs:257, 269, 284` |
| 自愈 L1/L2 | `client-expert/src/adapters/runtime_adapter/adapter/turbulence/tick.rs:960-1040` |
| 脚本 | `deploy/lab-5node/m2-turbulence/scripts/m2-restart-drill.sh:125, 156, 860-930, 1040-1073, 1117` |

## 9. 附：本目录文件

- `RCA-v18-post-restart-stall.md`（本文）
- `backup-scan-walk-sim.py` / `.out`：§2.4 扫描簿逐拍模拟（规则照 `write_service.rs:1763-1900`）
- `live-20261108T083744Z/`、`live-postresume-20261108T085249Z/`、`release-window/`：前次代理与本次复用的实时取证（未改动）

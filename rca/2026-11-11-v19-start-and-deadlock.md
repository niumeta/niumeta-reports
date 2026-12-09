> 内部原始记录，台架 v19，2026-11-11。由 AI 模型（档位见正文）做只读分析，写于修复之前，所以文中的“未修复”“建议”反映的是当时的状态，后续结果见[故障档案](../INCIDENTS.zh-CN.md)。发布时只删去了内网地址、机器路径、主机编号和账号名，主机编号改为主机 A–D；另有少数尚未确认已修复的潜在问题段落已删去并注明。其余内容原样保留，包括当时的错误判断和更正。
> Internal original record, test bed v19, 2026-11-11. Read-only analysis by an AI model, written before the fix: "not fixed" and proposals reflect that moment. See the [incident archive](../INCIDENTS.md) for what happened next. Only internal addresses, paths, host numbers and account names were removed; a few passages on possible issues not yet confirmed fixed were removed and marked. Everything else is unchanged, including mistaken guesses and corrections.

# v19 台架 RCA：10 席卡 h0（MissingInput("fill_latch")）/ 3 块后停 ~370 s / durable_head=0

- 分析档位：T4（Fable high）；只读取证，未对台架做任何重启 / 信号 / 配置变更。
- 代码基线：`fdcb333db`（〈构建树 v19-src〉，二进制 sha256 `9ddb5cab…0519` 与床上 `〈安装目录〉/expert-node` 一致）。
- 证据目录：`〈证据目录〉/v19/rca-fill-latch-20261111T012307Z/`
- 结论一句话：**两个互相独立的代码缺陷叠加**——(A) 专家创世前启动时把“创世尚未到”误判成 `RequiresWsc` 且只判一次，创世 C₀ 永不回灌（`cb25b104d`，v15 起潜伏）；(B) v18 停链修复 F1（`5228369af`）在关账闸锁内重入同一把 `std::sync::Mutex`，**每个块的提议者在关自己提的块时必然自死锁**，360 s 后被看门狗 exit 88。(C) durable_head=0 是 A（为主）+ B 的后果。均非台架配置 / 创世文件问题；bridge-eth 112–120 的 unset 副本与此无关。

## 1. 证据

### 1.1 症状 A（10 席永久 h0）
| 证据 | 位置 |
|---|---|
| 19 席启动时（00:14:25–00:15:05Z，早于创世 00:48:23.931Z 约 34 min）全部打出 `弱主观窗外：不回灌创世 C₀ … resume_anchor_ms=None genesis_time_ms=Some(1794358103931)` | 各席 expert-N.log 第 24–28 行；汇总 `per-expert-summary.txt` |
| 指标：卡住的 10 席与从未重启的 e7/e9 `l2_expert_committee_start_mode{mode="requires_wsc"}=1`、`committee_authority_head_record=0`；重启过的 7 席为 `resume` | samples/v19-t006（01:19:06Z） |
| 卡住 10 席各 ~1.08 万次 `catchup.rs:1056 … height=1 head=0 err=MissingInput("fill_latch")`；exit88=0（从未重启） | `per-expert-summary.txt` |
| 卡住席首拍：`Branch D … proposal_height=Some(1) aggregator_votes=1`，随后 `vote_reject="no_aggregator"`——h1 提案 / 首票在本席第 0 拍开始前 ~17–20 ms 已到，本地聚合路径错过，只能走 RC-Sync | e0 00:48:23.915–23.964；e5 / e13 同形 |
| 活着的 Rest 席 e7 / e9（与 h1 提议者 e8 同机 主机C）同样 2–3 次 fill_latch 拒收，但随即在主循环本地聚合终局 h1（`[W] derived height=2`，无 `applied finalized gossip incoming=1`），之后 h2+ 走 RC-Sync 正常 | e7 00:48:24.220–24.241 |
| v18（c598bdc7e）同样的告警与同样的 h1 拒收：e0 05:13:54Z 启动即 `弱主观窗外…`，05:23:00.45 两次 `MissingInput("fill_latch")`，05:23:00.555 本地聚合终局 h1 蒙混过关 | v18/FINAL-20261110T2329Z/logs-客机1.tgz expert-0.log 行 28 / 485–489 |

Working 名册 C₀（n=7）= e4 e8 e10 e11 e12 e15 e16；Rest 12 席中 e7/e9 靠本地聚合过了 h1，其余 10 席（主机A:席0-3、主机B:席0-1、主机D:席0/1/4/5）卡死。

### 1.2 症状 B（3 块 → ~370 s 停顿）
| 证据 | 位置 |
|---|---|
| 看门狗：`主循环迭代体调度冻结 … threshold_ns=360000000000 … tick_phase=which=subtick last_mark=collect … wchan=futex_wait_queue` → `调度冻结，exit 88` → 包装脚本拉起（`cold restart: T6 … head=N`） | e8 00:51:25 / 00:54:25；`exit88-timeline.txt` |
| 冻结转储符号化（同构建二进制 addr2line）：**finalize-apply worker 线程** `Mutex::lock_contended ← finalize_apply_locally_closed ← finalize_apply_dispose_proposer_fanout ← finalize_apply_close_block ← finalize_apply_advance_fence ← finish_checked_retire_after_fence ← finalize_apply_execute_or_pend`；**主循环** `lock_contended ← finalize_apply_pump ← handle_turbulence_simnet_subtick`；**close-attest 线程** `lock_contended ← finalize_apply_locally_closed`。无任何运行中线程持锁 ⇒ 同线程重入自死锁 | `e8-stall-symbolized.txt`（原始 `e8-watchdog-stall-1794358465121.stacks`） |
| e15×4、e4×2、e10×1 共 7 份其它转储含同样三帧（dispose ← close_block ← advance_fence） | 各席 data/watchdog-stall-*.stacks（偏移 0x2767a34 / 0x273edb8 / 0x275092c） |
| **18/18 一一对应**：每个块的提议者恰在该块终局后 361–365 s exit 88（h1→e8 00:54:25；h2→e15 00:54:34；h3→e12 00:54:37；h4→e16 01:00:52；h5→e4 01:00:55；h6→e15 01:01:05；… h18→e15 01:26:48）；只有 7 个 W 席有 exit 88 | `heights19.snapshot.txt` × `exit88-timeline.txt` |
| 冻结席不再投票：e8 冻结后 `kind="proposal" err=consensus handle_message: 内部错误`；e4 冻结期 `cannot judge 0x0045 → no vote … kyc_status_root_parent_not_committed`（h7/h13/h22，本席 h−1 永不落根） | e8 / e4 日志 |
| 全网无一次提议者主扇出（指标只有 `finalize_apply_fanout_total{result="skip_non_proposer"}`；仅 `ledger_backup_fanout_total{result="sent"}`） | samples/v19-t006 e-*.m |

### 1.3 症状 C（24 守卫者 durable_head=0）
| 证据 | 位置 |
|---|---|
| 24/24 守卫者 `close_anchor_installed_total=0`、`close_anchor_max_height=0`、`close_anchor_wanted_heights=12–15`；`replay_gate_stop_height{reason="no_close_anchor"}=1`（587 次）；`replay_bound{source="cert"}=0`；`ring_v2_roster_unavailable_total{site="l1l_fanout"}=291`；`u2l_ack_not_in_ring_group_total{kind="undeterminable"}=2066` | samples/v19-t006 g-*.m |
| 只有 9 席签过关账背书（`close_attestation_signed_total` 12–15），卡 h0 的 10 席为 0 | samples/v19-t006 e-*.m |
| 守卫者 WSC 待定只发生在创世前：`header_spine_total{outcome="ws_start_pending"}` 00:47:39Z=981，01:19:06Z 仍 981（守卫者侧 `needs_ws_start` 每次现判，创世后自愈） | samples t003 / t006 |
| 守卫者收到的 D1 全是迟到备援（`LedgerTickSnapViolation … wall_tick − finalize_tick` 数十至数百拍）；guardian-1 SMT 停在 h10（`RepairExhausted stalled_at_height=10 object_kind=PatchWitness`） | 客机1 guardian-1.log |

## 2. 根因

### A. 创世前启动 ⇒ C₀ 永不回灌（代码缺陷，创世边界；置信度 ~90%）
1. `MissingInput("fill_latch")` 来源：`check_working_committee_binding` 第 0 步要求“上一已提交终局块头之后的填充锁存”（mc-consensus/src/header_package.rs:918）。追块时该输入 = 受信委员会记录 `h−1` 的锁存（mc-consensus/src/engine/catchup.rs:1042 `trusted_committee_at(h−1)` → :668 `fill_latch: prev.and_then(|(_, l)| l)`）。h=1 时即创世 C₀ @ 0 记录（锁存 `GENESIS_FILL_LATCH=(0,false)`），只由 L4 `CommitteeAuthority` 回灌（client-expert/src/network/committee_authority.rs:507–516）。没有 C₀ 记录 ⇒ prev=None ⇒ 首个缺项报 `fill_latch`。
2. 回灌只做一次：`sync_engine_at` 进门即 `g.seeded = true`（committee_authority.rs:471–472），按 L3 `start_mode(now, None, genesis_ts, 7d)` 判起链方式（:486–488）。L3 规则（mc-committee-chain/src/ws_start.rs:126–144，`fresh(t) = t ≤ now + CLOCK_SKEW_TOLERANCE_MS(60 s) ∧ now − t ≤ W`，anchor.rs:24）把**创世时间在未来 > 60 s** 判成 `RequiresWsc`（“锚在未来 ⇒ 时钟不可信”），于是 `genesis_fresh=false`、C₀ 不回灌，且此后每拍不再重判。
3. `cb25b104d`（2026-10-31，RCA v14 R2 P-3b ①）把首次回灌从“首个边界拍”（此时 now ≥ 创世）提前到启动期（phase02_consensus.rs:736 `sync_engine_on_startup`）。全新创世的席位必然在创世时间之前启动（本床 lead 40 min，v18 约 9 min，均 > 60 s）⇒ 每个专家都落入 `RequiresWsc`，WSC 来源端口又是 `UnavailableWsSource`（fail-closed）⇒ **本进程内 h1 的 RC-Sync 永久不可判**。
4. 为何 v15–v18 没暴露：W 席本地终局 h1；Rest 席只要在第 0 拍内收齐提案 + 门限票也能本地聚合终局 h1，之后 `derive_head_committee`（catchup.rs:820–860）用“两可取值同结果”规则（7/7 坐满）自行补出 h1 记录，RC-Sync 从 h2 起正常。v19 中非 主机C 主机的 Rest 席因提案比本席第 0 拍早到 ~20 ms（主机间时钟偏差量级）错过本地聚合，被迫走 RC-Sync，潜伏缺陷显形。**回归提交 = `cb25b104d`（v18 已含）；v19 只是触发条件不同**（触发原因“时钟偏差竞态”置信度 ~65%，不影响根因）。
5. 不是创世 / 配置问题：`genesis_time_ms == tick_grid_anchor_ms` 是正确配置；生产全新创世同样会先启动后到创世时间。

### B. 关账闸锁重入自死锁（代码缺陷；回归提交 `5228369af`，v18 之后引入；置信度 ~97%）
- `finalize_apply_advance_fence` 持 `close_fence`（`std::sync::Mutex`，finalize_apply.rs:2954）在锁内逐高调用 `finalize_apply_close_block`（:2977–2978；函数注释明写“关账内…不回头拿闸锁”）。
- `5228369af`（F1）把关账处的扇出改为 `finalize_apply_dispose_proposer_fanout(height, job, "close")`（:4158–4159）→ `finalize_apply_proposer_fanout_decision`（:4169 → :2859–2868）→ `self.finalize_apply_locally_closed(height)`（:2866）→ **再次** `close_fence.lock()`（:2828–2834）。同线程二次加锁 ⇒ 永久 futex 等待。
- 触发条件 = 该高度有登记的提议者扇出作业（`deferred_fanout` 命中），即**本席是该块提议者**。于是每块的提议者在关自己块时 worker 线程死锁 → 主循环在 `finalize_apply_pump` 等同一把锁 → 该席不再执行 / 投票 → 360 s 后 exit 88 → 重启。
- “3 块 + ~370 s”：n=7 门限 `effective_consensus_threshold(7)=5`（mc-primitives/src/consensus.rs:301–323）。每出一块冻一席，3 块后只剩 4 席 < 5 ⇒ 停；最早冻结的席 360 s 看门狗 + ~11 s 重启后恢复法定人数，再出 3 块，如此循环。370 s ≈ 360 s 看门狗阈值 + 重启时间，与视图切换 / 轮换无关。
- **与 A 无关**（A 修好后 B 仍然 3 块即停）；也与 B-0 / 特性 68 / 80 / 109–111 / 120 / 121 无关。

### C. durable_head=0（A 为主、B 为辅的后果；置信度 ~80%）
- 守卫者只在“已存 D1 与关账锚一致”时才宣告 D1 ack ⇒ 出证（mc-ledger-ultimate/src/close_anchor.rs 模块规则 3）。关账锚门限 = `close_anchor_threshold(|expert_set|, d1_bft_threshold)` = `max(BFT 门限, 严格多数)`（close_anchor.rs:61–65；client-guard/src/network/partition_d_ingest.rs:4389，取本机**全名册** expert_set）。19 席 ⇒ max(13, 10)=13；能关账并背书的只有 9 席（A 卡死 10 席）⇒ 任何高度都凑不齐 ⇒ 24/24 `close_anchor_installed_total=0` ⇒ 重放闸停在 h1 `no_close_anchor` ⇒ 环 v2 名册（取自重放影子）读不出 ⇒ ack 组“判不出”⇒ 无证书 ⇒ durable_head=0。
- B 的贡献：死锁点正在 `finalize_apply_fanout_closed` 之前 ⇒ 提议者主 D1/D2 一次都没发，只剩迟到备援（且有 D2 PatchWitness 缺口）；死锁席的 close-attest 线程也卡在同一把锁上。
- 未逐项核实：守卫者 expert_set 规模是否确为 19（由“9 席背书而 0 锚”反推）；修复 A、B 后须在下一床验证 durable_head 推进。

### 其它排查项
- bridge-eth 9 份 bed-only unset 创世副本（112–120）：未见任何 0x005B / 锚委员会相关拒收或不投票；三个症状均已由 A/B 完整解释 ⇒ 判定无关（置信度 ~85%，未做穷尽审计）。
- 守卫者侧无同类缺陷：`needs_ws_start` 每次现判（client-guard/src/network/committee_authority.rs:1409–1416），创世后自动转正。

## 3. 治本修复（均为代码改动；不降安全、不引入中心化、不放宽绑定）

### Fix-A：区分“创世未到”与“须 WSC”，创世未到时不锁死、到点再灌 C₀
- L3 `mc-committee-chain/src/ws_start.rs` `start_mode`：无持久化锚 ∧ `genesis_time_ms > now + CLOCK_SKEW_TOLERANCE_MS` ⇒ 返回新变体 `StartMode::AwaitGenesis`（判定留在 L3；有持久化锚的分支不变，守卫者 `needs_ws_start` 语义不变）。
- L4 `client-expert/src/network/committee_authority.rs` `sync_engine_at`（:467–533）：`AwaitGenesis` 时照常装落盘回调、发指标，但**不置 `g.seeded`**、不灌任何记录；每拍入口（flash_sync 门，已存在）重判，首次 `now ≥ 创世 − 60 s` 即 `Genesis` ⇒ 按原规则灌 C₀（`GENESIS_FILL_LATCH`）。`needs_ws_start`（:569）在 `AwaitGenesis` 返回 false。
- 安全性不变：C₀ 仍只在墙钟 ∈ [创世 − 60 s, 创世 + 7 d] 时回灌；时钟停在创世前的席位永不回灌（fail-closed）；不信任供体、不改 `check_working_committee_binding`、不改任何共识字节 / 特性。
- 复现测试（先红后绿）：
  1. L3 `ws_start_tests.rs`：`start_mode(T0 − 34 min, None, Some(T0), W) == AwaitGenesis`；`T0 − 30 s ⇒ Genesis`；`T0 + 8 d ⇒ RequiresWsc`。
  2. L4 `committee_authority.rs` tests（沿用 `seats / committee / header / sign / genesis_of` 夹具）：`seed_engine_on_startup(engine, T0 − 34 min)` 后 `trusted_committee_at(0).is_none()` 且未锁死；`sync_engine_at(engine, T0 + 1)` 后 `start_mode()==Genesis`、`trusted_committee_at(0).is_some()`；再把 C₀ 门限签的 h1 块经 `production_catchup_record` 送入 ⇒ 应用成功、`production_catchup_last_committee_bind_reject()==None`（现码此处为 `(1,"missing_input")`）。

### Fix-B：关账路径不得回头拿闸锁
- `client-expert/src/adapters/runtime_adapter/adapter/finalize_apply.rs`：`finalize_apply_dispose_proposer_fanout` / `finalize_apply_proposer_fanout_decision` 增加入参 `locally_closed: bool`，不在内部取闸锁：
  - `"close"` 处（:4159，闸锁内）传 `true`——L3 `CloseFence::drain_closable` 在返回前已推进 `closed_through`（mc-ledger/src/close_gate.rs:313–323），与锁内读 `is_closed(h)` 逐值等价；
  - `"late_defer"` 两处（已在锁外查过 `finalize_apply_locally_closed`）传 `true`；
  - `"held_retry"`（每拍、锁外）先在锁外读 `finalize_apply_locally_closed(h)` 再传入。
  - L3 `proposer_fanout_decision` 判定不变；不调整关账顺序（仍在闸锁内升序、每高一次）。
- 复现测试：(1) 行为测试——本席作提议者 `finalize_apply_defer_fanout(H, …)` 后在子线程推进 `note_applied(H)` / `note_retired(H)`，`recv_timeout(5 s)` 须返回且扇出处置为 Send（现码永久挂起）；(2) 结构守卫（同文件既有 `include_str!` 守卫风格）：`finalize_apply_close_block` 至 `finalize_apply_dispose_proposer_fanout` 调用链源码内不得出现 `finalize_apply_locally_closed(` / `close_fence.lock(`。

### 落地方式
- A、B 都必须**改代码 → 重建 expert-node（L3 枚举变更同时重建 guardian-node）→ 新镜像 / SB-CHV 度量与 provenance → 重新创世**。没有等价的台架配置 / 创世参数修法：A 只能靠“创世前 60 s 内才启动专家”规避（预检本身 > 60 s，且属临时办法），B 无任何配置规避。
- 当前 v19 床不可救：按纪律不重启；且即便 10 席重启能过 A（重启时 now > 创世 ⇒ `Genesis`），B 仍使链每 3 块停 6 min、durable_head 仍难推进。建议 v19 判失败留证，v20 带 Fix-A + Fix-B 重建。
- 下一床验收点：启动日志不再出现 `弱主观窗外`（应为 await_genesis → genesis）；`l2_expert_committee_authority_head_record=1`；无 exit 88 / watchdog-stall 转储；`finalize_apply_fanout_total` 出现提议者发送计数；守卫者 `close_anchor_installed_total > 0`、durable_head 随块推进。

## 4. 置信度汇总
| 结论 | 置信度 |
|---|---|
| A 根因 = 启动期一次性 `RequiresWsc` 误判致 C₀ 不回灌（`cb25b104d`） | ~90% |
| A 在 v19 才显形的触发 = h1 提案早于本席第 0 拍到达、错过本地聚合（主机时钟偏差） | ~65% |
| B 根因 = `close_fence` 重入自死锁（`5228369af`），解释 3 块 / 370 s | ~97% |
| B 独立于 A | ~95% |
| C = A（19 席名册下关账锚门限 13 > 可背书 9 席）+ B（无主扇出）后果，非独立缺陷 | ~80% |
| bridge-eth unset 副本无关 | ~85% |
| 修复须改码 + 重建 + 新镜像 + 重新创世 | ~95% |

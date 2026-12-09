> 内部原始记录，台架 v18，2026-11-09。由 AI 模型（档位见正文）做只读分析，写于修复之前，所以文中的“未修复”“建议”反映的是当时的状态，后续结果见[故障档案](../INCIDENTS.zh-CN.md)。发布时只删去了内网地址、机器路径、主机编号和账号名，主机编号改为主机 A–D；另有少数尚未确认已修复的潜在问题段落已删去并注明。其余内容原样保留，包括当时的错误判断和更正。
> Internal original record, test bed v18, 2026-11-09. Read-only analysis by an AI model, written before the fix: "not fixed" and proposals reflect that moment. See the [incident archive](../INCIDENTS.md) for what happened next. Only internal addresses, paths, host numbers and account names were removed; a few passages on possible issues not yet confirmed fixed were removed and marked. Everything else is unchanged, including mistaken guesses and corrections.

# RCA · v18 台架信标桶交接多数以 "expired" 结束且无已提交 0xB7 结果

- 日期：2026-11-08（UTC）；执行：T4 fable-high（只读；台架零写）
- 证据目录：`〈证据目录〉/v18/rca-handoff/`
  - `logs-pre-restart/客机{1..4}/`：重启演练前全量 expert-*/guardian-*.log 只读副本（rsync，`CAPTURE_START_UTC` / `CAPTURE_END_UTC`）
  - `evidence-extract.txt`：本文引用的直方图 / 计数的原始输出
  - 指标序列沿用 `../samples/v18-t001..t150`
- 标记：〔测〕台架实测 /〔核〕代码核实 /〔推〕推断

## 0. 结论（先读）

1. **"expired" 是真实缺失的 0xB7 结果，不是计数假象。**〔测〕捕获期内 2004 条 `end=Expired` 告警对账为 **1002 个互异 (bucket, handoff_start_height)**，每个恰被 2 席（旧宿主 + 新宿主）各观察一次；指标 `committed_end_total` 把两席都计入，所以"按席位求和"会把每笔交接记 2 次，但去重后仍是 **约 57% 的成功提交（ok=true）的 Success 0xB7 从未上链**（t150：提交 1720 笔，已提交 Success 去重 745 笔，Expired 去重 1001 笔）。
2. **丢失发生在入块之前，不是块内判定拒绝。**〔测〕全部 19 席日志中块内 0xB7 拒绝只有 **19 笔互异**，且全部是 `AlreadyRecorded`（新旧宿主双方各提交一份 Abandon，后到者先提交者胜）；没有任何 `NoPendingHandoff` / `AssignmentMismatch` / `OutOfWindow` / 签名类拒绝。
3. **直接根因（0xB7 特有）：提交器"发一次就作罢"。**〔核〕`handoff_outcome_submit.rs` 把本席入池 / 交接队列收下（`AwaitingInclusion`）当作成功并 `mark_submitted`，该交接此后**永不再提交**；而交易 `deadline` 只有 **120 s**（`OFFCHAIN_SELF_TX_DEADLINE_WINDOW_MS`），链上时效窗却是 **100 块 ≈ 600 s**。只要这唯一一笔交易没在 120 s 内入块（下条），结果就永久缺失，在途交接到窗末由块末步按"失败"处置。
4. **触发条件（系统性，非 0xB7 特有）：席位自发交易在本台架的入块活性差。**〔测〕Working 名册目标 7 / 19 席，60% 自发交易走 U4 位 20 席位交接；可追踪的席位交易命运 `expert_self_tx_fate_total`：0xB7 included 187 / expired 118（**39% 过期**），脉冲 included 3341 / expired 12577（**79% 过期**），0x48 46 / 124；席位专属批 `seat_batch_fate`：sealed 147 580、included 1 689、pruned_unreferenced 140 738、reseal_stale_drop 241 111，`seat_batches_outstanding` 5 153 且随时间恶化（t030 段 Success 落地率 61% → t108–t150 段 34%）。
5. **后果不止是指标。**〔核〕新宿主已在收到 `FinalHandoff` 后上线签发写 Challenge；窗末无结果 ⇒ 块末步判失败、新宿主 `stand_down`、旧宿主按已提交归属 `ResumeOwner`（解 fence、折叠自身 side_log）。**新宿主上线期间（最长约 8 min）接受的写入不在旧宿主库中，随 stand_down 丢失**〔推〕（信标桶为软状态、客户端会重登，损失有界）。同时新宿主连续失败计数 +1（3 次 ⇒ 冷却 600 块）、桶 100 块内禁再交接、规划器稍后再规划 ⇒ 持续 ~76/h 的无效交接循环与 2 610 次 WrongEndpoint 提示。**无错误改派、无桶无主**：块末失败处置是确定性的、各席一致（§5）。
6. **修复不需要 ConsensusFeature**：块内规则一字不改（去重 `AlreadyRecorded` 已天然容纳重复提交），改的是 L4 提交节奏 + 一条 L3 纯函数"重提交判定"（§7）。

## 1. 问题 1：expired 是真缺失还是观测假象 —— 对账

| 候选假象 | 结论 | 依据 |
|---|---|---|
| 多席重复计数 | **部分成立但不改变结论** | 〔核〕`handoff_driver.rs:1106-1108` `committed_inflight_entries` 只取 `handoffs_involving(本席)`，即只有新旧宿主两席观察；〔测〕2004 Expired 行 ÷ 1002 互异 (bucket,start) = 恰 2.00 |
| 观测抢跑在 0xB7 入块之前 | **否** | 〔核〕`observe_committed_end` 仅在已提交在途记录**消失**时触发（`tick_inner` 的 `gone`）；在途记录只有两处删除：Op 0xB7 Success 同事务（`beacon_handoff_outcome_committed.rs:451`，此时结果记录已在同事务写入）与块末步失败处置（`:1217`，仅当已提交 Abandon 或 `height > window_end`）。故 "消失 ∧ 无结果" 只可能来自窗末处置 |
| 观测键与记录键不一致 | **否** | 〔核〕观测键 `beacon_handoff_outcome_key(shard, bucket, cover_epoch, start)`（`handoff_driver.rs:388-393`，`start` 来自已提交在途记录 `entry_of_committed` 的 `Some(p.handoff_start_height)`，不会是 `None`）；提交键 `ev.key()` 与块内 `r.dedup_key()` 同一函数；若键不一致会出现 `NoPendingHandoff`/`AssignmentMismatch` 块内拒绝，实测为 0 |
| 被取代 / 重规划 | **否** | 〔核〕在途记录按桶唯一（键 `shard‖bucket`），规划器对在途桶不再规划（`plan_beacon_host_handoffs_ordered` 入参 `in_flight`）；无"取代"路径 |

去重对账（t150 指标，按席求和 ⇒ 除 2）〔测〕：

| 量 | 值 | 去重 |
|---|---|---|
| `completed_total{via=final_handoff}` = `submit_total{success,ok=true}` | 1720 | 1720 笔 Success 交易成功提交（全部 ok=true，无 ok=false，无 `skipped_total` 样本） |
| `committed_end_total{success}` | 1490 | 745 笔已提交 Success |
| `committed_end_total{expired}` | 2002 | 1001 笔窗末无结果 |
| `committed_end_total{abandon}` | 60 | 30 笔 Abandon（提交 114 笔 ⇒ 双方各发，后到者 19 笔 `AlreadyRecorded` 与之相符） |
| `completed_total{via=timeout}` | 42 | 本地窗超时（Abandon 来源） |

745 + 1001 + 30 = 1776 ≈ 1720 + 42 + 少量跨样本边界。**约 57%（975 / 1720）的 Success 提交没有落链。**

## 2. 问题 2：ok=true 的 0xB7 在哪一段丢失

逐段核对：

1. **submit**〔核〕`handoff_outcome_submit.rs:77-88 submit()`：`submit_self_tx` 返回 `success` 即 `Ok(())`。`seat_tx_handoff.rs:1203-1211 outcome_to_result`：`HandoffOutcome::AwaitingInclusion ⇒ success=true`；本地路由走 `RuntimeNode::process_transaction` 入本席 tick 池同样返回 success。**"ok" 只表示被某席收下，不表示入块。** 随后 `:158-163` `mark_submitted(ev.key())`，`OutcomeQueue::offer` 对已 `submitted` 的键永远返回 false（`beacon_handoff_outcome_report.rs:217-224, 237-246`）⇒ **同一交接不再提交**（模块文档第 12 行明示）。交易 `deadline = now + 120 s`（`beacon_handoff_outcome_report.rs:28` → `mc-primitives/src/protocol.rs:114`）。
2. **席位交接（位 20）**〔测〕t150 全席：`seat_tx_route_total{handoff}` 16 470 vs `{local}` 10 821（本台架 `consensus_roster_target{shard_id=0}=7`，19 席中 12 席常为 Rest）。0xB7 回执：`queued` / `already_known` 为主，`prevalidate_refused` 仅见 0x48，`origin_not_seat` 仅见 0x5F；0xB7 无拒绝。**该段不丢。**
3. **收方入池 → 席位专属批 → 证书**〔测〕收方视角 `seat_tx_handoff_pending_cleared_total{reason}`（以 席0 为例）：脉冲 included 214 / expired 473；0xB7 included 11、无 expired（0xB7 多数在 ~120 s 内要么入块要么由收方 `drain_on_exit` 以 `already_sealed` 丢弃：席0 19 笔）。`seal_to_cert` p50 0.43 s / p99 2.0 s（出证本身不慢）。
4. **批被块引用（promote）**〔测〕`batch_dag_seat_batch_fate_total`（全席求和）：sealed 147 580 → included 1 689、pruned_unreferenced 140 738、reseal_stale_drop 241 111、outstanding 5 153；每席 `seal_local_elevate_ok{await_cert}` ≈ 其 sealed 数。即绝大多数席位专属批出证后仍未被块引用，被续证 / 剪除 / 重封循环消耗（同一叶被反复重封，批数 ≫ 交易数）。**交易在此段等待直到 120 s deadline 过期**（发送端 `awaiting_decision`：`head_ts_ms > deadline ⇒ Expired`，`mc-ranking/src/seat_tx_handoff_route.rs:414-434`）。
5. **块内判定**〔测〕仅 19 笔 `AlreadyRecorded`（双方各提交 Abandon）；无其它拒因。〔核〕`apply_beacon_handoff_outcome_tx`（`beacon_handoff_outcome_committed.rs:389-465`）判定顺序：特性 76 → 形状 → 时效窗 `[start, start+100]` → 报告人 → 去重 → 在途一致 → 席位 → 签名；都不是本次缺失原因。

**丢失段 = 第 4 段（已入池 / 已封批但在 120 s 内未被块引用），且第 1 段的"只提交一次"把一次入块失败放大为永久缺失。** 为什么第 4 段在本台架这么差（脉冲 79% 过期），属于 BatchDAG 席位专属批入块活性的独立问题（§8 建议另立 RCA），不在本文定论范围；本文只确认它是触发条件、给出可复算的量。

补充〔核〕：账户 nonce 不是放大器——`self_tx_nonce.rs` 使用已提交 nonce 窗口位图 + 本机占位，过期交易留下的空位不阻塞后续自发交易（F-1-19 `NonceWindowExceeded` 增量 0 与之相符）。

## 3. 问题 3：`owner_endpoint_missing` 152 → 172

〔核〕`mc-beacon/src/server.rs:1736-1762 build_wrong_endpoint_hint`：对错误宿主发 0x1A 回 WrongEndpoint 时，若 `bucket_owner_beacon_endpoints`（由 `committed_endpoints::refresh` 从已提交 `expert_beacon_endpoint_v1`〔特性 108，台架 dev 高度 0 已激活〕物化）中**没有该宿主的端点记录**，则只回 Owner 并计数。
〔测〕t001（创世后 12 min）已 100，24 h 仅 +72；同期 `wrong_endpoint_hint_total` 2 610。
〔推〕与本问题的关系是间接的：stand_down / ResumeOwner 来回切换放大了 WrongEndpoint 提示量（2 610 次），其中约 6.6% 命中尚无已提交端点记录的宿主（端点记录需 ≥ 7 互异环 v2 成员经 0x1C v2 报可达才写入，启动期为空、个别席长期缺）。它不是交接失败的原因，修复 §7 后其增速应随提示量下降；端点记录缺失本身是 0x1C v2 覆盖率问题，另案。

## 4. 根因（file:line）

| 层 | 位置 | 内容 |
|---|---|---|
| L4 直接根因 | `client-expert/src/beacon/handoff_outcome_submit.rs:77-88`, `:155-166`；`client-expert/src/beacon_handoff_outcome_report.rs:217-224`, `:237-246`（`OutcomeQueue::offer` / `mark_submitted`），模块文档 `handoff_outcome_submit.rs:12` "同一交接本地只成功提交一次" | 被收下 ≠ 已提交；一次性提交、无过期重提交 |
| L4 参数 | `client-expert/src/beacon_handoff_outcome_report.rs:28` → `mc-primitives/src/protocol.rs:114` | 交易 deadline 120 s，远短于链上窗 |
| L3 窗口 | `niumeta-core/crates/types/mc-beacon-types/src/handoff_outcome.rs:46`（`2 × DEFAULT_HANDOFF_WINDOW_TICKS` = 100 块） | 链上允许 600 s 内任意时刻提交 Success |
| L3 失败处置 | `niumeta-core/domains/governance/crates/mc-governance/src/beacon_handoff_outcome_committed.rs:1205-1232` | `height > window_end` ⇒ 删在途、桶间隔、新宿主失败 +1、旧宿主 ∉ E 且新 ∈ E 才改派 |
| L4 观测 | `client-expert/src/beacon/handoff_driver.rs:380-415`（`Ok(None) ⇒ Expired`）、`:322-352`（`stand_down_new_owner`） | 分类正确；按席各计一次 |
| L3 后果 | `mc-beacon/src/committed_bucket_admission.rs:57-117`（`ResumeOwner`）、`:139-146` | 旧宿主恢复 Live；新宿主停发 |
| 触发条件 | `client-expert/src/network/seat_tx_handoff.rs:1203-1211`（`AwaitingInclusion ⇒ success`）、`:853-885`（`sweep_awaiting`: 仅在 deadline 内等待）；BatchDAG 席位专属批入块活性（§2 第 4 段数据） | 入块概率 ~45–60%，随时间恶化 |

## 5. 问题 4：正确性 / 安全性，还是活性 / 指标

- **共识确定性与安全性：未受损。**〔核〕所有判定（在途、结果、窗末失败处置、改派）只读已提交状态，各席逐字节一致；窗末处置 "旧宿主 ∉ E ∧ 新宿主 ∈ E 才改派，否则留旧宿主" 不会产生双宿主或无主桶；块内 0xB7 规则无变化；未见 `InvalidProposal` / `StateRootMismatch` 增量（RESULT.md）。
- **信标宿主规范 D 步"确定性改派"：按设计工作，但被喂了错误事实。** 它把"新宿主已完成 FinalHandoff 并上线、只是 0xB7 没入块"的交接当作失败：桶回旧宿主（旧宿主恢复 Live）、新宿主失败计数 +1、桶 100 块禁再交接；三次即冷却 600 块。结果是宿主集合的实际负载长期偏离规划目标、桶持续被"规划—失败—回退"循环（~76/h），而且被惩罚的是无过错的新宿主。
- **数据层面（〔推〕，有界）：** 新宿主在 FinalHandoff 后到 stand_down 之间接受的桶写入（最长 ~8 min）不进入旧宿主 side_log，随 `ResumeOwner` 折叠丢失；信标桶为客户端周期重登的软状态，损失为"该窗口内新登记需等客户端重试"，无资金效应、不作罚没依据（例外 52 明示）。
- **活性 / 指标：** `committed_end{expired}` 增速 76/h、`stood_down` 797、`fence_reopened` 556、WrongEndpoint 提示 2 610 均为该循环的直接产物。

## 6. 复现测试建议

1. **单元（先红后绿，client-expert）**：桩 `RuntimeHandoffPorts` / 账本端口：① 事件入队并提交，收方回 `Queued`（ok=true）；② 推进本席已提交头时间 > deadline，`nonce_consumed=false`，已提交在途记录仍在、无结果记录；③ 断言提交器**再次**提交同一交接（新 nonce、新 deadline），直到 `height > start + 100` 或结果记录出现为止；现行代码在 ② 后不再提交 ⇒ 红。
2. **L3 纯函数测试**：§7 的重提交判定对 (在途存在, 结果不存在, head_ts > last_deadline, height ≤ start+window) 四元组逐项取反，均只在全真时返回 `Resubmit`。
3. **块内幂等性**：同一交接两份 Success（不同 nonce）顺序执行 ⇒ 第二份 `AlreadyRecorded`、零写；已有测试族 `beacon_handoff_outcome_committed_tests.rs` 可直接加用例。
4. **台架复现（v19）**：保持 roster 目标 7/19 与 BatchDAG 现状即可自然复现（57%）；若需定向注入：在收方 `submit_local` 后对该 tx_hash 作一次性丢弃（lab-only 故障注入开关，生产档拒启），观察修复前 Expired、修复后 Success。
5. **验收指标**：`committed_end{expired}` 去重后 ≈ `completed{timeout}`；`new_owner_stood_down{ended_without_success}` 增量 → 0；`submit_total{success}` 与 `committed_end{success}/2` 之差收敛到 0。

## 7. 修复设计（不降安全 / 不中心化 / 治本 / L3 持有逻辑）

**A. 治本——把"提交直到已提交为止"做成 L3 规则，L4 只做 IO。**
- 在 L3（建议 `mc-beacon` 或 `mc-beacon-types::handoff_outcome`，与 `prepare_outcome_report` 同族）新增纯函数 `outcome_resubmit_decision(committed_pending: Option<&BeaconPendingHandoffV1>, committed_outcome_exists: bool, head_ts_ms, last_tx_deadline_ms, next_height, start_height) -> {Done | Wait | Resubmit | Expired}`：
  - 已有结果记录 ⇒ `Done`；在途记录已不存在 ⇒ `Done`（窗末已处置或他方已提交）；
  - `next_height > start + BEACON_HANDOFF_OUTCOME_WINDOW_BLOCKS` ⇒ `Expired`（停止）；
  - `head_ts_ms ≤ last_tx_deadline_ms` ⇒ `Wait`；否则 ⇒ `Resubmit`（新 nonce、新 deadline、同一报告体 — 签名原像不含 nonce / deadline，无需重签）。
  - 全部输入只取本席已提交状态（在途 / 结果 / 块头时间），不读对端、不读墙钟作判定（墙钟只决定本机何时去读）。
- L4 `OutcomeQueue`：`mark_submitted` 改为记录 `(key, last_deadline)` 的"在途"态而非终态；每 tick 对在途条目调上述判定；`Done`/`Expired` 才移出。队列上限不变。
- 安全性：块内规则不变；重复落链由既有 `AlreadyRecorded` 去重为零写（先提交者胜），不新增验签、不新增免票形状、不改交易字节；不读任何本机配置或内存名册。重提交次数上界 = ⌈600 s / 120 s⌉ = 5 次 / 交接，零费 0xB7 的块内代价仍受例外 52 既有零费闸约束。
- 这同时修正了 0xAF / 0xB5 / 0x1D / 0x48 等"一次性自发提交"的同类弱点的**模式**（本文只改 0xB7；其余按各自 SSoT 另案登记）。

**B. 配套（可选，L3 规则不变）**：`observe_committed_end` 的指标按角色打标 `role=old|new`，使按席求和不再把一笔交接记两次；文档化 "committed_end_total 按参与席计数"。

**C. 不建议的方案**：① 延长交易 deadline（治标、违反 A2 复核 m7 的统一 L0 窗口口径，且加大收端边缘界）；② 放宽块内时效窗或允许窗后 Success（需新 ConsensusFeature、改块有效性，且窗后桶已被改派、Success 语义失真）；③ 由块末步"推定成功"（无 FinalHandoff 签名证据，违背例外 52）。

**D. 独立待办（另立 RCA）**：BatchDAG 席位专属批入块活性——脉冲 79% 过期、`seat_batches_outstanding` 持续增长、`reseal_stale_drop` 241k；与 roster 7/19 + 逐块 Pop/Push 下"封批席离开密封名册 ⇒ 批软拒 / 续证陈旧"机制相关〔推〕。A 方案可让 0xB7 在该问题修复前达到接近 100% 落链（5 次独立尝试），但不替代该修复。

## 8. 是否需要 ConsensusFeature

**不需要。** 方案 A 只改 L4 提交节奏与 L3 纯判定，不改块内规则、交易字节、已提交记录格式或激活计划；块内对重复提交的处置（`AlreadyRecorded` 零写）已存在。若将来选择改块内时效窗或失败处置语义，才需挂特性（不建议）。

## 9. 证据清单

- 日志副本：`rca-handoff/logs-pre-restart/客机{1..4}/{expert,guardian}-*.log`
- 直方图原始输出：`rca-handoff/evidence-extract.txt`
- 指标：`../samples/v18-t150/e-*.m`（per-seat）、趋势 t001/t030/t054/t080/t108/t130/t150
- 验收结论来源：`../accept-20261108T0537Z/RESULT.md` F-6-08 段
- 台架创世（只读）：`deploy/lab-5node/m2-turbulence/params/genesis/{beacon_handoff_outcome,beacon_host_planner_hysteresis,beacon_host_assignment_header_root,expert_beacon_endpoint_committed,main_track_activation_committed}.toml`（76 / 109 / 108 / 主轨 dev 0；110 于 1002）

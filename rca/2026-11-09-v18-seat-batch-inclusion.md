> 内部原始记录，台架 v18，2026-11-09。由 AI 模型（档位见正文）做只读分析，写于修复之前，所以文中的“未修复”“建议”反映的是当时的状态，后续结果见[故障档案](../INCIDENTS.zh-CN.md)。发布时只删去了内网地址、机器路径、主机编号和账号名，主机编号改为主机 A–D；另有少数尚未确认已修复的潜在问题段落已删去并注明。其余内容原样保留，包括当时的错误判断和更正。
> Internal original record, test bed v18, 2026-11-09. Read-only analysis by an AI model, written before the fix: "not fixed" and proposals reflect that moment. See the [incident archive](../INCIDENTS.md) for what happened next. Only internal addresses, paths, host numbers and account names were removed; a few passages on possible issues not yet confirmed fixed were removed and marked. Everything else is unchanged, including mistaken guesses and corrections.

# RCA · v18 台架席位专属批封出 147 580 / 入块 1 689：席位自发交易为何多数到不了块

- 日期：2026-11-08（UTC）；执行：T4 fable-high（只读；台架零写；本目录 `rca-seatbatch/` 为唯一写入点）
- 证据：`../samples/v18-t001..t150`（每席 `e-*.m`，全席求和 = 19 席）；`../rca-handoff/logs-pre-restart/客机{1..4}/`（重启演练前只读副本）；原始计数见本目录 `evidence-extract.txt`
- 台架二进制：`f706e3b67`（`../A-build-f706e3b67.log`）。**今日 02:30 / 03:46 已入仓的修复 `228cf7319` / `965c231ed`（legacy 留池 + T3 H-1）不在台架二进制内**；本文按台架二进制分析，并评估这两条修复覆盖了多少。
- 标记：〔测〕台架实测 /〔核〕代码核实（仓 HEAD `d728c6cfa`，所引行号已与 `f706e3b67` 核对相关函数存在）/〔推〕推断

## 0. 结论（先读）

1. **席位专属批 99% 不入块不是"没人引用"，而是 legacy 打包下叶在每个席位的 tick 池里只停留 ≤ 300 ms。**〔核〕〔测〕台架主轨关（`block_packing_plane.toml: main_track_activation_height = -1`），块体 = 提议者本席 tick 池；BatchDAG `peer_da` 开。每个席位把已出证的席位批 **promote** 进本池后，同一函数把叶再登记为**封批候选**（`core.rs:941 note_unsealed_wire`），而封批抽取 `drain_seal_candidates`（`mc-consensus/src/seal_inventory.rs:799`）**不查已封集合**、`mark_sealed` 迟于登记且不出队（`core.rs:1046`）⇒ 下一轮 300 ms 封批冲刷必把这片叶**再封成一个新席位批**，并经 `post_seal_commit_housekeeping`（`batch_dag.rs:1036`，非留池分支）**从本池抽干**。全席实测 `batch_dag_seal_txs` 214 558 ≈ `tick_tx_drained_on_seal` 214 450 ≈ `promote_txs` 212 139 + 交接入池 19 015 + 本地入池 10 821 − 封批剪枝 23 538（已消费 8 581 + 陈旧 14 957）= 218 418〔测〕——**每片被 promote 的叶都被再封并抽干，每笔自发交易平均被封 ≈ 7 次**（147 580 批 / ≈ 2 万笔互异交易；1.45 叶/批），`sealed ≫ distinct` 由此而来。
2. **因此一笔自发交易入块的充要条件退化为"某提议者恰在 promote 入池后、下一次封批冲刷前（≤ 300 ms，块距 ≈ 6 s）打包"，每块概率约 5%。**〔推〕脉冲块内回看窗 8 块 ⇒ 期望 ≈ 8 × 5% ≈ 30 %–40 %（扣除新鲜度边缘与窗内重试）；实测 **21 %**（3 341 / 15 918）。0xB7 截止 120 s ≈ 20 块 ⇒ ≈ 60 %；实测 **61 %**（187 / 305）。0x48 锚高窗更窄，实测 27 %。三种形状的入块率与"每块一次 300 ms 窗口"模型一致，而与出证、BatchAck、提议者选批、去重、账户序号都无关（§2 逐段否定）。
3. **已入仓修复 `228cf7319`（封批席把席位叶留本池）+ `965c231ed`（留池叶出证后才可打包）只修了链条的"原封批席"一半，但碰巧也覆盖了另一半的直接后果**：留池逻辑按"本席封出的席位批"生效，再封的叶同样留池、随本席批 `verified` 后可打包 ⇒ 上台架后入块率应大幅回升〔推〕。**但放大器原样保留**：每叶 ≈ 7 次重封、全网 2.67 M 份证书、`reseal` 续证 463 k 次 / 陈旧丢弃 242 k、收侧 B 类丢弃 `origin_not_in_roster` 331 733（≈ 18.4 k 批，封批席不在该拍密封名册——Rest 席或刚轮出的席也在重封）、`seat_leaf_stale` 68 474，以及**封批准入流控被虚高的在制库存（WIP = 本席未入块席位批 ≈ 5 153，恒等于保留窗 544 拍 × 9.4 批/拍）触发 288 028 次暂停**。这些在修复后会从"害处"变成"纯浪费 + 新的传播饥饿"（§5）。
4. **时间趋势：漏斗各级速率全程平稳（线性）**〔测〕：封批 9.37 批/块、入块 0.107 批/块、脉冲入块率按段 29 % → 20 % → 22 % → 20 %。0xB7 按段 56 % → 60 % → 49 %，轻微下滑；`rca-handoff` 看到的 61 % → 34 % 主要是 `committed_end` 计量窗口（过期在 100 块后才被观察、含本地超时）与一次性提交叠加的统计效应〔推〕。`seat_batches_outstanding` ≈ 5 k 不是增长而是**保留窗饱和**（`REPAIR_SERVICE_WINDOW_TICKS` 512 + 32）。
5. **安全性：无共识 / 块有效性影响**；全部在 L4 池 / 封批 / promote 本地机制。拜占庭封批席不能让他席饿死（§7）。
6. **修复不需要 ConsensusFeature**（§6）：改的是 L3 封批库存规则（抽取时按已封 / 已终局集合过滤；promote 入池的叶不是封批候选）、L3 封批前名册谓词（封批席须在该拍密封名册）与 L3 WIP 口径；块内规则、交易字节、已提交记录一字不动。

## 1. 台架事实（决定分析框架）

| 事实 | 值 | 依据 |
|---|---|---|
| 块体来源 | legacy：提议者本席 tick 池（主轨关） | 〔核〕`deploy/lab-5node/m2-turbulence/params/genesis/block_packing_plane.toml:11 main_track_activation_height = -1`；`client-expert/src/block_packing_boot.rs:259 main_track_at_or_abstain`；promote 回灌分支只在 `Some(false)` 执行（`core.rs:830-850`），`batch_dag_promote_txs` 212 139 > 0 证实〔测〕 |
| BatchDAG / 席位专属批 | 开（`peer_da=1`），`pack_path{gamma}=1` | 〔测〕`start-all.log`、`l2_expert_pack_path` |
| Working 名册 | 目标 7 / 19 席；`u4_roster_committed_working_members` 每席读 7 | 〔测〕 |
| 证书门限 | 5（`batch_cert_effective_thr` 每席 5） | 〔测〕 |
| 块距 | 15 746 块 / ≈ 26 h ⇒ ≈ 5.96 s | 〔测〕t001 16:35Z → t150 18:37Z 次日 |
| 封批冲刷 / promote 节奏 | 同一 300 ms 定时器：先 `flush_batch_dag_seal`（≤ 4 轮）再 `promote_certified_batches_to_tick_txs`（经 actor 异步） | 〔核〕`phase08_serve.rs:216-238`、`:320` |
| 自发交易截止 | 120 s（`OFFCHAIN_SELF_TX_DEADLINE_WINDOW_MS`，`mc-primitives/src/protocol.rs:114`）；脉冲回看窗 `TURBULENCE_COMMITTED_REF_LAG_BLOCKS` = 8（`mc-primitives/src/consensus.rs:73`） | 〔核〕 |
| 封批保留窗 | `K_RET` 32 + `REPAIR_SERVICE_WINDOW_TICKS` 512（带 `applied_floor` 的三处常驻 prune） | 〔核〕`mc-consensus/src/batch_store/hot_view.rs:384-420` |
| 全席已应用头 | 19 席 `finalize_apply_seat_lag_blocks` = 0 | 〔测〕（排除"落后席按旧头判新鲜度"） |

## 2. 漏斗分段量化（t150 全席求和；每段附"是否瓶颈"）

```
自发交易生成/路由 ───► 交接(位 20) ───► 入封批席池 ───► 封席位批 ───► BatchAck/证书 ───► Packable/promote 入各席池 ───► 提议者打包 ───► 入块 ───► 执行
   27 291 路由决策        26 659 发送      19 015 入队        147 580 批        2.67 M 证书            212 139 叶入池             (≤300 ms 可见窗)   1 689 批     ← 块内零拒
   (handoff 16 470        (含再交接 9.6k)  (+已知重复 7 473   214 406 叶        p50 0.4–0.5 s           每叶 ≈ 7 个池             214 450 叶被抽干    3 341 脉冲
    / local 10 821)                        拒绝)             ≈ 7× 放大         (门限 5/7)                                       (再封)              187 0xB7
```

| 段 | 量 | 结论 |
|---|---|---|
| ① 生成 → 交接 | `seat_tx_handoff_sent` 26 659（脉冲 25 072）；收方 `queued` 19 015；拒绝几乎全是 `already_known` 7 473（再交接重复）；`receiver_not_working` 58、`budget_exceeded` 15、`origin_not_seat` 676（全为 0x5F，非席位起源）；再交接 `rehandoff{accepted}` 9 588、`local` 2 032 | **不丢**。HRW 目标偶有非 Working（58 次），再交接兜住〔测〕 |
| ② 入池 → 封批 | 封批剪枝 `seat_seal_prune{consumed}` 8 581、`{stale}` 14 957；`seal_drop_no_admit` 24 910 与 `seal_drop_admit_expired` 23 537 属守卫者批路径，与席位批无关 | 席位叶几乎全部被封；**但封的是重复副本**（§3.1） |
| ③ 封批 → 证书 | `ring07_batch_cert_total` 2 672 003（每席 ≈ 140 k ≈ 其 sealed 数）；`seal_to_cert` p50 0.39–0.52 s、p99 0.6–28.8 s；`batch_ack_sign_skip_not_in_roster` 0.94 M / `batch_ack_recv` 2.76 M = 34 %（12/19 为 Rest，正常）；`batch_roster_lookup_miss` 全 0 | **证书不是瓶颈**：几乎每个席位批都成证 |
| ③′ 收侧块外复核（B / U 类） | `ingress_dropped{tx_batch_broadcast}`：`origin_not_in_roster` 331 733（≈ 18.4 k 批 ≈ 12.5 %）、`seat_leaf_stale` 68 474（≈ 3.8 k 批）、`stale_included` 22 439、`tick_out_of_range` 12 681、`budget_deferred` 17；无 A 类 | 放大器（§3.3），不是主因：被丢的批本身就是重复副本 |
| ④ 证书 → Packable → promote | `ring06_blocked_by_cap` 2 628 597（全部 `PackableOrigin`：每起源 Packable 上限 `max(8, n/4)`，`ring06_gate.rs:402`）；`gate_cert_reject` 647 180；`admit_expired` 103 701；`reseal_attempted` 463 096 / `resealed_ok` 220 897 / `reseal_inflight_stale_drop` 242 138（≈ 席位批 `reseal_stale_drop` 241 111）/ `reseal_solicit_nack` 331 213；`promote_batches` 183 777、`promote_txs` 212 139 | promote **在发生**：每叶被 promote 进 ≈ 7 个池（≈ Working 规模）。帽阻塞 / 续证陈旧是重复副本堆积的**后果**（§3.2） |
| ⑤ 提议者打包 | `batch_dag_tick_tx_drained_on_seal` 214 450 ≈ `seal_txs` 214 558：**每片入池叶都在下一次封批冲刷时被抽出本池**；`pack_deadline_expired` 17 053（打包时见到的已过期自发交易 ≈ 过期总数 13 k+）；`pack_skip_no_wire` 88 068；`ring07_select_calls_total` = 0（legacy 不走 refs-first 选批，`select_certified_batches` 从未被调用） | **瓶颈在此**：叶在提议者池中的可见窗 ≤ 300 ms（§3.1） |
| ⑥ 入块 | `seat_batch_fate{included}` 1 689（0.107 批/块，1.1 %）；`pruned_unreferenced` 140 738；`admitted_but_dropped{pruned_unreferenced,stage=cert_expired}` 1 148 447 叶（全席求和；"cert_expired" 在 prune 时只表示"出证但从未被引用"，`hot_view.rs:333-345`） | 与 ⑤ 一致 |
| ⑦ 执行 | 块内 0xB7 仅 19 笔 `AlreadyRecorded`（`rca-handoff`）；无其它拒因 | **不丢** |

## 3. 根因（file:line，按台架二进制 `f706e3b67` 核对函数存在）

### 3.1 主因 RC-1：promote 入池的叶被当作封批候选 → 再封 → 抽干本池

| 环节 | 位置 | 内容 |
|---|---|---|
| promote 入池并登记封批候选 | `client-expert/src/adapters/runtime_adapter/adapter/core.rs:901-955`（`apply_certified_batch_bodies` 回调内 `:941 note_unsealed_wire(key, wire)`） | 对端已出证批的每片叶入本池同时进入未封队列 |
| 已封标记迟到且不出队 | `core.rs:1046 mark_sealed(&newly_sealed)`（整轮 promote 结束后）；`mc-consensus/src/seal_inventory.rs:659 mark_sealed_hashes` 只写 `sealed` 集合 | 登记在前、标记在后；标记不移除已入队条目 |
| 抽取不查已封 / 已终局集合 | `mc-consensus/src/seal_inventory.rs:799-814 drain_seal_candidates`（`pop_front` 直出）；`note_seal_candidate` 的 `sealed` / `finalized` 检查只在**入队时**（`:742-756`） | 下一轮 300 ms 冲刷必取到该叶 |
| 封批侧过滤只看叶认证，不看"已在他席批里" | `client-expert/src/adapters/runtime_adapter/batch_dag.rs:184 retain_packable_seal_candidates`；`:782 prepare_seat_only_seal_batch` → L3 `seat_leaf_prune_verdict`（`mc-consensus/src/seat_leaf.rs:289`：读失败 / 已消费 / 陈旧 / 非成员 / **本席**近期已封）；`seat_kind_sealed_recently` 的 `SEALED_KINDS` 是**本席进程级**（`seat_leaf.rs:352`） | 他席封过的叶在本席看来是"新实例" ⇒ 再封成新批 |
| 抽干本池 | `batch_dag.rs:1036-1066 post_seal_commit_housekeeping`：非留池分支 `tick_transactions.remove_hashes(newly)`（台架二进制无留池分支，`seat_seal_retains_in_tick_pool` 不存在于 `f706e3b67`） | legacy 块体只取本池 ⇒ 叶从打包源消失 |
| 封批冲刷节奏 | `client-expert/src/bootstrap/run/phase08_serve.rs:216-238`（300 ms 定时器 2b 封批 → 2c promote） | 入池后至多 300 ms 被抽走 |

〔测〕守恒：`seal_txs` 214 558 ≈ `promote_txs` 212 139 + 交接入队 19 015 + 本地路由 10 821 − 剪枝 23 538 = 218 418（偏差 1.8 %，为样本边界与 `requeue` 噢噪）。`sealed_note_noop_total`（入队时命中已封）仅 2 008 ⇒ 几乎没有一次登记被已封集合拦住，印证"登记先于标记"。

〔推〕入块概率模型：提议者 P 在拍起点打包；P 的池里只在 promote 入池 → 下一次冲刷之间（≤ 300 ms / 5.96 s ≈ 5 %）含该叶，另加"封批准入暂停期间叶留池"（§3.4）与"刚交接到 P 自己且尚未冲刷"两条偶然路径。脉冲须在 `as_of + 8` 块内入块（`seat_leaf.rs:134-139` 收侧同窗），期望 ≈ 20 %–35 %，实测 21 %；0xB7 窗 ≈ 20 块，期望 ≈ 60 %，实测 61 %。

### 3.1′ 同链条的另一半（已由 `228cf7319` / `965c231ed` 修复，台架二进制未含）

〔核〕原封批席封后抽干本池，且 promote 对本席已封叶 `is_sealed(&key) ⇒ continue`（`promote_batch_apply.rs:108`）不再回灌 ⇒ 原封批席永远打不进自己封的叶（`228cf7319` 提交说明）。两条修复把"本席封出的席位批"的叶留池、随本席批库 `verified` 后可打包。**它们同样作用于 3.1 的再封批**（再封也是"本席封出的席位批"），所以修复后再封的叶会留在池中并很快可打包 ⇒ 入块率应显著回升〔推〕。但 3.1 的放大器不变（下文 3.2–3.4），且留池后每席池里会同时存在同一叶的"本席再封副本"与来自他席批的体，重复由账户序号消费去重（`228cf7319` 说明）——这把去重压力从封批侧移到块内 / 打包侧（`pack_nonce_replay_filtered` 已 39 476）。

### 3.2 放大器 RC-2：封批席不在该拍密封名册也照封；收侧 B 类丢弃 12.5 %

〔核〕`prepare_seat_only_seal_batch`（`batch_dag.rs:782`）与 `flush_batch_dag_seal`（`phase08_serve.rs:484`）均无"本席 ∈ 该拍密封名册"前置；收侧 `resolve_origin_key`（`mc-consensus/src/admit_evidence.rs:319-336`）命中名册但 `origin ∉ seats ⇒ NotInRoster ⇒ B 类丢`（`:489`），先于 BLS。密封名册按拍由各席在自己拍边界用**当前** `voting_working_set` 密封，未来拍为投机、不同席可得不同名册（`mc-consensus/src/service/gates.rs:1725-1770` 文档自述）。每拍 Pop 1 / Push 1 使 7 席名册每块变动。
〔测〕`origin_not_in_roster` 331 733 ⇒ ≈ 18.4 k 批被全部 18 个收方丢弃（12.5 %）；`seat_leaf_stale` 68 474 ⇒ ≈ 3.8 k 批（收方头领先封批席 ≥ 4 块时判陈旧，`SEAT_LEAF_STALE_SLACK_BLOCKS` 2 + 剪枝余量 2）。这些批正是 3.1 再封的副本：Rest 席也在 promote → 再封，其批全网必丢。

### 3.3 放大器 RC-3：每起源 Packable 上限与续证绞杀

〔核〕`ring06_gate.rs:402 origin_packable_n_cap = max(8, n/4)`；帽阻塞的批挂 `AwaitGateTx(blocked_by_cap)` 等释放（`:609-640`），admit 窗 `ADMIT_TO_SEAL_MAX_TICKS` 32 拍过期即驱逐（`admit_expired` 103 701）。〔测〕`blocked_by_cap` 2.63 M 全为 `PackableOrigin`；每席 Packable 常驻 ≤ 8。因 3.1 每个 Working 席每拍封 ≈ 1.3 批重复副本且永不入块，8 个槽长期被"已出证、永不被引用"的批占满，新批排队到 admit 过期；续证（`reseal`）对席位批 242 k 次陈旧丢弃、331 k 次 NACK。**这是 3.1 的后果而非原因**（即使帽放宽，legacy 下叶仍只有 300 ms 可见窗）。

### 3.4 放大器 RC-4：封批准入流控按虚高 WIP 暂停

〔核〕`mc-consensus/src/seal_inventory.rs:591-618 seal_admission_paused`：`WIP（本席已封未入块批）> k × refs_cap ⇒ 暂停抽取`；WIP 来自 `seat_batches_outstanding` 同一集合（t150 每席 `seal_admission_wip_batches` ≡ `seat_batches_outstanding`），而该集合按保留窗 544 拍（`hot_view.rs:384-420`）才剪除。〔测〕17 个封批席全部触发，累计 288 028 次（t001 为 0，t010 起恒定增速 ≈ 1.7 k / 样本）。在台架二进制下暂停**反而**让叶留在池里可被打包（是 21 % 的来源之一〔推〕）；修复留池后它变成纯饥饿：被暂停的 Working 席池里的叶只有该席自己出块才能入块，他席永远拿不到。

### 3.5 旁证与排除

- 排除"去重 / 账户序号冲突"：块内 0xB7 仅 19 笔 `AlreadyRecorded`；`pack_local_origin_nonce_loss` 席位形状仅 128（0xF3 95、0x10 31、0x5F 2）。**但发现另一个问题**（另案）：Zone **0x35 `ORACLE_REQUEST`** 本席自发交易在打包侧按 `nonce_replay/loss` 被剔除 **19 385** 笔（expert-0 日志 1 342 行 `本席自发交易在打包侧按 nonce_replay/loss 被剔除（同 nonce 已被另一笔消费）`，`k1a_pack.rs:1951`）——预言机请求与席位自发交易共用同一起源的账户序号空间且相互踩号〔测〕，与本案无因果，但说明 Expert 自发交易的序号分配器有并发缺口。
- 排除"提议者选批饥饿"：legacy 下 `select_certified_batches` 从未被调用（`ring07_select_calls_total` = 0），不存在守卫者批压过席位批的选序问题；台架也几乎无守卫者批。
- 排除"BatchAck 法定人数不足"：每席证书数 ≈ 其 sealed 数。
- 排除"落后席按旧头判新鲜度"：19 席 lag = 0。
- 排除"outstanding 增长"：恒 ≈ 5.1 k = 544 拍 × 9.4 批/拍，是保留窗容量，不是积压增长。

## 4. 时间趋势解释

〔测〕累计序列（见 `evidence-extract.txt`）全程线性：sealed 9.37/块、included 0.107/块、promote ≈ seal ≈ drained。脉冲按段入块率 t001–t010 29 %、t010–t050 20 %、t050–t100 22 %、t100–t150 20 %；0xB7 按段 56 % / 60 % / 49 %。
〔推〕解释：(a) 机制是确定性的（300 ms 窗 / 6 s 块），与负载无关，故速率不随时间变；(b) 启动初期（t001–t010）封批准入暂停尚未触发、重封副本尚少，脉冲略好（29 %）；(c) `rca-handoff` 的 61 % → 34 % 是 `committed_end` 口径：Expired 在交接开始 100 块后才被观察且每笔计两席，晚段窗口内 Success 已计入而对应 Expired 尚未到窗末，叠加 0xB7 一次性提交，使按段比值被低估；按 `self_tx_fate{0xb7}` 直接计数只有轻微下滑（56 % → 49 %），与"交接频率随桶规划循环上升、同窗内 0xB7 更多"相符。

## 5. 对已入仓修复（`228cf7319` / `965c231ed`）的覆盖评估

| 现象 | 修复后预期 | 依据 |
|---|---|---|
| 席位叶入块率 | **显著回升**：原封批席与每个再封席的池都保留叶，`verified` 后可打包；提议者每 ≈ 7 块轮到一次，脉冲 8 块窗内约 1 次机会，0xB7 约 3 次 | 〔推〕留池逻辑作用于全部本席封出的席位批 |
| 每叶 ≈ 7 次重封、2.67 M 证书、463 k 续证 | **不变** | 3.1 的登记 / 抽取缺陷未改 |
| `origin_not_in_roster` 331 k | **不变**（Rest 席仍再封） | 3.2 未改 |
| 封批准入暂停 288 k | **恶化为饥饿**：暂停期间 Working 席的新自发叶不封 ⇒ 他席池里没有 ⇒ 只能等本席出块 | 3.4 |
| 池内重复副本 | 新增：同一叶的"本席再封副本"与他席批体并存，靠账户序号消费与 `pack_nonce_replay` 去重 | `228cf7319` 自述 |

## 6. 修复设计（不降安全 / 不中心化 / 治本 / L3 持有逻辑）

**F1（治本，L3 `mc-consensus::seal_inventory`）：经已出证批到达本席的叶不是封批候选。**
- 新增 L3 入口 `note_promoted_leaf(hash)`（或等价）：只写 `sealed` 集合、不入队；promote 回调（`core.rs:941`）改调它，删除 `note_unsealed_wire`。
- `drain_seal_candidates` 在出队时再按 `sealed ∪ finalized` 过滤（防任何"登记先于标记"的竞态），被过滤条目计数 `seal_drain_already_sealed_total`。
- 同时把 `requeue_unsealed` / `try_requeue_origin_batch` 的回灌限定为**本席为该批起源**（后者已如此）。
- 效果：席位批数回到 ≈ 互异交易数（≈ 1.3 批/块），证书 / 续证 / 帽阻塞 / WIP 同比例回落；legacy 与主轨两种打包路径下语义一致（主轨下 promote 本不回灌，F1 等价无变化）。
- 安全：只减少本席自己发出的重复批；叶的传播仍靠原封批席的批 + 证书 + promote；块内规则不变。

**F2（L3 谓词 + L4 接线）：封席位批前判"本席 ∈ 该拍密封名册"。**
- 复用收侧同一 L3 查找（`resolve_origin_key` 的名册分支 / `lookup_batch_roster(gen, tick)`，由已提交 Working 集派生）作为封批前置：不在册 ⇒ 本轮不封、叶留队（主轨）或留池（legacy）；并按 `seat_tx_handoff_route` 既有规则交接给 Working 席（口径同 CLAUDE.md 例外 18 括注 (a)）。
- 效果：`origin_not_in_roster` → ≈ 0；Rest 席不再产生必被丢弃的批。
- 安全：判定只读本席密封名册（来源已提交 Working 集），与收侧同源；不新增信任。

**F3（L3 `seal_inventory`）：封批准入 WIP 只计"仍可能被引用"的批。**
- WIP 分子排除 `cert_within_default_ttl == false` 或叶全部已过 `deadline` 的批，或对席位专属批单独计数 / 不计入（零费、≤ 32 叶、不占守卫者批容量）；保留窗 544 拍只服务补体，不应作为流控分子。
- 效果：F1 落地后 WIP 自然 ≈ 1.3 × 窗内批数，再加本条防止流控把新自发叶卡在池里。

**F4（保留）：`228cf7319` / `965c231ed` 留池 + 出证后可打包。** F1 落地后验收指标应为 `batch_dag_seat_leaf_retained_legacy_total ≈ 交接入队 + 本地路由`（而非 ≈ `promote_txs`）。

**F5（另案登记）：** Expert 自发交易账户序号分配器对 Zone 0x35 预言机请求的并发踩号（19 385 笔 loss），以及每起源 Packable 上限 8 在席位批场景的合理性（F1 后可能已足够）。

**不建议**：放宽脉冲块内回看窗或 120 s 截止（治标，且改块内规则需挂特性）；让 Rest 席也打包 / 广播本池（违反 legacy 块体口径）；按墙钟在 drain 前 sleep 等 promote 结束（竞态式修法）。

## 7. 是否需要 ConsensusFeature

**不需要。** F1–F4 全部是 L4 本地池 / 封批 / promote 行为与 L3 纯判定，块内规则、交易字节、已提交记录、密封名册派生、票据闸均不变；块有效性与各席判定一致性不受影响。只有改脉冲回看窗 / 自发交易截止才会触及块内规则（不建议）。

## 8. 安全相关备注

- **共识确定性**：本案全部环节在块外（池、封批、BatchAck、promote），`consensus_abstain{stale_view}` 仅 42，无 `InvalidProposal` / 状态根分歧；块内 0xB7 判定只读已提交记录（`rca-handoff` §5）。
- **拜占庭封批席能否饿死他席？** 不能：席位交接目标由 HRW 按已提交 Working 名册选取，发送方在目标离席 / 超时后再交接（9.6 k 次），拜占庭席最多拖延一个交接窗；每起源封批配额（4 批 / 拍、32 叶、128 KiB）与 Packable 每起源上限按起源隔离；收侧对不在册起源的批先于 BLS 丢弃（B 类、不罚分、不缓存），伪造 / 滥发成本在收方极低。3.1 的再封放大是**诚实节点**行为导致的自我放大，不是攻击面；F2 不会给任何席位新的"拒收他席"能力（只约束本席是否封）。
- **F1 的失败方向**：若 `sealed` 集合误标（例如 `SEALED_FIFO_CAP` 逐出后再入），最坏是本席多封一个重复批（回到现状），不会丢叶；叶本体仍在池中由 F4 留池规则管理。
- **F2 的失败方向**：名册读不到（`RosterMiss`）⇒ 本轮不封、留队重试，fail-closed，与收侧一致。
- 残余风险（与本案无关，顺带记录）：预言机请求与席位自发交易共用序号空间的踩号会让 0x35 请求无回执丢失（19 385 笔），属活性问题。

## 9. 复现测试建议

1. **L3 单元（`seal_inventory`，先红后绿）**：`note_seal_candidate(h)` → `mark_sealed_hashes([h])` → `drain_seal_candidates(16)` 断言不含 `h`（现返回 `h` ⇒ 红）。
2. **L4 单元（promote）**：桩批库给一个已出证对端批；运行 `promote_certified_batches_to_tick_txs_limited`；断言 `unsealed_queue_len() == 0 ∧ is_sealed(h) ∧ pool.contains(h)`；再调用 `flush_batch_dag_seal` 断言不产生含 `h` 的席位批、`h` 仍在池（现：被再封并抽干 ⇒ 红）。
3. **两席模拟（legacy 主轨关）**：席 A 封叶 T；席 B 收到 A 的批与证书、promote；推进 ≥ 2 轮 300 ms 冲刷；断言 B 池含 T 且 B 出块能打包 T；统计 `seal_txs` 恒等于互异叶数。
4. **F2 单元**：封批席 ∉ `lookup_batch_roster(gen, tick)` ⇒ `prepare_seat_only_seal_batch` 返回 `None`，叶回队；收侧 `origin_not_in_roster` 在模拟中为 0。
5. **台架验收（v19）**：`batch_dag_seal_txs ≈ seat_tx_handoff_queued + seat_tx_route{local}`；`ingress_dropped{origin_not_in_roster}` ≈ 0；`self_tx_fate{pulse,included}` ≥ 90 %、`{0xb7,included}` ≥ 95 %；`seat_batch_fate` sealed / included → ≈ 1；`seal_admission_pause_total` 增速 → 0；`ring07_batch_cert_total` 增速 ≈ 封批数 × 1。

## 10. 证据清单

- 指标：`../samples/v18-t{001,010,…,150}/e-*.m`；聚合与时间序列见本目录 `evidence-extract.txt`
- 日志：`../rca-handoff/logs-pre-restart/客机1/expert-0.log`（`[DIAG] self-ack skip` 151 行；`nonce_replay/loss` 1 342 行；`Ring-04 D10: sealed FIFO included ≠ pending block_txs` 500 行）
- 台架配置：`deploy/lab-5node/m2-turbulence/params/genesis/block_packing_plane.toml`、`../start-all.log`
- 代码（HEAD `d728c6cfa`）：`client-expert/src/adapters/runtime_adapter/adapter/core.rs:830-1050`、`client-expert/src/adapters/runtime_adapter/batch_dag.rs:782-860,1036-1066`、`client-expert/src/bootstrap/run/phase08_serve.rs:216-238,484-620`、`mc-consensus/src/seal_inventory.rs:591-618,659-690,742-814`、`mc-consensus/src/seat_leaf.rs:120-150,289-320,352-380`、`mc-consensus/src/admit_evidence.rs:305-336,470-560`、`mc-consensus/src/service/gates.rs:1725-1770`、`mc-consensus/src/batch_store/hot_view.rs:333-345,384-420`、`mc-consensus/src/ring06_gate.rs:390-420,600-640`、`client-expert/src/adapters/runtime_adapter/adapter/k1a_pack.rs:780-870,1934-1960`
- 相关已入仓修复：`228cf7319`、`965c231ed`（2026-11-08，台架二进制 `f706e3b67` 未含）

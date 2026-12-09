> 内部原始记录，台架 v33，2026-12-06。由 AI 模型（档位见正文）做只读分析，写于修复之前，所以文中的“未修复”“建议”反映的是当时的状态，后续结果见[故障档案](../INCIDENTS.zh-CN.md)。发布时只删去了内网地址、机器路径、主机编号和账号名，主机编号改为主机 A–D；另有少数尚未确认已修复的潜在问题段落已删去并注明。其余内容原样保留，包括当时的错误判断和更正。
> Internal original record, test bed v33, 2026-12-06. Read-only analysis by an AI model, written before the fix: "not fixed" and proposals reflect that moment. See the [incident archive](../INCIDENTS.md) for what happened next. Only internal addresses, paths, host numbers and account names were removed; a few passages on possible issues not yet confirmed fixed were removed and marked. Everything else is unchanged, including mistaken guesses and corrections.

# v33 浸泡：F18b（V31-24c `over_bound == 0`）在 V154 之后仍反复告警 —— 根因分析（V281 V33-F18B-RCA）

- 日期：2026-12-06（UTC）；档位 T4（Fable 5.2 / high）；**只读**：未改仓库主检出、未提交、未重启 / 停止 / 改动台架进程与文件、未用 sudo、未读取任何秘密、未跑 ZK 证明。
- 台架构建：`7ccfc49f93`（`v33/BUILD_COMMIT` = main `71ff326033` + 床补丁）；热视图三文件（`hot_view_readiness.rs` / `service/hot_view_plane.rs` / `batch_store/cert.rs`）与当前 main 无差异。
- 证据：`v33/` 证据树（`ALERTS.txt`、`samples/v33-post2|post4`）+ 本次两轮只读高频采样（19 席 `/metrics`，2.3 s 一轮，13:53:46–14:13Z 与 14:15:50–14:25:50Z）+ 4 台来宾专家日志只读摘取。原始数据与脚本：`〈源机器数据盘〉/`（`hf1.jsonl` / `hf2.jsonl` / `an*.py` / `repro-test-red.log`）。
- 复现测试（未提交）：工作树 `〈源机器数据盘〉/niumeta-wt-f18b-rca`（由 main 分离检出）`mc-consensus/src/service/hot_view_plane_tests.rs` 末尾两例；补丁副本 `〈源机器数据盘〉/niumeta-f18b-v33-rca-repro.patch`。
- **结论可信度分两级，正文逐条标注**：〔已证〕= 代码 + 复现测试 + 台架数据三者一致；〔未定〕= 台架结构已证、具体失败判定项尚未定位（现有指标把所有证校验失败并成一个计数、无日志）。

---

## 0. 根因报告（§4.1 模板）

```
【现象】v33 自 05:16Z（特性 165 于 h=1722 激活后第一个窗）起 F18b 告警 50 行（36 次 HALT / RE-ALERT），失败原因恒为
        bootstrap_total{over_bound} 窗口增量 > 0；13:52:57Z 全网累计 over_bound 224（cold 6 / rewarm 56 / relapse 162），
        同期 fills_rejected_cert_invalid 累计 44 623、fills_skipped_roster_miss 0、形状类拒收 0。链健康（19/19、24/24）。
【根因】两种形态，同一个出口：观察者拉到的填充在 BatchStore::verify_cert_meta_only（batch_store/cert.rs:261）被拒
        ⇒ 该批永远收不下 ⇒ V154 滞后一拍谓词按设计从第 2 拍起判 Missing，直到该批不再被新鲜摘要列出。
        B 形态〔已证〕席内多拍全拒：cert.rs:270–273 用批库本地拍 observed_tip_tick 做“封批拍 ≤ tip + LEAD(4)”闸，
          而该拍只在 ack 路径推进（service/batch_plane.rs:1502 / 1709 / 2692 / 3438）。热视图平面（hot_view_tick /
          ingest_hot_view_fills）从不推进它。休息席离开工作集后 ack 路径静默 > 4 拍 ⇒ 所有新封的证被判
          CertSealedAheadOfTip（并入 cert_invalid 计数）⇒ 整席连续 Missing，直到某条 ack 碰巧到达。
        A 形态〔结构已证、失败判定项未定〕全网风暴：某一工作席 S 在其整个在任期内，签名摘要里列着一个批 X，
          全体观察者每拍向 S 拉 X、S 给出的填充每拍被全体拒收（每席每拍 cert_invalid +1），S 出工作集才结束。
【证伪】不是 V154 没进二进制（by_entry / young_gaps 量表在跑，速率由 v32 约 27 / 100 块降到 4.3 / 100 块）；不是采样—推送
        竞态残留（风暴拍 young_gaps≈0、缺口恒为同 1 个批、持续 10 拍）；不是丢帧 / 不服务（S 在风暴中服务拉取 106 帧，
        他席 ≤ 32）；不是名册缺失（roster_miss 恒 0）；不是界值过紧或监视口径伪影（见 §5）；与早块 / 晚块相位无关（§3.5）。
【复现】rca_f18b_v33_observer_fill_ingest_must_not_depend_on_ack_plane_tip、
        rca_f18b_v33_pure_observer_stays_ready_without_ack_traffic（hot_view_plane_tests.rs；main 上红：逐拍
        MRRRRRMMMMMMMRRR、cert_invalid 13、relapse 超界 1；按 §6 包 A 改法探针后 hot_view 46 例全绿，探针已还原）。
【修复方向】① 包 A（推荐，立即可派）：观察者证校验显式传本席墙钟拍 ctx.tip_tick，不再读 ack 路径驱动的 observed_tip_tick；
          同包补“按拒因分列 + 限频一行日志 + 连段被进工作集截断计数”。治本、不降安全（见 §6）。
        ② 包 B：凭包 A 的拒因分列在下一床定位 A 形态的失败判定项后再定修法（候选见 §3.4）；不预先放宽谓词。
        ③ 包 C（T3 设计）：observed_tip_tick 改为随批面上下文发布单点推进、删四处顺带调用（同类位置全收口）。
【影响面】同类：cert.rs:149–153 / 327–331（工作席收证同一闸，刚换入席首条 ack 之前收到的证会被拒）、ack.rs:127 / 216、
        meta_pending.rs、ring06.rs:238、cert.rs:1070–1271（均以 observed_tip_tick 为 now，休息期间冻结）。
        不涉状态根 / 线格式 / 创世 / 已提交字节；不需共识特性；多版本并存无碍。
【验收标准】两例复现测试绿；下一床 fill_rejected{why="sealed_ahead_of_tip"} 全程 0；V31-24c over_bound == 0 各进入方式
        口径不变（A 形态未治前仍可能红，届时拒因分列直接给出判定项）。
```

---

## 1. 问题 1：V154 在不在 v33 二进制里、有没有接线

〔已证〕在，且生效。
- `git merge-base --is-ancestor 53868f4b0b 7ccfc49f93` 与 `d1bce2c280` 均为真；`〈构建树 v33-src〉` 工作树干净（仅镜像步骤改写的 provenance 文件）。
- 运行中的席位导出 V154 才有的量：`l2_expert_hot_view_bootstrap_by_entry_total{entry,outcome}`、`hot_view_observer{stat="young_gaps"|"fills_skipped_roster_miss"|"bootstrap_*"}`（19 席全有）。来宾日志启动行的度量前缀 `125c6d3624eb3a0b…` = `V33-BUILD.txt` 的 expert-node sha256。
- 效果：全网 `missing` 采样 4 450 / 就绪 127 549（3.4%；v32 竞态相位席 19–38%）；over_bound 224 / 5 168 块 = 4.3 / 100 块（v32 约 27）；`rewarm` 3 330 段里超界 56（1.7%）。V154 治掉的是“在途”，剩下的是“收不下”。

## 2. 问题 2：热视图、就绪连段、界值、三种进入方式；哪条路径在 rewarm / relapse 上产出 over_bound

- **热视图**（特性 165）：非工作席（观察者）持有的“工作集当前存活已证批”的元数据 + 可用性证。工作席每拍签名推存活批摘要（`hot_view_plane.rs` `hot_view_tick` 工作席分支）；观察者按摘要拉缺口、收填充、与工作席同法验证后入观察者存储。
- **就绪**：`hot_view_ready_lagged`（`hot_view_readiness.rs:497–544`）——`W(tip)` 内 ≥ need（n=7 ⇒ 3）份新鲜摘要，且并集里“上一次温采样已列出、本次仍没收下”的批数为 0。只进本席脉冲自门第 6 项。
- **连段与界**：`hot_view_note_sample`（`hot_view_plane.rs:388–418`）每次非工作席采样未就绪 `unready_streak += 1`；回到就绪时 `ticks = streak + 1`，`> HOT_VIEW_BOOTSTRAP_BOUND_TICKS(4)` 记 `over_bound`。进入方式取连段首拍的上一次采样：无 / 未就绪 ⇒ `cold`；在工作集 ⇒ `rewarm`；已就绪 ⇒ `relapse`。
- **产出 over_bound 的路径**：`ingest_hot_view_fills`（`hot_view_plane.rs:527–571`）第 549–551 行 `verify_cert_meta_only(..).is_err()` ⇒ `note_fill_rejected(FillShape::Ok)` ⇒ 不入库。被拒的批仍在新鲜摘要并集里 ⇒ 下一拍进入 `L_{k−1}` ⇒ `Missing`，每拍重拉、每拍再拒。`relapse` = 已就绪席遇上；`rewarm` = 刚离开工作集的席在重新预热途中遇上（首个温采样本就严格判，此后一直清不掉）。
- **V154 为什么不覆盖**：V154 的规则就是“只容忍在途、不容忍丢失”，第 2 拍起仍缺即计。被本席拒收的批对谓词而言正是“丢失”。V154 没错；错在填充**不该被拒**（B），以及一个单席才列出、谁也验不过的批能挡住全体观察者（A）。
- **测试为什么没抓到**：`BootSim::begin_tick`（`hot_view_plane_tests.rs:651`）每拍手动 `observe_tip_tick`，填充经 `insert_verified` 直接入库（约 698 行，注释“此处只测调度”），真实入口 `ingest_hot_view_fills` 只有单拍专测。

## 3. 问题 3：根因与证据

### 3.1 全量画像（13:52:57Z 快照，19 席求和）

| 量 | 值 |
|---|---|
| 就绪 / missing / too_few 采样 | 127 549 / 4 450 / 2 461 |
| over_bound：cold / rewarm / relapse | 6 / 56 / 162 |
| within_bound：rewarm / relapse | 3 274 / 217（relapse 一旦发生 43% 超界 ⇒ 成因是持续性的，不是独立随机丢帧） |
| `fills_rejected_cert_invalid` | 44 623（主机B 两席 12 341 / 9 173；主机C 六席 2 189–3 429；主机A / D 各席 187–1 152） |
| `fills_skipped_roster_miss` / 形状类拒收 | 0 / 0 |

告警按 10 分钟窗成簇（如 10:37Z 一窗 13 席共 26 次、rewarm 与 relapse 同时出现），簇间有 10–60 分钟全绿；负载恒定约 3 笔 / 块。

### 3.2 A 形态：单工作席单批的全网风暴〔结构已证〕

现场抓到一场完整风暴（`hf2.jsonl`，拍 7151–7160 = 14:17:56–14:18:56Z）：

| 拍 | 未就绪席 / 就绪采样 | 缺口直方（多数席） | 当拍 cert_invalid 合计 / 涉及席 | over_bound |
|---|---|---|---|---|
| 7151 | 8 / 8 | 1 | 12 / 12 | 0 |
| 7153 | 13 / 8 | 1 | 13 / 10 | 0 |
| 7156 | 12 / 5 | 1 | 13 / 12 | 0 |
| 7158 | 13 / 7 | 1 | 13 / 13 | 0 |
| 7160 | 9 / 11 | 1 | 104 / 10 | 2 |
| 7161 | 2 / 19 | 0–1 | 60 / 9 | 5 |
| 7162 | 0 / 17 | 0 | 0 / 0 | 2 |

- 全体非工作席同一拍起 `Missing`、缺口恒为 1、每席每拍被拒 1 次，持续 10 拍，同一拍全体恢复；9 次 over_bound 在恢复拍一起记账。
- 工作集日志（`[W] derived`）：席 `03aa9fcf…`（客机2 expert-6 = 主机B-席1）在 W(7150) 被换入、W(7161) 被换出——**在任区间与风暴区间逐拍重合**。
- 该席风暴期间 `pulls_served` +106（其余 18 席 0–32），风暴后 10 拍 +0 ⇒ 全体观察者每拍都在向它拉同一个批，它每拍都应答，应答每拍被全体拒收。
- 该席在任期间 ack 面正常（收 ack 151、自签 132、`ack_drop{binding|verify_fail}` 0），说明不是它整份名册视图错了。
- 历史快照同形：`samples/v33-post4`（06:52:49Z，h=2700）11 席连段 1–15、多数缺口 = 1、6 席 `ticks_to_ready_last = 11`；`post2`（05:57:47Z）4 席连段 3–6。

〔未定〕X 的填充为什么人人验不过。`verify_cert_meta_only` 的全部失败出口（封批拍超前、结构、`n_cert` 低报、本地门限、名册承诺不符、聚合验签）都并入同一个计数，没有日志，现有观测无法区分。候选见 §3.4。

### 3.3 B 形态：席内多拍全拒〔已证〕

- 代码：`verify_cert_meta_only` 开头 `let tip = self.observed_tip_tick; if tip != 0 && cert.sealed_at_tick > tip + ROSTER_PRESEAL_LEAD ⇒ Err(CertSealedAheadOfTip)`。`observe_tip_tick` 全仓生产调用点只有四处，全在 ack 路径：`prepare_batch_ack_verify_job`（收 BatchAck，且须先过期龄闸与名册查找）、`commit_reseal_outcome`（ack 落账）、`flush_d17_meta_pending`、`note_own_ack`。字段文档（`batch_store/types.rs:575–583`）写明它应当 ≡ `BatchPlaneCtx::tip_tick`，但没有任何每拍推进点。
- 台架逐拍（主机C-席1，W(7153) 被换出）：最后一次收到 BatchAck 在拍 7153；7154–7158 仍能收下填充；拍 7159 / 7160 / 7161 被拒 10 / 56 / 28 次（7160 拍收下 0），缺口涨到 11，7162 恢复。即“最后 ack 拍 + 4”之后封的证开始全拒，与闸的算式逐拍吻合。更早一例：主机C-席1 / 主机C-席3 拍 7081–7084 每拍被拒 20–33 次、收下 0，7086 拍恢复并记一次 over_bound（5 拍）；同一时刻其余席照常收下同一批填充。
- 统计（`hf2.jsonl` 前 575 s）：单采样被拒 ≥ 5 次的 65 个样本（距该席上次收到 BatchAck 的拍数可知者）**全部 ≥ 5 拍**（63 个 ≥ 7、2 个 5–6），**≤ 4 拍的为 0**；同期 ≤ 4 拍的其它样本 338 个（只收不拒 297、风暴型小拒 41）。
- 复现：两例测试在 main 上红、探针修法下绿（§0）。
- 局限：`ring07_batch_ack_recv_total` 是“收到 ack”的计数，不等于“tip 被推进”（其后还有期龄闸与名册查找）；休息席另有自签 ack / D17 冲刷也会推进 tip，所以“≥ 5 拍无 ack”是必要而非充分条件——这与数据一致（≥ 7 拍仍只收不拒的样本 384 个）。

### 3.4 A 形态的候选判定项（下一床由包 A 的拒因分列直接判定）

1. **名册承诺不符 / 聚合验签不过**：S 本地成形的证走 D7′（不做聚合验，`cert.rs` `insert_cert_preverified`），若成形时所依名册或 ack 组合与他席不一致，只有 S 自己认。`seal_batch_roster`（`engine/roster_verify.rs:246`）取 `voting_working_set` = 本席在途提案的冻结工作集（`state.rs:460`，`clear_proposal` 只在停滞 / 放弃路径调用），否则 `active_list`——名册内容取决于本席瞬时视图，这是结构性的分歧来源。
2. **本地门限 / `n_cert`**：S 成证时的 `ctx.seal_thr` 与观察者 `effective_local_cert_threshold`（本床 5）不一致。
3. **S 重入工作集后列出上一任期遗留的自有批**（`batch_dag_seat_leaf_retained_certified_batches` 在 主机B 席见过 1），其证在他席已不可验。
本报告不对三者下结论。无论哪一项，都暴露同一个设计弱点：**并集取全部新鲜摘要 ⇒ 任一工作席列出一个他人验不过的批，就能让全体休息席在其任期内全部自门**（§4）。

### 3.5 已排除

- 早块 / 晚块相位：全程 113 个“拍后 0.07 s 即终局”的块、885 个“拍后 2 s”的块，与告警窗无对应（09:27–09:51Z 早块密集而无告警）。
- 丢帧 / 每对端在途上限：`s4_unicast{peer_inflight_cap}` 约 6%，但风暴拍的缺口恒为同一个批且每拍确有应答被拒。
- 名册跨席分歧的直接证据：全程 `[DIAG] self-ack skip` 行里同拍多席可比的只有 2 拍，名册相同——既不支持也不否定候选 1。

## 4. 问题 4：安全与活性

- **安全：仍无影响。** 就绪只进本席脉冲自门；未就绪席不会因此投错票 / 盖错章 / 提交错块。两种形态都是 fail-closed 方向（把有效证拒掉，从不把无效证收下）；覆盖闸、门限、证校验、块有效性一字未动。未就绪席仍可能被换入（脉冲新鲜度窗 40 块内的旧脉冲仍有效），换入后与今天一样走覆盖延签 + 修复，不构成错误签名。
- **活性：比 v32 的结论更重。**
  - 风暴期间全体休息席同时自门约 10 拍（已见连段 15 拍、`ticks_to_ready` 11），距“脉冲周期 16 块 + 新鲜度窗 40 块”的 24 块余量不远；F18（600 s 饥饿）抓不到这个量级。
  - **单席可挡全体**：A 形态说明一个工作席（故障或作恶）在任期内列出一个不可验的批，即可让全部休息席停发就绪脉冲；若工作席轮番如此，候选池收缩，触及 ADR §2.6“抗合谋依赖候选池足够大”的假设。这属于去中心化 / 抗审查面的设计缺陷，须在主网前治。
  - 旁证：各席日志里换入首块 `BLS co-sign deferred … certs_ok=false`（每席每 10 分钟 4–8 次），即热视图本应消除的“换入首块缺证”仍在发生；是否与 §0 影响面所列同类闸（`cert.rs:149–153`）有关，未证，归包 C 核。

## 5. 问题 5：监视口径对不对

- **F18b 报得对，不是测量伪影，不应放宽。** 界值 4 针对“在途”成立（rewarm 98.3% 界内、典型 2–3 拍）；超界段全部对应真实的“收不下”。正常湍流轮换后的重新预热不需要超过 4 拍。
- 口径本身有两处**偏松**，建议补（不改既有判据）：
  1. 连段若以“本席进入工作集”结束，`hot_view_tick` 工作席分支直接清零（`hot_view_plane.rs:312`）、不计任何 outcome ⇒ 风暴被轮换截断的席不入账，over_bound 低估。补计数 `bootstrap_cut_by_working{entry, over|within}`，监视把 `over` 并入 F18b。
  2. 新增硬判据：诚实网络里观察者填充拒收应为 0 ⇒ `fill_rejected_total{why}` 任一非零即 FAIL（按拒因分列，见包 A）。
- 验收口径维持：V31-24c `over_bound == 0`（三种进入方式分别为 0）+ 上述两条。

## 6. 修复规格

### 包 A：HV-FILL-TIP（T2 opus / medium；仅 L3 `mc-consensus`；不需共识特性）

```
【目标】观察者填充的证校验不再依赖 ack 路径驱动的批库本地拍；拒收可按原因归因。
【改动点】
 1. mc-consensus/src/batch_store/cert.rs  BatchStore::verify_cert_meta_only
    → 增加入参 now_tick: u64（本席墙钟拍）；把 `let tip = self.observed_tip_tick;` 改为 `let tip = now_tick;`，
      其余判定逐字不动（含 `tip != 0 &&` 守卫）。函数文档写明“now_tick MUST 为 BatchPlaneCtx::tip_tick”。
      不保留旧签名、不留双轨。
 2. mc-consensus/src/service/hot_view_plane.rs  BatchPlane::ingest_hot_view_fills（第 549 行）
    → 传 self.ctx.tip_tick。
 3. 同文件 note_fill_rejected 调用处 + hot_view_readiness.rs HotViewObserverStore
    → 证校验失败按 BatchValidateError 分列：sealed_ahead_of_tip / structure / n_cert_underclaim / threshold_local /
      agg_or_commitment（`fills_rejected_by[3]` 拆成 5 项，和仍 == fills_rejected_total）；hot_view_stats() 随之加项
      （HOT_VIEW_STATS_LEN 同步；L4 只遍历，无须接线）；metrics 特性下出 l2_expert_hot_view_fill_rejected_total{why}。
      另加限频（每拍至多 1 行）tracing::warn!：批 origin 前 4 字节、sealed_at_tick、ctx.tip_tick、committee_generation、
      证内与本席名册承诺各前 4 字节、签名席数、threshold、来源席。
 4. hot_view_plane.rs hot_view_tick 工作席分支（第 311–317 行）
    → unready_streak > 0 时按 streak_entry × （streak + 1 > 界）记 bootstrap_cut_by_working，再清零；只观测。
 5. 测试：并入 〈源机器数据盘〉/niumeta-f18b-v33-rca-repro.patch 两例；BootSim::begin_tick 删去 `p.batch_store.observe_tip_tick(tick)`
    （第 651 行，不得再替生产路径补拍）；hot_view_readiness_tests.rs 五处调用补 now_tick；新增“now_tick 落后封批拍 > LEAD
    ⇒ 仍拒（D124 语义保留）”一例。
 6. 文档：休息区规范 §6.3、ADR-Turbulence-BatchDAG-001 §2.6、.claude/features/f-165.md 补注；矩阵由主会话登记。
【约束】不降安全：闸的语义（拒绝封批拍超前本席 tip + LEAD 的证）原样保留，时钟源换成字段文档本就规定的本席墙钟拍，
        且不受对端控制；tip 已知时只会更严不会更松。fail-closed 不变。逻辑全在 L3。
【禁止】不改 hot_view_ready_lagged 谓词、不改界值 4、不改 insert_cert / cert_pre_crypto_gate 等工作席路径（归包 C）、
        不改线格式、不碰 client-expert。
【测试】rca_f18b_v33_observer_fill_ingest_must_not_depend_on_ack_plane_tip、
        rca_f18b_v33_pure_observer_stays_ready_without_ack_traffic 先红后绿；
        cargo test -p mc-consensus --lib --features crypto hot_view 全绿（探针下 46 例）；mc-consensus --lib 全量。
【编译】源机器 cargo-channel 空闲通道；连带 check client-expert（公开签名变化）与 client-guard lab。
【回报】≤ 15 行。
```

为什么是治本而非补丁：缺陷是“观察者路径借用了一口只有 ack 面才上弦的钟”。在 `ingest_hot_view_fills` 里顺手调一次 `observe_tip_tick` 也能转绿，但那是第五处顺带调用、且会改动批库其它以该拍为 now 的判定；显式传拍把依赖切断，作用面只有观察者函数。

### 包 B：A 形态定位与修法（T4 / T3；依赖包 A 上床后的拒因分列）

- 先定位：风暴时看 `fill_rejected_total{why}` 与 warn 行 ⇒ 直接得到 §3.4 的判定项与 S 的身份。
- 再定修法，两层都要有结论：（i）S 为什么会持有并列出一个他人验不过的证——在成证 / 列出侧治；（ii）单席列出的不可验批不应挡住全体观察者——就绪谓词 / 拉取源口径的设计题，须写清对“漏发无法由单源证明，故取并集”这一前提的影响，不得以放宽就绪保证为代价。**在（i）定位前不动谓词。**

### 包 C：`observed_tip_tick` 推进点收口（T3 设计 + T2 实现）

- 现状：四处顺带调用，休息席的批库时钟冻结；影响 `cert.rs:149–153 / 327–331`（收证超前闸）、`:164 / 335 / 395 / 464`（替换禁止）、`ack.rs:127 / 216`、`meta_pending.rs:36–146`、`ring06.rs:238`、`cert.rs:1070–1271`（打包 / 选批 TTL）。
- 方向：在批面上下文每拍发布处单点推进、同批删除四处顺带调用。涉及工作席选批 / 证 TTL 时序（不涉已提交字节），须先出设计核对 D84 / D92 / D124 各条纪律，再实现。

## 7. 下一床（v34）验证计划

1. 上床前：包 A 合入；`bed-preflight` P3 增标记（`fill_rejected_total{why}`、`bootstrap_cut_by_working`）。
2. 监视（`freeze34.py` / `v34checks.py`）：F18b / V31-24c 不变；新增 V34-1 `fill_rejected_total{why="sealed_ahead_of_tip"}` 全席全程 == 0（硬）；V34-2 其余 `why` 任一 > 0 ⇒ FAIL 并在详情里带拒因；V34-3 `bootstrap_cut_by_working{over}` 并入 F18b 判据。
3. 高频复核（激活后任取 30 分钟，脚本在 `〈源机器数据盘〉/`：`sampler.py` 抓取、`an3.py` 逐拍汇总、`an5.py` 拒收与 ack 静默拍数对照）：
   - 预期 B 形态消失：单采样被拒 ≥ 5 次的样本为 0；离开工作集 5–7 拍后不再出现整席连拒。
   - A 形态若仍在：表现为“全体非工作席缺口 = 1、单席 `pulls_served` 突增、持续到该席被换出”，此时读拒因分列与 warn 行，转包 B。
4. 通过标准：48 h 浸泡 F18b 0 条、V34-1 / V34-2 恒 0；若仅 A 形态残留，记为“已归因待包 B”，不放宽任何判据。

## 8. 本次操作记录（只读约束下的偏差，如实登记）

- 一次误操作：在 客机1 上一条日志摘取命令多带了重定向，写出临时文件 `〈tmpfs 临时文件〉`（54 MB，tmpfs），约 1 分钟后发现并删除；未触及台架进程、数据目录与日志。
- 首个采样进程因继承了本机代理环境变量空转约 2 分钟（请求未到台架），已杀；之后的采样绕过代理。
- 采样负载：19 席 `/metrics` 每 2.3 s 一轮，合计约 30 分钟（与 V153 同法）。
- 复现测试的构建目录 `〈源机器数据盘〉/target-f18b-rca` 已 `cargo clean`（12.8 GiB）；工作树 `〈源机器数据盘〉/niumeta-wt-f18b-rca` 保留（仅多两例测试，未提交），供包 A 先红后绿使用，用毕请 `git worktree remove`。

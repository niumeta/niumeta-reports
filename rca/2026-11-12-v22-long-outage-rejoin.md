> 内部原始记录，台架 v22，2026-11-12。由 AI 模型（档位见正文）做只读分析，写于修复之前，所以文中的“未修复”“建议”反映的是当时的状态，后续结果见[故障档案](../INCIDENTS.zh-CN.md)。发布时只删去了内网地址、机器路径、主机编号和账号名，主机编号改为主机 A–D；另有少数尚未确认已修复的潜在问题段落已删去并注明。其余内容原样保留，包括当时的错误判断和更正。
> Internal original record, test bed v22, 2026-11-12. Read-only analysis by an AI model, written before the fix: "not fixed" and proposals reflect that moment. See the [incident archive](../INCIDENTS.md) for what happened next. Only internal addresses, paths, host numbers and account names were removed; a few passages on possible issues not yet confirmed fixed were removed and marked. Everything else is unchanged, including mistaken guesses and corrections.

# v22 演练 5（单席长停）恢复后不能重回共识 —— RCA

- 床：bed/v22 @ `22ca6ce1a`（源 `〈构建树 v22-src〉`），创世 2026-11-12T02:14:06Z
- 对象：客机3 专家 主机C:席4（pid 179633，`〈用户目录〉/logs/expert-11.log`，非 Working、非桶宿主）
- 分析：只读（代码 + 指标样本 + guest 日志）；未改代码、未重启、未跑 cargo、未 git 写
- 模型 / 档位：Fable high（T4 根因分析）
- 标注：〔测〕= 指标 / 日志实测；〔核〕= 读代码核实；〔推〕= 推断，未实跑

---

## 0. 先更正派工前提（重要）

派工单写“该席靠块体拉取重放追平：15:29:39Z 账本 7914 / 链头 7915”。**这不成立。**

演练脚本 `drill5-longstop/run-d5.sh:68` 取的 `ledger` 是 `niumeta_ledger_consensus_height`——那是**共识头（块头 + QC）**的高度，不是执行高度。该席的**执行水位从未离开 3515**〔测〕：

| 样本（UTC） | `ledger_consensus_height` | `ledger_exec_applied_height` | `finalize_apply_applied_height` | `ledger_available_height` |
|---|---|---|---|---|
| drill5-pre 07:55:47 | 3378 | 3378 | 3379 | 3375 |
| t078 15:25:56 | 7021 | **3515** | **3515** | 3516 |
| t079 15:36:26（“追平”之后 7 分钟） | 7982 | **3515** | **3515** | 3516 |

所以真实情况是：**块头链追上了，状态一块也没追上**。派工单里的两个假设——“重放路径不写候选快照”“候选保留窗 256 < 离线长度”——都被排除：`consensus_ws_candidates_unavailable_total` 只有 `why="not_applied"`（9164），`older_than_retained` 为 0〔测〕。

## 1. 根因一句话

专家席执行落后超出对端**已验块体保留窗（链头下 128 块，约 13 分钟）**后，唯一的追平路径是“守卫者认证状态导入”，而该路径自 v21 提交 `676b53bc7` 起**只在有已签关账根（块头扩展 0x0056，特性 7 `ClosedRootHeight`）时才导入**；0x0056 在 dev / 台架 / 生产三份创世里都是 `unset` ⇒ 导入永不发生 ⇒ 执行永停在停机高度 ⇒ W(h+1) 派生所需的 `h−8` 已提交候选记录“本席尚未执行到”⇒ 每个高度 `Unresolved(candidates_storage)`，该席永不提议 / 投票。

`candidates_storage` 与 `no_refs_no_ids` 都是这一个根因的下游症状，不是两个独立缺陷。

## 2. 精确机制

### 2.1 `candidates_storage` 是什么〔核〕

- W(h+1) 由提交钩子派生：`mc-consensus/src/engine/working_set_derived.rs` `compute_derived_working`。输入 = 链头块头 `members_root`（按根解名册 R_h）+ 参考高度 `H_ref = (h+1) − 1 − 8` 的**已提交候选记录** + 同高度已提交存活读面 + 由链头身份导出的种子。`LAG = TURBULENCE_COMMITTED_REF_LAG_BLOCKS = 8`（`mc-primitives/src/consensus.rs:73`）。
- 候选**不是**本机快照，而是已提交记录 kind 0x34 `ws_push_cand_{epoch,at,head}_v1`，由每个已执行块的块末步 ⑯ 写入、随块落根（L3 `mc-ranking/src/committed_push_in_candidates.rs`，L4 只装配 `client-expert/src/committed_push_in_candidates.rs`）。保留窗 `RETAIN_HEIGHTS = 256`。
- 读口三态（同文件 `committed_push_in_candidates_at_in` / `candidates_as_of`）：
  - `at[h_ref]` 在 ⇒ 答案；
  - 缺且 `h_ref >` 最近写入高度 ⇒ `NotApplied` → `Err(Storage)`，指标 `why="not_applied"`；
  - 缺且 `h_ref ≤` 最近写入高度 ⇒ `OlderThanRetained`。
- 引擎把 `Err(Storage)` 记为 `Unresolved { why: "candidates_storage" }`（`working_set_derived.rs:693 / 752 / 848`）。所以这里的 `candidates_storage` 实为“本席执行还没到 `h_ref`”，不是存储故障，也不是保留窗问题。模块文档明写这是设计内耦合：“执行落后 `> LAG` 块的席对该高度弃权，追平即自愈”。

### 2.2 为什么“冻在 3524”〔测〕〔核〕

- `consensus_working_set_derived_height` 只在 `Resolved` 时更新（`working_set_derived.rs:1000`），是“最后一次解出的高度”，不是“当前尝试高度”。
- 该席执行停在 3515 ⇒ 最后一条候选记录是 `at[3515]` ⇒ 能解出的最高被选高度 = 3515 + 1 + 8 = **3524**。日志第一条 `unresolved` 正是 `height=3525`（需 `at[3516]`），此后 3525 … 链头 + 1 每高各记一条，共 4518 条，全部 `why=candidates_storage`。
- **不存在“必须逐高连续派生”**：每个高度独立重算（`derive_working_set_on_head` / `retry_derived_working_if_unresolved`），执行一旦追到链头下 8 块以内，下一高度立即解出。
- `consensus_working_set_root` 自 15:30 不动：共识头到链头后不再有停滞拍，特性 122 的回退集不再被安装，派生集又解不出 ⇒ 本席 Working 无人改写。纯症状。

### 2.3 执行为什么追不上〔测〕〔核〕

三层保留窗叠在一起，本次停机 4206 块，三层全部越过：

| 层 | 内容 | 保留 | 代码 |
|---|---|---|---|
| ① 已验块体（交易体） | 对端内存 + 盘 | `min(认证前缀, 链头−128)`，认证前缀健康时 = **链头 − 128** | `mc-ledger/src/apply_catchup.rs` `body_retention_floor`；健康席 主机C:席3 实测 floor 7749 / tip 7877 |
| ② 冷追块历史（块头 + QC + tx_ids + 名册） | 对端盘 | **链头 − 4096** | `mc-consensus/src/engine/catchup.rs` `PRODUCTION_CATCHUP_COLD_KEEP_BEHIND_TIP` |
| ③ 守卫者块头包（层 C，W9） | 块头 + QC，**不带 tx_ids / batch_refs** | 守卫者保留窗 | `catchup.rs` `GuardianHeaderPackagePull` |

恢复后的时间线〔测〕：

| UTC | 事件 |
|---|---|
| 08:09:20 | SIGSTOP；执行 3515，已派生 W(3524) |
| 15:11:00 | SIGCONT（链头 7729）|
| 15:11:18 / 15:12:00 | `emergency CatchupSyncRequest from_height=3516`；对端冷表地板 = 7744 − 4096 = 3648 > 3516 ⇒ 升级到 `guardian_header_package`（`escalation_total{tier}` = 4）|
| 15:12:01 – 15:12:28 | 守卫者块头包 7 轮，应用 **132** 个块头（3516 … 3647，`guardian_header_applied_total 132`）|
| 15:12:01 起 | 3516 … 3647 逐高 `body unnamed (no tx_ids, no candidate leaves)`；泵对最低 8 个 pending（3516 – 3523）循环报 `pump stalled: no_refs_no_ids`（至 15:42 约 30 分钟 79 730 条 ERROR）|
| 15:12:06 起每 6 s | `leaf pull escalated → importing Guardian-certified state applied=3515 from=3516 to=3516 durable=3516` → `no signed closed root (0x0056) covers the import span yet — not importing`（至 15:42 共 300 次；`closed_root_claim_activation_height −1`）|
| 15:12:30 起 | 3648 以上由对端冷表服务，带 tx_ids ⇒ `body incomplete have=0 want=N (leaf pull armed)`；`leaf_pull_got_total` 恒 2867、`still_missing_total` 9718 → 45 927：体已被对端按 ① 删掉，拉不到 |
| 15:28:15 | pending 到硬顶 4096，此后新终局高度被丢（`pending cap hit — highest dropped`）|
| 15:29:39 | **共识头**到链头（被脚本读成“账本追平”）|
| 15:29:30 起 | 每块 `cannot judge 0x004C → no vote … seat ledger not exactly at h-1` |
| 15:36:26 | 执行仍 3515；`available` 仍 3516 |

设计上 ① 之下的高度应走认证状态导入（`apply_catchup.rs` 模块文档；冷表常量注释③“体已删的高度仍可走认证状态导入”）。导入入口 `client-expert/.../finalize_apply/catchup.rs:197–221`：`certified_import_target` 找不到带已签 0x0056 关账根的高度 ⇒ `None` ⇒ 不导入、退避 6 s 重试，永远如此。

### 2.4 `no_refs_no_ids` 与此同根〔核〕

- 守卫者块头包只有块头 + QC，追块记录的 `tx_ids` / `batch_refs` 为空；`finalized_tx_ids_at` 文档明写“空 ⇒ 本席只凭聚合证明推进、无提案体，不等于空块”。
- `check_legacy_body`：id 表空、候选空而头根非零 ⇒ `BodyUnnamed`（正确地**不**当空块执行）。泵 `finalize_apply_pump` 只看最低 8 个 pending，对这些高度只能打日志。
- 这些高度按设计就该由认证导入覆盖，不需要 id 表。导入休眠 ⇒ `applied+1 = 3516` 永远无体可命名 ⇒ 泵永停。
- 即便停机只在 128 – 4096 块之间（不触发层 C、id 表齐全），结果相同：本次 3648 以上的高度 id 表齐全、体一片也没拿到〔测〕。“无名”只是本次停机越过 4096 多出的一层表象。

## 3. 影响面

### 3.1 门槛

**专家席执行落后超过约 128 块（6 s 块 ≈ 12.8 分钟）即永久不能重回共识**——认证前缀健康时对端体保留地板就是链头 − 128。生产创世 `params/genesis/closed_root_claim.production.toml` 同为 `unset` ⇒ 生产同样如此。4096 不是门槛，只是多一层“无名”。

升级重启本身不触发（重启远短于 13 分钟；演练 3a / 3b 全重启落后不超过体保留窗，靠落盘已验体过关〔推〕）。触发的是任何 > 13 分钟的停机：宿主机维护、断网、OOM 后人工介入等。

### 3.2 只影响该席，不伤链〔测〕〔核〕

- 该席 fail-closed：不提议、不投票（`Unresolved` 弃权 + 0x004C 本席判定不出不投）；账本没写错任何东西，无分歧。
- 其余 18 席派生高度 = 链头 + 1，链在停机期间平稳出块 4206 块。
- **不会被错误 Push-In**：发送端自门 `ExpertPulseSelfGate`（`mc-consensus/src/push_in_committed.rs:104`）在账本落后且不前进时停发脉冲，`pulse_self_gated_total 243`；已提交存活窗 100 块，该席最后脉冲早已出窗 ⇒ 不在就绪池。作恶席绕过自门的情形由特性 122 停滞回退兜底，本次不涉及。
- 长期风险〔推〕：每个有过 > 13 分钟停机的专家都永久出局且无自动回归路径，专家池单调缩水；规模化后是活性问题，不是安全问题。

### 3.3 不是 v22 引入

| 版本 | 认证导入状态 |
|---|---|
| 2026-09-26 `2b8e48596` 起至 v20 | 路径存在但对生产 cert 恒拒（`write_set_hash` 恒 0，v20 RCA stall1582 R1）|
| v21（`676b53bc7`，2026-11-11）| 绑定修好，但复核发现 #4 把导入收紧为“只到已签关账根覆盖的最高高度”；提交说明自述“closed_root_claim 休眠时认证导入不发生（安全优先）；**处置须另定**（启用 0x0056，或以专家关账背书法定数作第二已签来源），不得回退到信任 cert” |
| v22 | 同 v21；F1 – F4 让演练 5 第一次走到恢复段，才暴露 |

即：**超出体保留窗的执行追平在任何一版台架上都没成功过**。这是 v21 留下的已知待定项，不是新回归。

## 4. 治本修复

三原则核对：不降安全（不回退到“只信 15 守卫者 cert”）、不中心化（无人工注入 / 点名）、治本（不靠重启——重启后状态相同，照样卡）。

### F1（必做）启用 0x0056 `ClosedRootHeight`（特性 7）

- 这是 v21 提交自己点名的处置，也是设计本意：落后席手里有 99/129 签过的块头链 ⇒ 块头上的关账根是委员会签过的状态根 ⇒ 守卫者 D1 / D2 重放根必须等于它才提交。信任根仍是委员会签名，守卫者只提供数据。
- 代码已全部在仓（DSR P4：提议写扩展、跟随者 R1 – R5 比对、分歧停席、导入侧 `certified_import_target` / `stage_certified_import`），只差创世参数。
- 范围：`params/genesis/closed_root_claim.toml`（及台架副本）设 `activation_height ≥ H_bind + W`（台架 `h_bind = 1001, window = 1` ⇒ ≥ 1002）；重钉 L0 `EXPECTED_GENESIS_CLOSED_ROOT_CLAIM_DEV_ROOT`（`mc-primitives/src/constitution_root.rs`）⇒ 新认可版本 + 新创世。`signed_header_binding.toml` 的 `h_claim = "unset"` 须一并核对（实现评审定）。
- **共识字节 / 块有效性变更**（激活既有特性，不需新特性号，不新增块内验签——0x0056 是跟随者复算比对）。**需用户批准**：台架新创世，以及生产档何时设定并钉根。
- 风险：R1 – R5 含“分歧粘滞停席”，此前只有单元级（纪要 P0-09“缺台架差分”）；激活后须先跑常规演练 1 – 4、6 确认无误停席，再跑演练 5。

### F2（必做，否则 F1 追不平）解除导入对本席 `available` 的逐高耦合

- 现状〔测〕〔核〕：导入上界 `to ≤ durable_floor = available_ledger_height`；而落后席的 `available` 只能到 `applied + 1`——校验高度 H 的 cert 组成员要用**本席已提交**的 H−1 块头摘要环（`archive_group.rs` `PrevHeaderDigestUnavailable`）。本次全程 `from=3516 to=3516 durable=3516`，而链上已盖章水位约 7870。v20 RCA (c) 已记“导入后逐高自解”。
- 后果〔推，未实跑〕：F1 生效后每轮只能导入 1 高（派发一拍 + 提交一拍 + 前缀补洞一拍），速度与出块同量级，落后 4000 块的席追不平或极慢；`max_import_heights_per_round = 64` 形同虚设。
- 修法（L3 判定，L4 只装配；非共识字节，无新特性）：
  1. 导入上界改取**本席已验块头链上的已提交盖章水位**（块头携带的 0xD302 证书 / 0x004C），不取本席派生的 `available`；
  2. 批内 cert 组校验在 `stage_certified_import` 的**暂存重放态**上逐高推进（重放 H 即得 H 的摘要环 ⇒ 可校验 H+1 的组）；整批仍然“末高根 == 已签关账根才一次提交、中间高不单独落根”。
- 涉及 `mc-ledger/src/apply_catchup.rs`、`mc-ledger-ultimate/src/certified_catchup.rs`、`expert/write_service.rs`、`client-expert/.../finalize_apply/catchup.rs`。`mc-ledger-ultimate` 专家 / 守卫者共用 ⇒ 两类二进制都出新度量。建议 T3 复核安全论证。
- 验收：落后 > 4096 块的席 `catchup_imported_heights_total` 增长速率 ≫ 出块速率；`exec_applied_height` 追到链头 − 8 以内后 `working_set_derived_height = 链头 + 1`、`unresolved` 停止增长、恢复投票。

### F3（随 F1 / F2 的小修）

- 导入重定基后须回补被 pending 硬顶丢掉的高度（15:28 后的新块）——确认 `finalize_apply_fill_gap` 覆盖此情形并加测试。
- `pump stalled: no_refs_no_ids` 日志限频失效：`height_warn_due` 按高度限频，而泵在 8 个高度间轮转 ⇒ 约 30 分钟 79 730 条 ERROR。改为按原因限频。
- `no_refs_no_ids` 本身不需要语义修复（`BodyUnnamed` 不当空块执行是对的）；给守卫者块头包补 tx_ids 没有意义——体照样没有。

### F4（演练脚本，证据口径）

`run-d5.sh` 验收改读 `niumeta_ledger_exec_applied_height`（或 `finalize_apply_applied_height`），并加判 `consensus_working_set_derived_height == 链头 + 1`。现口径读共识头，会把“只追上块头”判成追平。

### 不建议

- 回退到只信 cert 导入（降安全，v21 复核 #4 已否）。
- 把体保留窗从 128 拉到 4096 当作修复：只把门槛从 13 分钟挪到 6.8 小时，且高负载下受 256 MiB 字节硬顶截短，不治本。可作 F1 落地前的缓解，但须明说是缓解。
- 派工单设想的“候选改已提交记录 / 派生从锚跳跃恢复 / 晚加入席从守卫者已验头取 W”：前者已经是现状；后两者解决不了问题——该席缺的是**状态**（投票点还要求账本恰在 h−1 才能判 0x004C 等扩展），不是 W。

### 另案（本次不做）

停机超过守卫者 partition D 保留下限（10 080 块 ≈ 16.8 h）时逐高导入也无数据可取，须“快照起播 + 已签关账根绑定”的全量状态同步（`CatchupGapTier::FullResync`，代码标“层 D，待实现”）。F1 是它的前置。

## 5. 文档漂移（须报告，未改）

`CLAUDE.md` 特性 68 B-0 条写“候选现取各席块末本机快照（非已提交记录，已提交逐高度记录另案）”。代码早已改为已提交记录 kind 0x34 `ws_push_cand_*_v1`（两处模块文档均写“取代首版各席块末本机快照”）。该句已过时，并直接误导了本次派工的假设方向，建议主会话更正。

## 6. 置信度

| 结论 | 置信度 | 依据 |
|---|---|---|
| 执行停在 3515、从未追平；“追平”是读错指标 | ~99% | 三个样本 + 脚本源码 |
| `candidates_storage` = `not_applied`，与保留窗 256 无关 | ~98% | 指标标签 + 读口代码 + 3524 / 3525 算术吻合 |
| 导入因 0x0056 unset 不发生 | ~98% | 日志 300 次 + 指标 −1 + 三份创世文件 + 提交说明 |
| 3516 – 3647 无名 = 守卫者块头包不带 id 表 | ~95% | 132 = 132；边界 3648 = 7744 − 4096 |
| 门槛 ≈ 128 块（而非 4096）| ~85% | 保留地板代码 + 健康席实测 floor；3648 以上有 id 无体。未单独做 128 – 4096 区间的演练 |
| F2 的“每轮 1 高、追不平” | ~70% | 代码耦合 + 本次 `durable = applied + 1` 实测；导入成功路径的实际节奏未实跑 |
| 只影响该席、不会被误 Push-In | ~92% | 自门指标 + 存活窗 + 其余 18 席正常 |

## 7. 证据清单

- 本目录 `metrics-excerpt.txt`：故障席 5 个样本 + 健康席对照的关键指标
- 本目录 `log-excerpt-expert-11.txt`：恢复后各类日志首 / 末条与计数
- `../samples/v22-{drill5-pre,t077,drill5-post,t078,t079}/e-主机C-席4.m`、`../samples/v22-t078/e-主机C-席3.m`
- `../drill5-longstop/{run-d5.sh,run-d5.out,d5-recover.txt}`
- 前序：`../../v20/rca-stall1582-20261111T073045Z/RCA.md`（R1 / Fix-1 / (c)），提交 `676b53bc7` 说明
- 取证备注：摘日志时在 guest `〈临时目录〉` 建过一个去色临时文件，已当场删除；未触碰台架其它任何东西

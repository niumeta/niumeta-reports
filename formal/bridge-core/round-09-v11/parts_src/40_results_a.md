### R9-4 逐项结果

状态数取自 `v11/results.log`（“不同状态数 / 深度 / 用时”见 R9-7）。“成立”一律指该配置内**穷尽**无违例；未跑完的写“有界”。C.1 的 D1 侧正控都在 `V10 = ALL(P) ∧ V11 = ALL` 上跑，窗在第 14 天终止（另注者除外）、至第 84 天。

#### R9-4.0　回归：`V11 = {}` = 第八轮定稿模块 —— **逐值相同**

- `CoreV11D1Auth`（`V11 = {}`）对 `CoreV10D1Auth` 成对运行，不同状态数逐对相同、且等于 R8-7：`H2a_control_honest` 51 054（`D11v_ / D11r_`）、`text_prem` 1 491 869；@@REG_A@@
- `CoreV11VetoCap`（三个开关全关）：@@REG_VO@@
- `CoreV11Grad`（`CrossMode = v9`）`Gr11r_base` **2 999 650** = `Gr10r_base` = `Gr9_base`；`CoreV11Pin`（`ShelveMode = v28`）@@REG_PIN@@；`CoreV11Latch` `L11r_latch_base` 1 502 = `L10_latch_base`；`CoreV11Dual` `U11r_dual_off / advE / advG` 339 / 687 / 687 = `U10r_*`。
- `CoreV10WdSet2`、`CoreV10Add`（C.1 第 10 项 (a) 点名的 `WS10_i49_lit_n5`、`A10_add_twostep_fall_4`）在 v11 没有开关，`v11/` 里的副本与 `../v10/` 的 SHA-256 相同（`85818b7a…`、`0d3f9d49…`），未重跑；`addOp` 格式不入模型。

#### R9-4.1　C.1 第 1 项：P-ii 死判据改 `provGen` + 执行核（N8-1 (a) / R10-H1 (a)；说明 23 (a)）—— **闭合**

- **正控**（129 席届被俘获 `Cap129`、P-ii 待生效期间按 7 天节拍纯签名轮换、快照任取合约允许值、真实届长恒 7 天）：`InvDevReach`（24 天界）、**`InvNoAdvClear`**、`InvDeadClearSafe`、`InvNoResurrect` 成立——隔离版（D2 窗开、P-iii 不介入）`D11_1_pgen_isolated`（伪造 129 席记录，**29 183 526 个状态，穷尽**）、`D11_1_pgen_isolated_fn`（伪造 10 / 129 席记录，**50 389 953**）；非隔离版（D2 窗关、P-iii 可介入；TLA-8 `_cancel_live_pii` 的配置）`D11_1_pgen_cancel_live`（**60 309 583，穷尽**）。量出自背离起到换回已提交记录的最大值 **23 天**（`NEWDEV`）。
- **负控**（全部查出）：`pgen` 关（v10 `recHash` 判据）⇒ N8-1 (a) 的两条轨迹复现——`D11n_1_recHash_cancel_live`（`InvDevReach`）、`D11n_1_recHash_deadsafe`（`InvDeadClearSafe`），另 `D11n_1_recHash_advclear`（`InvNoAdvClear`，984 个状态处）；`provGen` 也计纯签名轮换 ⇒ `D11n_1_pgen_all_advclear`（`InvNoAdvClear`）、`D11n_1_pgen_all_devreach`（`InvDevReach`）；去掉执行核 ⇒ `D11n_1_noxchk_deadsafe`（`InvDeadClearSafe`：背离方把链轮换到小届记录、小届带证明轮换回已提交记录后，那份 P-ii 仍到期执行）。
- 结论：说明 23 (a) 的改法在模型内消除 N8-1 (a)；I-68 v11 后半对 P-ii 成立。

#### R9-4.2　C.1 第 2 项：P-ii 提案前置第二支（N8-1 (b) / R10-H1 (b)；说明 23 (b)）—— **改法有效；v11 正文的 `≤` 在非严格块头时间下不成立（N9-1），取 `<` 后闭合；真实届长 {7, 9} / {7, 8, 9} 有界**

四档都跑了（`TS` × `CMP`），**现实档是 `TS = nonstrict`**（R9-2 (2)）。隔离配置：`Cap129`、真实届长恒 9 天（伪造届号按 7 天节拍领先）、D2 窗开。

| 块头时间 | 比较 | 伪造领先下可达（`InvDevReach`） | 诚实领先不误判（`InvNoFalseDev`） | 量出 |
|---|---|---|---|---|
| 严格 | `≤`（v11 正文） | 成立，界 27 d：`D11_2_pii2_isolated_e9`（13 768 706，穷尽；另 `InvDevProposable`、`InvNoAdvClear`、`InvDeadClearSafe`） | 成立：同上；`D11_2_lead_strict_le_tp1 / 2 / 3`（成熟时延 1 / 2 / 3 天，682 657 / 592 855 / 511 005） | 背离至换回最大 23 d；`npd` 最大 2 |
| 严格 | `<` | 成立，界 28 d：`D11_2b_ep_strict_lt`（@@EPLT@@） | 成立（同上） | 最大 24 d；`npd` 最大 4（`D11o_2_pii2_lt_npd`，15 444 936，`≤ TP + 2` 穷尽成立） |
| **非严格** | `≤`（v11 正文） | 成立：`D11_2_pii2_ns_le_isolated_e9`（17 124 396） | **违例**：`D11x_2_lead_ns_le_tp1 / 2 / 3`（423 / 503 / 548 个状态处；**N9-1**） | — |
| **非严格** | **`<`** | **成立**，界 29 d：`D11_2_pii2_ns_lt_isolated_e9`（**19 940 911，穷尽**） | **成立**：同上；`D11_2_lead_ns_lt_tp1 / 2 / 3`（946 372 / 801 145 / 1 750 733） | 最大 24 d；`npd` 最大 4 |

- **现实档的非隔离配置**（非严格、`<`；D2 窗关、P-iii 可介入、真实届长恒 7 天；即须冻结的文本）：`D11_2c_ns_lt_cancel_live` **84 193 929 个状态，穷尽**——`InvDevReach`（29 天界，量出 24 天）、`InvNoFalseDev`、`InvNoAdvClear`、`InvDeadClearSafe`、`InvNoResurrect` 成立。
- **`_never` 转为成立**：`D11_2_pii2_isolated_e9_never`（至第 105 天，34 467 112，穷尽）——“伪造届在位 60 天而格里始终没有 P-ii”不再可达。
- **负控**（全部查出）：`pii2` 关（只第一支，v10）⇒ `D11n_2_nopii2_never`（`_never` 复现，3 168 万个状态处）、`D11n_2_nopii2_devreach`（`InvDevReach`）；第二支去掉时刻合取项 ⇒ `D11n_2_notime_lead`（诚实领先被判背离）；时刻合取写反 ⇒ `D11n_2_rev_lead`（同）。
- **`InvDevProposable` 在 `D11_2_pii2_lt_isolated_e9`（严格、`<`）的违例——定性：计数器跨两次背离连数，是界与计法的出入，不是设计违例。** 轨迹（`traces/O9-1_…txt`）：第 41 天伪造轮换（快照 41）→ 第 42、43 天两支同假（`npd` = 1、2；`<` 比 `≤` 多一天）→ 第 43 天**早先那份 P-ii 到期执行**，`act[0]` 换回已提交记录 → 被俘获届**当天**再伪造一次（快照 43）→ 第 44、45 天同假（`npd` = 3、4）→ 第 46 天可提案。`npd` 只在 `Tick` 上清零，同一天内“执行 → 再伪造”没有经过 `Tick`，于是把两次背离连成 4 > `TP + 1` = 3。按次计法（R9-2 (3)）：@@EPTXT@@
- **真实届长可变**：`{7, 9}`（`D11_2_pii2_isolated_e79`，严格、`≤`）1 800 s 未跑完（1.29 亿个状态，无违例，**有界**）；`{7, 8, 9}`（`D11_2_pii2_isolated_e789`，至第 70 天）1 800 s 未跑完（1.36 亿，无违例，**有界**）；@@E79NS@@
- 天数与文稿的对应（C.5 第 56 项）：两支同时为假的最长连续时长，`≤` 下 = 成熟时延（模型 `TP` = 2 天，含伪造当天），`<` 下 = 成熟时延 + 一个时间戳粒度（模型里放大成 1 天）；自背离起到 P-ii 执行 ≤ 成熟时延 + 粒度 + 21 d，量出 23 / 24 天（附录写的“24 d + 成熟时延 + 1”是宽界）。

#### R9-4.3　C.1 第 3 项：P-iii 执行写入头记录、D2 绑被写入记录（N8-5 / R10-M1；说明 24）—— @@S3@@

@@B3@@

#### R9-4.4　C.1 第 4 项：P-iii 保留与 I-64 v11（N8-2、R10-L5；说明 25）—— @@S4@@

@@B4@@

#### R9-4.5　C.1 第 5、8 项：`rotate` 不挤出在期叫停；`vo` 容量（N8-3；说明 26；= TLA-8 A 组第 5 项重跑）—— **闭合（I-67 v11 / I-76 的口径）：写入值龄 ≤ 20 d 穷尽、≤ 26 d 有界；附录写的“`InvVo`、`voMax = 0`”按字面不成立，是文稿已披露的 P-ii 入区残余**

`CoreV11VetoCap`，P-i / P-ii / P-iii 三类入区合在一个配置里（`RecoverOn ∧ DevOn`），`RotGuard = TRUE`。

- **负控先行**：`RotGuard = FALSE`（v10）⇒ N8-3 复现为“一次**轮换**挤出带在期叫停的届项”（`InvVoRot`）：`C11n_vo5_dev_noguard`（2 455 个状态处；`traces/C1-5_neg_…txt`）、成熟状态只落后 6 天的 `C11n_vo5_dev_noguard_lag6`。
- **正控**（`InvVoRot`：轮换不挤出在期叫停；`InvVoRe`：P-i / P-iii 入区不挤出；`InvRotateEventually`：被挡的轮换至多等该叫停的剩余时间）：
  - P-ii 写入值龄 ≤ 6 d：`C11_vo5_dev_lag6` **199 631 236 个状态，穷尽**（979 s）；被挡等待最大 2 d，解挡时 `act[0]` 届龄最大 9 d。
  - P-ii 写入值龄 ≤ 20 d：`C11_vo5_dev_lag20` **373 819 590 个状态，穷尽**（1 778 s）；被挡等待最大 **7 d**，解挡时届龄最大 **23 d**（不超龄）。
  - P-ii 写入值龄 ≤ 26 d（合约允许的全范围）：`C11_vo5_dev` 1 800 s 未跑完（**3.94 亿个状态，无违例，有界**）；有界内量出等待最大 7 d、解挡时届龄最大 30 d（> 26 d，即会超龄）。
- **引理（说明 4）**：只有轮换 / P-i / P-iii 入区时 `RotGuard` 从不触发，且 `InvVo`（全式）成立、`voMax = 0`——`C11_vo5_xsel_guard_idle` **60 889 968 个状态，穷尽**，与 TLA-8 `C10_vo5_xsel` 的状态数**逐值相同**（检查从未改变任何可达行为）；`C11n_vo5_xsel_norecheck_guard`（无执行时复核 ⇒ 检查会触发）、`C11n_vo5_xsel_norecheck`、`C11n_vo5_recover2` 两个旧负控照旧查出。
- **P-ii 入区的残余（文稿 I-67 v11 / §11.14 第 5 条已披露；附录 C.1 第 5、8 项正控栏写的“`InvVo`（P-ii 入区下）、`voMax = 0`”按字面不成立）**：P-ii 执行自己挤出 `vo[2..4]` 三项，其中可带在期叫停——`C11o_vo5_dev_invvo_all`（`InvVo`）、`C11o_vo5_dev_p2_entry`（`InvVoDev`）违例：某届项带着剩 1 天的叫停停在 `vo[2]`，P-ii 执行把它挤出。量出被 P-ii 挤出项的最大剩余 **2 天**（`lag6 / lag20` 穷尽，`lag26` 有界内同为 2），小于文稿写的“至多 7 天”；每次 P-ii 一回。附录该栏应改写为“`InvVoRot ∧ InvVoRe`；P-ii 入区残余 ≤ 7 d（量出 2 d）”。
- **被挡的轮换会不会超龄**（C.5 第 57 项）：写入值龄 ≤ 20 d 时不会（上条，23 d）；≤ 26 d 时会（`C11o_vo5_dev_rotnoage`，`InvRotNoAge` 违例，514 万个状态处）——与说明 26“仅当 P-ii 写入值龄 > 19 d 时可能超龄、转由超龄重锚恢复”相容，模型里的门槛还要高一些（20 d 仍不超龄）。`C11o_vo5_dev_rotnoage_lag19` 因与 `lag20` 重复，约 9 分钟后按 PID 停止（有界行）。
- **为什么重锚不加此检查**（`ReGuard`，负控）：重锚也回退 ⇒ 背离方持续把带叫停的届项推进 `vo[2..4]`，到期的 P-ii 执行不了，`InvDevExec` 违例（`C11n_vo5_reguard_devexec`，1 625 万个状态处）。量“被连续挡多久”的 `C11o_vo5_reguard_blk` 约 10 分钟后按 PID 停止（有界内最长 2 天；不是文稿采用的规则）。
- **回归**：@@REG_VO@@
- **未建**：附录要求的“在 `CoreV11D1Auth` 的 `Cap129` 配置加 `act[j]` 发叫停动作”。`CoreV11D1Auth` 里重锚执行不受 `vo` 检查影响（说明 26），`RotGuard` 只会拦背离方自己的纯签名轮换与 P-ii 之后的追赶轮换，所以它对 `InvDevReach` 只能是无影响或有利；这一句是推断，没有机检。

#### R9-4.6　C.1 第 6 项：(A′) 窗内小届 `approve` 至届龄 51 天（R10-M3；说明 27）—— @@S6@@

@@B6@@

#### R9-4.7　C.1 第 7 项：TLA-8 A 组第 4 项重跑（次序判据 + P-ii + 被俘获 129 席届；`V11` 全开）—— @@S7@@

@@B7@@

#### R9-4.9　C.1 第 9 项：TLA-8 A 组第 7 项重跑（死提案清除；三类）—— @@S9@@

@@B9@@

#### R9-4.10　C.1 第 10 项：全集回归 —— @@S10@@

@@B10@@

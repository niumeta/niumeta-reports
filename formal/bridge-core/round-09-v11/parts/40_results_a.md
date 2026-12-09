### R9-4 逐项结果

状态数取自 `v11/results.log`（“不同状态数 / 深度 / 用时”见 R9-7）。“成立”一律指该配置内**穷尽**无违例；未跑完的写“有界”。C.1 的 D1 侧正控都在 `V10 = ALL(P) ∧ V11 = ALL` 上跑，窗在第 14 天终止（另注者除外）、至第 84 天。

#### R9-4.0　回归：`V11 = {}` = 第八轮定稿模块 —— **逐值相同**

- `CoreV11D1Auth`（`V11 = {}`）对 `CoreV10D1Auth` 成对运行，不同状态数逐对相同、且等于 R8-7：`H2a_control_honest` 51 054（`D11v_ / D11r_`）、`text_prem` 1 491 869；定稿前后各跑一遍（`lists/00` 与 `lists/08`，后者在模块的两处接手后改动之后）：`D11x_ / D11y_12_h28_e35_a` 1 730 776、`_12_h35_e35_b` 171 128、`_12_h28_e56_cap` 376 980、`_13_text` 2 580 887、`_14_ovh_cap` 2 692 318——逐对相同，且与 R8-7 的 `D10_12_* / D10_13_text / D10_14_ovh_cap` 相同；`D11s_13_text`（`V11 = ALL`，首位代理的冒烟）15 008 681。
- `CoreV11VetoCap`（三个开关全关）：`C11r_vo5_xsel`（`RotGuard = ReGuard = Split = FALSE`、`DevOn = FALSE`）**60 889 968** = TLA-8 `C10_vo5_xsel`（R8-7）。
- `CoreV11Grad`（`CrossMode = v9`）`Gr11r_base` **2 999 650** = `Gr10r_base` = `Gr9_base`；`CoreV11Pin`（`ShelveMode = v28`）`Pn11r_pin_base` 3 217 = `Pn10_pin_base`；`CoreV11Latch` `L11r_latch_base` 1 502 = `L10_latch_base`；`CoreV11Dual` `U11r_dual_off / advE / advG` 339 / 687 / 687 = `U10r_*`。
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
| 严格 | `<` | 成立，界 28 d：`D11_2b_ep_strict_lt`（15 444 936，穷尽；另 `InvNoFalseDev`、`InvNoAdvClear`、`InvDeadClearSafe`、`PEp2`、`npd ≤ TP + 2`） | 成立（同上） | 最大 24 d；`npd` 最大 4（`D11o_2_pii2_lt_npd`，15 444 936，`≤ TP + 2` 穷尽成立） |
| **非严格** | `≤`（v11 正文） | 成立：`D11_2_pii2_ns_le_isolated_e9`（17 124 396） | **违例**：`D11x_2_lead_ns_le_tp1 / 2 / 3`（423 / 503 / 548 个状态处；**N9-1**） | — |
| **非严格** | **`<`** | **成立**，界 29 d：`D11_2_pii2_ns_lt_isolated_e9`（**19 940 911，穷尽**） | **成立**：同上；`D11_2_lead_ns_lt_tp1 / 2 / 3`（946 372 / 801 145 / 1 750 733） | 最大 24 d；`npd` 最大 4 |

- **现实档的非隔离配置**（非严格、`<`；D2 窗关、P-iii 可介入、真实届长恒 7 天；即须冻结的文本）：`D11_2c_ns_lt_cancel_live` **84 193 929 个状态，穷尽**——`InvDevReach`（29 天界，量出 24 天）、`InvNoFalseDev`、`InvNoAdvClear`、`InvDeadClearSafe`、`InvNoResurrect` 成立。
- **`_never` 转为成立**：`D11_2_pii2_isolated_e9_never`（至第 105 天，34 467 112，穷尽）——“伪造届在位 60 天而格里始终没有 P-ii”不再可达。
- **负控**（全部查出）：`pii2` 关（只第一支，v10）⇒ `D11n_2_nopii2_never`（`_never` 复现，3 168 万个状态处）、`D11n_2_nopii2_devreach`（`InvDevReach`）；第二支去掉时刻合取项 ⇒ `D11n_2_notime_lead`（诚实领先被判背离）；时刻合取写反 ⇒ `D11n_2_rev_lead`（同）。
- **`InvDevProposable` 在 `D11_2_pii2_lt_isolated_e9`（严格、`<`）的违例——定性：计数器跨两次背离连数，是界与计法的出入，不是设计违例。** 轨迹（`traces/O9-1_…txt`）：第 41 天伪造轮换（快照 41）→ 第 42、43 天两支同假（`npd` = 1、2；`<` 比 `≤` 多一天）→ 第 43 天**早先那份 P-ii 到期执行**，`act[0]` 换回已提交记录 → 被俘获届**当天**再伪造一次（快照 43）→ 第 44、45 天同假（`npd` = 3、4）→ 第 46 天可提案。`npd` 只在 `Tick` 上清零，同一天内“执行 → 再伪造”没有经过 `Tick`，于是把两次背离连成 4 > `TP + 1` = 3。按次计法（R9-2 (3)）：`<` 下“本次背离第 `TP + 1` 天起格内已有 P-ii 或可提案”穷尽成立（`D11_2b_ep_strict_lt` 的 `PEp2`，15 444 936；非严格块头时间下同样成立，`D11_2b_ep_ns_lt` 的 `PEp3` 与 `D11o_2b_ep_ns_lt_p2` 的 `PEp2`，各 19 940 911），再紧一天即违例（`D11n_2b_ep_strict_lt_tight`）；`≤` 下是第 `TP` 天起（`D11_2b_ep_strict_le` 的 `PEp1`，13 768 706；`D11n_2b_ep_strict_le_tight` 违例）。即**每次背离内**两支同假的时长：`≤` 为成熟时延，`<` 为成熟时延 + 一个时间戳粒度（模型里 1 天），都在附录的“成熟时延 + 1 d”之内；连续计数 `npd` 的上界在 `<` 下是 `TP + 2`（两次背离首尾相接），`InvDevProposable` 的 `TP + 1` 只对 `≤` 成立。I-74 的界应写成“每次背离起”，不要写成对 `act[0]` 伪造状态的连续时长。
- **真实届长可变**：`{7, 9}`（`D11_2_pii2_isolated_e79`，严格、`≤`）1 800 s 未跑完（1.29 亿个状态，无违例，**有界**）；`{7, 8, 9}`（`D11_2_pii2_isolated_e789`，至第 70 天）1 800 s 未跑完（1.36 亿，无违例，**有界**）；非严格、`<` 的 `{7, 9}`（`D11_2b_ns_lt_e79`，至第 63 天）900 s 未跑完（6 424 万，无违例，**有界**）。恒 9 天的四档都穷尽。
- 天数与文稿的对应（C.5 第 56 项）：两支同时为假的最长连续时长，`≤` 下 = 成熟时延（模型 `TP` = 2 天，含伪造当天），`<` 下 = 成熟时延 + 一个时间戳粒度（模型里放大成 1 天）；自背离起到 P-ii 执行 ≤ 成熟时延 + 粒度 + 21 d，量出 23 / 24 天（附录写的“24 d + 成熟时延 + 1”是宽界）。

#### R9-4.3　C.1 第 3 项：P-iii 执行写入头记录、D2 绑被写入记录（N8-5 / R10-M1；说明 24）—— **头为 129 席时闭合；回落支在“提案签名可复用”下仍有两条可写（N9-2）；否决后的恢复界比附录式多 1–2 天（O9-3）**

`V10 = ALL ∧ V11 = ALL`，见证链完好或可断，D2 已关窗。

- **负控**（全部查出）：`xhead` 关（v10“任一”）⇒ `D11n_3_noxhead_pick_oldest`（`PM1`：写入剩余届龄 < 17 d，R10-M1 复现）；`d2x` 关（D2 只绑 `rec_p`）⇒ `D11n_3_nod2x_not_the_signed_record`（`PD2`）；回落支下 D2 对任一 final 129 席记录照签 ⇒ `D11n_3_anysig_fallback`（`PC1f`）。
- **正控，头为 129 席**（Working 保持 129，`Mono`）：`PM1h`（写入剩余届龄 ≥ 17 d）、**`PC1`**（可写入记录恰 1 条）、`PD2`、`InvRecoverReachVeto`、`InvWriteFresh`、`InvNoRegress` 成立——`D11_3_xhead_mono`（10 117）与 k = 1…3 次被作废否决 × 作废当天 / 晚 1 天的六个配置（最大 `D11_3_xhead_veto3_lat1_mono` **33 483 400，穷尽**）。写入记录的龄：无否决时最大 **2 d**（剩余 24 d；v10 是 24 / 17 / 10 / 3 d 四选一），带否决时最大 5–6 d（剩余 ≥ 20 d）。
- **恢复时刻 `now − t₀` 的最大值**（Working 保持 129）：

| 否决次数 k | 作废当天完成 | 作废晚 1 天（12 h 取整） | v10（R8-4.10） |
|---|---|---|---|
| 0 | 23 d | — | 23 d |
| 1 | 26 d | 27 d | 26 / 27 d |
| 2 | **30 d** | 31 d | 29 / 31 d |
| 3 | **33 d** | **37 d** | 32 / 35 d |

  模型里的界 `t₀ + 25 d + k × (3 d + 作废时延)` 都成立；但**附录 C.1 第 3 项写的 `t₀ + 23 d + k × (3 d + 作废时延)` 在 k = 2、3 时被超出 1–2 天**（30 对 29、33 对 32、37 对 35），I-64 v11 的 `t₀ + 24 d + 累计推迟` 在 k = 3、作废晚 1 天时差 1 天（37 对 36）。成因见 O9-3：合约在执行时读 final 头记录，而 GBC-29 v13 (e3)(e4) 让诚实 D2 只签“本机头记录且已 final”——每个届界之后约 `T_PEND` 内两者指向不同的记录，P-iii 执行不了；作废后的 72 h 一旦落进这段，就再等到新头记录 final。
- **正控，提案后 Working 可回落**（`T0Stay` 前提）：`PC1`、`PD2`、`InvWriteFresh`、`InvNoRegress`、`InvRecoverReach` 成立（`D11_3_xhead_fallback`，208 602；最大 23 d）。
- **回落支（头非 129 席）的可写入记录数——N9-2**：按文稿（提案时那份 D2 签名在其 `deadline` 内可复用，`D2Reuse = TRUE`）`PC1f` **违例**（`D11x_3_fallback_pc1f_text`，2 589 个状态处；`traces/N9-2_…txt`）：`rec_p` = 第 2 届（第 16 天提案、`readyAt` = 第 37 天），Working 在第 4 届又是 129、第 5 届回落；第 37 天头记录为小届，`rec_p`（龄 23 d，凭提案时的 D2 签名）与第 4 届记录（龄 9 d，D2 执行时按 (e3) 新签）**都可写入**，由抢到执行的一方择。不许复用时 `PC1f` 成立（`D11o_3_fallback_pc1f_noreuse`，192 129），恢复仍可达、仍是 23 天（`D11o_3_fallback_noreuse_reach`，185 386）。

#### R9-4.4　C.1 第 4 项：P-iii 保留与 I-64 v11（N8-2、R10-L5；说明 25）—— **闭合（“小届已越过 `rec_p` 轮换”的保留情形）；I-64 v11 “提案后回落即保留”的写法偏宽（O9-4）**

- **负控**（全部查出）：`hold` 关（v10）⇒ N8-2 以“提案已到期、Working 复回 129 并保持，却要重走 21 天”的形态复现——`D11n_4_nohold_witok`（被俘获小届、见证链完好）、`D11n_4_nohold_lit`（`traces/C1-4_neg_…txt`）；I-64 原式 `D11n_4_nohold_i64lit`（`InvRecoverReach`）；“Working 回落即作废”⇒ `D11n_4_hold_void`；“P-i 可顶替保留中的 P-iii”⇒ `D11n_4_pi_disp_held`（对手反复顶替）。
- **正控**（TLA-8 中 I-64 原式违例的三个配置，Working 每届界任取 {10, 129}）：**`InvRecoverReachHeld`**、**`InvHeldWitness`**、`InvNoResurrect`、`InvDeadClearSafe`、`InvWriteFresh`、`InvNoRegress` 成立——`D11_4_hold_forged_small_witok`（被俘获小届、至第 112 天，1 012 827）、`D11_4_hold_forged_small`（见证链可断，**15 679 171，穷尽**）、`D11_4_hold_cell_text_lit`（15 679 171）。量出：Working 复回 129 并保持后 **2 天**（= `T_PEND`）内恢复，不重走 21 天（`NEWHELD` = 2）。带前提的 23 天回归：`D11_4_hold_stay_23d`（`InvRecoverReach`、`InvNoForgedBySmall`，15 008 681，最大 23 d）；被俘获的 129 席届写伪造小届记录时 `InvHeldWitness`、`InvNoResurrect` 成立（`D11_4_heldwitness_cap129`，628 533）。
- **观察（O9-4）**：`D11o_4_hold_veto1`（一次被作废的否决）`InvRecoverReachHeld` **违例**（160 万个状态处）——不是否决造成的。轨迹：`act[0]` 是第 1 届小届记录（快照 7）；第 16 天对第 2 届（129 席）提 P-iii（`readyAt` = 37）；第 3 届起 Working 回落，**小届没有把链轮换过 `rec_p`**（`act[0]` 仍是快照 7 的记录，第 34 天起超龄、此后也轮换不了）；`piiiHeld` 要求 `act[0].snapshotTime > recSnap`，为假；`rec_p` 在第 40 天龄超 25 d 写不进去；提案在 `readyAt + 30 d` = 第 67 天照常过期；Working 第 70 天复回 129，只能重提、再等 21 天。即保留只覆盖“小届已越过 `rec_p` 轮换”这一种回落；小届不轮换（被俘获的小届可以不轮换，超龄的链也轮换不了）而 Working 在 `readyAt + 30 d` 之后才复回的，仍要重走 21 天。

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
- **回归**：`C11r_vo5_xsel`（`RotGuard = ReGuard = Split = FALSE`、`DevOn = FALSE`）**60 889 968** = TLA-8 `C10_vo5_xsel`（R8-7）。
- **未建**：附录要求的“在 `CoreV11D1Auth` 的 `Cap129` 配置加 `act[j]` 发叫停动作”。`CoreV11D1Auth` 里重锚执行不受 `vo` 检查影响（说明 26），`RotGuard` 只会拦背离方自己的纯签名轮换与 P-ii 之后的追赶轮换，所以它对 `InvDevReach` 只能是无影响或有利；这一句是推断，没有机检。

#### R9-4.6　C.1 第 6 项：(A′) 窗内小届 `approve` 至届龄 51 天（R10-M3；说明 27）—— **闭合**

`V11 ∋ apx`；被俘获小届 / 真实小届；窗在第 15 天（或毕业时）终止。

- **负控**（全部查出）：`OvhC ≤ 49` 违例（界紧，`D11n_6_ovh_bound49`）；(B) 变体（窗内小届之间纯签名轮换）⇒ `ovhF > 0`（`D11n_6_varB_ovhF`，R9-H2 (b) 复现）；`signAlive` 一并放宽 ⇒ `OvhA ≤ 25` 违例（`D11n_6_alive_relaxed`）；去掉 (A′) 而锚登记自第 10 天起停出一切证明 ⇒ `InvOutageWindow` 违例（`D11n_6_noapx_outage`：窗内小届到届龄 26 天即签不出换库授权）；“届龄恰 51 天仍可 `approve`”可达（`D11p_6_apx51_reachable`）。
- **正控**：`OvhC ≤ 50`（`approve`，天步长）∧ `ovhF = 0`、**`OvhA ≤ 25`**（`signAlive`）、`InvGradHardAuth`（51 天版）、`InvNoForgedBySmall` 成立——被俘获小届 `D11_6_ovh_cap`（3 471 661）、不守 CRV-NODE-10 的真实小届 `D11_6_ovh_nocoop`（3 471 661）、带 `Vault` 退出与存活联署的 `D11_6_ovh_cap_exit`（至第 70 天，**160 113 918 个状态，穷尽**，1 533 s）、毕业触发的 `D11_6_ovh_grad_cap`（**41 912 305，穷尽**）；量出 `approve` 悬垂最大 **50 天**、`signAlive` 悬垂最大 **25 天**。守 CRV-NODE-10 时 `≤ 9`（量出 8 天 = 7 d + `T_PEND`，O8-2 不变；`D11_6_ovh_coop`）。**`InvOutageWindow`**：`RegOut` 下窗内小届至 `act[0]` 届龄 51 d 仍可签出换库授权，同时 `InvGradHardAuth`、`InvNoForgedBySmall` 成立（`D11_6_regout_window`，244 282）。
- 与文稿的对应（C.5 第 55 项）：届龄上界 51 d = `AGED_STOP_MAX`，天步长模型界 50；(A′) 只放宽 `approve`，`rotate` 仍须带证明、`signAlive` 仍 26 天。

#### R9-4.7　C.1 第 7 项：TLA-8 A 组第 4 项重跑（次序判据 + P-ii + 被俘获 129 席届；`V11` 全开）—— **闭合（真实届长恒 7 天：隔离与非隔离都穷尽）；届长 {7, 9} / {7, 8, 9} 有界**

`Cap129`（129 席届被俘获）、`V10 = ALLP ∧ V11 = ALL`。带 `InvReanchorNotBlockedByK` 的各行以订正幽灵量 `xblk` 之后的 `lists/17`（`D11_7b_*`）为准；`lists/04` 的四条同名违例作废（R9-6：第八轮的幽灵量把“已被 v11 死判据判死的 P-ii”算作“被次序判据挡住”，四条轨迹都停在“背离方把链轮换回已提交小届记录、小届再带证明轮换、格里那份 P-ii 已死”这一种状态，其时 `act[0]` 已是已提交记录）。

- **负控**：v9 次序判据（`k* ≥ act[0].k`）、真实届长 {7, 9} ⇒ `D11n_7_v9order_e79_isolated`（`InvReanchorNotBlockedByK`）；`V11 = {}`（v10 文本）⇒ `D11n_7_v10text_devreach`（`InvDevReach`，959 万个状态处）。
- **正控**（`InvDevReach` 24 天界、`InvReanchorNotBlockedByK`、`InvNoRegress`、`InvNoAdvClear`、`InvDeadClearSafe`）：
  - 隔离（D2 窗开、P-iii 不介入）：`D11_7b_dev_e7_isolated` **18 134 266，穷尽**。
  - **非隔离**（D2 窗关、P-iii 可介入；TLA-8 该行作废后本轮首次有结果）：`D11_7b_dev_e7`（伪造 129 席记录）**42 209 876，穷尽**；`D11_7b_dev_e7_fn`（伪造 10 / 129 席记录）**77 685 392，穷尽**。
  - 背离至换回已提交记录最大 **23 天**（三个配置相同）。
  - 被俘获 129 席届纯签名写伪造小届记录、其后 P-iii 恢复：`D11_7_cap129_small_stay`（`InvReanchorNotBlockedByK`、`InvNoRegress`、`InvWriteFresh`、`InvRecoverReach`，620 798，最大 23 天）。
- **真实届长可变**：`{7, 9}` 非隔离 `D11_7b_dev_e79` 1 200 s 未跑完（8 646 万个状态，无违例，**有界**）；`{7, 8, 9}` 非隔离 `D11_7_dev_e789`（订正后的模块，至第 70 天）1 800 s 未跑完（1.40 亿，无违例，**有界**）。恒 9 天的可达性在 R9-4.2（隔离）穷尽。

#### R9-4.9　C.1 第 9 项：TLA-8 A 组第 7 项重跑（死提案清除；三类）—— **闭合（三类；P-ii 的判据在 v11 下成立）**

- **负控**（`V11 = ALL` 下照旧查出）：死判据改“此刻 `hasAuth ∧ ¬超龄`”⇒ `D11n_9_dead_now`（`InvNoResurrect`）、`D11n_9_dead_now_safe`（`InvDeadClearSafe`）；固定提案记录而无清除 ⇒ `D11n_9_nodead_fixedrec`（`InvRecoverReach`，N7-3 变体）。
- **正控**：`InvRecoverReach`（带前提）、`InvDeadClearSafe`、`InvNoResurrect`、`InvWriteFresh`、`InvNoRegress`——`D11_9_cell_ownrec`、`D11_9_cell_ownrec_cap`（各 15 008 681；“授权恢复后再失去”在 Working 任取 {10, 129} 的配置里可达）。**P-ii 与 P-iii 先后进格**（129 席届被俘获且可让链超龄、伪造 10 / 129 席记录、D2 窗关、至第 77 天）：`InvDeadClearSafe`、`InvNoResurrect`、`InvNoAdvClear`、`InvDevReach`、`InvHeldWitness` 成立——`D11_9_pii_then_piii`（**48 068 138，穷尽**；背离至换回最大 23 天）。
- 第八轮在这一项下的 P-ii 违例（`D10x_R10H1a_deadsafe / _cancel_live_pii`）由 C.1 第 1 项的改法消除（R9-4.1）。

#### R9-4.10　C.1 第 10 项：全集回归 —— **闭合**：(a) 逐值相同；(b) 性质不变（第 14 项按 51 天界），TLA-8 负控 14 条在 `V11` 全开下照旧查出

- **(a) `V11 = {}` ⇒ 与 TLA-8 定稿模块成对运行**：见 R9-4.0，全部逐值相同（D1 五对、`C11r_vo5_xsel`、`Gr11r_base`、`Pn11r_pin_base`、`L11r_latch_base`、`U11r_*`）。`WS10_i49_lit_n5`、`A10_add_twostep_fall_4` 的模块没有 v11 开关、字节与第八轮相同，未重跑。
- **(b) `V11` 全开重跑 TLA-8 A 组的代表配置**（`lists/08`，`D11a_*`；全部**穷尽成立**，另注者除外）：

| TLA-8 项 | 运行（不同状态数） | 量出 |
|---|---|---|
| 第 1 项（小届轮换带证明） | `D11a_1_stay_witok`（970 743）、`D11a_1_stay`（15 008 681）；届长 {7, 9}：`D11a_1_stay_e79`（4 149 074） | `now − t₀` 最大 23 d；**{7, 9} 时 25 d**（v10 为 23 d，O9-3） |
| 第 2 项（小届 → 129 成熟证明） | `D11a_2_forged129_sunset`（100 258）、`D11a_2_forged129_grad`（**43 598 037**） | — |
| 第 3 项（毕业做硬） | `D11a_3_forgedboot_sunh`（2 123 727）、`D11a_3_forgedboot`（**43 598 037**） | 小届 `approve` 悬垂最大 44 / 50 d（(A′) 的 51 天界，v10 为 25 d） |
| 第 6 项（顶替 P-i） | `D11a_6_cell_witok`（970 743）、`_cell_text`（15 008 681）、`_cell_mono`（672 864） | 23 d |
| 第 11 项（P-iii 须 D2 关窗） | `D11a_11b_d2open_nofoundation`（1 887 339）、`D11a_11b_d2closed_d2cap`（5 404 531）、`D11a_11_d2closed_twodomain`（15 008 681） | — |
| 第 12 项（D1 授权模型全集） | `D11a_12_h28_e35_a`（2 349 561）、`_h35_e35_b`（166 171）、`_h42_e35_a`（395 786）、`_h28_e56_cap`（645 985）、`_h35_e35_grad_cap`（8 472 431）、`_h35_e35_grad_b`（**33 767 432**） | I-48 (a)–(h) 的九条不变量 + `BootLatch` |
| 第 13 项（G-REC 全集） | `D11a_13_text`、`_cap`、`_regbug_d2honest`（各 15 008 681）、`_exit`（417 203）、`_coop_fast`（5 298）；届长 {7, 9}：`D11a_13_text_e79` 900 s 未跑完（1.17 亿，无违例，**有界**） | 23 d（{7, 9} 有界内 25 d） |

  第 10 项（执行时选记录、作废否决）= R9-4.3；第 14 项（悬垂界）= R9-4.6（51 天版）；第 4、5、7 项 = R9-4.7、R9-4.5、R9-4.9。
- **TLA-8 各项负控在 `V11` 全开下照旧查出**（14 条，`D11an_*`）：`_1_v9rotate_witok / _forged`、`_2_v9rotate_sunset`、`_3_v9rotate_forgedboot`、`_6_nodisp_mono`、`_6_pi_displaces`、`_11_nod2w_foundation`、`_12_nodl`、`_12_nolatch`（须配 `Cap129`，同第八轮）、`_13_rec_nod2`、`_13_rec_noself`、`_13_rule4`、`_13_rec_matured`、`_13_rec_displace_inwindow`。

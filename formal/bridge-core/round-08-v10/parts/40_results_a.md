### R8-4 逐项结果

状态数取自 `v10/results.log`（“不同状态数 / 深度 / 用时”见 R8-7）。“成立”一律指该配置内**穷尽**无违例；未跑完的写“有界”。A 组 D1 侧的正控都在 `V10 = ALL`（v10 合约全集）上跑，窗在第 14 天终止（另注者除外）、Working 每届界任取 {10, 129}、至第 84 天。

#### R8-4.0　A 组第 15 项：回归 —— **逐值相同**

- `CoreV10D1Auth`（`V10 = {}`）对第七轮定稿模块 `CoreV9D1Auth` 成对运行（同一常量），不同状态数逐对相同：`H2a_control_honest` 51 054、`text_prem_exit` 175 245、`text_prem_cap` 4 602 779、`text_coop_fast` 1 639、`roster_n10` 12 007、`auth_h28_e35_a` 1 042 531、`auth_h35_e35_grad_b` 9 679 503、`auth_h28_e56_cap` 1 795 880、`ovh_grad` 9 841 443；另 `text_prem` 1 491 869、`ovh_nocoop` 869 432 与 R7-7 相同。**定稿模块**（加完 `c129 / xblk` 等之后）在 `lists/07` 再成对跑一遍（`D10v2_* / D10r2_*`），仍逐对相同：`text_prem` 1 491 869、`text_prem_cap` 4 602 779、`H2a_control_honest` 51 054、`auth_h28_e35_a` 1 042 531、`roster_n10` 12 007、`nofreeze_short` 18 237 919；`D10r2_auth_h35_e35_grad_cap` **79 709 230**，与 R7-7 的 `D9_auth_h35_e35_grad_cap` 相同。说明：R7-7 里 17:07 之前的几行（如 `D9x_H2a_control_honest` 1 765 780）出自第七轮运行途中约简之前的模块版本，不能与定稿模块比，所以一律改用成对运行。
- `CoreV10WdSet2`（`JoinRule = "v9"`）：186 880 / 98 049 / 72 411，与 `CoreV9WdSet2` 的 `WS9x_M2_i49_lit_n5b / WS9h_lit_h2_b2 / WS9r2_h2_b2` 逐值相同（生成状态数也相同）。`CoreV10VetoCap`（`DevOn = FALSE`）：6 679 958 / 23 198 127，与 `C9r2_vo5_lag26_re47 / C9_vo5_recover2_newer` 相同。`CoreV10Add`（`AddPre = none`）：7 / 23 / 9，与 `A9x_* / A9o_*` 相同。
- 第七轮第 5 项（R8-H1）：`roster_n10` 一对与 `nofreeze_short` 一对（`lists/07`）。第 6、7、8 项与双层闸三条：模块无 v10 开关（v10 没有改它们依赖的规则），`lists/08` 从 `../v9`、`../v8` 原样取模块重跑代表配置，与 R7-7 逐值相同：重钉 `P10r_chain1_vl0 / chain2_vl0` 7 431 / 45 807；类计数 `M10r_v8_n129_hs30_a43` 2 568；类界 `K10r_strict_7_128 / d1_129` 8 357 / 130；双层闸 `U10r_dual_off / advE / advG` 339 / 687 / 687（三个负控照旧查出）。
- “全开时性质不变”：见下各项（第七轮性质在 `V10 = ALL` 上重查的是第 12、13、14 项与消息层全部配置）。

#### R8-4.1　第 1 项：小届轮换带证明（R9-H1 / N7-2）—— **改法有效；I-64 须带前提（N8-2）**

- **正控**（被俘获小届，`SmallCap`）：前提“自 t₀ 起 Working 保持 129”下 `InvRecoverReach`、`InvNoForgedBySmall` 成立——`D10_1_stay_witok`（见证链完好，至第 112 天，921 836）、`D10_1_stay`（见证链可断，2 580 887）、`D10_1_forged_small_mono`（Working 不回落，114 151）；量出的 `now − t₀` 最大值都是 **23 天**（文稿 24 d + 1）。第七轮的 43 步反例不再可达：小届写不进伪造记录（`InvNoForgedRecord`）。
- **真实届长 7–9 天可变**：`D10_1_stay_elen`（{7, 8, 9}）4 分钟未跑完（3 040 万个状态，无违例，**有界**）；缩小配置（{7, 9}，至第 70 天）**穷尽成立**：`D10_1_stay_e79`（被俘获小届，4 628 104）、`D10_13_text_e79`（见证链可断，**54 034 881**，340 s），`now − t₀` 最大仍 23 天。
- **I-64 原式（无前提）违例**：`D10_1_forged_small_witok`、`D10_1_forged_small`、`D10_6_cell_text_lit`（N8-2）。这不是第七轮的那条反例：格没有被占、`act[0]` 都是已提交记录。
- **负控**：v9 的 `rotate` 规则 + 其余 v10 规则 ⇒ `D10n_1_v9rotate_witok`（`InvRecoverReach` 带前提仍违例）、`D10n_1_v9rotate_forged`（`InvNoForgedRecord`）；v9 文本整体 ⇒ `D10r_x_H1_forged_small_witok`（`InvRecoverReachNoCell`，即第七轮 43 步反例）。

#### R8-4.2　第 2 项：小届 → 129 一律成熟证明（R9-H2 (a) / N7-1 (a)）—— **闭合**

`InvAuthHardCap`、`PG`、`InvNoForgedBySmall`：`D10_2_forged129_sunset`（107 472）、`D10_2_forged129_grad`（毕业任一届界锁存、至第 84 天，**31 624 007 个状态，穷尽**）、对照 `D10_2_control_honest`。负控（证明条件带 `¬hasAuth`）：`D10n_2_v9rotate_sunset`（`InvAuthHardCap`）、`D10n_2_v9rotate_grad`（`PG`）。

#### R8-4.3　第 3 项：毕业做硬（R9-H2 (b) / N7-1 (b)）—— **闭合**

`InvNoForgedRecord`、`InvNoForgedBySmall`、`InvGradHardAuth`（I-48 (g)）、`ovhF = 0`：`D10_3_forgedboot`（毕业 + 被俘获小届，31 624 007，**穷尽**——第七轮同配置只有有界测量）、`D10_3_forgedboot_sunh`（兜底高度第 28 天，1 189 848）。量出：窗真实终止后真实小届合约上仍有授权至多 **25 天**（天步长下“届龄 ≤ 26 d”）。负控：`D10n_3_v9rotate_forgedboot`（`ovhF > 26`，即“毕业后第 27 天起仍签出授权”）。

#### R8-4.4　第 4 项：重锚次序判据 + P-ii + 129 席届被俘获 —— **次序判据本身成立；P-ii 可达性按文稿违例（N8-1 = 复审 v10 R10-H1）**

- **次序判据**：`InvReanchorNotBlockedByK`、`InvNoRegress` 在“被俘获 129 席届纯签名写伪造小届记录（快照任取）”下成立，其后 P-iii 23 天内恢复（`D10_4_cap129_small_stay`，654 708）。P-ii 的隔离正控（D2 窗开 ⇒ P-iii 不介入；无死判据；真实届长恒 7 天；129 席届被俘获、按 7 天节拍纯签名写伪造记录）：`InvDevReach`（24 天内换回已提交记录）、`InvReanchorNotBlockedByK`、`InvNoRegress` 成立——`D10_4_dev_e7_isolated`（伪造 129 席记录，10 183 889）、`D10_4_dev_e7_isolated_fn`（伪造 10 / 129 席记录，**20 998 976**）。即：去掉死判据、届号不领先时，v10 的次序判据确实让 P-ii 走得通。
- **负控**：v9 判据 `k* ≥ act[0].k`、真实届长 {7, 9} ⇒ `InvReanchorNotBlockedByK` 违例（`D10n_4_v9order_e79`；隔离版 `D10n_4_v9order_e79_isolated`）。
- **P-ii 可达性 `InvDevReach` 在 v10 文本上违例**，两种成因，见 R8-4.15（复审 v10 的配置）与 N8-1。`lists/04` 里的 `D10_4_dev_e7_nodeadrule` 与 `D10x_R10H1b_k_leads_*` 三行是在“无死判据”的开关集上跑的，轨迹里挡住 P-ii 的是格内一份已执行不了的 P-iii（N7-3 变体），**不是**所问的机制，作废；以 `lists/07` 的隔离配置为准。

#### R8-4.5　第 5 项：P-iii 执行核“新于 `act[0]`”与 `vo` 容量（N7-4）—— **P-iii / P-i 成立；P-ii 入区违例（N8-3）**

- **正控**：`C10_vo5_xsel`（写入值 = 龄 2…25 天、新于头届的任一已提交届，即执行时选记录；**60 889 968 个状态，穷尽**）`InvVo` 成立、`voMax = 0`（没有带在期叫停的届项被挤出）。
- **负控**：无执行时复核 ⇒ `C10n_vo5_recover2`（即 `C9_vo5_recover2`）、`C10n_vo5_xsel_norecheck` 违例。
- **I-67 末句（三类重锚入区）**：加上 P-ii（写入成熟头记录、不要求新于头届）⇒ `C10_vo5_dev` **违例**（6 步，N8-3）；与成熟状态落后多少无关：写入值限为龄 ≤ 6 / 13 / 20 / 21 天的四个配置都违例（`C10o_vo5_dev_lag*`）。

#### R8-4.6　第 6 项：P-ii / P-iii 顶替 P-i（R9-M1 / N7-3）—— **闭合**

`InvRecoverReach`（带前提）：`D10_6_cell_witok`（921 836）、`D10_6_cell_text`（见证链可断，2 580 887）、`D10_6_cell_mono`（114 151）；对手随时可提 P-i、可清死提案。负控：无顶替 ⇒ `D10n_6_nodisp_mono` 违例（R9-M1 的“Working 保持 129、见证链已断”形态；`D10n_6_nodisp_witok` 在带前提的性质下成立——第七轮那条 58 步轨迹靠 Working 回落，落在前提之外）；“P-i 可顶替 P-iii”⇒ `D10n_6_pi_displaces` 违例（对手反复顶替）。

#### R8-4.7　第 7 项：死提案清除（N7-3 变体）—— **P-i / P-iii 的判据成立；P-ii 的判据违例（N8-1）**

- **正控**：`InvRecoverReach`、`InvDeadClearSafe`、`InvNoResurrect`、`InvWriteFresh`、`InvNoRegress`：`D10_7_cell_ownrec`、`D10_7_cell_ownrec_cap`（各 2 580 887）；“授权恢复后再失去”在 Working 任取 {10, 129} 的每个配置里都可达。P-i 的判据（链未超龄）在模型里不可达为真（超龄的链只能经重锚变年轻，而重锚执行即清格 / 顶替）；P-iii 的 `authGen` 判据成立后其执行条件恒假，清除不丢失可执行提案。
- **负控**：死判据改“此刻 `hasAuth ∧ ¬超龄`”⇒ `InvNoResurrect`、`InvDeadClearSafe` 违例（`D10n_7_dead_now`、`D10n_7_dead_now_safe`）。“无清除”：在 v10 的执行时选记录下，格里那份旧 P-iii 仍可拿新记录执行，所以去掉死判据并不复现 N7-3 变体（`D10n_7_nodead_ownrec` 成立）；复现须同时回到 v9 的固定提案记录（`D10n_7_nodead_fixedrec` 违例）。顺带的对照：“固定记录 + N7-4 复核 + 死判据”三者并用时，旧提案既执行不了（不新于 `act[0]`）又不满足死判据（`authGen` 未变），照样占格（`D10o_7_fixedrec_dead` 违例）——v10 靠执行时选记录化解这一点；没有更新的 129 席记录时它仍占格到过期（N8-2 末段）。
- **P-ii**：`InvDeadClearSafe` 违例（`D10x_R10H1a_deadsafe`），清除被滥用（`D10x_R10H1a_cancel_live_pii`）——N8-1。

#### R8-4.8　第 8 项：`STOP_JOIN` 并集门限与少数不续期（R9-M2 / N7-6；RESUME-7）—— **闭合**

N = 5（3 诚实 + 2 对手，`T_stop` = 2）与 N = 7（4 + 3，`T_stop` = 3），文稿字面读法（集内席位不再签并入）。

| 配置 | 结果 |
|---|---|
| 迟到席并入 / 不被搁浅 / 少数不续期（`WS10_M2_latejoin_q` 921 934、`WS10_M2_stranded_q` 83 473） | `InvJoinReach10`、`InvNewNotStrandedQ`、`InvNoMinorityExtend` 成立 |
| I-49 与第七轮第 1 项全套（`WS10_i49_lit_n5` 814 785 含迟到席、`_n5b` 214 875、`WS10_i49_n5_t5` 210 254；**N = 7**：`WS10_lit_n7_t4_nolag` 317 059、含迟到席 `WS10_lit_n7_late_t4` 1 537 748） | `InvNoAdvEnd`、`InvTolerant`、`InvNoReplay(V)`、`InvNoRejoin`、`InvNoHarm`、`InvNoStaleVoid`、`InvNoHoard`、`InvBanned`、`InvQuorumV8`、`InvJoinBound`、`InvNoMinorityExtend`、`InvJoinReach10(T)` 成立 |
| 第七轮第 2 项各配置（`WS10h_lit_h1_b1`、`_h2_b2`、`WS10h_lit_late_h2_b2` 1 395 426、`WS10h_h2_b2`；原因任意：`WS10a_lit_h2_free`、`WS10a_lit_late_h2_free` 1 887 130） | `InvNoStaleVoid`（前提式）、`InvJoinBound`、`InvRelease`、`InvNoStaleAlpha`、`InvNoReplay(V)`、`InvNoMinorityExtend` 成立；残余 (γ) 照旧（`WS10g_lit_h2_b3` 违例 = 文稿残余） |
| 负控 | v9 `|S| ≥ T_stop` ⇒ `InvJoinReach10` 违例（`WS10n_v9join_latejoin_q`）；并集门限但少数也续期 ⇒ `InvNoMinorityExtend` 违例（`WS10n_ext_minority`）；无 RESUME-7 ⇒ `InvNewNotStrandedQ` 违例（`WS10n_noR7_stranded`）；无 RESUME-5、`EmptyWd = revert` 两个旧负控照旧查出 |

观察（O8-1，不判违例）：实例在撤回后“低于门限继续在期”（情形 i′）时，并集条件要求一次并入把 `|stopSet ∪ S|` 抬回 `T_stop`，单个迟到席并不进去——`T_stop` = 3 的 N = 7 里不可达（`WS10o_join_below_n7` 成立），人为取 `T_stop` = 4 时可达（`WS10o_join_below_T4`）。真实 D1（`T_stop` = 44）在 i′ 状态下 `stopCount` 可低到 22，迟到席须凑够 `44 − stopCount` 人同笔并入；与 v8 相同，不是 v10 引入的。类计数模型（真实规模）未按 v10 并入重写（文稿：效果与 v8 并入相同；对手的并入能力在 v10 下多出“少于 `T_stop` 人的并入”，消息层 N = 5 / 7 的 I-49 全套成立，真实规模未查，R8-6）。

#### R8-4.9　第 9 项：`ADD(s)` 须新片 D1 可授权（R9-M3 (a) / N7-7）—— **闭合**

`AddKeepsGov`、`AddNewHasAuth`：一步模型 `A10_add_after_end`（2 片）、`_3`（3 片）；提案 / 执行两步、其间窗可终止、新片与已登记片 Working 可变 `A10_add_twostep_3`、`A10_add_twostep_fall_4`（4 片，562 个状态）。负控：无前置 ⇒ `A10n_v9_add_after_end`（3 步反例复现）、`_3`；只在提案时核 ⇒ `A10n_add_prop_only`、`_gov` 违例（执行时重核是必要的）。

#### R8-4.10　第 10 项：恢复重锚执行时选记录（R9-M3 (b) / N7-7）—— **闭合（Working 保持 129）；执行者可择优（复审 v10 R10-M1，N8-5）**

- **正控**（见证链可断、至第 98 天、Working 保持 129）：k 次被作废的否决后仍恢复，`InvRecoverReachVeto`、`InvWriteFresh`、`InvNoRegress` 成立；量出的 `now − t₀` 最大值：

| 否决次数 k | 作废当天完成 | 作废晚 1 天（12 h 取整） |
|---|---|---|
| 1 | 26 d（`D10_10_veto1_lat0_mono`） | 27 d |
| 2 | 29 d | 31 d |
| 3 | 32 d（4 738 047 个状态） | 35 d（6 073 598） |

即 t₀ + 23 d + k × (3 d + 作废时延)，与文稿式一致。提案后 Working 可回落的配置：`D10_10_veto2_lat1_fallback` 5.5 分钟未跑完（4 830 万个状态，无违例，**有界**），缩小配置 `D10_10_veto1_lat1_fallback`（1 次否决、作废晚 1 天、至第 77 天，2 017 442）在前提 `T0Stay` 下穷尽成立，最大 27 天。
- **负控**：固定写入提案记录（v9 规则 + N7-4 复核）⇒ 一次作废否决即错过（`D10n_10_fixedrec_veto1`，`traces/C1-10_neg_…`）；无否决时同规则成立（`D10r_10_fixedrec_veto0`）。

#### R8-4.11　第 11 项：P-iii 须 D2 关窗（R9-M4）—— **按附录口径成立；同一伪造名册另有不经 P-iii 的路（N8-4 = 复审 v10 R10-M4）**

- **正控**：`InvRecoverNoFoundation`（I-70）、`InvRecoverTwoDomain`：D2 窗关、锚登记 final 读口可出错（`D10_11_d2closed_twodomain`，795 306）。“D2 窗开 ∧ D2 被俘获 ∧ 小 Working 伪造 129 席名册”的两个大配置（至第 70 天、见证链可断）未跑完（`D10_11_d2open_nofoundation` 7 860 万个状态、`D10_11_d2closed_d2cap` 2 040 万，无违例，**有界**）；缩小配置（至第 49 / 42 天）穷尽成立：`D10_11b_d2open_nofoundation`（1 847 038）、见证链可断的 `_wb`（3 369 791）、`D10_11b_d2closed_d2cap`（5 363 585）。
- **负控**：去掉前置 ⇒ D2 窗开时 P-iii 被接受（`D10n_11_nod2w_foundation`，`InvRecoverNoFoundation`）、伪造名册经 P-iii 取得授权（`D10n_11_nod2w_forged_roster`）。
- **但**同一份伪造名册在 **v10 全集**下经“带成熟证明的 `rotate`”照样写入：`D10x_R10M4_rotate_d2open`（D2 窗开，10 步以内）——见 R8-4.15 与 N8-4。

#### R8-4.12　第 12 项：D1 授权模型全集（v10 规则）—— **闭合**

`InvAuthBound`、`InvNoReEnable`、`InvChainAlive`、`InvNoTransientEnd`、`InvNoPostEndSmallTo129`、`BootLatch`、`InvAuthHardCap`、`InvNoForgedBySmall`、`InvGradHardAuth`（即 I-48 (a)–(h)），天步长至第 70 天：兜底高度与 `BOOT_SUNSET_ETH` 三种先后（第 28 / 35 / 42 天对第 35 天）× Working {6, 10, 129} 或 {7, 128, 129}，带 / 不带毕业，被俘获小届——**全部穷尽成立**：`D10_12_h28_e35_a` 1 730 776、`_b` 820 266、`_grad_a` **68 577 446**（411 s）、`_grad_cap` 8 588 053；`h35`：403 873 / 171 128 / **69 145 198** / 8 639 520；`h42`：403 873 / 171 128 / **69 935 628** / 8 714 491；`D10_12_h35_e35_grad_b` 32 847 056；`D10_12_h28_e56_cap` 376 980。（`h35` 与 `h42` 的两个无毕业配置状态数相同：`BOOT_SUNSET_ETH` 先到之后，届记录的 `d1Boot` 位在 v10 规则下不再影响任何可达行为，两个状态图同构。）被俘获配置比第七轮小一个量级（小届写不进伪造记录）。负控：TLA-7 的五个在 v9 文本（`V10 = {}`）上全部复现（`D10n_12_v8wc_dropstuck / _transient / _nolatch / _nodl / _noproof`）；v10 全集下 `nodl` 仍被查出（`D10n_12_nodl_v10`），`nolatch` 须配“129 席届被俘获”才可达（`D10n_12_nolatch_v10`：小届自己已写不出 `d1Boot = 1` 的伪造记录）。

#### R8-4.13　第 13 项：G-REC 全集（v10 规则，无前提幽灵量）—— **带“Working 保持 129”前提成立；五个负控全部复现**

- **正控**（`InvRecoverReach`、`InvRecoverTwoDomain`、`InvRecoverNoDisplace`、`InvRecoverNoFoundation`、`InvDeadClearSafe`、`InvNoResurrect`、`InvWriteFresh`、`InvNoRegress`）：见证链可断 `D10_13_text`（2 580 887）、`Vault` 可退出 `D10_13_exit`（445 933，= `InvRecoverAfterExit`）、小届被俘获 `D10_13_cap`、final 读口可出错而 D2 诚实 `D10_13_regbug_d2honest`；`now − t₀` 最大 23 天。见证链完好且小届配合时 t₀ + 3 天（`D10_13_coop_fast`：`InvRecoverFast` 与**无前提**的 `InvRecoverReach` 都成立）。D2 窗开（P-iii 不可用）、见证链可断：恢复只剩路径 (i) / (iii)，无上界（`D10_13_d2open_paths` 量到 70 天 = 时域上限）——文稿已披露的代价。
- **负控**：无 D2 联署 ⇒ `D10n_13_rec_nod2`；无自证 ⇒ `D10n_13_rec_noself`；v8 规则 4 ⇒ `D10n_13_rule4`；恢复读成熟证明 ⇒ `D10n_13_rec_matured`，四个都违例。**不要求 `¬hasAuth`（`rec_displace`）在窗第 14 天终止的配置里不违例**（`D10n_13_rec_displace` 穷尽成立，3 550 768）：v10 的 `authGen` 判据与“写入值新于 `act[0]`”已经把“顶替有授权且未超龄的 `act[0]`”挡掉大半，只剩“窗内有授权的小届”一种；长窗配置（窗到第 70 天）`D10n_13_rec_displace_inwindow` 违例，第五个负控也复现。

#### R8-4.14　第 14 项：悬垂界对一切小届 —— **闭合；配合时 7 天应读作 7 d + `T_PEND`**

被俘获小届：`OvhC ≤ 25`、`ovhF = 0`、`InvGradHardAuth`、`InvNoForgedBySmall`——`D10_14_ovh_cap`（2 692 318）、`D10_14_ovh_cap_bound25`、毕业触发的 `D10_14_ovh_grad_cap`（**31 088 861，穷尽**）；不守 CRV-NODE-10 的真实小届 25 天（`D10_14_ovh_nocoop`）。负控：`≤ 24` 违例（`D10n_14_ovh_bound24`）；v9 `rotate` 规则下被俘获小届 `ovhF > 0`（`D10n_14_v9rotate_ovhF`）。**观察（O8-2）**：守 CRV-NODE-10 / 12 的诚实小届，合约上的悬垂由第七轮的 6 天变为 **8 天**（`D10_14_ovh_coop`；`≤ 7` 违例 `D10o_14_ovh_coop_bound7`、`≤ 9` 成立）——v10 下轮换到下一条记录须等其 final（`T_PEND` 2 天）；这期间诚实小届按 CRV-NODE-10 不签授权（实际签出的悬垂为 0），文稿“约 7 天”宜写“约 7 天 + `T_PEND`”。

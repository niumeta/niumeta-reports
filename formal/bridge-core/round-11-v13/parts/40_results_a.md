### R11-4 逐项结果

状态数取自 `v13/results.log`（“不同状态数 / 深度 / 用时 / 线程”见 R11-7）。“成立”一律指该配置内**穷尽**无违例；未跑完的写“有界”。D1 侧正控除另注外都在 v13 文稿档上跑：`V10 = ALL(P) ∧ V11 = ALL ∧ V12 = ALL ∧ V13 = ALL`、`CMP = lt`、`TS = nonstrict`、`D2Reuse = FALSE`、`Mode ∋ d2_final`（`TEXT=1`）；由第十轮运行重放的（`rg13.sh`）沿用该次运行的常量、只覆盖写明的那几个。

#### R11-4.0　回归：`V13 = {} ∧ C13 = {}` = 第十轮定稿模块 —— **逐值相同（不同状态数与生成状态数都相同）；小规模上状态图逐边相同**

- **成对重放 24 条**（只取第十轮里用定稿 `CoreV12D1Auth.tla` 跑的运行，名单 `v12_final_module_runs.txt`，271 条里 160 条）：
  - `V12 = {}` 的 `D12f_*` 八条（R10-4.0 的那一组）：`D13f_text_prem` 1 491 869、`D13f_13_text` 2 580 887、`D13f_14_ovh_cap` 2 692 318、`D13f_4_hold_forged_small` 15 679 171、`D13f_1_pgen_isolated` **18 134 266**、`D13f_3_xhead_veto3_lat1_mono` 33 483 400、`D13f_7b_dev_e7` 42 209 876、`D13f_9_pii_then_piii` 48 068 138。
  - v12 文稿档（`V12 = ALL`，各带第十轮的一种新常量）十六条：`D13g_5_xhead_fallback` 189 525、`_5_fallback_pc1f` 197 803、`_5_stay_e79` 4 052 698、`_5_stay_e7` 13 097 801、`_5a_latest_e5_1` 20 079 103、`_5_xhead_veto2_lat1_mono` 19 828 257、`_4d_hold_forged_small` 13 764 626、`_4d_hold_stay_23d` 13 097 801、`_4d_gap_held12` 1 433 893、`D13go_4d_hold_veto1` 8 804 249、`D13g_9_nostop_t63` 9 811 679、`D13gb_6_ovh_cap` 3 511 134、`_6_regout_window` 244 282、`_6_ovh_grad_cap` 42 558 832、`D13gc_a13_text_nodisp_track`（候选 `NoDispPi = TRUE` 原值）13 530 216、`D13g_1b_e79_mono_t63` **41 308 352**。
  - `cmp13.py`：24 对不同状态数、结果、追踪量全部相同；在定稿的 `CoreV13D1Auth.tla` 上跑的各条（含重跑的前六条，见下）**生成状态数也逐对相同**（例：`D13f_7b_dev_e7` 316 450 161、`D13f_1_pgen_isolated` 118 722 549）。
- **状态图逐边比对**（小规模，`runs/Xdot12 / Xdot13`，30 天时域、v12 文稿档）：两模块各导出状态图，去掉第十一轮变量后 1 570 个节点的标签集合相同、4 013 条不同的边相同、自环 667 条相同。
- **本轮中途两次重生成 `CoreV13D1Auth.tla`**（都只动本轮新增的部分，旧文本留作 `CoreV13D1Auth.before_*.tla`）：(i) 加 `Mode` 值 `nd_lit`；(ii) 把五处新增守卫写成布尔**值**（`(…) = TRUE`）——TLC 在动作里把析取的每个为真的分支各算一条后继，初版的 `KeyOK`（四项析取）使 `Approve` 的重复后继成倍增加（`D13f_1_pgen_isolated` 生成 3.36 亿对 1.19 亿，不同状态数不变、用时 2.1 倍）；改写后生成状态数与第十轮逐值相同。`lists/10` 里在 (ii) 之前跑的六条在 `lists/12` 用定稿模块重跑，上面列的是重跑值。
- **`CoreV13BKey` 对 `CoreV12BKey`**：取 `U14 = BB = 53`、只留块头时间一支（= D2-15 v12 的“取晚者 + 53 天”）时不同状态数与第十轮相同——见 R11-4.5。`CoreV13Latch`（C.2 第 9 项）、`CoreV12BKeyR`（C.2 第 10 项）的中性值回归见各节。

#### R11-4.0a　VIEW 约简（为 C.1 第 1 项 (b) 所加）—— **在七个小规模配置上与全状态图逐一比对相同；已穷尽配置上结论与量出值相同；负控照旧查出**

第十轮在 C.1 第 1 项 (b) 上只拿到有界结果，原因是状态数（{7, 9} 不加前提 63 天 > 2.12 亿）。本轮先核一种**不改变可达行为**的约简，再用它重跑。

- **约简是什么**：TLC 的 `VIEW`——把“只差在若干幽灵量上”的状态当成同一个。隐去的 41 个变量（共 87 个，留 46 个）是只被自己的更新式（或另一个被隐去的幽灵量）读到的记录量：`smallDl, t0, ovh, ovhF, badAuth, reen, lateForged, gBad, everEnd, rej, noform, transEnd, pure129, displaced, recForged, recNoSelf, recNoD2, recOpen, regress, staleW, minLeft, xOther, fSmall, blkA, blkR, blkK, xblk, npd, ovhA, minLeftH, bgap, bgapH, agedR, lcs, fx, hE, bgapE, pidis, pidA, fbOld, apxLate`。它们不出现在任何动作的守卫里，也不进任何留在视图里的变量的更新式（对模块全文逐变量机械扫描：除 `Init` 外的读取处只有 `t0` 自己的更新、`everEnd → badAuth′ / reen′`、`hE → bgapE′`，都在隐去集合内）。所以隐去它们不改变其余变量的可达取值；被查的性质只许读视图内的变量（`InvDevReach`、`InvNoFalseDev`、`InvNoAdvClear`、`InvDeadClearSafe`、`InvNoResurrect`、`PEp2 / PEpL`；量出用只读 `devT0` 的 `TrackDevV`；查 `InvDevTotal` 的那一条把 `lcs` 放回视图）。`TypeOK`、`TrackDev`（读 `npd`）不在 VIEW 运行里用。
- **V1　小规模逐一比对**（`vw.py`：全状态图与 VIEW 运行各导出全部状态，投影到视图变量后比较两个集合）：

| 配置 | 全状态图 | 投影数 | VIEW 运行 | 两集合 |
|---|---|---|---|---|
| `V13_v1a`：{7, 9}、隔离、至第 28 天 | 383 937 | 44 768 | 44 768 | 相同 |
| `V13_v1d`：恒 7 天、伪造 10 / 129 席、`CapTo = 20`、P-iii 可介入、至第 30 天 | 204 766 | 23 267 | 23 267 | 相同 |
| `V13_v1f`：时间锁与过期缩到 5 天（P-ii 在时域内**执行**）、至第 27 天 | 10 181 | 1 825 | 1 825 | 相同 |
| `V13_v1g`：同上、非隔离、`TP = 1`、至第 25 天 | 8 420 | 1 720 | 1 720 | 相同 |
| `V13_v1j`：`LagX = 1`、至第 24 天 | 58 855 | 9 575 | 9 575 | 相同 |
| `V13_v1k`：`LagX = 2`、至第 22 天 | 31 096 | 7 288 | 7 288 | 相同 |
| `V13_v1l`：`LagX = 1`、时间锁 5 天、至第 26 天 | 52 775 | 9 831 | 9 831 | 相同 |

  （`V13_v1e` 误带了不含 `LagX` 的 `PEp2`，两次运行都停在这条预期的违例上，比的是两张残图，**不作数**；`V13_v1b / v1c` 全图 188 万 / 873 万、`V13_v1h` 4 855 万未完，按规模不导出。）
- **V2　第十轮已穷尽的配置**：`D12_1b_e79_mono_t63`（41 308 352）在 VIEW 下 `V13_v2_e79_mono_t63` **1 913 490 个状态**（27 s）穷尽成立，背离至换回最大 24 天，与全图相同——约简 21.6 倍。
- **V3　负控在 VIEW 下照旧查出**：`DEVB = 23`（紧一天）⇒ `InvDevReach`（`V13n_v3_devb23`）；`PEp1`（`V13n_v3_pep1`）；`CMP = le` ⇒ `InvNoFalseDev`（`V13n_v3_le`）；`pgen_all` ⇒ `InvNoAdvClear` 与 `InvDevReach`（`V13n_v3_pgen_all / _devreach`）。
- **用法与口径**：下文凡名字以 `V13_` 起头的 D1 运行都是“同一配置 + VIEW”，写“穷尽（VIEW）”。它们与全图运行的差别只在被隐去的记录量，不在规则；附录要的“原样”全图运行另跑（R11-4.1），两者并列给出。

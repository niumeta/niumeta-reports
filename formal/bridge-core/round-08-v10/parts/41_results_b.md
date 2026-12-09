#### R8-4.15　联合复审 v10 §6 的配置（协调方 20:06 追加；在 v10 文本上复现，模型不含改法）

| 复审项 | 运行 | 结果 | 轨迹 |
|---|---|---|---|
| R10-H1 (a) 被俘获 129 席届轮换一次后 `cancelChainOp` 清掉活的 P-ii | `D10x_R10H1a_cancel_live_pii`（`InvDevReach`）、`D10x_R10H1a_deadsafe`（`InvDeadClearSafe`）、`D10x_R10H1a_xhash`；隔离版 `D10x_R10H1a_isolated` | **复现** | `traces/N8-1_R10-H1a_*.txt`（两份） |
| R10-H1 (b) 伪造 k 领先成熟头记录时 P-ii 提不进去 | `D10x_R10H1b_isolated_e9 / _e79`（`InvDevReach`，24 天界；最短反例只是“提案被推迟 4 天、第 25 天才执行”）；`D10x_R10H1b_isolated_e9_devb45`（45 天内换不回，556 万个状态处违例）、`D10x_R10H1b_isolated_e9_never`（伪造届在位 60 天而 P-ii 始终提不进去）；对照：真实届长恒 7 天时 24 天界成立（`D10_4_dev_e7_isolated*`）；`lists/04` 的同名非隔离版作废（R8-4.4） | **复现** | `traces/N8-1_R10-H1b_*.txt` |
| R10-M1 P-iii 执行时在至多 4 条候选中择优 | `D10x_R10M1_pick_oldest`（剩余届龄 < 17 d）、`_four_candidates`（4 条可选）、`_left_measure`（写入龄最大 25 d）、`_not_the_approved_record` | **复现** | `traces/R10-M1_*.txt` |
| R10-M4 Working 名册不受约束时伪造 129 席名册 | `D10x_R10M4_rotate_d2open`（经带成熟证明的 `rotate`，D2 窗开）、`_honest_d2_rotate / _hardcap / _piii`（诚实 D2 不核名册） | **复现** | `traces/R10-M4_*.txt`（两份） |
| R10-M5 (a)(b) 锁存前自成门限的冲突举证、锁存后宇宙缩小 | `L10x_R10M5a_prelatch_conflict_stop`、`L10x_R10M5b_postlatch_small_block` | **复现** | `traces/R10-M5*.txt` |
| R10-L2 后继钥轮“发牌已截止、尚未定稿” | `Pn10x_R10L2_dealt_not_final`；基线内不可达 `Pn10o_R10L2_baseline` | **复现**（须该方在后继轮过半） | `traces/R10-L2_*.txt` |
| R10-L1 48 窗 | `stats10.out` | 48（文稿约 52） | — |

#### R8-4.16　B 组第 16、24 项：复核层单向锁存 —— **所查性质成立；两处残余复现（N8-6）**

缩小常量（基金会 4 席、`LN` = 8、`RUN` = 2 / 3、净增 1 / 窗）。

- **正控**：`InvLatchMonotone`、`InvLatchNeedsRun`、`InvPreLatchNoBlock`、`InvPostLatchDual`、`InvDualGateLatched`、（专家层诚实时）`InvNoForged`：`L10_latch_base`（1 502）、宇宙可缩小 `L10_latch_shrink`（3 165）、专家层被俘获 `L10_latch_advE`（4 858；锁存后伪造摘要被消费 ⇒ 对手身份自达复核门限，即两层同破）、`RUN = 3` `L10_latch_run3`；锁存可达（`L10p_latch_reachable`）。换库继承：`InvLatchMonotone` 含 `Replace` 步。
- **负控**：自创世合取（v9）⇒ `InvPreLatchNoBlock` 违例（`L10n_v9_from_genesis`：4 席之外 2 个弃签身份，即“24 席之外 12 个”）；规模达标即锁 ⇒ `InvLatchNeedsRun` 违例且锁存后立即不成熟（`L10n_size_only`、`L10n_size_only_block`）；换库不继承 ⇒ `InvLatchMonotone` 违例（`L10n_b_inherit_drop`）；锁存可清除 ⇒ 违例（`L10n_c_clearable`，`lists/12`：须宇宙可缩小才清得掉——宇宙只增时计数不会断，`L10n_b_clearable` 成立；`lists/06` 的同名两行没有查到性质，作废）。合取的固有代价照旧：锁存后对手身份占到 `n − T*(n) + 1` 即可弃签挡放款（`L10o_b_block_after_latch` 可达）。
- **第 24 项（净增上限）**：`L10_24b_fill_slow`（宇宙到 `LN` ≥ 4 窗、锁存 ≥ 第 5 窗，成立）；再紧一窗即违例（`L10n_24b_one_earlier`）；无净增上限 ⇒ 宇宙一窗灌满（`L10n_24b_nocap_fill` 违例）。真实常量下 24 → 563 为 **48 窗**（N8-8）。`InvDrawFrozen`（抽样冻结）与钥龄、`Draining` 剔除的细节未建。
- **复审 v10 R10-M5**：(a) `L10x_R10M5a_prelatch_conflict_stop`——锁存前对手身份自成门限（缩小：4 席之外 9 个，n = 13、T = 9），对诚实专家摘要签一份内容不同的复核 ⇒ 证据型停止。对照：把锁存前的冲突改为只告警时该状态不可达（`L10o_R10M5a_warn_only`；这是文稿所列的另一口径，只用来确认停止确由“锁存前冲突置停”一条引起，**不是**对任何改法的验证）。(b) `L10x_R10M5b_postlatch_small_block`——锁存后诚实守卫者流失、宇宙回落到 `LN` 以下，少数身份弃签即挡全部放款，锁存不可清。

#### R8-4.17　B 组第 17 项：毕业交叉核段尾 `grad_height`（N7-5）—— **N7-5 消除；对伪造毕业位的纵深变弱（N8-7）**

- **回归**：`Gr10r_base`（`CrossMode = "v9"`）2 999 650，与 `Gr9_base` 逐值相同（定稿模块 `Gr10r2_base` 同）。
- **正控**（`CrossMode = "v10"`）：`InvFlipNotBlockedByLaterBad` 与第七轮第 11 / 12 项全部性质成立——`Gr10_base`（2 851 745）、新片 `Gr10_newshard`（2 058 013）；`Grad` 可达（`Gr10p_grad`）。段尾版 `InvGradCross10 / InvGradCrossSeg`（翻档 ⇒ L3 位为真 ∧ 段内无亲见不合格窗）：大配置 `Gr10_cross_segment` 420 s 未跑完（1 225 万个状态，无违例，**有界**），缩小配置 `Gr10_cross_segment_s`（至 11 步、n ∈ {9, 262}）**穷尽成立**（4 690 375）。
- **负控**：v9 交叉核 ⇒ `InvFlipNotBlockedByLaterBad` 违例（`Gr10n_v9cross_laterbad`、`_newshard`，即 N7-5）。“完全不核 `lastBadW`”：毕业位为真时段内各窗本就合格、亲见的不合格窗不可能落在段内，所以该变异**只在毕业位被伪造时**才有区别（`Gr10n_nolastbad_forged_seg2` 违例，`lists/12`；`lists/09` 的 `Gr10n_nolastbad_forged_seg` 把伪造的 `W_g` 固定成了 0，段为空，作废）。`lists/06` 的 `Gr10n_nolastbad_forged`、`Gr10o_v10_forged_segment` 两行查的是 `InvGradCross10`，在 `ForgePV` 下任何伪造翻档都违例，不说明问题，作废。
- **观察（N8-7）**：伪造的毕业位在“最近 G 窗内装入过不合格窗”时，v9 式翻不了档（缩小配置 `Gr10o_v9_forged_cleanG_s` 穷尽成立，3 783 481；大配置有界无违例；按构造成立），v10 式翻得了（`Gr10o_v10_forged_cleanG` 违例，`traces/N8-7_forged_graduation_bit_…txt`）；v10 式下连“所称段内有亲见不合格窗”也照翻（`Gr10o_v10_forged_seg` 违例，`traces/N8-7_forged_bit_flips_…txt`：`lastBadW` 只存最近一条，段内那条被其后一条盖掉）。

#### R8-4.18　B 组第 19、20、22 项

- **第 19 项（方案 C + D4-25）—— 成立**：`CoreV10Stale`，天步长、真实常量（至第 90 天，热库可在任一天停付）。`InvStaleExitReach`（热库停付且叶未付未作废 ⇒ 叶过期 + 7 d + 35 d 时退出已可达；天步长下早一天，`S10n_exit_one_day_earlier` 亦成立）、`InvNoMutualWait`（举证冻结期间装集与 CRV 证明照常）、`InvVoidNoFalseStale`（健康热库在宽限内作废过期叶则不触发举证：作废时延 0 与恰 7 天，`S10_stale_base`、`S10_stale_voidlag7`）。负控：作废晚于宽限 1 天 ⇒ 误举证（`S10n_stale_voidlag8`）；举证冻结内部成熟 ⇒ 互等复现（`S10n_freeze_all`）。模型是一条时间线上的算术，不含两层集的装入细节。
- **第 20 项（退出后换库可达）—— 成立（抽象）**：`Vault` 可在任一天退出时 `InvRecoverReach`（带前提）成立（`D10_13_exit`），其后“D1 有授权 ⇒ 换库提案可提”（`D10_20b_replace_after_exit`，2 859 220）、换库完成可达（`D10p_20_replace_reachable`）；v8 规则 4 ⇒ 恢复不可达、换库提不进去（`D10n_13_rule4`、`D10n_20b_rule4`）。`lists/05` 的 `D10_20_replace_after_exit` 违例是性质写在了紧迫步之前的瞬态上，作废。付款读面不变（I-38）在模型里是构造（退出后只有治理读面前进），不是机检结论。
- **第 22 项（侧树）—— 所查三条成立（缩小实例）**：`InvSideTotal`、`InvSelfAuditCatches`、`InvKeyOneWindow`：2 个诚实账户 + 1 个对手账户、1 个桶（`Sd10b_2hon_1tag` 4 616；金额到 2 的 `_amax2` 30 645）、1 个诚实账户、2 个桶（`Sd10b_1hon_2tags` 156 688）、3 个诚实账户（`Sd10b_3hon_1tag` 5 136），对手对每片叶、额外叶与 PV 总量任取。负控：无金额解码检查（负数）⇒ `InvSideTotal` 违例（`Sd10nb_negative_amount`）；自审只在余额变动时触发 ⇒ 只动侧树的再分配不被发现（`Sd10n_audit_onchange`，R9-L1 复现）；永久键 ⇒ `InvKeyOneWindow` 违例（`Sd10n_perm_keys`）。`lists/06` 的两个正控规模估错（> 10¹⁰ 条迁移），按 PID 停止，只有有界行。“根等于状态根下的侧树根记录”在模型里是构造；整窗供数的带宽不在模型内（C.5）。

#### R8-4.19　B 组第 23 项：信标钉高（v2.8 §4.6 / §8.5 第 10 条）—— **所查性质成立**

`CoreV10Pin`（4 名持钥成员、门限 3、对手 2 名可永不交份额）：`InvPinnedUnique`、`InvShelveBounded`（读者对一个钉高至多等 7 窗）、`InvRerollUnknown`、`InvWithholdNoSlash`、`InvPinExitBounded`（退出至多顺延到上界）、`InvHonestExitFree`（已交份额的成员不被扣）、`InvWithholdComplete`——`Pn10_pin_base`（3 217）、诚实成员份额丢失 `Pn10_pin_lost`、后继轮早已定稿 / 恰在弃置后定稿 `Pn10_pin_fin_early / _fin_just_after`。负控：v2.7（无搁置上限）⇒ 永久搁置（`Pn10n_v27_no_shelve`）；后继取已定稿钥轮 ⇒ 对手可择值（`Pn10n_succ_final`）；v2.6 无界顺延（`Pn10n_v26_exit`）；怠工记录进罚没（`Pn10n_slash`）。**O8-4（= 复审 v10 R10-L2）**：后继轮“发牌已截止、尚未定稿”且对手在该轮过半时 `InvRerollUnknown` 违例（`Pn10x_R10L2_dealt_not_final`）；基线内（对手不过半）不可达（`Pn10o_R10L2_baseline`）。`InvRerollUnknown` 与 `InvWithholdNoSlash` 在这个小模型里基本是规则的直接转写，负控说明性质有判别力，不是独立的机检发现；`sunset(r)` 三支单调（C.2 第 25 项）未做。

#### R8-4.20　B 组第 18、21 项

- **第 18 项（双层见证闸其余性质）—— 只做了与锁存相接的部分**：第七轮三条（`InvDualGate / InvSetTtlPair / InvNoFrozenDual`）与三个负控在 `lists/08` 重跑（`U10r_* / U10n_*`）；锁存后的合取、锁存前后的冲突举证“只停不挪”（冲突当窗不成熟、无伪造摘要被消费）在 `CoreV10Latch` 里成立。`InvSetCustodyG`、`InvUnbondG`、`InvExonerateG`、`InvNoNewLeverG`、`InvIndexAppendOnly / InvDrawFrozen`、`InvAdvanceOrder`、冷启动收紧位**未做**（`InvNoNewLeverG` 在锁存前按 R10-M5 (a) 不成立）。
- **第 21 项（额度算术、`G2 / liftBoot`、多片；`T8_*` 的 v10 口径重跑）—— 未做**。

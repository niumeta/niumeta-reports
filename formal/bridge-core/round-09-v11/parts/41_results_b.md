#### R9-4.11　C.2 第 11 项：毕业交叉核两式并用（N8-7）—— **N8-7 的两条在所查实例内消除、N7-5 不回来；四个负控查出；诚实 PV 的大配置与伪造 PV 的配置见下（穷尽 / 有界分列）**

`CoreV11Grad`（G = 4 代 183、4 取 3、兜底第 9 窗，至第 14 窗；`CrossMode = v11` 即 §4.6.6 §7.2 v11 的四项）。v11 的三个新存储量使状态图比 v10 大，带伪造 PV 时伪造的 `W_g` 再把分支数乘上窗数，420 s 的清单多数跑不完，另以较长上限 / 较短时域重跑（`lists/11b`、`23`–`31`）。

- **回归**：`Gr11r_base`（`CrossMode = v9`）2 999 650 = `Gr10r_base`。
- **正控，诚实 PV**（N7-5 不回来 + 第七轮第 11 / 12 项全部性质）：`InvFlipNotBlockedByLaterBad`、`InvGradNeedsRun`、`InvNoClockGrad`、`InvDepositPostGrad`、`InvNoRestart`、`InvBackstopDepositOnly`、`InvNoColdForNewShard`、`InvGradMonotone`——新片（无信任窗）14 窗 `Gr11b_newshard` **9 155 312，穷尽**；有信任窗的 14 窗配置 `Gr11b_base` 900 s 未跑完（1 031 万，无违例，**有界**），12 窗的 `Gr11c_base_t12`（2 834 949）、`Gr11c_newshard_t12`（2 290 754）**穷尽成立**。 段尾版 `InvGradCross11`（翻档 ⇒ L3 位真 ∧ (i)(ii)(iii) 成立）、`InvGradCross10`、`InvGradCrossSeg`、`InvFlipNotBlockedByLaterBad` 在缩小配置 `Gr11_cross_segment_s`（至 11 窗、n ∈ {9, 262}）**穷尽成立**（6 070 693）；`Grad` 可达（`Gr11p_grad`）。
- **正控，伪造毕业位**（`ForgePV`，伪造方任取每个条目所称的 `W_g`）：`InvForgedFlipCleanG11`（以毕业位 0 装入的不合格窗落在最近 G 窗内时翻不了）、**`InvForgedSegCovered`**（所称段内有任一亲见不合格窗时翻不了）：6 窗的 `Gr11c_forged_t6` **1 123 776 个状态，穷尽成立**（同一实例上去 (iii)、去 `gradHSeen` 两个负控照样查出：`Gr11cn_no3_seg_t6`、`Gr11cn_noseen_seg_t6`，各在 42.5 万个状态处——这个时域有判别力；负控的反例都只需 4–5 窗）。带伪造 PV 时每个状态有数百个后继（每分钟只展开约 7 万个状态），更长的时域只有**有界**结果：7 / 8 窗的 `Gr11c_forged_t7`（183 万）、`Gr11c_forged_t8`（1 200 s，463 万）、`Gr11c_forged_t8_nohalt`（169 万），9 窗的 `Gr11c_forged_t9` 1 200 s 未跑完（476 万个状态，无违例，**有界**）；10 窗的 `Gr11_forged_cleanG_s`、`Gr11_forged_seg_s` 与 14 窗的 `Gr11_forged_cleanG` 各 420 s 未跑完（约 150–180 万个状态，无违例，**有界**）。
- **负控**（全部查出）：v10 段尾式单独 ⇒ N8-7 两条复现（`Gr11n_v10_forged_cleanG`、`Gr11n_v10_forged_seg`）；v9 式按字面对 `lastBadW` ⇒ N7-5 复现（`Gr11n_v9cross_laterbad`）；去一致性核 (iii) ⇒ `Gr11n_no3_seg`（`InvForgedSegCovered`，97 万个状态处；`traces/C2-11_neg_…txt`：先以 `W_g = 0` 的伪造位装入一条不合格窗，再装三条毕业位 0 的合格窗，第 5 窗换一个 `W_g` 使第 1 窗落在所称段内而 `lastBadW` 已被第 5 窗盖掉）；去 `gradHSeen` ⇒ `Gr11n_noseen_seg`（同一性质，100 万个状态处，换 `W_g` 绕过）。这两个变异对 `InvForgedFlipCleanG11` 不敏感（`Gr11n_no3_cleanG`、`Gr11n_noseen_cleanG` 420 s 内无违例，有界）——(i) 单独已保住它，(iii) 保的是段覆盖。
- **观察（O9-5）**：`Gr11o_forged_cleanG_allbad_s`——v9 式对**全部**亲见不合格窗的写法（“最近 G 窗内没有装入过不合格窗”）在 v11 下**不成立**（85 753 个状态处；`traces/O9-5a_…txt`）：第 1 窗毕业位 0 合格；第 2 窗伪造毕业位、`W_g = 2`；第 3 窗装入不合格集（毕业位 1、窗号 > `W_g`，按规则只进 `lastBadW`，与真实毕业后的回落不可分）；第 4 窗翻档。即“两式并用”找回的是“**伪造位首次出现之前**所见不合格窗”的 v9 约束，其后装入的不合格窗不再推迟翻档——与文稿的措辞（“未毕业时所见的不合格窗”）一致，比 v9 式弱。候选读法 `v11b` 同样如此（`Gr11o_v11b_seg`）。另见 O9-5 的 `gradHSeen` 只写一次的后果。

#### R9-4.12　C.2 第 12 项：信标后继钥轮（R10-L2 / O8-4）—— **闭合**

`CoreV11Pin`（4 名持钥成员、门限 3、钉高在第 7 窗弃置；钥轮 2 / 3 各有发牌窗起点、发牌截止、定稿三个时刻）。

- **回归**：`Pn11r_pin_base`（`ShelveMode = v28`）3 217 = `Pn10_pin_base`。
- **正控**（v2.9 §8.5 第 11 条：后继 = 发牌窗起点**晚于**弃置高度且自己定稿的首个钥轮）：`InvRerollUnknown`、`InvShelveBounded`、`InvSuccLate1`（后继至多比 v2.8 晚一轮）与 v2.8 §19 其余性质（`InvPinnedUnique`、`InvWithholdNoSlash`、`InvPinExitBounded`、`InvHonestExitFree`、`InvWithholdComplete`）成立——`Pn11_pin_base`（3 217）、份额丢失 `Pn11_pin_lost`、后继轮早已定稿 / 恰在弃置后定稿 `Pn11_pin_fin_early / _fin_just_after`；**O8-4 的配置**（钥轮 2 发牌已截止、尚未定稿，对手在该轮过半）`Pn11_R10L2_dealt_not_final`（12 673）成立——后继改取钥轮 3；“对手在后继轮过半”`Pn11_advmaj_successor`（对手在钥轮 2、3 都过半，但两轮的发牌窗都在弃置之后才开）成立；“后继轮失败顺延”`Pn11_succ_fails_carry`（钥轮 2 失败 ⇒ 后继取自己定稿的钥轮 3）成立；发牌窗恰在弃置高度当窗开（`Pn11_deal_starts_at_abandon`：不算“晚于”，取下一轮）成立。
- **负控**（全部查出）：v2.8 规则（定稿高度 > `H_ab`）在同一配置复现 O8-4（`Pn11n_v28_R10L2`）；后继取顺延副本（`carry > 0` 的旧钥轮）⇒ `InvRerollUnknown` 违例（`Pn11n_v29carry`：持旧钥轮门限份额的一方弃置前已知后继值）；v2.7 无搁置上限、后继取已定稿钥轮、怠工记录进罚没三个旧负控照旧（`Pn11n_v27_no_shelve`、`Pn11n_succ_final`、`Pn11n_slash`）。
- 同 R8-4.19 的说明：`InvRerollUnknown` 在这个小模型里基本是规则的直接转写，负控说明它有判别力。`sunset(r)` 三支单调（C.3 第 17 项）未做。

#### R9-4.13　C.2 第 13 项：D2-12 硬约束下伪造名册不可达（R10-M4 / N8-4）—— **闭合（模型内；前提是 D2-12 确实落在两套 guest 里，DR-3）**

`RForge = d212`：被俘获的小 Working 终结一块写入的伪造 129 席名册过不了两套 guest 的特性 197 重放，**即使 D2 被俘获**也成不了“已提交记录”（可伪造面只剩“对手真有足以构成该名册的已提交合格身份”，那不是伪造，不在本项内）。`V10 = ALL ∧ V11 = ALL`，被俘获小届。

- **正控**：`act[0]` 从不是伪造名册、P-iii 从不写入伪造记录、`InvForgedNeedsD2`、`InvAuthHardCap`、`InvNoForgedRecord`、`InvRecoverNoFoundation` 成立——D2 窗开且 D2 被俘获（`D10x_R10M4_rotate_d2open` 的常量）`D11_13_d212_d2open_d2cap`（162 060）；D2 诚实已关窗、见证链可断 `D11_13_d212_honest_d2`（4 384 498）；D2 已关窗且被俘获 `D11_13_d212_d2closed_d2cap`（10 577，至第 49 天）。
- **负控**（R10-M4 / N8-4 在 `V11 = ALL` 下照旧复现）：`RForge = d2cap`（只在 D3 检查点签前复算一处，D2 被俘获即过）⇒ `D11n_13_d2cap_rotate_d2open`；`RForge = any`（D2-12 不成立）⇒ `D11n_13_any_honest_d2_rotate`（`InvForgedNeedsD2`）、`_hardcap`（`InvAuthHardCap`）、`_piii`（伪造名册经 P-iii 写入）。
- 这一项在模型里是“约束成立 ⇒ 伪造名册不产生”的直接转写：它确认的是 **I-48 (h) / I-70 / C.1 第 2、3 项的结论只在 D2-12 落在 guest（而不只是 D2 签前复算）时不依赖 D2 诚实**；D2-12 本身是否被两套 guest 正确实现不是模型问题（门禁 65 硬判、ES-D2）。

#### R9-4.14　C.2 第 14 项：复核锁存残余（维持）的回归与量出（R10-M5 / N8-6；R10-L1 / N8-8）—— **闭合（残余按文稿保留并复现）**

缩小常量同第八轮（基金会 4 席、`LN` = 8、`RUN` = 2 / 3、净增 1 / 窗、宇宙 ≤ 13）。

- **回归**：`L11r_latch_base` 1 502，与 `L10_latch_base` 逐值相同（三个新幽灵量在该配置恒假）。
- **正控**：`InvLatchMonotone`、`InvLatchNeedsRun`、`InvPreLatchNoBlock`、`InvPostLatchDual`、`InvDualGateLatched` 回归成立，另 **`InvConflictStopNeedsQuorum`、`InvForgedStops`、`InvNoNewLeverG`** 成立——`L11_latch_base`（1 502）、宇宙可缩小 `L11_latch_shrink`（3 165）、专家层被俘获 `L11_latch_advE`（4 858）与 `L11_latch_advE_shrink`（12 458）、`RUN = 3` `L11_latch_run3`（1 834）。R10-M5 (a) 的配置上（4 席之外 9 个对手身份）`L11_R10M5a_quorum`：置停确实要 ≥ `T(n)` 个身份签假摘要（缩小：n = 13、T = 9；真实：n = 73、`T*` = 49），而“挡住诚实摘要须 ≥ `n − T(n) + 1` 个身份”在锁存前后都成立——锁存前只有冲突置停一条路，成本是 `T(n)` 个**可被 EV-G1 罚**的签名，高于锁存后的弃签门槛。
- **残余照旧可达（按 v11 文稿保留，非缺陷）**：`L11x_R10M5a_prelatch_conflict_stop`（锁存前对手身份自成门限即可置停一次）、`L11x_R10M5b_postlatch_small_block`（锁存后宇宙回落，少数身份弃签即挡）。
- **负控**：“锁存后带人数地板”⇒ 对手撤身份使 `n < LN` 后伪造摘要只凭专家层被消费，`InvPostLatchDual` 违例（`L11n_floor_postlatch`）——说明为何不设地板；“锁存前冲突只告警”⇒ 专家层伪造摘要在复核层已对真摘要达门限时照样成熟，`InvForgedStops` 违例（`L11n_warn_forged`）——说明为何保留置停；自创世合取、规模达标即锁两个旧负控照旧（`L11n_v9_from_genesis`、`L11n_size_only`）；净增上限 `L11_24_fill_slow` 成立。
- **数值**（`stats11.out`，`stats10.py` 原样重跑）：24 → 563 **48 窗**（+ 钥龄 7 = 55）；锁存前自成门限 x = **49**（n = 73、`T*` = 49），16 窗 + 钥龄 7 窗 = 23 窗；锁存后诚实宇宙 24 / 59 / 100 时 **12 / 30 / 72** 个弃签身份。与 §4.6.7.2a v11、C.5 第 52–54 项一致。

#### R9-4.15　C.2 第 15 项（TLA-8 B 组第 18 项）：双层见证闸其余性质 —— **闭合（缩小常量 / 抽象；四个小模型）**

- **回归（第七轮三条）**：`CoreV11Dual` 开关取中性值时 `U11r_dual_off / advE / advG` = 339 / 687 / 687，与 `U10r_*`（`CoreV9Dual`）逐值相同；三个旧负控照旧：单层 `U11n_single_advE`、两个标志不绑同一摘要 `U11n_flags_advG`、重钉只恢复一层 `U11n_repin_Eonly_frozen`。
- **闸 + 锁存 + 冲突置停 + 集的保管**（`InvDualGateLatched`、`InvForgedNeedsGAbsent`、`InvSetCustodyG`、`InvSetTtlPair`、`InvCrossConflictStopOnly`、`InvPreLatchAbsentNoBlock`、`InvLatchMonotone`）：无人被俘获 `U11_dual_off`（921；另含 `InvDualGate`、`InvNoFrozenDual`）与复核层可缺席的 `U11_dual_off_goff`（1 106）；专家层被俘获 `U11_dual_advE`（6 379）；复核层被俘获 `U11_dual_advG`（1 530，`InvDualGate` 全程成立）；自始锁存的 `U11_dual_advE_latched / advG_latched`（各 1 165，`InvDualGate` 成立）。锁存可达（`U11p_latch_reachable`）。
  - **`InvSetCustodyG`**：`grSets` 的每次写入都来自成熟条目（锁存后须两层签同一摘要）或已执行的钉；一层被俘、另一层诚实且在场时假集装不进去。负控：单层闸 ⇒ `U11n_single_custody`、`U11n_single_advE_latched` 违例。
  - **`InvCrossConflictStopOnly`**：置停那一步不消费条目、不写集；无人被俘获时置不了停（局外人拿着已过期集的门限钥无效）。负控：冲突举证不核集有效期 ⇒ `U11n_conf_no_ttl` 违例（R5-M2 (b) 的同形）。
  - **观察**（预期可达）：锁存前专家层被俘获而诚实复核层**缺席**的那一窗，伪造摘要被消费（`U11o_forged_prelatch_G_absent`）——即文稿“锁存前放款安全 = v8 基线”；诚实复核层在场时冲突置停把它挡住（`InvForgedNeedsGAbsent` 成立）。复核层被俘获可随时以签假摘要置停（`U11o_advG_can_stop`，= R10-M5 (a) 的机制，须达门限）。“两个标志”的实现缺陷在冲突举证在位时不再能被利用（`U11o_flags_advG_conf` 成立）——前提是有人在 `T_PEND` 内举证。
  - **`InvNoNewLeverG`**：在 `CoreV11Latch` 里（R9-4.14）。锁存前按 R10-M5 (a) 的“约 49 个身份可停桥一次”是冲突置停，不是弃签；其成本 `T(n)` ≥ 弃签门槛 `n − T(n) + 1`，所以按“所需身份数”的写法锁存前后都成立；“锁存前本层不应有任何杠杆”这一更强读法不成立（`L11x_R10M5a_*`，文稿已披露）。
- **`InvAdvanceOrder`**（`CoreV11Adv`）：按 c 升序逐条、两集同笔推进时两条集链始终相等、计数环不丢窗（`AD11_order`）；只取最新 ⇒ 丢窗（`AD11n_latest`，v7 / R7-L3）；两集分开推进 ⇒ 链不相等（`AD11n_split`）。
- **`InvIndexAppendOnly / InvDrawFrozen`**（`CoreV11GrSet`）：快照之后的登记、置空都不改变抽位，后登记者不入选，快照时入选且仍合格者不被挤出（`GS11_draw_base` 4 765、`GS11_draw_g3` 2 792，种子遍历）；按现长度取模 ⇒ `GS11n_live` 违例；格号复用 ⇒ `GS11n_reuse`、`GS11n_reuse_draw` 违例。净增上限、钥龄见 R9-4.14（`Draining` 剔除以“置空”建模）。
- **`InvUnbondG`（43 d）/ `InvExonerateG`**（`CoreV11GrBond`，真实天数、可停链 ≤ 10 天，各 2 570 万个状态穷尽）：`GB11_unbond43`——签名使条目成熟时、证据受理时、应诉窗结束前质押都仍锁定；**不靠“受理即冻结”也成立**（`GB11_unbond43_nofreeze`）。35 天时：有冻结规则成立（`GB11o_unbond35_freeze`），无冻结规则违例（`GB11n_unbond35_nofreeze`：第 0 天请求退出、第 30 天签、第 32 天受理、第 35 天解锁而应诉窗到第 40 天）——即 43 天的作用是让 I-59 不依赖冻结规则。签名不核集有效期 ⇒ 违例（`GB11n_sig_no_ttl`）。诚实复核人不被罚，含停链跨应诉窗尾（`GB11_exonerate`）；“先执行挂起罚没、后消费出罪”⇒ 违例（`GB11n_slash_first`）。可达性：解锁、对签假者的罚没都可达（`GB11p_unlock`、`GB11p_slash`）。
- **冷启动收紧位**：见 R9-4.16 的 `InvTightenF`（CORE v11 只把专家层 `F̂` 作入金条件；复核侧 `GF` 只公示，§4.6.7.4——GR 设计 §9.4 第 11 项写的“`F̂` 与 `GF` 任一为 1 时入金为假”与 CORE 不同，按 CORE 建模）。
- **未在本项内**：跨片子集合成（开第二片前定稿的草图）、`identity_id` 判重（I-57）。

#### R9-4.16　C.2 第 16 项（TLA-8 B 组第 21 项）：额度算术、`G2 / liftBoot` 与多片 —— **闭合（缩小常量；两片带账目的穷尽结果在 G = 2 的实例上）**

`CoreV11Quota`（W108r 新写；R9-2 (7)）：两片（片 1 自创世，片 2 可在任一天激活，含首个毕业 / 兜底之后）、每片的 L3 毕业计数与锚登记档位 `Closed / Cold / Grad / G2`、`Q(n̂)`、`ΣQ` 与按片近似、`Intake` G7、`liftBoot`、上限上调；金额以 1 000 万 USDC 为单位。两片带账目的配置在 G = 3 / 3 取 2 / n ∈ {3, 10, 262} 下 420–600 s 跑不完（`Q11_two_tiers`、`Q11_two_money`、`Q11b_two_money` 有界），穷尽结果取自缩小实例（G = 2、2 取 2、n̂ = 最近一窗）。

- **正控，两片**：`InvCapBound`、`InvLiftNeedsTwo`、`InvG2NeedsAll`、`InvNoColdForNewShard`、`InvNewShardWaitsG`、`InvTightenF`、`InvShardWithinOwnQuota`、`TierMonotone`、`LiftOnce`——`Q11c_two_money`（n ∈ {10, 262}，入金 1–2 个单位，**2 893 080，穷尽**）、片可退出的 `Q11c_two_exit`（**11 841 564，穷尽**）；锚登记可谎报 `Q11c_two_reglie`（8 133 481，穷尽）、伪造 PV `Q11c_two_forgepv`（`InvCapBound`、`InvLiftNeedsTwo`，1 843 603，穷尽）、兜底早于毕业 `Q11c_two_backstop`（1 893 649，穷尽）； 只看档位（无账目、n ∈ {3, 10, 262}、至第 7 窗）`Q11b_two_tiers`（682 404，穷尽）。`liftBoot` 可达、解除并上调后金库可超过 5 000 万（`Q11p_lift`、`Q11cp_bal_after_lift`）；晚激活片能开（`Q11p_newopen`）。
- **正控，单片**（Phase 0 的形态）：`Q11_single`（37 313）——天花板从不解除；**锚登记谎报 `bridgeFinalAll()`** 时仍不解除（`Q11_single_reglie`，37 313：`liftBoot` 自核 `CRV.shardCount() ≥ 2`）；**伪造 PV 把档位推到 `G2`** 且锚登记谎报时仍不解除、金库仍 ≤ 5 000 万（`Q11_single_forgepv`，28 959）。
- **新片 ≥ 183 窗无出入金（R9-L5 量出）**：首个毕业 / 兜底之后激活的片不进 `Cold`、自激活起不足 G 窗不收入金，最早恰在第 G 窗开（`InvNewShardWaitsG` 成立；再紧一窗即违例 `Q11p_newwait_tight`）——即文稿“至少约 6 个月”是紧的。
- **负控**（全部查出）：`liftBoot` 不核片数 ⇒ 单片下锚登记一谎报即解除（`Q11n_lift_nocount`，`InvLiftNeedsTwo`），伪造 PV 下金库超过 5 000 万（`Q11n_lift_nocount_cap`，`InvCapBound`；`traces/C2-16_neg_…txt`）；`G2` 不须全部已激活片毕业 ⇒ `Q11n_g2_self`（`InvG2NeedsAll`）；晚激活片也给信任窗 ⇒ `Q11n_elig_always`（`InvNoColdForNewShard`）；毕业后入金不看 `F̂` ⇒ `Q11n_tight_nof`（`InvTightenF`，= 冷启动收紧位的负控）。
- **观察**：没有“按片近似”一支时一片的入金吃到另一片的额度（`Q11o_no_pershard`，O9-6）；两片时锚登记谎报即可解除天花板（`Q11co_reglie_lifts_without_g2`，文稿 §6 已披露：上调仍须全域联署 + 7 d + ×2）。
- **`T8_*` 形状（单片，v11 档位规则）**：`T8_multi` = 上面的两片各行；`Q11_t8_fastchain`（链可一天出两窗：L3 高度兜底先于以太坊时刻，149 335）、`Q11_t8_k7m10_n2`（10 取 7、n̂ 取 7 窗、n ∈ {9, 20}，32 546）、`Q11_t8_k5m7_n3`（7 取 5、n̂ 取 4 窗、n ∈ {3, 20, 262}，212 786）全部性质**穷尽成立**。两片下这两组较大的环没有跑（状态空间过大）。
- 没有覆盖：`D / I / S` 的出金额度算术（第五轮 `CoreV7Quota` 未按 v11 重写——v11 没有改这部分）、跨片复核子集合成、加片时间锁与“新片 D1 可授权”（第八轮 `CoreV10Add`）、毕业交叉核（R9-4.11）。

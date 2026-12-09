#### R9-4.11　C.2 第 11 项：毕业交叉核两式并用（N8-7）—— @@S11@@

@@B11@@

#### R9-4.12　C.2 第 12 项：信标后继钥轮（R10-L2 / O8-4）—— @@S12@@

@@B12@@

#### R9-4.13　C.2 第 13 项：D2-12 硬约束下伪造名册不可达（R10-M4 / N8-4）—— @@S13@@

@@B13@@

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

#### R9-4.16　C.2 第 16 项（TLA-8 B 组第 21 项）：额度算术、`G2 / liftBoot` 与多片 —— @@S16@@

@@B16@@

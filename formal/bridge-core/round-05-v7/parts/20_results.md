### R5-4 逐项结果

表中“无违例（穷尽）”= 该配置全状态空间跑完；“未跑完（有界）”= 到上限为止未见违例，**不得当闭合结论引用**；名字以 `n` 结尾的前缀（`WS7n_`、`W7n_`、`T7n_` …）是负控，`p` 是可达性探针（应“违例”），`o` 是观察项，`R7_` 是对前一轮的回归。

#### R5-4.1 C.1 第 1、2、4 项：消息层（`CoreV7WdSet`）

N = 5：3 诚实 + 2 攻击者（m 届，`T_stop` 2、过半数 3）或 4 + 1（h 届）；N = 7：4 + 3（`T_stop` 3、过半数 4）或 5 + 2；N = 9：5 + 4（`T_stop` 3、过半数 5）。`_s`：至 3 刻、`STOP_TTL` 2 刻、宽限 1 刻；`_t4` / `_t5`：至 4 / 5 刻、TTL 3、宽限 2；同届至多两次叫停（`_i3` 三次）；`_nolag` 含同一时间戳的块被重组。v7 取值：撤回 / 作废都绑 `seq`，作废窗 0 刻（同一刻内），撤回窗 1 刻（= `STOP_ISSUE_WINDOW`），两支可同笔。

**负控（v6 文本或单项退回）**

@@TABLE WS7n_

**v7 规则**（`InvNoReplay`、`InvNoReplayV`、`InvNoRejoin`、`InvNoHarm`、`InvNoStaleVoid`、`InvNoHoard`、`InvBanned`、`InvQuorum`；`_count` 另查 `InvNoInval`）

@@TABLE WS7_

说明：

- `seq` 绑定 + 两窗 + 同笔之下，上述性质在 N = 5（至 5 刻、含三次叫停）与 N = 7（至 4 刻）全部穷尽成立；N = 9 与 N = 7 至 5 刻见表（未跑完的为有界）。
- 退回 `stopSetHash`（只退作废一支，其余保持 v7）：无作废窗时重放与伤害都重现（`WS7n_hashvoid_replay / _harm`，对应第四轮 `WS_v6_n5_voidreplay / _s_voidharm`；整套 v6 文本即 `WS7n_v6text_*`）；**作废窗取“同一刻”时在本界内不再重现**（`WS7n_hashvoid_w0_replay` 穷尽无违例）——窗把“自然到期后同集合再起”的重放也挡住了，但失效次数（C.1 第 4 项）仍在（`WS7n_hash_count`）。
- 退回只绑 `(k, stopSince)`：同一时间戳重组下重放、伤害都重现，**加了作废窗也挡不住**（`WS7n_sincevoid_nolag_w0` 违例）——取序号而不取 `stopSince` 的理由成立。
- 去掉作废窗 ⇒ `InvNoStaleVoid` 违例（`WS7n_novoidwin_stalevoid`，对应 `WX_v6_stalevoid`）；去掉撤回窗 ⇒ `InvNoHoard` 违例（`WS7n_nowdwin_hoard`：R6-M4(a)）。
- **C.1 第 4 项**：`seq` 绑定下 `InvNoInval` 穷尽成立（`WS7_n5_s_count`、`WS7_n5_t4_count`）：并入 / 离开不使任何已收集签名失效；真实规模见 R5-4.2。

**C.1 第 2 项：作废窗与“原因由假复真”**（`InvNoStaleVoid`；`hold` = 原因转假后至少保持的刻数，`w` = 作废窗刻数，`start` = 诚实席只在原因转假的那一刻签作废——探针开关，**不是文稿规则**）

@@TABLE WS7w_

| 作废窗 w（刻） | 不加额外节点规则（`startFALSE`） | 只在转假那一刻签（`startTRUE`） |
|---|---|---|
| 0 | 成立（hold = 1 / 2 / 3） | 成立 |
| 1 | **违例**（hold = 1 / 2 / 3 都违例） | hold = 1 违例；hold ≥ 2 成立 |
| 2 | **违例** | hold ≤ 2 违例；hold = 3 成立 |

即：**“窗 < 原因翻转最短间隔”不是充分条件**。签名可以签在假期的最后一刻，下一刻原因复真时它仍在窗内（`WS7w_hold2_w1_startFALSE`：假期保持 2 刻、窗 1 刻，第 2 刻签出、第 3 刻原因复真、攻击者以自己两席加这一份旧签名作废诚实叫停）。成立的条件是“签出之后窗内原因不复真”；只有加上“每个假期只在开头签一次”这样的规则，才变成 `w <` 假期最短长度。结论与建议见 R5-5 L-1。

**观察：撤回窗 1 d**

@@TABLE WS7o_

`STOP_ISSUE_WINDOW`（1 d）之内原因复真时，诚实签名人仍可被其已签出的撤回签名移出并封禁（`WS7o_stalewd_w1`）；窗取“同一刻”时不出现。v6 下诚实签名人签出即自行提交，后果相同；v7 的并入情形里撤回签名要等作废凑齐才提交，这段时间里对手可单独提交它（与“原因反复”的既有残余同类，不判违例）。

#### R5-4.2 C.1 第 3–5 项：真实规模、子日步长（`CoreV7Wd`）

D1：n = 129、`T_stop` 44、过半数 65、诚实叫停 44 席；一步 1 h（`_spd4`：6 h），`HOLD` = 1 步，`VL` = 作废收集时延（步）。

**负控**

@@TABLE W7n_ --not=_rst

度量列：`HOLD` = 原因为假时同一次叫停连续在期的最长步数；`BLK` = 原因为假而 `observe` 被挡的最长连续步数（封顶 192 = 8 天）；`RST` = 作废收集被清零的次数。

- `W7n_V6_*_voidable`：v6 的 RESUME-3 读法（时延自“可作废”起算，`VL` = 23 h 合规）下，原因只持续 1 h 的诚实叫停被留痕——**第四轮 K-1 反例重现**（最短轨迹是“先起”变体：攻击者先起、诚实并入、`stopSince` 取攻击者那次；`traces/W7n_V6_voidable_K1.txt`）。这个读法下不变量对“对手不自撤”也违例（叫停在作废落地前站满宽限、`observe` 被挡到作废落地为止），自撤的作用体现在下面的成对度量里。把规则换成 v7 的同笔而读法不变，同样违例（`W7n_V7_n129_a44_h1_vl23_voidable`）：**关掉 K-1 的是时延的起算点与上界，不是同笔本身**。
- `W7n_V6hash_*_fine`：v6 绑定（`stopSetHash`）下对手逐席并入 / 离开把作废收集反复清零，一条纯攻击者叫停在 `VL` = 1 步时也作废不掉、站满宽限（`traces/W7n_V6hash_jitter.txt`：6 h 步长，第 6 层违例，只用了两次清零；1 h 步长的同一配置 10 分钟内只到第 21 层，有界）。`InvRelease` 同样违例。这是第四轮 K-2 (b) 在子日步长下的形态：v6 下“作废时延在宽限内”这一前提本身可被对手破坏。

**成对度量（第四轮的形式）**：原因只持续一步（`cm1`），比较允许 / 不允许对手撤回自己（`aw`）时“原因为假而 `observe` 被挡”的最长连续步数 `BLK`

@@TABLE W7m_

v6（读法 `voidable`、`VL` = 23 h）：不自撤 24 步（1 天，作废落地为止）对自撤 192 步（封顶）——第四轮的“1 → 7 天”。v7 在 `VL` = 1 h 时两者都为 0；`VL` = 22 / 23 h 时仍是 22–23 步对 190 步以上：作废时延本身 ≥ 12 h 时“先起”变体使任何时长的原因都可被留痕（L-3），与规则是否同笔无关。

**v7 规则**（`InvNoNewLever`、`InvBrake`、`InvRelease`、`InvOnce`；`since` 读法）

@@TABLE W7_V7_n129_a1_,W7_V7_n129_a43_,W7_V7_n129_a44_h1_vl,W7_V7_n129_a64_h1_vl,W7_V7_n21_a10_h,W7_V7_n21_a8_,W7_V7_n59,W7_V7_n257,W7_V7_n385,W7_SEQ2 --not=_cl_,_fine

**逐席并入 / 离开（`Fine`）与失效次数（C.1 第 4 项）**

@@TABLE W7_V7_n129_a44_spd4,W7_V7_n129_a64_spd4,W7_V7_n21_a10_spd4,W7_V7_n129_a44_h1_vl1_fine,W7_V7_n129_a44_h1_vl6_fine,W7_V7_n129_a64_h1_vl1_fine,W7_V7_n129_a64_h1_vl6_fine,W7_V7_n385_a192_h1_vl1_fine,W7_V7_n21_a10_h1_vl1_fine,W7_SEQ2_n129_a64_h1_vl1_fine,W7n_V6hash_n129_a64_spd4_rst,W7n_V6hash_n21

（C.1 第 4 项：v7 规则下 `InvNoReset` 成立——按规则本身收集就不被清零，真正的依据是消息层的 `InvNoInval`。第四轮的 40 / 126 是 v6 下“集合变化次数”的上界（`CoreV6Wd` 的 `_chg`），本轮没有重跑；本轮 v6 绑定负控的 `RST` 只计“已有进度被清零”的次数：n = 21、A = 10 为 5，D1 的 `_rst_inv` 在第 6 层即违例。）

**残余的精确位置（以“诚实方独自也会留痕”为唯一免责：`LateRule = voidable`）与“先起”变体（C.1 第 5 项）**

@@TABLE W7r_,W7_V7_n129_a44_h1_vl1_cl,W7_V7_n129_a44_h1_vl6_cl

（`W7r_*` 的 `InvNoNewLever` 用“基线读法”：只有诚实方独自也会留痕时才免责；`_cm1` = 原因只持续一步。）

读法（机检结论 + 由它直接读出的算式）：

- v7 规则下，**原因为假而 `observe` 被挡，当且仅当“原因消失时叫停自 `stopSince` 起的龄 + max(`HOLD`, `VL`) ≥ 24 h”**（`W7_V7_*` 全部穷尽成立；D1 的 A ∈ {1, 43, 44, 64}、D2 的 n = 21 / 59 / 257 / 385）。对手的并入、离开、续签、自撤、单独提交诚实撤回签名都不改变这个判据；`InvRelease`：原因为假时任何一次叫停至多再在期 max(`HOLD`, `VL`) + 1 步。
- **“两支同笔”在模型里不是承重件**：`SEQ2`（`stopSeq` 绑定、两笔）同样穷尽成立。承重的是 (i) `stopSeq` 绑定——收集不被并入 / 离开清零（`InvNoReset`；v6 绑定下清零次数见 `NEWRST`）；(ii) RESUME-3 并入情形的起算点。同笔的好处是不出现“诚实签名人已离开并封禁、作废却还没落地”的中间态，无害。
- 与“诚实方独自也会留痕”相比多出来的区间：原因持续时长 ∈ [24 h − max(`HOLD`, `VL`), 24 h − `HOLD`)。`VL ≤ HOLD`（目标 1 h）时为空（`W7r_*_vl1_base_noprestart` 成立），`VL` = 2 h 时宽 1 h（`W7r_*_vl2_base_noprestart` 违例）。
- **“先起”变体（C.1 第 5 项）**：攻击者先起叫停，诚实原因在其被作废之前成立并入，`stopSince` 取攻击者那次——诚实方的宽限预算被吃掉至多一个 `VL`（`W7_V7_*_cl_prestart` 违例、`_cl_noprestart` 成立；`VL` = 6 h 的轨迹：先起 6 h、原因持续 17 h、原因消失时龄已 23 h）。v7 下**残余量级 = 一个作废时延**：`VL` = 1 h 时只有持续 22–23 h 的原因受影响；`VL` 越大残余越大，`VL ≥ 12 h` 时任何时长的原因都可被留痕（先起 12 h + 作废再收 12 h）。所以 K-1 的闭合以“作废端到端时延远小于宽限”为前提；这在 v6 做不到（可被清零），v7 做得到。

#### R5-4.3 C.1 第 3、6 项：主模型（`CoreV7`，开关 `V7Same`）

@@TABLE R7_J1q,J7

- 回归：`v6` 预设下 `R7_J1q_m_hon1_v6` / `_hon2_v6` / `_nowd_v6` 与第四轮 `J1q_m_hon1`（4 720 个不同状态、`liveAge` 11）/ `J1q_m_hon2`（19 790、19）/ `J1q_m_hon1_nowd`（3 627、4）逐值相同——**退回 v6 开关即重现 K-1 的量级**。
- v7（`V7Same = TRUE`，`HonQuick`：诚实原因在宽限内消失）：一至四次诚实叫停、有无对手自撤、配合轮换，`liveAge` ≤ 2、最大停滞 3–9 天，`InvLive10` / `InvNoExit` / `InvHold` 全部穷尽成立——与“没有诚实叫停”的基线（`J7_m_hon0`：2）相同；第四轮有界的三次、四次（`J1qr_m_hon3`、`J1qx_m_hon4`）本轮穷尽。
- 不带 `HonQuick` 的一端（诚实原因自己就持续过宽限：`J7_m_hon1` / `J7_m_hon3` / `J7_ms3_m_hon1` / `J7_m_coopr_hon1`）`liveAge` 10 / 26 / 10 / 10：这是 G-8 的设计代价（诚实方独自撤回也留尾巴，§11.2 已披露），不是对手带来的。
- C.1 第 6 项（含 M 届、两片）：有界，见 R5-0。

#### R5-4.4 C.2：`voidVeto` 撤回支（`CoreV7VetoWd`；消息层见 R5-4.1 的 `VS7*`）

**消息层（第 7 项）**：否决格 = 一次性实例、无期限、`veto` 消息无 `issuedAt`、作废 / 撤回绑 `(h, c, k, 格.since)`、作废窗“同一刻”、撤回窗 1 刻。

@@TABLE VS7

- `since` 绑定在“格一次性”之下无重放面（含同时间戳重组，`VS7_n5_*`、`VS7_n7_t4` 穷尽）；同样的绑定若格可再起一次即可重放（`VS7n_since_twoshot_nolag`）——所以结论依赖“同一 `(c, k)` 作废后再 `veto` 回退”这一条，实现须有负例。
- 绑格 `setHash`：失效重现（`VS7n_hash_count`；只查了“是否发生失效”，附录所说的“次数翻倍”没有计数）；去掉 `issuedAt`：`InvNoStaleVoid` 违例（`VS7n_noissuedat`）。作废窗与原因反复的关系同 R5-4.1（L-1 同样适用于 `voidVeto`）。

**类计数（第 8、9 项）**：D1 与 D2 各规模，`VL` = 作废时延（天），`Same = TRUE`（`_same0` 是第四轮候选改法的回归；`V7_CUR_*_v6` 是 v6 合约，`Same = FALSE`；`DELAY` = 时间锁届满后最晚执行的天数）

@@TABLE V7_ --not=V7_pv

#### R5-4.5 C.7：冷启动档

**档位、k-of-m、日落、run-off（`CoreV7Tier`；第 36–39、41、45 项，C.3 第 18 项）**

@@TABLE T7n_,T7p_,T7o_,T7_

- 负控全部被查出：连续窗 + 缺窗清零（`T7n_consec`）、签名率门槛（`T7n_sigrate`、`T7n_sigrate_live`：对手不签即永不开放）、只看高度（`T7n_heightonly`：链慢时日落被推后）、治理可写日落（`T7n_govextend`）、委员会可置位（`T7n_govset`）、`F_CAN_SIGN` 跳过开放条件（`T7n_fskip`）、降级回退（`T7n_degradeback`）、run-off 同时停出金（`T7n_runoffstopspay`：出金停而不退出）。
- 可达性：`Cold`、`G1`、`G2`（多片）、`runoff`、**日落后达成 G1 而恢复入金**（`T7p_runoff_cleared`）、退出，都可达。
- `T7_live` / `T7_live262`：每个集 n ≥ 10、没有可被跳过的窗时，K 窗之后必已开放（`InvOpenLive`），与对手签不签无关；同一配置加签名率门槛即永不开放（`T7n_sigrate_live`）。
- 真实窗数（10 取 7、`n̂` 7 集）的运行见表尾（有界与否以表为准）。
- 观察 `T7o_fastchain`：若 NiuMeta 出块可快于 6 s，L3 的高度日落会早于以太坊镜像时刻，其间（到下一条被直接见证的条目带出 `boot_runoff` 为止）锚登记的入金闸仍为真。块间隔不可能短于 6 s 时不出现；否则须在 L3 摄取侧另挡。

**额度（`CoreV7Quota`；第 32–34、40、44 项）**

@@TABLE Q7n_,Q7_,Q7o_,Q7p_

- 负控：`n̂` 取当窗 n 且 n 一窗内暴涨（`Q7n_ncur`）、`n̂` 取最大值（`Q7n_nmax`）、保底在 n̂ < 10 也生效（`Q7n_flooralways`：`InvNHatSmoothing` 违例；但 `InvBootDepositCap` 不违例——入金闸另有 `n̂ ≥ 10`，`Q7n_flooralways_dep_nh2` 穷尽）、日额取 `Q(n̂)/10`（`Q7n_dq`：n 跌到 4 时出金能力低于 `min(R, C/10)`）、热库日额取较大者（`Q7n_paymax`）、去掉 (g)（`Q7n_nog`）。
- 伪造场景（`Q7_breach*`、`Q7o_*`）：见 L-4。`Q7_base`（`n̂` 取 3 集、n ∈ {4, 20, 232}）状态空间约 40 万、每状态 190 余个后继，600 s 内跑不完；穷尽的是 `Q7_base_nh2`（2 集）、`Q7_n4`、`Q7_nh7`（7 集、无出金请求）。

**不可变侧（`CoreV7Vault`；C.3 第 19 项、C.7 第 35 项、`firstDepositAt`）**

@@TABLE U7n_,U7o_,U7p_,U7_

- v6 构造器（`U7n_v6exit*`）：开放之前即可进入退出；最早第 35 天（存活联署一次也没落地时），存活联署照 ALIVE-2 签到第 14 天则为第 49 天——文稿“约第 49–55 天”是后一种。只加前置而两钟不取 max（`U7n_preonly`）：首笔入金当天即可退出。
- `U7o_reglie`：锚登记谎报 `bridgeFinalAll()` 时 `liftBoot` 可被调（`InvVaultCeiling` 的“只在 `bridgeFinalAll` 为真时置”一半不成立）——文稿 §4.3.3 说明 13 已写明这一点及其理由（可换部件被全域俘获时本来就能换库），列为观察。

**门限的确定性计数（`CoreV7Cold`；第 42、43、45 项）**

@@TABLE C7

**算术与探针（`ba_stats7.py`，无 JVM；C.5 第 29–31 项、P-5、P-6）**

@@FILE ba_stats7.out

#### R5-4.6 C.3：见证闸未建模的 6 条与 v7 改动

**第 13、16、17 项与 C.5 第 28 项、P-3（`CoreV7BA`，一步一天）**

@@TABLE R7_B,B7n_,B7_,B7p_

- 回归：`R7_B6_ttl`（3 584）、`R7_B13_fences_wl0`（718）与第四轮 `B6_ttl`、`B13_fences_wl0` 的不同状态数相同。
- **第 16 项**：见 L-5。`ANCH` = 成熟发生时“上一条已成熟状态”的最大龄：不重钉时 ≤ 30。
- **第 17 项**：持续阻断、对手不放签、池在第 10 天换成可签的人：不重钉则什么都不成熟、约第 49 天退出（`B7_norepin`：50 个状态）；把“池组成变化即装入新集”写进模型即出现无重钉的成熟（`B7n_autoinst`）。
- **第 13 项**：重钉后恢复可达（`B7p_repin_recovers`）；重钉装入的是 `c*` 处的池，仍是同一批阻断者时不恢复（`B7_repin_sameblockers`、`B7p_repin_sameblockers`：探针不可达）；v6 换锚路径下新实例一条推进也收不进、随后退出（`B7n_v6swap`、`B7n_v6swap_exit`）；动作体可填任意集摘要（`B7n_repinfree`、`B7n_repinfree_forge`，说明见 L-9 末条）。
- **C.5 第 28 项 / P-3**（`B7_repin_at<P>`：池第 1 天起已可签、现集持续阻断、在停滞第 P 天提案）：P ≤ 26 不退出，P ≥ 27 退出先到；执行拖延 9 天时 P = 20 也来不及。提案后第 22–23 天首条成熟；`ANCH` = P + 23（L-6）。

**第 16 项在 12 h 步长下的复核（`CoreV7LQ` = `CoreV6LQ` + (d2)）**

@@TABLE R7_L29,R7_L32,L7_out,L7n_out,L7_eth,L7x_,L7y_

- `R7_L29_*`（`FenceD2 = 0`）重现第四轮边界（49 / 50、48 / 49）。`L7_out<步数>_fl<灌队>_d<Delay>`：停链 `步数 / 2` 天后能否恢复（`InvNoDoom`）；`d2` = 见证及时、`d4` = 晚一窗、`d5` = 晚一窗半、`d6` = 晚两窗。`L7_eth*` = 证明者断供。`L7x_*` / `L7y_*` 见 L-9（表中“深度”一栏对违例运行是 TLC 的搜索深度，不是反例长度）。

**第 10、11、12、14、15 项（专用小模型）**

@@TABLE V7n_,V7_pv,E7,P7,X7

**探针 P-2（`p2_stats.py`，无 JVM）**：现集处于阻断区、对手不放签，池每日按比例换人（新人 30% 为对手）；`D_fix` = 派生池首次不再处于阻断区的天数。v7 下这不改变装入集（第 17 项），恢复须对手放签，或在 `D_fix` 之后提案重钉（再 21 天）。

@@FILE p2_stats.out

#### R5-4.7 C.4：模型合成与第四轮转入项

**第 25 项（合成，登记侧）**：`CoreV7BA` 的 `S7_*`——开放闩（10 取 7）+ 首笔入金前置与两钟取 max + (d)(d2) + 集有效期 + 接受栅栏 + 只成熟被直接见证条目 + (g) + 长停 / 阻断 / 伪造 / 见证钥失守 / 重钉

@@TABLE S7n_,S7p_,S7_

- `S7_blocked_never`：见证自始被挡 ⇒ 永不开放、无入金、**不退出**（v6 的退出规则下同一场景在开放之前退出：`S7n_v6exit_blocked`）。`S7_keyslost_forge1`：见证钥失守时伪造条目可成熟（`S7p_keyslost_pay`），但带超限出金的条目被 (g) 挡住；去掉 (g) 即被消费（`S7n_nocapg`）。`S7_repin`：见 L-6。`S7_lucky3_tb2` 约 8 分钟未收敛（有界），换成 `S7_lucky1_tb1` 穷尽。

**第 20–24、26 项（主模型与 `CoreV6LQ`）**

@@TABLE G2_,RM_,G4_,P_A,L30_

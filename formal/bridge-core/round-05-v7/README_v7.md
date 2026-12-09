## 第五轮（v7）：ES-D11-CORE v7 的 TLA+ 复验

> 任务：T4 形式化验证第五轮 · 2026-11-28 · 只写 `〈模型目录〉/**`（本轮新增全部在 `v7/`），未改设计稿、未改仓库、未派子代理。
> 对象：`〈内部文稿 es-d11-core-v7〉`（附录 C.1–C.7、§4.5.3、§4.6 第 8–16 条、§4.6.3、§4.6.6、§4.3.3 说明 12–14、§4.10、§9.6）；`〈内部文稿 es-d3-v9〉` 与 `〈源机器数据盘〉/niumeta-seed-beacon-spec-v2.5.md` 只读了与桥相接的口径。
> 优先级（协调方）：① C.1 K-1 / K-2 新机制 → ② C.2 `voidVeto` 撤回支 → ③ C.7 冷启动档 + P-5 / P-6 → ④ C.3 未建模 6 条 + 锚龄 (d2) / 定向重钉 / 近 10 窗计数 → ⑤ C.4 合成、C.5 / C.6。
> 全部数字取自 `v7/results.log` 与 `v7/runs/<名称>/tlc.log`；反例在 `v7/traces/`。前四轮各节原样保留，凡与本节冲突处以本节为准（**含对第四轮 C.5 第 32 项读数的一处订正，见 L-9**）。运行条件（**全程串行、单队列、任一时刻一个 JVM**）与操作记录见 R5-6。

### R5-0 结论

**闭合的（各配置内全状态空间穷尽；括号内为运行名）**

1. **C.1 第 1、4 项（消息层：`stopSeq` 绑定 + 作废 1 h 窗 + 撤回 1 d 窗 + 两支同笔）**：`InvNoReplay` / `InvNoReplayV` / `InvNoRejoin` / `InvNoHarm` / `InvNoStaleVoid` / `InvNoHoard` 在 N = 5（至 5 刻；m 届与 h 届；含同一时间戳的块被重组）与 N = 7（至 4 刻）穷尽成立（`WS7_n5_*`、`WS7_n7_t4_nolag`）；并入 / 离开使已收集签名失效的次数为 0（`InvNoInval`：`WS7_n5_s_count`、`WS7_n5_t4_count`）。负控全部被查出：作废绑 `stopSetHash`（重放、伤到诚实叫停）、只绑 `(k, stopSince)` + 同时间戳重组、去掉作废窗、去掉撤回窗（R6-M4(a)）、撤回不封禁。更大的界（N = 7 至 5 刻、N = 9、三次叫停）见 R5-4.1 表。
2. **C.1 第 3、5 项（K-1）**：真实规模、1 h 步长的类计数模型 `CoreV7Wd` 上，v7 规则下 `InvNoNewLever` / `InvRelease` / `InvBrake` / `InvOnce` 在 D1（n = 129，A ∈ {1, 43, 44, 64}）与 D2（n = 21 / 59 / 257 / 385）、作废时延 1 / 2 / 6 / 23 h 下全部穷尽成立（逐席并入 / 离开的 `Fine` 运行：D1 的 A = 44（时延 1 / 6 h）与 A = 64（1 h）在 1 h 步长下穷尽，A = 44 / 64 与 n = 21 在 6 h 步长下穷尽；A = 64、时延 6 h 的 1 h 步长运行有界）；主模型 `CoreV7` 的 `liveAge` 上界回到 **2**（一至四次诚实叫停、配合轮换：`J7q_m_hon1 … hon3`、`J7q_m_coop_hon1`、`J7qr_m_hon2 / hon3`、`J7qx_m_hon4`，全部穷尽；v6 为 11 / 19–20 / 29 / 有界）。**第四轮 K-1 反例在 v7 下无违例；退回 v6 开关即重现**：主模型 `R7_J1q_*_v6` 与第四轮逐值相同（4 720 个状态 / `liveAge` 11；19 790 / 19；3 627 / 4），类计数模型 v6 读法下 `observe` 被挡 1 天 → 8 天封顶（`W7m_V6_*`：24 步对 192 步），v6 绑定下作废收集被逐席并入 / 离开清零（`W7n_V6hash_*`）。闭合的精确条件与残余见 L-3。
3. **C.2（`voidVeto` 撤回支）**：消息层——绑 `(h, c, k, 格.since)` + `issuedAt` 在“格一次性”下 `InvNoReplay` / `InvNoReplayV` / `InvNoStaleVoid` / `InvNoInval` 穷尽成立（N = 5、N = 7：`VS7_*`），负控（绑 `setHash`、去掉 `issuedAt`、格可再起）被查出。类计数（同笔语义）——`InvVetoRelease` / `InvVetoBrake` / `InvVoidDelay` 在 D1 的 11 组 `(HV, A)`（HV = 44 的 A ∈ {0, 1, 21, 43, 44, 64}；HV = 64 的 A = 1；HV = 65 的 A ∈ {0, 64}；HV = 86 的 A ∈ {0, 43}）、作废时延 0 / 1 / 2 天与 D2 的 n = 21 / 385 上穷尽成立（`V7_WD_*`）；`Same = FALSE` 的回归与第四轮状态数相同（445 340）；负控被查出：v6 合约在 `HV + A > ⌊n/2⌋` 时违例（`V7_CUR_*_v6`：A = 44 / HV = 44、A = 0 / HV = 65 违例，A = 20 / HV = 44 不违例）、撤回不写 `lastVoidAt`（`V7_WD_NOLV_*`）。`InvVetoRelease` 的天数边界不变：原因消失满 2 天成立（`_reld2`），1 天在 A ≥ `T_stop` 时可被撤销（`_reld1`；A = 1 时成立）。
4. **C.7（冷启动档 14 条）**：第 36–39、41、45 项与 C.3 第 18 项在 `CoreV7Tier` 上穷尽成立（`T7_base` 718 142 个状态、`T7_multi` 1 489 717、`T7_skip1`、`T7_live`、`T7_live262`），8 种负控（10 个运行）各被查出；第 32、33、34、40、44 项在 `CoreV7Quota` 上穷尽成立（`Q7_base_nh2`、`Q7_n4`、`Q7_nh7`、`Q7_breach`、`Q7_breach_dep`），6 个负控被查出（第 7 个“保底在 n̂ < 10 也生效”被 `InvNHatSmoothing` 查出，但它不破 `InvBootDepositCap`——入金闸另有 `n̂ ≥ 10`）；第 35 项与 C.3 第 19 项在 `CoreV7Vault` 上成立（`U7_exit`、`U7_neveropen`、`U7_ceil`、`U7_ramp`），负控（v6 构造器、只加前置不取 max、`proposeCap` 不查、v6 爬坡起点）被查出；第 42、43 项对 n = 4…97 的每个 `(n, 对手, 离线, n_F)` 成立（`C7_star` 382 506 个、`C7_star97` 11 542 804 个初始状态），初拟式（n = 20、对手 6 席即阻断）、`⌊n/2⌋`、`F_CAN_SIGN` 降门限三个负控被查出。探针 P-5、P-6 见 `ba_stats7.out`。
5. **C.3**：第 10 项 `InvPvBound`（`V7_pv`）、第 11 项 `InvConflictHorizon` 与第 12 项 `InvExonerate`（`E7_*`，停链 0 / 3 / 9 天）、第 14 项 `InvPoolNoEvict`（`P7_v7`；宽限的下限 = `FQ_DEADLINE` = 7 d）、第 15 项 `InvXsCouple′`（`X7_direct`）、第 16 项 `InvAnchorAge`（去掉集有效期仍成立：`B7_d2_nottl_wl4`、`_forge`；去掉 (d2) 且去掉集有效期违例）、第 17 项 `InvNoAutoRecover`（`B7_norepin`、`B7_repin`）、第 13 项的可机检部分（重钉装入的是 `c*` 处的派生集、不使任何状态成熟、队列保留：`B7_repin`、`B7_repin_forge`；“动作体可填任意集摘要”与“v6 换锚路径”两个负控被查出）——各自在专用模型上成立，负控各被查出。**“严格按序”的负控在 v7 常量下仍未复现**（`B7n_strict_wl2 / wl4` 与“跳过”状态数相同）：越界条目只在集有效期 / (d2) 已使其后条目一并失效时才出现。
6. **C.4 第 25 项（合成，登记侧）**：`CoreV7BA` 的 `S7_*`——`InvConsumeWitnessed`、`InvBASetsFromWitnessed`、`InvBAStall`、`InvUnbond` / `InvUnbondT` / `InvUnbondM`、`InvAnchorAge`、`InvLatch`、`InvNoPreOpenExit`、`InvNoOneWay`、`InvBootPerCkpt` 在长停 45 天 + 见证迟 2 天（`S7_halt45_wl2`）、伪造 1 条 + 停 20 天（`S7_forge1_halt20`）、阻断 / 短暂不可见证（`S7_lucky1_tb1`）、持续阻断永不开放（`S7_blocked_never`：不开放、无入金、**不退出**）下穷尽成立；见证钥失守时 (g) 仍把每检查点新增限在 `I` 内（`S7_keyslost_forge1`）；回归 `R7_B6_ttl`（3 584）/ `R7_B13_fences_wl0`（718）与第四轮状态数相同。带重钉的合成运行 `S7_repin` 给出一条违例，见 L-6。合成不含 `ForceQueue`、主模型、多片（R5-6）。
7. **C.5 数值**：`T*` 全表（4…512）、§3.4 概率表、`BA_GRAD_N` 262 / 314、§5.2 额度表、`R(d)` 的 47 / 124 / 159 天逐值相符；重钉须在停滞后 **≤ 26 天**提案（`B7_repin_at26` 不退出、`_at27` 退出；文稿“约 25 天”成立），装入时集有效期 / 锚龄余 8 天；(d2) 之后长停可恢复窗在见证及时 / 晚一窗时不变（24.5 / 24 d，灌队 22.5 / 22 d；断供 34.5 / 28 d），见 L-5；“越过栅栏到退出”的读数订正见 L-9。

**违例、发现与须裁定点（R5-5；无盗取、多付、改去向类问题）**

| # | 级别 | 内容 | 建议 | 须裁定 |
|---|---|---|---|---|
| L-1 | 中（K-2 (c) 的残余；口径） | 作废窗 1 h 下 `InvNoStaleVoid` 的成立条件不是“窗 < 原因翻转最短间隔”：签名可签在假期末尾，窗 ≥ 1 刻时不论假期最短多长都违例（`WS7w_*`）。残余 = “诚实席签出作废后 1 h 内原因复真”，实际形态是诚实叫停期间一次短暂的假读数（RESUME-1 无持有时长） | 订正判据与 I-14b 前提；RESUME-1 对“本实例期间曾为真”的叫停加持有时长；窗长与 L-2 一起定 | **是**（口径 + 节点规则） |
| L-2 | 低中（实现，未机检） | `issuedAt` 在被聚合的 BLS 消息里：须规定确定性取值，否则各席签的不是同一条消息；端到端（单格凑齐过半数 + 上链）超过窗长即**落不了地**，而非迟到 | ES-D6 定取整规则与格长；窗长下限由台架时延定 | 交 ES-D6 |
| L-3 | 订正 + 一处数值 | K-1 闭合靠 `stopSeq`（收集不被清零）与时延上界，**不靠同笔**（两笔在同前提下同样无违例；同笔而沿用 v6 时延读法仍违例）。不留痕 ⇔ `stopSince` 龄 + max(持有, 作废时延) < 24 h；“先起”残余 = 一个作废时延；作废时延 ≥ 12 h 时任何时长的原因都可被留痕（`W7r_*_vl12_cm1_base` 违例、`vl11` 成立） | RESUME-3 一般硬上限 `min(24 h, 42 h / S)` 改为 `min(11 h, 42 h / S)`；订正说明 12 的归因 | **是**（数值） |
| L-4 | 中低（披露口径） | 伪造场景累计损失不以“攻破时余额”或 `Q(n̂)` 为界：伪造出金使 `C` 下降、额度重新放开，新入金再被付走（`Q7o_breach_dep_loss / _lossq`）。成立的是任一时刻敞口 ≤ `Q`、每检查点 ≤ `I`、每天 ≤ `min(R(d), D)` | 改 §4.6.6 §6 第 3 行、总结句与 §11.11 | **是**（披露） |
| L-5 | 低（口径） | (d2) 与集有效期是同一只钟、再紧一个 `T_PEND`，不是独立的第二道闸；见证及时 / 晚一窗 / 晚两窗时可恢复窗不变，**晚一窗半时少 ≥ 1 天**（`L7_out47_fl0_d5` 不可恢复，去掉 (d2) 可恢复） | 订正“两道独立的闸”；或把 (d2) 的界放到 31 d | 否 / 可选 |
| L-6 | 中（K-3 (3)；重钉） | 重钉后首条成熟所依据的旧已成熟状态（D2 名册、`crv` 根的来源）龄 = 提案时停滞天数 + 23 d：模型上界 **49 d**，超过 32 d 自第 9 天提案起、超过守卫者解绑 43 d 自第 21 天提案起。`InvAnchorAge`（(d2) 口径，锚取 `τ*`）成立，`InvUnbondM`（旧状态龄 < 32 d）在带重钉的合成运行里违例（`S7_repin`） | `executeRepin` 加“旧已成熟状态龄 ≤ 解绑期 − 余量”的判定（即重钉须在停滞约 18 天内提案），或在 I-39 / §11.10 写明此时依赖的是重钉集（新鲜）与 CRV-NODE-7 复算 | **是** |
| L-7 | 多片（交 ES-D10） | 暂定口径下，见证停滞片 t 的**一笔**跨片转入使接收片 s 此后每条条目都“含 t 的新流入”，s 的成熟一并挂住（`X7o_direct_xfer_stall`） | 改推迟粒度为“该笔流入对应的叶”，或 L3 拒绝停滞片转出 | 交 ES-D10 |
| L-8 | 低（例外 83 的块内顺序） | 应诉窗 8 d = `FQ_DEADLINE` + 1 d 是紧的：停链跨窗尾后复链的第一块须先消费到期的强制出罪、后执行挂起罚没 | 写入 ex-83 与门禁负例 | 交登记包 |
| L-9 | 低（订正，含第四轮） | “越过栅栏到退出”：第四轮把 TLC 违例时打印的搜索深度（84 / 126 层）当成了退出时刻。反例长度给出最早退出：全停链自停链起 **35 d**（越过可恢复窗 24.5 d 后 10.5 d），最晚 41–41.5 d（约 17 d）；断供自断供起 **56 d**（越过 34.5 d 后 21.5 d），最晚约 62 d。文稿的 17 d / 28–34.5 d / 62.5 d 是区间上端。另：v6 构造器最早第 35 天可退出（非 49） | 改 §0 / §4.6.5 / §4.9 / §6.5 / §11.2 为区间 | 否 |

**仅有界 / 小模型 / 未做的（有界结果不得当闭合结论引用）**

- **消息层只在小界内穷尽**（N = 5、N = 7；更大的界见 R5-4.1 表中“未跑完”行）；真实规模的 K-1 结论来自类计数模型，它把“`seq` 绑定下收集不被清零”作为建模前提（由消息层的 `InvNoInval` 支持），两者之间不是机检过的精化。
- **K-1 的 v6 绑定负控在 1 h 步长下有界**（`W7n_V6hash_n129_a64_h1_vl1_fine`：10 分钟、第 21 层）；违例取自 6 h 步长的同一配置。`W7_V7_n129_a64_h1_vl6_fine`（v7、逐席、1 h 步长、时延 6 h）被停、有界。
- **主模型含 M 届的组合与两片 + 诚实叫停（C.1 第 6 项）**：`J7_m_coopr_hon1`（配合轮换；诚实撤回留尾巴的一端）穷尽，`liveAge` ≤ 10；两片各一条 m 届 + 一次诚实叫停的 `J7_M01c_rr_hon1` / `J7q_M01c_rr_hon1` 各 5 分钟未跑完（第 33 层，`liveAge` 10 / 2，无违例）；含 M 届的 `J7_hmM_hon1`（`InvStall ≤ 55`）10 分钟到第 62 层（366 万个不同状态，最大停滞 37、`liveAge` 35，无违例；第四轮为第 61 层）——只比第四轮深一层，仍是有界。v7 的新规则不触及 M 届（M 届的叫停本来就作废不了），`liveAge` 上界在含 M 届时仍由退出线给出。
- **冷启动档**：`Tier` 的穷尽结果用缩小窗数（4 取 3）；真实窗数的两项各 4 分钟未跑完、无违例（`T7_k7m10_n2`：10 取 7、`n̂` 7 集，第 14 层、689 万状态；`T7_k5m7_n3`：7 取 5，第 11 层、489 万状态）。`Quota` 在 `n̂` 取 3 集的两项未跑完（`Q7n_flooralways_dep`：600 s、37 万状态；`Q7_base` 被停、作废），穷尽的是 2 集与 7 集（无出金请求）的配置。
- **合成只到登记侧**；`S7_lucky3_tb2`（3 次阻断 + 2 次不可见证）约 8 分钟未收敛（第 35 层、310 万状态，有界）。`ForceQueue` / 判据 L、Q、主模型的叫停 / 否决 / 轮换、多片、额度算术没有进合成模型。
- **C.2 第 9 项（否决侧逐席并入 / 离开）**：`V7_WD_n129_a44_hv44_vl1_fine` 5 分钟到第 28 层（20 万个不同状态，无违例；第四轮同类停在第 21 层）；A = 64 的同类本轮未运行。
- **C.4 第 20–24、26 项**：除 `L30_D1_d4` 外全部有界、无违例——`G2_M01c_hm_rr`（不依赖 `d1=m` 的 G-2）8 分钟到第 44 层（116 万个不同状态；第四轮 18 分钟到第 46 层，**没有更深**）；`maxalive` 约简的对拍 `RM_C12_M_coop1w_alivemax` / `RM_C12_M_coop1w` 各 2 分钟未完成（第 64 / 47 层），约简仍是纸面论证；M 届 + 配合轮换 + 存活联署的 `G4_M_coop_stall_am` / `G4_M_coop_duty_am`（`InvStall ≤ 55`、`InvDuty`、`InvConfirmP`）各 4 分钟到第 31 层；A 类届 `P_A11_cap_A_halt` 4 分钟到第 22 层；`L30_D2_d2`（D2 被俘获）7 分钟到第 76 层（3 100 万个不同状态，已见的被服务最坏值 74 步）。第 24 项的第二轮遗留清单（`lists/C4b.txt` 16 项及未列入清单的 6 项）与 `noalive` 的机检精化本轮未运行。
- **只有分析、没有机检的**：L-2（`issuedAt` 的取整与端到端时延）；C.6 的“D4-9(b) 期限按在场时长顺延”（未做）与“40 片余量”；探针 P-4；按片情形的“越过栅栏到退出”。

**作者估算复核（附录 C.5 / C.6）**

| # | 数值 | 文稿 | 机检 / 精确算 | 结论 |
|---|---|---|---|---|
| 27 | 越过栅栏到退出（全停链 / 见证晚一窗 / 断供） | 约 17 d / 约 14 d / 约 28–34.5 d；断供退出约 62.5 d | 自停链起最早 35 d、最晚 ≤ 41.5 d（`L7x_out140_*` 反例 71 个状态；`L7y_out140_fl0_le76` 违例、`_le82` 成立）；见证晚一窗相同；断供最早 56 d、最晚 ≤ 62.5 d（反例 113 个状态；`L7y_eth140_fl0_le118` 违例、`_le124` 成立）。按片情形未建模 | 文稿是上端；应写区间（L-9） |
| 26 | 强制请求最坏值：见证晚一窗；D2 被俘获 | 38 d（D1 被俘获 + 灌队、见证及时，第四轮） | 见证晚一窗（D1 被俘获 + 灌队）：被服务的最坏值 **37 d**（74 步；`L30_D1_d4` 穷尽，2 915 万个状态），再坏的情形不被服务而走退出；D2 被俘获：`L30_D2_d2` 未跑完（已见 37 d） | 38 d 仍是已知最大值；D2 一项有界 |
| 28 | 重钉提案期限；重钉后余量 | 停滞后约 25 天内；余约 7–9 天 | ≤ 26 天（一天步长、执行不拖延；执行拖 9 天时第 20 天提案也来不及：`B7_repin_at20_lag9`）；装入时 `τ*` 龄 22 d，余 8 天 | 成立 |
| 29 | `R(d)` 自首笔入金：1 000 万 / 5 000 万放完；恶意换库 | 约 47 / 124 天；约 159 天 | 47 / 124；159（= 35 + 124） | 成立 |
| 30 | `BA_GRAD_N` | 2% ⇒ 262、5% ⇒ 314 | 262、314；0% ⇒ 232 | 成立 |
| 31 | n = 4…40 的确定性边界与 §3.4 概率表 | §4.6.6 §3 | `T*` 逐值；30% 对手在 4…40 的任何 n 上都挡不住（初拟式在 n ∈ {4, 5, 7, 8, 10, 11, 14, 17, 20} 可挡）；概率表逐值相符（一处 1.6e-3 对 1.7e-3） | 成立 |
| P-3 | 重钉提案（停滞第 1 / 10 / 20 / 25 天）到首条成熟 | — | 提案后第 22–23 天；届时旧已成熟状态龄 24 / 33 / 43 / 48 d（L-6） | — |
| P-4 | 证明者断供 k 天后追平 | — | 按规约语义推演（未单独运行）：现集可见证全部待见证检查点，逐条在同一遍成熟循环里装下一集，追平 = 证明积压 + `T_PEND`；上限由首条的接受栅栏与 (d2) 给出（k ≤ 约 27–28 天） | — |
| C.6 | J-1 后“撤回 → 作废”的时延增量 | — | v6：持有 + 收集（串行）且可被清零；v7：max(持有, 收集)（并行），原因为假时任何叫停至多再在期 max + 1 步（`InvRelease`） | — |
| C.6 | 40 片、作废 1 h 的余量 | 无余量 | 硬上限 1.05 h 不变；v7 起不再被清零消耗，但合约窗 1 h（L-2）成为更紧的上限 | 仍无余量 |
| C.6 | `R(d)` 起点改为首笔入金 | — | 点火期 1 000 万满额兑付 47 天（v6 口径若爬坡已到顶为 10 天） | 披露项 |


### R5-1 文件清单（`v7/`）

| 文件 | 内容 |
|---|---|
| `CoreV7WdSet.tla` | **消息层小模型**（C.1 第 1、2、4 项；C.2 第 7 项）：单届 `stop / resume(c, i, W, V)`，具体位图 + 三类签名消息。接 `../v6/CoreV6WdSet2.tla`：撤回 / 作废消息带 `issuedAt` 与各自的窗（`WdW` / `VoidW`），绑定方式 `seq`（v7）/ `since` / `hash`，新增“两支同笔”动作 `SubmitBoth`（先撤后废、作废条件在撤回之后求值、撤回致结束则不作废）与 v7 RESUME-4 的“集合内诚实席同时签撤回与作废”；原因由真转假后至少保持 `CondHold` 刻；探针开关 `VoidAtStart`。否决格（`voidVeto`）= 同一对象取 `MaxInst = 1`（格一次性）、`TTL = ISSUE_W = 99`（无期限、`veto` 消息无 `issuedAt`）、绑定 `since` |
| `CoreV7Wd.tla` | **真实规模的类计数模型，子日步长**（C.1 第 3–5 项）：D1 129、D2 21 / 59 / 257 / 385；一步 = 1 / `SPD` 天（`SPD = 24` 即 1 h；带逐席并入 / 离开的 `Fine` 运行用 `SPD = 4`）。规则 `V7`（`stopSeq` 绑定 + 同笔）/ `SEQ2`（`stopSeq` 绑定、两笔）/ `V6`（`stopSetHash` 绑定：集合外席位才签、诚实签名人离开后才开始收集、**每次集合变化重收**）；`LateRule` = `since`（v7 RESUME-3：自 `stopSince` 起算）/ `voidable`（v6：自可作废起算） |
| `CoreV7.tla`（由 `../v6/CoreV6.tla` 加一个开关生成）、`mk7.py`、`batch7.sh` | 主模型：开关 `V7Same`（并入叫停 `J` 的同届作废与诚实撤回同笔落地，即 `sa ≥ HonDur`；`FALSE` = v6 的 `HonDur + VLAT`）。`v6` 预设下与 `CoreV6` 状态图相同（`R7_J1q_*` 回归） |
| `CoreV7VetoWd.tla`（由 `../v6/CoreV6VetoWd.tla` 生成） | `voidVeto(c, i, h, W, V)`：开关 `Same`（并入的诚实否决人不单独离开，撤回与作废同笔；对手仍可单独提交诚实撤回签名）。`Same = FALSE` 即第四轮候选改法 |
| `CoreV7Tier.tla` | **冷启动档位状态机**（C.7 第 36–39、41、45 项；C.3 第 18 项）：`Closed → Cold → G1 → G2`、k-of-m 窗计数（L3 锁存位 ∧ 锚登记计数器）、硬日落两支、`runoff`、入金闸、退出线。缩小常量：4 窗取 3、`n̂` 取 2 集、日落第 6 天、退出线 4 天（另有 10 取 7、`n̂` 7 集的运行） |
| `CoreV7Quota.tla` | **冷启动额度**（C.7 第 32–34、40、44 项）：`Q(n̂)`（含保底）、`D = max(Q, C) / 10`、`I = 2D·Δw`、`min(R(d), D)`；金额单位 50 万 USDC；伪造场景（证明、`T*` 把见证钥、D2 同失） |
| `CoreV7Vault.tla` | **不可变侧**（C.3 第 19 项；C.7 第 35 项）：`firstDepositAt` 前置与两钟取 max、`bootLiftedAt / liftBoot / proposeCap`、`R(d)` 起点 |
| `CoreV7Cold.tla` | `T*(n)` 在 n = 4…97 的确定性计数（C.7 第 42、43、45 项），每个 `(n, 对手, 离线, n_F)` 一个初始状态 |
| `CoreV7BA.tla` | **见证闸登记侧合成模型**（C.3 第 13、16、17 项；C.4 第 25 项；C.5 第 28 项）：`../v6/CoreV6BA.tla` + (d2) 锚龄栅栏 + 同实例定向重钉 + 开放闩（10 取 7）+ “已有过入金”前置与两钟取 max + D4-10 (g) + 见证钥失守；v6 开关下与 `CoreV6BA` 状态数相同（`R7_B*`） |
| `CoreV7Ev.tla` | EV-1 / 出罪 / 应诉窗 / 时效“或” / 解绑关系式 / `reportBalanceConflict` 时效的时间线模型（C.3 第 11、12 项） |
| `CoreV7Pool.tla`、`CoreV7Xs.tla`、`CoreV7Pv.tla` | C.3 第 14 项（`ExpertAttestRenew` 新鲜度按入队时刻）、第 15 项（跨片耦合与向未开放片转入）、第 10 项（被读字段 ⊆ `pv_digest` 原像）的专用小模型 |
| `ba_stats7.py` / `ba_stats7.out` | `T*(n)` 全表与性质、§3.4 概率表、`BA_GRAD_N`、§5.2 额度表、`R(d)` 放完天数、探针 P-5 / P-6 的整数精确核对（单线程 Python，无 JVM） |
| `run7.sh` / `gen7.sh` / `runlist.sh` | 运行脚本：**全程一把锁、任一时刻一个 JVM**；清单之间另有一把队列锁 |
| `ws.sh`、`wd.sh`、`tier.sh`、`ba.sh`、`lq7.sh`；`lists/*.sh`、`lists/*.txt` | 各模块的参数封装与各批清单（清单一经启动不再修改；改动另起新文件，`results.log` 的 `NOTE` 行说明哪一份生效） |
| `summ7.py`、`tr7.py`、`traces/`、`parts/`、`build_readme7.py` | 结果转表、反例压缩、本节的生成 |
| `results.log` | 每次运行一行；`NOTE` 行记手动停止、清单替换与原因 |

### R5-2 规约与抽象（相对第四轮）

**(1) 消息层 `CoreV7WdSet`。** 时间以“刻”计，一刻内可落多笔（同一块）。每份诚实撤回 / 作废签名带幽灵量“签给第几次叫停”与签出时刻。`SignLag = FALSE` 含“同一时间戳的块被重组”。新增幽灵量：`staleW`（原因为真时诚实签名人被其撤回签名移出）、`hoard`（撤回签名在签出 `STOP_ISSUE_WINDOW` 之后才生效）、`ninv`（集合变化使已收集签名失效的次数）。沿用第四轮的四处约简（席位按角色对称、原因只随刻变、诚实席同类同签、不可能再被接受的签名回收——本轮多一类：出窗的签名）；后三处仍是纸面论证。

**(2) 类计数 `CoreV7Wd`。** 第四轮的 `CoreV6Wd` 一步一天，靠开关 `Quick` 表示“诚实撤回落在宽限内”；K-1 的关键量（作废是否在自 `stopSince` 起 24 h 内落地）在那里只能取两端。本轮改为子日步长，把它变成状态性质：

| 量 | 规约中的写法 |
|---|---|
| 诚实原因 | 环境选何时成立、成立多久（至多 `CondMax` 步，一次）；成立期间诚实 `HS` 席叫停 / 续签 |
| RESUME-4 持有 | 原因为假超过 `HOLD` 步后诚实签名人签出撤回 |
| 作废收集 | 原因为假起每步进度 +1，满 `VL` 步即可提交；`V6` 规则下集合外席位才签（诚实签名人离开后才开始）、任何集合变化把进度清零 |
| 并入情形（v7） | 攻击者在集合内 ≥ `T_stop` 时诚实签名人不单独离开，`fd > HOLD ∧ 进度 ≥ VL` 时一笔“撤回 + 作废”抹去 |
| 对手 | 任意时刻起叫停 / 并入 / 续签（可借 1 天内的诚实叫停签名逐席并入）、撤回自己的全部或一席、**单独提交已存在的诚实撤回签名**（`hx`） |
| 留痕 | 叫停自 `stopSince` 起满 `GR` 步后以非作废方式结束 ⇒ `STREAK` 步尾巴；在期且已满 `GR` 步或尾巴未尽 ⇒ `observe` 被挡 |

`InvNoNewLever`：原因为假而 `observe` 被挡，只发生在节点规则本就无法满足的情形（`late`）。`LateRule = since` 时 `late` := “原因消失那一步，叫停自 `stopSince` 起的龄 + max(`HOLD`, `VL`) ≥ `GR`”。这把 K-1 写成了不依赖成对运行比较的不变量；第四轮的成对度量（`NEWBLK`，有 / 无对手自撤）另跑了一组（`W7m_*`）。

**(3) 主模型 `CoreV7`。** 只加开关 `V7Same`，其余同第四轮（诚实叫停是环境事件、`HonQuick` 两端）。它表达的是“并入情形下作废与诚实撤回同日落地”，前提（收集时延在宽限内、不被重收）由 (2) 机检，不在主模型里重证。

**(4) 冷启动档拆成四个模块**（`Tier` / `Quota` / `Vault` / `Cold`），各自带负控；登记侧的时间行为（集有效期、三道栅栏、重钉、开放闩与首笔入金）在 `CoreV7BA` 里合成。`Tier` 与 `Quota` 的“登记实现”与“条文函数”分开写（前者带变异开关，后者是独立写的幽灵谓词），所以 `InvTierDeterministic`、`InvNHatSmoothing` 一类性质查的是“实现不偏离条文”，对条文本身不构成证明——条文层面的性质是 `InvOpenKofM`、`InvRunoffExitReachable`、`InvSunsetEitherFirst`、`InvNoOneWay`、`InvDrainCapacity`、`InvLossBound`。

**(5) `CoreV7BA`** 相对 `CoreV6BA`：成熟谓词加 (d2)（锚 = 上一条已成熟检查点条目与最近一次生效重钉 `τ*` 的较新者）；`proposeRepin / executeRepin`（21 d 时间锁；`c*` = 提案时最新的真链已接受检查点；装入它带出的集；`c*` 不新于现集起源则只清提案；队列保留）；开放闩（最近 10 窗中 ≥ 7 窗有被直接见证且成熟的检查点；被跳过的窗记 0）；首笔入金（须开放闩 ∧ 已成熟状态龄 < `N1`）与 `enterExit` 两钟取 `max(·, firstDepositAt)`；伪造条目可带“超出 `I` 的新增出金”标记，(g) 开时永不成熟；`KeysLost`（真实集也签伪造条目）。

**(6) 没有建模 / 没有合成的**：`ForceQueue` 与 D4-9（仍只在 `CoreV6LQ`）；主模型的叫停 / 否决 / 轮换 / 存活联署与登记侧的见证闸仍是两个模型（`CoreV7BA` 里的两钟是登记侧的抽象：ALIVE-2 的 14 天政策，没有叫停）；多片（`CoreV7Xs` 只有三片的耦合骨架）；额度算术没有进 `CoreV7BA`（那里只有 (g) 的“超限 / 不超限”一位）；NDV 取数、BLS 验签、EIP-2537、gas。


### R5-3 性质（前四轮之外新增或改写的）

| 名称 | 定义 | 模块 |
|---|---|---|
| `InvNoReplay` / `InvNoReplayV` / `InvNoRejoin` / `InvNoHarm` / `InvNoStaleVoid` | 同第四轮，对象改为 v7 消息（`(k, stopSeq, issuedAt)`）与两支同笔 | `CoreV7WdSet` |
| `InvNoHoard` | 撤回签名不在签出 `STOP_ISSUE_WINDOW` 之后生效（R6-M4(a)） | `CoreV7WdSet` |
| `InvNoStaleWd`（观察） | 原因为真时没有诚实签名人被其撤回签名移出 | `CoreV7WdSet` |
| `InvNoInval` / `InvNoReset` | 并入 / 部分离开不使任何已收集签名失效 / 不使作废收集重来（C.1 第 4 项） | `CoreV7WdSet` / `CoreV7Wd` |
| `InvNoNewLever` | 原因为假而 `observe` 被挡（叫停已满宽限或 `LIVE_STREAK` 尾巴）⇒ `late`（见 R5-2 (2)）：对手的并入、离开、自撤、单独提交诚实撤回都不新增留痕 | `CoreV7Wd` |
| `InvNoTraceCL` | 同上，前提改为“原因本身持续时长 + max(`HOLD`, `VL`) ≥ 宽限”（“先起”变体的度量） | `CoreV7Wd` |
| `InvRelease`（子日） | 原因为假时同一次叫停连续在期 ≤ max(`HOLD`, `VL`) + 1 步 | `CoreV7Wd` |
| `InvLive10` | 主模型 `liveAge ≤ 10`（v7 下 K-1 的量级） | `CoreV7` |
| `InvVetoRelease` / `InvVetoBrake` / `InvVoidDelay` | 同第四轮，`Same = TRUE` | `CoreV7VetoWd` |
| `InvOpenKofM` | 按 v7 条文（近 M 窗中 ≥ K 窗有被直接见证且成熟的检查点、L3 锁存位成立、未日落）应翻转时档位确已翻转 | `CoreV7Tier` |
| `InvOpenLive` | 每个集 n ≥ 10、对手挡不住见证时，K 窗之后必已开放，与对手签不签无关 | `CoreV7Tier` |
| `InvSunsetNoExtend` / `InvSunsetEitherFirst` | 日落常量不被任何迁移改动；片未达 G1 时，以太坊镜像时刻已到或 L3 `boot_runoff` 已被见证之后入金闸恒假 | `CoreV7Tier` |
| `TierMonotone`（动作性质） | `tier` 只前进；`runoff` 只在 `< G1 → ≥ G1` 的那一步被清 | `CoreV7Tier` |
| `InvTierDeterministic` | 每次档位变化都等于独立写出的 v7 谓词（已提交锁存位 ∧ 计数器）的结果；兼作 `InvFoundationNeutral` 的动态一半 | `CoreV7Tier` |
| `InvRunoffExitReachable` | 开放之后，出金能力连续缺失不超过退出线而仍未进入退出的状态不存在 | `CoreV7Tier` |
| `InvNoOneWay` | 入金闸为真 ⇒ 档位 ≥ `Cold` 且现集成形 | `CoreV7Tier`、`CoreV7BA` |
| `InvBootDepositCap` / `InvBootOutflowRate` / `InvBootPerCkpt` / `InvDrainCapacity` / `InvNHatSmoothing` | C.7 第 32、33、34、40、44 项，左边是登记 / 热库的实现，右边是条文函数 | `CoreV7Quota` |
| `InvLossBound` | 伪造场景下累计被付的伪造出金 ≤ 攻破时余额 | `CoreV7Quota` |
| `InvNoPreOpenExit` / `InvVaultCeiling` / `BootLatched` / `InvRampFromDeposit` / `InvExitEnabled` | C.3 第 19 项、C.7 第 35 项、§4.3.3 说明 14；首笔入金后 49 天无已证状态则 `enterExit` 可调 | `CoreV7Vault` |
| `InvColdLiveness` / `InvColdSafety` / `InvThirty` / `InvFoundationNeutral` / `InvFlags` | C.7 第 42、43、45 项的确定性计数 | `CoreV7Cold` |
| `InvAnchorAge` | 任何成熟发生时，锚（上一条已成熟检查点或最近一次生效重钉）的龄 < 32 d | `CoreV7BA` |
| `InvNoAutoRecover` | 持续阻断且对手不放签时，没有重钉就没有任何条目成熟 | `CoreV7BA` |
| `InvExonerate` / `InvGuardianLocked` / `InvAdmitInLock` / `InvEvNotRunOut` / `InvConflictHorizon` | C.3 第 11、12 项（I-39） | `CoreV7Ev` |
| `InvPoolNoEvict`、`InvXsCouple` / `InvNoIntoClosed`、`InvPvBound` | C.3 第 14、15、10 项 | `CoreV7Pool`、`CoreV7Xs`、`CoreV7Pv` |


### R5-4 逐项结果

表中“无违例（穷尽）”= 该配置全状态空间跑完；“未跑完（有界）”= 到上限为止未见违例，**不得当闭合结论引用**；名字以 `n` 结尾的前缀（`WS7n_`、`W7n_`、`T7n_` …）是负控，`p` 是可达性探针（应“违例”），`o` 是观察项，`R7_` 是对前一轮的回归。

#### R5-4.1 C.1 第 1、2、4 项：消息层（`CoreV7WdSet`）

N = 5：3 诚实 + 2 攻击者（m 届，`T_stop` 2、过半数 3）或 4 + 1（h 届）；N = 7：4 + 3（`T_stop` 3、过半数 4）或 5 + 2；N = 9：5 + 4（`T_stop` 3、过半数 5）。`_s`：至 3 刻、`STOP_TTL` 2 刻、宽限 1 刻；`_t4` / `_t5`：至 4 / 5 刻、TTL 3、宽限 2；同届至多两次叫停（`_i3` 三次）；`_nolag` 含同一时间戳的块被重组。v7 取值：撤回 / 作废都绑 `seq`，作废窗 0 刻（同一刻内），撤回窗 1 刻（= `STOP_ISSUE_WINDOW`），两支可同笔。

**负控（v6 文本或单项退回）**

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `WS7n_v6text_voidreplay` | **违例** `InvNoReplayV` | — | 6912 / 44502 | 9 | 3 s |
| `WS7n_v6text_voidharm` | **违例** `InvNoHarm` | — | 6768 / 52994 | 9 | 4 s |
| `WS7n_hashvoid_replay` | **违例** `InvNoReplayV` | — | 5387 / 34327 | 9 | 4 s |
| `WS7n_hashvoid_harm` | **违例** `InvNoHarm` | — | 20375 / 133800 | 11 | 5 s |
| `WS7n_hashvoid_w0_replay` | 无违例（穷尽） | — | 82888 / 926516 | 19 | 16 s |
| `WS7n_sincevoid_nolag_replay` | **违例** `InvNoReplayV` | — | 5316 / 30683 | 9 | 3 s |
| `WS7n_sincevoid_nolag_harm` | **违例** `InvNoHarm` | — | 13949 / 81529 | 10 | 5 s |
| `WS7n_sincevoid_nolag_w0` | **违例** `InvNoReplayV` | — | 4928 / 30416 | 9 | 4 s |
| `WS7n_novoidwin_stalevoid` | **违例** `InvNoStaleVoid` | — | 2013 / 13010 | 8 | 3 s |
| `WS7n_nowdwin_hoard` | **违例** `InvNoHoard` | — | 11294 / 79911 | 10 | 4 s |
| `WS7n_noban_rejoin` | **违例** `InvNoRejoin` | — | 289 / 1818 | 6 | 2 s |
| `WS7n_noban_replay` | **违例** `InvNoReplay` | — | 16588 / 131505 | 10 | 4 s |
| `WS7n_hash_count` | **违例** `InvNoInval` | — | 559 / 3874 | 7 | 3 s |

**v7 规则**（`InvNoReplay`、`InvNoReplayV`、`InvNoRejoin`、`InvNoHarm`、`InvNoStaleVoid`、`InvNoHoard`、`InvBanned`、`InvQuorum`；`_count` 另查 `InvNoInval`）

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `WS7_n5_s` | 无违例（穷尽） | — | 14952 / 138022 | 16 | 5 s |
| `WS7_n5_s_nolag` | 无违例（穷尽） | — | 22363 / 202383 | 17 | 7 s |
| `WS7_n5_s_count` | 无违例（穷尽） | — | 22363 / 202383 | 17 | 8 s |
| `WS7_n5_h_s` | 无违例（穷尽） | — | 8034 / 78717 | 16 | 3 s |
| `WS7_n5_t4` | 无违例（穷尽） | — | 45911 / 414267 | 18 | 8 s |
| `WS7_n5_t4_nolag` | 无违例（穷尽） | — | 62544 / 566118 | 18 | 10 s |
| `WS7_n5_h_t4` | 无违例（穷尽） | — | 36469 / 313807 | 18 | 9 s |
| `WS7_n5_t4_count` | 无违例（穷尽） | — | 62544 / 566118 | 18 | 11 s |
| `WS7_n5_t5_nolag` | 无违例（穷尽） | — | 110893 / 1016649 | 20 | 14 s |
| `WS7_n7_t4_nolag` | 无违例（穷尽） | — | 153877 / 3170522 | 18 | 101 s |
| `WS7_n5_t5_i3_nolag` | 无违例（穷尽） | — | 126739 / 1123468 | 20 | 15 s |
| `WS7_n7_t5_nolag` | 无违例（穷尽） | — | 275532 / 5649930 | 20 | 175 s |
| `WS7_n9_s_nolag` | 未跑完（有界） | — | 23,344 / 1,449,516 | 9（进度） | 301 s |

说明：

- `seq` 绑定 + 两窗 + 同笔之下，上述性质在 N = 5（至 5 刻、含三次叫停）与 N = 7（至 4 刻）全部穷尽成立；N = 9 与 N = 7 至 5 刻见表（未跑完的为有界）。
- 退回 `stopSetHash`（只退作废一支，其余保持 v7）：无作废窗时重放与伤害都重现（`WS7n_hashvoid_replay / _harm`，对应第四轮 `WS_v6_n5_voidreplay / _s_voidharm`；整套 v6 文本即 `WS7n_v6text_*`）；**作废窗取“同一刻”时在本界内不再重现**（`WS7n_hashvoid_w0_replay` 穷尽无违例）——窗把“自然到期后同集合再起”的重放也挡住了，但失效次数（C.1 第 4 项）仍在（`WS7n_hash_count`）。
- 退回只绑 `(k, stopSince)`：同一时间戳重组下重放、伤害都重现，**加了作废窗也挡不住**（`WS7n_sincevoid_nolag_w0` 违例）——取序号而不取 `stopSince` 的理由成立。
- 去掉作废窗 ⇒ `InvNoStaleVoid` 违例（`WS7n_novoidwin_stalevoid`，对应 `WX_v6_stalevoid`）；去掉撤回窗 ⇒ `InvNoHoard` 违例（`WS7n_nowdwin_hoard`：R6-M4(a)）。
- **C.1 第 4 项**：`seq` 绑定下 `InvNoInval` 穷尽成立（`WS7_n5_s_count`、`WS7_n5_t4_count`）：并入 / 离开不使任何已收集签名失效；真实规模见 R5-4.2。

**C.1 第 2 项：作废窗与“原因由假复真”**（`InvNoStaleVoid`；`hold` = 原因转假后至少保持的刻数，`w` = 作废窗刻数，`start` = 诚实席只在原因转假的那一刻签作废——探针开关，**不是文稿规则**）

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `WS7w_hold1_w0_startFALSE` | 无违例（穷尽） | — | 94827 / 891420 | 18 | 13 s |
| `WS7w_hold1_w0_startTRUE` | 无违例（穷尽） | — | 83522 / 756962 | 19 | 12 s |
| `WS7w_hold1_w1_startFALSE` | **违例** `InvNoStaleVoid` | — | 2214 / 13690 | 8 | 2 s |
| `WS7w_hold1_w1_startTRUE` | **违例** `InvNoStaleVoid` | — | 1974 / 12677 | 8 | 4 s |
| `WS7w_hold1_w2_startFALSE` | **违例** `InvNoStaleVoid` | — | 2135 / 13286 | 8 | 2 s |
| `WS7w_hold1_w2_startTRUE` | **违例** `InvNoStaleVoid` | — | 2737 / 17419 | 8 | 3 s |
| `WS7w_hold2_w0_startFALSE` | 无违例（穷尽） | — | 88108 / 848133 | 18 | 15 s |
| `WS7w_hold2_w0_startTRUE` | 无违例（穷尽） | — | 72671 / 658882 | 18 | 11 s |
| `WS7w_hold2_w1_startFALSE` | **违例** `InvNoStaleVoid` | — | 3839 / 22316 | 9 | 3 s |
| `WS7w_hold2_w1_startTRUE` | 无违例（穷尽） | — | 81386 / 759899 | 18 | 12 s |
| `WS7w_hold2_w2_startFALSE` | **违例** `InvNoStaleVoid` | — | 3966 / 23097 | 9 | 3 s |
| `WS7w_hold2_w2_startTRUE` | **违例** `InvNoStaleVoid` | — | 4948 / 29713 | 9 | 5 s |
| `WS7w_hold3_w0_startFALSE` | 无违例（穷尽） | — | 71968 / 747005 | 18 | 14 s |
| `WS7w_hold3_w0_startTRUE` | 无违例（穷尽） | — | 55469 / 540761 | 18 | 11 s |
| `WS7w_hold3_w1_startFALSE` | **违例** `InvNoStaleVoid` | — | 9156 / 53032 | 10 | 4 s |
| `WS7w_hold3_w1_startTRUE` | 无违例（穷尽） | — | 62609 / 628116 | 18 | 13 s |
| `WS7w_hold3_w2_startFALSE` | **违例** `InvNoStaleVoid` | — | 10968 / 61672 | 10 | 4 s |
| `WS7w_hold3_w2_startTRUE` | 无违例（穷尽） | — | 66998 / 673962 | 18 | 13 s |

| 作废窗 w（刻） | 不加额外节点规则（`startFALSE`） | 只在转假那一刻签（`startTRUE`） |
|---|---|---|
| 0 | 成立（hold = 1 / 2 / 3） | 成立 |
| 1 | **违例**（hold = 1 / 2 / 3 都违例） | hold = 1 违例；hold ≥ 2 成立 |
| 2 | **违例** | hold ≤ 2 违例；hold = 3 成立 |

即：**“窗 < 原因翻转最短间隔”不是充分条件**。签名可以签在假期的最后一刻，下一刻原因复真时它仍在窗内（`WS7w_hold2_w1_startFALSE`：假期保持 2 刻、窗 1 刻，第 2 刻签出、第 3 刻原因复真、攻击者以自己两席加这一份旧签名作废诚实叫停）。成立的条件是“签出之后窗内原因不复真”；只有加上“每个假期只在开头签一次”这样的规则，才变成 `w <` 假期最短长度。结论与建议见 R5-5 L-1。

**观察：撤回窗 1 d**

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `WS7o_stalewd_w1` | **违例** `InvNoStaleWd` | — | 1949 / 13160 | 8 | 3 s |
| `WS7o_stalewd_w0` | 无违例（穷尽） | — | 11539 / 101119 | 16 | 5 s |

`STOP_ISSUE_WINDOW`（1 d）之内原因复真时，诚实签名人仍可被其已签出的撤回签名移出并封禁（`WS7o_stalewd_w1`）；窗取“同一刻”时不出现。v6 下诚实签名人签出即自行提交，后果相同；v7 的并入情形里撤回签名要等作废凑齐才提交，这段时间里对手可单独提交它（与“原因反复”的既有残余同类，不判违例）。

#### R5-4.2 C.1 第 3–5 项：真实规模、子日步长（`CoreV7Wd`）

D1：n = 129、`T_stop` 44、过半数 65、诚实叫停 44 席；一步 1 h（`_spd4`：6 h），`HOLD` = 1 步，`VL` = 作废收集时延（步）。

**负控**

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `W7n_V6_n129_a44_h1_vl23_voidable` | **违例** `InvNoNewLever` | HOLD=23 | 4060 / 68791 | 25 | 5 s |
| `W7n_V6_n129_a44_h1_vl23_voidable_noadvwd` | **违例** `InvNoNewLever` | HOLD=23 | 4270 / 17070 | 25 | 2 s |
| `W7n_V6_n129_a64_h1_vl23_voidable` | **违例** `InvNoNewLever` | HOLD=23 | 22132 / 363685 | 25 | 17 s |
| `W7n_V6_n129_a64_h1_vl23_voidable_noadvwd` | **违例** `InvNoNewLever` | HOLD=23 | 23165 / 88695 | 25 | 6 s |
| `W7n_V7_n129_a44_h1_vl23_voidable` | **违例** `InvNoNewLever` | HOLD=23 | 7541 / 117447 | 25 | 6 s |
| `W7n_V6hash_n129_a64_h1_vl1_fine` | 未跑完（有界） | HOLD=4 | 171,784 / 7,212,462 | 21（进度） | 601 s |
| `W7n_V6hash_n129_a64_spd4_fine` | **违例** `InvNoNewLever` | HOLD=3 | 159 / 2391 | 6 | 3 s |
| `W7n_V6hash_n129_a64_spd4_fine_release` | **违例** `InvRelease` | HOLD=2 | 136 / 1951 | 6 | 3 s |

度量列：`HOLD` = 原因为假时同一次叫停连续在期的最长步数；`BLK` = 原因为假而 `observe` 被挡的最长连续步数（封顶 192 = 8 天）；`RST` = 作废收集被清零的次数。

- `W7n_V6_*_voidable`：v6 的 RESUME-3 读法（时延自“可作废”起算，`VL` = 23 h 合规）下，原因只持续 1 h 的诚实叫停被留痕——**第四轮 K-1 反例重现**（最短轨迹是“先起”变体：攻击者先起、诚实并入、`stopSince` 取攻击者那次；`traces/W7n_V6_voidable_K1.txt`）。这个读法下不变量对“对手不自撤”也违例（叫停在作废落地前站满宽限、`observe` 被挡到作废落地为止），自撤的作用体现在下面的成对度量里。把规则换成 v7 的同笔而读法不变，同样违例（`W7n_V7_n129_a44_h1_vl23_voidable`）：**关掉 K-1 的是时延的起算点与上界，不是同笔本身**。
- `W7n_V6hash_*_fine`：v6 绑定（`stopSetHash`）下对手逐席并入 / 离开把作废收集反复清零，一条纯攻击者叫停在 `VL` = 1 步时也作废不掉、站满宽限（`traces/W7n_V6hash_jitter.txt`：6 h 步长，第 6 层违例，只用了两次清零；1 h 步长的同一配置 10 分钟内只到第 21 层，有界）。`InvRelease` 同样违例。这是第四轮 K-2 (b) 在子日步长下的形态：v6 下“作废时延在宽限内”这一前提本身可被对手破坏。

**成对度量（第四轮的形式）**：原因只持续一步（`cm1`），比较允许 / 不允许对手撤回自己（`aw`）时“原因为假而 `observe` 被挡”的最长连续步数 `BLK`

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `W7m_V6_n129_a44_vl23_voidable_cm1_awTRUE` | 无违例（穷尽） | BLK=192 HOLD=24 | 12753 / 208497 | 216 | 8 s |
| `W7m_V7_n129_a44_vl23_cm1_awTRUE` | 无违例（穷尽） | BLK=191 HOLD=23 | 18924 / 307233 | 215 | 10 s |
| `W7m_V7_n129_a44_vl22_cm1_awTRUE` | 无违例（穷尽） | BLK=190 HOLD=22 | 17392 / 282353 | 214 | 9 s |
| `W7m_V7_n129_a44_vl1_cm1_awTRUE` | 无违例（穷尽） | HOLD=1 | 24 / 433 | 5 | 3 s |
| `W7m_V7_n129_a64_vl1_cm1_awTRUE` | 无违例（穷尽） | HOLD=1 | 46 / 1065 | 5 | 2 s |
| `W7m_V6_n129_a44_vl23_voidable_cm1_awFALSE` | 无违例（穷尽） | BLK=24 HOLD=24 | 8337 / 34461 | 48 | 3 s |
| `W7m_V7_n129_a44_vl23_cm1_awFALSE` | 无违例（穷尽） | BLK=23 HOLD=23 | 7738 / 32065 | 47 | 3 s |
| `W7m_V7_n129_a44_vl22_cm1_awFALSE` | 无违例（穷尽） | BLK=22 HOLD=22 | 7117 / 29489 | 46 | 3 s |
| `W7m_V7_n129_a44_vl1_cm1_awFALSE` | 无违例（穷尽） | HOLD=1 | 18 / 85 | 6 | 2 s |
| `W7m_V7_n129_a64_vl1_cm1_awFALSE` | 无违例（穷尽） | HOLD=1 | 33 / 189 | 6 | 2 s |

v6（读法 `voidable`、`VL` = 23 h）：不自撤 24 步（1 天，作废落地为止）对自撤 192 步（封顶）——第四轮的“1 → 7 天”。v7 在 `VL` = 1 h 时两者都为 0；`VL` = 22 / 23 h 时仍是 22–23 步对 190 步以上：作废时延本身 ≥ 12 h 时“先起”变体使任何时长的原因都可被留痕（L-3），与规则是否同笔无关。

**v7 规则**（`InvNoNewLever`、`InvBrake`、`InvRelease`、`InvOnce`；`since` 读法）

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `W7_V7_n129_a1_h1_vl1` | 无违例（穷尽） | BLK=169 HOLD=1 | 486 / 8961 | 194 | 3 s |
| `W7_V7_n129_a1_h1_vl2` | 无违例（穷尽） | BLK=169 HOLD=1 | 486 / 8961 | 193 | 2 s |
| `W7_V7_n129_a1_h1_vl6` | 无违例（穷尽） | BLK=169 HOLD=1 | 486 / 8961 | 193 | 3 s |
| `W7_V7_n129_a1_h1_vl23` | 无违例（穷尽） | BLK=169 HOLD=1 | 484 / 8929 | 193 | 3 s |
| `W7_V7_n129_a43_h1_vl1` | 无违例（穷尽） | BLK=169 HOLD=1 | 486 / 9537 | 194 | 2 s |
| `W7_V7_n129_a43_h1_vl2` | 无违例（穷尽） | BLK=169 HOLD=1 | 486 / 9537 | 193 | 2 s |
| `W7_V7_n129_a43_h1_vl6` | 无违例（穷尽） | BLK=169 HOLD=1 | 486 / 9537 | 193 | 3 s |
| `W7_V7_n129_a43_h1_vl23` | 无违例（穷尽） | BLK=169 HOLD=1 | 484 / 9505 | 193 | 3 s |
| `W7_V7_n129_a44_h1_vl1` | 无违例（穷尽） | BLK=169 HOLD=1 | 1188 / 21377 | 194 | 3 s |
| `W7_V7_n129_a44_h1_vl2` | 无违例（穷尽） | BLK=170 HOLD=2 | 2319 / 40193 | 194 | 3 s |
| `W7_V7_n129_a44_h1_vl6` | 无违例（穷尽） | BLK=174 HOLD=6 | 9623 / 159777 | 198 | 6 s |
| `W7_V7_n129_a44_h1_vl23` | 无违例（穷尽） | BLK=191 HOLD=23 | 77626 / 1256529 | 215 | 25 s |
| `W7_V7_n129_a64_h1_vl1` | 无违例（穷尽） | BLK=169 HOLD=1 | 2274 / 57289 | 195 | 4 s |
| `W7_V7_n129_a64_h1_vl2` | 无违例（穷尽） | BLK=170 HOLD=2 | 4557 / 104673 | 194 | 5 s |
| `W7_V7_n129_a64_h1_vl6` | 无违例（穷尽） | BLK=174 HOLD=6 | 19239 / 382049 | 198 | 11 s |
| `W7_V7_n129_a64_h1_vl23` | 无违例（穷尽） | BLK=191 HOLD=23 | 155360 / 2660553 | 215 | 55 s |
| `W7_SEQ2_n129_a44_h1_vl1` | 无违例（穷尽） | BLK=169 HOLD=1 | 1188 / 21377 | 194 | 3 s |
| `W7_SEQ2_n129_a44_h1_vl6` | 无违例（穷尽） | BLK=174 HOLD=6 | 8438 / 140817 | 198 | 4 s |
| `W7_SEQ2_n129_a64_h1_vl1` | 无违例（穷尽） | BLK=169 HOLD=1 | 2274 / 57289 | 195 | 5 s |
| `W7_SEQ2_n129_a64_h1_vl6` | 无违例（穷尽） | BLK=174 HOLD=6 | 16869 / 344129 | 198 | 9 s |
| `W7_V7_n21_a10_h1_vl1` | 无违例（穷尽） | BLK=169 HOLD=1 | 2274 / 57289 | 195 | 4 s |
| `W7_V7_n21_a10_h1_vl6` | 无违例（穷尽） | BLK=174 HOLD=6 | 19239 / 382049 | 198 | 11 s |
| `W7_V7_n21_a8_h1_vl1` | 无违例（穷尽） | BLK=169 HOLD=1 | 1188 / 21377 | 194 | 3 s |
| `W7_V7_n21_a8_h1_vl6` | 无违例（穷尽） | BLK=174 HOLD=6 | 9623 / 159777 | 198 | 5 s |
| `W7_V7_n59_a29_h1_vl1` | 无违例（穷尽） | BLK=169 HOLD=1 | 2274 / 57289 | 195 | 4 s |
| `W7_V7_n59_a29_h1_vl6` | 无违例（穷尽） | BLK=174 HOLD=6 | 19239 / 382049 | 198 | 10 s |
| `W7_V7_n257_a128_h1_vl1` | 无违例（穷尽） | BLK=169 HOLD=1 | 2274 / 57289 | 195 | 4 s |
| `W7_V7_n257_a128_h1_vl6` | 无违例（穷尽） | BLK=174 HOLD=6 | 19239 / 382049 | 198 | 10 s |
| `W7_V7_n385_a192_h1_vl1` | 无违例（穷尽） | BLK=169 HOLD=1 | 2274 / 57289 | 195 | 4 s |
| `W7_V7_n385_a192_h1_vl6` | 无违例（穷尽） | BLK=174 HOLD=6 | 19239 / 382049 | 198 | 11 s |
| `W7_V7_n385_a129_h1_vl1` | 无违例（穷尽） | BLK=169 HOLD=1 | 1188 / 21377 | 194 | 3 s |
| `W7_V7_n385_a129_h1_vl6` | 无违例（穷尽） | BLK=174 HOLD=6 | 9623 / 159777 | 198 | 5 s |

**逐席并入 / 离开（`Fine`）与失效次数（C.1 第 4 项）**

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `W7_V7_n129_a44_spd4_vl1_fine` | 无违例（穷尽） | BLK=29 HOLD=1 | 556 / 24421 | 37 | 3 s |
| `W7_V7_n129_a44_spd4_vl3_fine` | 无违例（穷尽） | BLK=31 HOLD=3 | 839 / 34957 | 37 | 4 s |
| `W7_V7_n129_a64_spd4_vl1_fine` | 无违例（穷尽） | BLK=29 HOLD=1 | 2398 / 119809 | 38 | 7 s |
| `W7_V7_n129_a64_spd4_vl3_fine` | 无违例（穷尽） | BLK=31 HOLD=3 | 9044 / 385549 | 41 | 16 s |
| `W7_V7_n21_a10_spd4_vl1_fine` | 无违例（穷尽） | BLK=29 HOLD=1 | 1098 / 57229 | 37 | 5 s |
| `W7n_V6hash_n129_a64_spd4_rst_inv` | **违例** `InvNoReset` | HOLD=2 | 92 / 1826 | 6 | 2 s |
| `W7n_V6hash_n21_a10_spd4_rst` | 无违例（穷尽） | RST=5 BLK=32 HOLD=4 | 8112 / 403357 | 64 | 12 s |
| `W7_V7_n129_a44_h1_vl1_fine` | 无违例（穷尽） | BLK=169 HOLD=1 | 13206 / 736381 | 197 | 38 s |
| `W7_V7_n129_a44_h1_vl6_fine` | 无违例（穷尽） | BLK=174 HOLD=6 | 22676 / 1140961 | 198 | 47 s |
| `W7_V7_n129_a64_h1_vl1_fine` | 无违例（穷尽） | BLK=169 HOLD=1 | 64879 / 3867973 | 197 | 214 s |
| `W7_V7_n129_a64_h1_vl6_fine` | 未跑完（有界） | HOLD=6 | 31,600 / 1,131,962 | 15（进度） | 111 s |
| `W7_V7_n21_a10_h1_vl1_fine` | 无违例（穷尽） | BLK=169 HOLD=1 | 8631 / 503341 | 194 | 27 s |
| `W7_SEQ2_n129_a64_h1_vl1_fine` | 无违例（穷尽） | BLK=169 HOLD=1 | 64879 / 3867973 | 197 | 218 s |

（C.1 第 4 项：v7 规则下 `InvNoReset` 成立——按规则本身收集就不被清零，真正的依据是消息层的 `InvNoInval`。第四轮的 40 / 126 是 v6 下“集合变化次数”的上界（`CoreV6Wd` 的 `_chg`），本轮没有重跑；本轮 v6 绑定负控的 `RST` 只计“已有进度被清零”的次数：n = 21、A = 10 为 5，D1 的 `_rst_inv` 在第 6 层即违例。）

**残余的精确位置（以“诚实方独自也会留痕”为唯一免责：`LateRule = voidable`）与“先起”变体（C.1 第 5 项）**

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `W7_V7_n129_a44_h1_vl1_cl_prestart` | **违例** `InvNoTraceCL` | BLK=142 HOLD=1 | 659 / 12709 | 167 | 3 s |
| `W7_V7_n129_a44_h1_vl1_cl_noprestart` | 无违例（穷尽） | BLK=169 HOLD=1 | 913 / 15793 | 194 | 2 s |
| `W7_V7_n129_a44_h1_vl6_cl_prestart` | **违例** `InvNoTraceCL` | BLK=1 HOLD=6 | 2044 / 35767 | 25 | 5 s |
| `W7_V7_n129_a44_h1_vl6_cl_noprestart` | 无违例（穷尽） | BLK=174 HOLD=6 | 7923 / 127953 | 198 | 4 s |
| `W7r_V7_n129_a44_vl1_base_noprestart` | 无违例（穷尽） | BLK=169 HOLD=1 | 913 / 15793 | 194 | 3 s |
| `W7r_V7_n129_a44_vl1_base_prestart` | **违例** `InvNoNewLever` | BLK=129 HOLD=1 | 637 / 12341 | 154 | 3 s |
| `W7r_V7_n129_a44_vl2_base_noprestart` | **违例** `InvNoNewLever` | BLK=163 HOLD=2 | 1252 / 20981 | 187 | 4 s |
| `W7r_V7_n129_a64_vl1_base_noprestart` | 无违例（穷尽） | BLK=169 HOLD=1 | 1652 / 38569 | 194 | 3 s |
| `W7r_V7_n129_a64_vl1_base_prestart` | **违例** `InvNoNewLever` | BLK=5 HOLD=1 | 747 / 22500 | 31 | 4 s |
| `W7r_V7_n129_a64_vl2_base_noprestart` | **违例** `InvNoNewLever` | BLK=8 HOLD=2 | 935 / 19942 | 32 | 3 s |
| `W7r_V7_n129_a44_h2_vl2_base_noprestart` | 无违例（穷尽） | BLK=170 HOLD=2 | 2499 / 41169 | 194 | 4 s |
| `W7r_V7_n129_a1_vl6_base` | 无违例（穷尽） | BLK=169 HOLD=1 | 488 / 8993 | 194 | 2 s |
| `W7r_V7_n129_a44_vl11_cm1_base` | 无违例（穷尽） | HOLD=11 | 2134 / 35233 | 24 | 4 s |
| `W7r_V7_n129_a44_vl12_cm1_base` | **违例** `InvNoNewLever` | HOLD=12 | 2607 / 41737 | 25 | 4 s |
| `W7r_V7_n129_a44_vl12_cm1_base_noprestart` | 无违例（穷尽） | HOLD=12 | 239 / 3841 | 16 | 2 s |

（`W7r_*` 的 `InvNoNewLever` 用“基线读法”：只有诚实方独自也会留痕时才免责；`_cm1` = 原因只持续一步。）

读法（机检结论 + 由它直接读出的算式）：

- v7 规则下，**原因为假而 `observe` 被挡，当且仅当“原因消失时叫停自 `stopSince` 起的龄 + max(`HOLD`, `VL`) ≥ 24 h”**（`W7_V7_*` 全部穷尽成立；D1 的 A ∈ {1, 43, 44, 64}、D2 的 n = 21 / 59 / 257 / 385）。对手的并入、离开、续签、自撤、单独提交诚实撤回签名都不改变这个判据；`InvRelease`：原因为假时任何一次叫停至多再在期 max(`HOLD`, `VL`) + 1 步。
- **“两支同笔”在模型里不是承重件**：`SEQ2`（`stopSeq` 绑定、两笔）同样穷尽成立。承重的是 (i) `stopSeq` 绑定——收集不被并入 / 离开清零（`InvNoReset`；v6 绑定下清零次数见 `NEWRST`）；(ii) RESUME-3 并入情形的起算点。同笔的好处是不出现“诚实签名人已离开并封禁、作废却还没落地”的中间态，无害。
- 与“诚实方独自也会留痕”相比多出来的区间：原因持续时长 ∈ [24 h − max(`HOLD`, `VL`), 24 h − `HOLD`)。`VL ≤ HOLD`（目标 1 h）时为空（`W7r_*_vl1_base_noprestart` 成立），`VL` = 2 h 时宽 1 h（`W7r_*_vl2_base_noprestart` 违例）。
- **“先起”变体（C.1 第 5 项）**：攻击者先起叫停，诚实原因在其被作废之前成立并入，`stopSince` 取攻击者那次——诚实方的宽限预算被吃掉至多一个 `VL`（`W7_V7_*_cl_prestart` 违例、`_cl_noprestart` 成立；`VL` = 6 h 的轨迹：先起 6 h、原因持续 17 h、原因消失时龄已 23 h）。v7 下**残余量级 = 一个作废时延**：`VL` = 1 h 时只有持续 22–23 h 的原因受影响；`VL` 越大残余越大，`VL ≥ 12 h` 时任何时长的原因都可被留痕（先起 12 h + 作废再收 12 h）。所以 K-1 的闭合以“作废端到端时延远小于宽限”为前提；这在 v6 做不到（可被清零），v7 做得到。

#### R5-4.3 C.1 第 3、6 项：主模型（`CoreV7`，开关 `V7Same`）

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `R7_J1q_m_hon1_v6` | 无违例（穷尽） | maxstall=6 maxlive=11 maxrec=6 maxshard=6 | 4720 / 10742 | 105 | 3 s |
| `R7_J1q_m_hon2_v6` | 无违例（穷尽） | maxstall=10 maxlive=19 maxrec=10 maxshard=10 | 19790 / 60360 | 105 | 7 s |
| `R7_J1q_m_hon1_nowd_v6` | 无违例（穷尽） | maxstall=3 maxlive=4 maxrec=3 maxshard=3 | 3627 / 9173 | 105 | 3 s |
| `J7_m_hon0` | 无违例（穷尽） | maxstall=2 maxlive=2 maxrec=2 maxshard=2 | 424 / 719 | 105 | 3 s |
| `J7q_h_hon1` | 无违例（穷尽） | maxstall=1 maxlive=2 maxrec=1 maxshard=1 | 63 / 112 | 9 | 2 s |
| `J7q_m_hon1` | 无违例（穷尽） | maxstall=3 maxlive=2 maxrec=3 maxshard=3 | 3350 / 8608 | 105 | 3 s |
| `J7q_m_hon1_nowd` | 无违例（穷尽） | maxstall=3 maxlive=2 maxrec=3 maxshard=3 | 3350 / 8608 | 105 | 4 s |
| `J7q_m_hon2` | 无违例（穷尽） | maxstall=4 maxlive=2 maxrec=4 maxshard=4 | 8458 / 34662 | 105 | 5 s |
| `J7q_m_hon3` | 无违例（穷尽） | maxstall=5 maxlive=2 maxrec=5 maxshard=5 | 15627 / 77567 | 105 | 9 s |
| `J7q_m_coop_hon1` | 无违例（穷尽） | maxstall=5 maxlive=2 maxrec=5 maxshard=5 | 233510 / 1756387 | 105 | 104 s |
| `J7qr_m_hon2` | 无违例（穷尽） | maxstall=6 maxlive=2 maxrec=6 maxshard=6 | 150352 / 1127305 | 105 | 80 s |
| `J7qr_m_hon3` | 无违例（穷尽） | maxstall=7 maxlive=2 maxrec=7 maxshard=7 | 266988 / 2461897 | 105 | 172 s |
| `J7qx_m_hon4` | 无违例（穷尽） | maxstall=9 maxlive=2 maxrec=9 maxshard=9 | 412716 / 4229688 | 105 | 299 s |
| `J7_m_hon1` | 无违例（穷尽） | maxstall=6 maxlive=10 maxrec=6 maxshard=6 | 6762 / 14276 | 105 | 4 s |
| `J7_m_hon3` | 无违例（穷尽） | maxstall=14 maxlive=26 maxrec=14 maxshard=14 | 334786 / 957041 | 105 | 35 s |
| `J7_ms3_m_hon1` | 无违例（穷尽） | maxstall=6 maxlive=10 maxrec=6 maxshard=6 | 10116 / 28052 | 105 | 5 s |
| `J7_m_coopr_hon1` | 无违例（穷尽） | maxstall=9 maxlive=10 maxrec=9 maxshard=9 | 120294 / 399230 | 105 | 23 s |
| `J7_M01c_rr_hon1` | 未跑完（有界） | maxstall=12 maxlive=10 maxrec=12 maxshard=12 | 876,609 / 4,070,976 | 33（进度） | 301 s |
| `J7q_M01c_rr_hon1` | 未跑完（有界） | maxstall=9 maxlive=2 maxrec=9 maxshard=9 | 577,626 / 3,057,497 | 33（进度） | 301 s |
| `J7_hmM_hon1` | 未跑完（有界） | maxstall=37 maxlive=35 maxrec=36 maxshard=37 | 3,662,068 / 21,197,875 | 62（进度） | 602 s |

- 回归：`v6` 预设下 `R7_J1q_m_hon1_v6` / `_hon2_v6` / `_nowd_v6` 与第四轮 `J1q_m_hon1`（4 720 个不同状态、`liveAge` 11）/ `J1q_m_hon2`（19 790、19）/ `J1q_m_hon1_nowd`（3 627、4）逐值相同——**退回 v6 开关即重现 K-1 的量级**。
- v7（`V7Same = TRUE`，`HonQuick`：诚实原因在宽限内消失）：一至四次诚实叫停、有无对手自撤、配合轮换，`liveAge` ≤ 2、最大停滞 3–9 天，`InvLive10` / `InvNoExit` / `InvHold` 全部穷尽成立——与“没有诚实叫停”的基线（`J7_m_hon0`：2）相同；第四轮有界的三次、四次（`J1qr_m_hon3`、`J1qx_m_hon4`）本轮穷尽。
- 不带 `HonQuick` 的一端（诚实原因自己就持续过宽限：`J7_m_hon1` / `J7_m_hon3` / `J7_ms3_m_hon1` / `J7_m_coopr_hon1`）`liveAge` 10 / 26 / 10 / 10：这是 G-8 的设计代价（诚实方独自撤回也留尾巴，§11.2 已披露），不是对手带来的。
- C.1 第 6 项（含 M 届、两片）：有界，见 R5-0。

#### R5-4.4 C.2：`voidVeto` 撤回支（`CoreV7VetoWd`；消息层见 R5-4.1 的 `VS7*`）

**消息层（第 7 项）**：否决格 = 一次性实例、无期限、`veto` 消息无 `issuedAt`、作废 / 撤回绑 `(h, c, k, 格.since)`、作废窗“同一刻”、撤回窗 1 刻。

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `VS7n_hash_count` | **违例** `InvNoInval` | — | 648 / 4097 | 7 | 2 s |
| `VS7n_noissuedat` | **违例** `InvNoStaleVoid` | — | 3773 / 27997 | 8 | 3 s |
| `VS7n_since_twoshot_nolag` | **违例** `InvNoReplayV` | — | 5006 / 28874 | 9 | 4 s |
| `VS7_n5_s` | 无违例（穷尽） | — | 30115 / 426909 | 15 | 8 s |
| `VS7_n5_t4` | 无违例（穷尽） | — | 90384 / 1301663 | 16 | 16 s |
| `VS7_n5_h_t4` | 无违例（穷尽） | — | 49905 / 668332 | 17 | 13 s |
| `VS7_n7_t4` | 无违例（穷尽） | — | 240290 / 8774826 | 18 | 261 s |

- `since` 绑定在“格一次性”之下无重放面（含同时间戳重组，`VS7_n5_*`、`VS7_n7_t4` 穷尽）；同样的绑定若格可再起一次即可重放（`VS7n_since_twoshot_nolag`）——所以结论依赖“同一 `(c, k)` 作废后再 `veto` 回退”这一条，实现须有负例。
- 绑格 `setHash`：失效重现（`VS7n_hash_count`；只查了“是否发生失效”，附录所说的“次数翻倍”没有计数）；去掉 `issuedAt`：`InvNoStaleVoid` 违例（`VS7n_noissuedat`）。作废窗与原因反复的关系同 R5-4.1（L-1 同样适用于 `voidVeto`）。

**类计数（第 8、9 项）**：D1 与 D2 各规模，`VL` = 作废时延（天），`Same = TRUE`（`_same0` 是第四轮候选改法的回归；`V7_CUR_*_v6` 是 v6 合约，`Same = FALSE`；`DELAY` = 时间锁届满后最晚执行的天数）

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `V7_WD_n129_a44_hv44_vl1_same0` | 无违例（穷尽） | DELAY=30 | 445340 / 2609341 | 53 | 25 s |
| `V7_WD_NOLV_n129_a44_hv44_vl1` | **违例** `InvVoidDelay` | — | 25869 / 149422 | 23 | 4 s |
| `V7_WD_n129_a0_hv44_vl1` | 无违例（穷尽） | DELAY=30 | 193375 / 394005 | 53 | 8 s |
| `V7_WD_n129_a1_hv44_vl1` | 无违例（穷尽） | DELAY=30 | 388273 / 2322965 | 53 | 24 s |
| `V7_WD_n129_a21_hv44_vl1` | 无违例（穷尽） | DELAY=30 | 388273 / 2322965 | 53 | 25 s |
| `V7_WD_n129_a43_hv44_vl1` | 无违例（穷尽） | DELAY=30 | 388273 / 2343293 | 53 | 26 s |
| `V7_WD_n129_a44_hv44_vl1` | 无违例（穷尽） | DELAY=30 | 447078 / 2711377 | 53 | 30 s |
| `V7_WD_n129_a64_hv44_vl1` | 无违例（穷尽） | DELAY=30 | 702497 / 6977081 | 53 | 80 s |
| `V7_WD_n129_a1_hv64_vl1` | 无违例（穷尽） | DELAY=30 | 388273 / 2322965 | 53 | 24 s |
| `V7_WD_n129_a0_hv65_vl1` | 无违例（穷尽） | DELAY=30 | 193375 / 394005 | 53 | 8 s |
| `V7_WD_n129_a64_hv65_vl1` | 无违例（穷尽） | DELAY=30 | 702497 / 6977081 | 53 | 82 s |
| `V7_WD_n129_a0_hv86_vl1` | 无违例（穷尽） | DELAY=30 | 193375 / 394005 | 53 | 7 s |
| `V7_WD_n129_a43_hv86_vl1` | 无违例（穷尽） | DELAY=30 | 388273 / 2343293 | 53 | 26 s |
| `V7_WD_n129_a44_hv44_vl0` | 无违例（穷尽） | DELAY=30 | 419693 / 2499215 | 53 | 26 s |
| `V7_WD_n129_a64_hv44_vl2` | 无违例（穷尽） | DELAY=30 | 732753 / 7323225 | 53 | 86 s |
| `V7_WD_n21_a3_hv8_vl1` | 无违例（穷尽） | DELAY=30 | 388273 / 2322965 | 53 | 24 s |
| `V7_WD_n21_a10_hv8_vl1` | 无违例（穷尽） | DELAY=30 | 702497 / 6977081 | 53 | 80 s |
| `V7_WD_n385_a64_hv129_vl1` | 无违例（穷尽） | DELAY=30 | 388273 / 2322965 | 53 | 24 s |
| `V7_WD_n385_a192_hv129_vl1` | 无违例（穷尽） | DELAY=30 | 702497 / 6977081 | 53 | 80 s |
| `V7_WD_n129_a44_hv44_vl1_reld2` | 无违例（穷尽） | DELAY=30 | 382761 / 2343195 | 53 | 30 s |
| `V7_WD_n129_a44_hv44_vl1_reld1` | **违例** `InvVetoRelease` | — | 454 / 1990 | 12 | 2 s |
| `V7_WD_n129_a64_hv44_vl1_reld2` | 无违例（穷尽） | DELAY=30 | 601741 / 6019922 | 53 | 74 s |
| `V7_WD_n129_a1_hv44_vl1_reld1` | 无违例（穷尽） | DELAY=30 | 273688 / 1666265 | 53 | 22 s |
| `V7_CUR_n129_a44_hv44_vl1_v6` | **违例** `InvVetoRelease` | — | 313 / 837 | 10 | 2 s |
| `V7_CUR_n129_a0_hv65_vl1_v6` | **违例** `InvVetoRelease` | — | 146 / 203 | 11 | 3 s |
| `V7_CUR_n129_a20_hv44_vl1_v6` | 无违例（穷尽） | DELAY=30 | 379979 / 1475107 | 53 | 9 s |
| `V7_WD_n129_a44_hv44_vl1_fine` | 未跑完（有界） | DELAY=6 | 199,933 / 4,260,966 | 28（进度） | 301 s |

#### R5-4.5 C.7：冷启动档

**档位、k-of-m、日落、run-off（`CoreV7Tier`；第 36–39、41、45 项，C.3 第 18 项）**

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `T7n_consec` | **违例** `InvOpenKofM` | — | 2258 / 5319 | 5 | 3 s |
| `T7n_sigrate` | **违例** `InvOpenKofM` | — | 3336 / 11271 | 6 | 3 s |
| `T7n_sigrate_live` | **违例** `InvOpenLive` | — | 11 / 11 | 4 | 2 s |
| `T7n_heightonly` | **违例** `InvSunsetEitherFirst` | — | 18088 / 57722 | 7 | 3 s |
| `T7n_govextend` | **违例** `InvSunsetNoExtend` | — | 19 / 19 | 4 | 2 s |
| `T7n_govset` | **违例** `InvTierDeterministic` | — | 19 / 19 | 4 | 3 s |
| `T7n_fskip` | **违例** `InvTierDeterministic` | — | 1375 / 6507 | 6 | 2 s |
| `T7n_degradeback` | **违例** `TierMonotone` | — | 6955 / 19494 | 6 | 3 s |
| `T7n_degradeback_det` | **违例** `InvTierDeterministic` | — | 7461 / 20188 | 6 | 4 s |
| `T7n_runoffstopspay` | **违例** `InvRunoffExitReachable` | — | 205124 / 1346827 | 9 | 11 s |
| `T7p_cold` | **违例** `ProbeNoCold` | — | 1215 / 2818 | 5 | 2 s |
| `T7p_g1` | **违例** `ProbeNoG1` | — | 2289 / 5423 | 5 | 3 s |
| `T7p_g2` | **违例** `ProbeNoG2` | — | 4493 / 15674 | 5 | 3 s |
| `T7p_runoff` | **违例** `ProbeNoRunoff` | — | 14789 / 42751 | 7 | 3 s |
| `T7p_runoff_cleared` | **违例** `ProbeNoRunoffCleared` | — | 62610 / 305754 | 8 | 6 s |
| `T7p_exit` | **违例** `ProbeNoExit` | — | 204715 / 1380177 | 9 | 12 s |
| `T7_base` | 无违例（穷尽） | — | 718142 / 10781720 | 18 | 66 s |
| `T7_multi` | 无违例（穷尽） | — | 1489717 / 32942515 | 18 | 190 s |
| `T7_live` | 无违例（穷尽） | — | 12 / 13 | 12 | 2 s |
| `T7_live262` | 无违例（穷尽） | — | 426 / 854 | 16 | 2 s |
| `T7o_fastchain` | **违例** `InvNoDepAfterHeight` | — | 21794 / 86615 | 6 | 4 s |
| `T7_skip1` | 无违例（穷尽） | — | 373268 / 3449257 | 18 | 30 s |
| `T7_k7m10_n2` | 未跑完（有界） | — | 6,889,200 / 12,050,986 | 14（进度） | 241 s |
| `T7_k5m7_n3` | 未跑完（有界） | — | 4,889,098 / 12,348,682 | 11（进度） | 241 s |

- 负控全部被查出：连续窗 + 缺窗清零（`T7n_consec`）、签名率门槛（`T7n_sigrate`、`T7n_sigrate_live`：对手不签即永不开放）、只看高度（`T7n_heightonly`：链慢时日落被推后）、治理可写日落（`T7n_govextend`）、委员会可置位（`T7n_govset`）、`F_CAN_SIGN` 跳过开放条件（`T7n_fskip`）、降级回退（`T7n_degradeback`）、run-off 同时停出金（`T7n_runoffstopspay`：出金停而不退出）。
- 可达性：`Cold`、`G1`、`G2`（多片）、`runoff`、**日落后达成 G1 而恢复入金**（`T7p_runoff_cleared`）、退出，都可达。
- `T7_live` / `T7_live262`：每个集 n ≥ 10、没有可被跳过的窗时，K 窗之后必已开放（`InvOpenLive`），与对手签不签无关；同一配置加签名率门槛即永不开放（`T7n_sigrate_live`）。
- 真实窗数（10 取 7、`n̂` 7 集）的运行见表尾（有界与否以表为准）。
- 观察 `T7o_fastchain`：若 NiuMeta 出块可快于 6 s，L3 的高度日落会早于以太坊镜像时刻，其间（到下一条被直接见证的条目带出 `boot_runoff` 为止）锚登记的入金闸仍为真。块间隔不可能短于 6 s 时不出现；否则须在 L3 摄取侧另挡。

**额度（`CoreV7Quota`；第 32–34、40、44 项）**

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `Q7n_ncur` | **违例** `InvBootDepositCap` | — | 78 / 859 | 4 | 2 s |
| `Q7n_nmax` | **违例** `InvNHatSmoothing` | — | 30 / 475 | 4 | 2 s |
| `Q7n_flooralways` | **违例** `InvNHatSmoothing` | — | — | （进度） | 2 s |
| `Q7n_flooralways_dep` | 未跑完（有界） | — | 369,531 / 45,368,637 | 13（进度） | 602 s |
| `Q7n_dq` | **违例** `InvDrainCapacity` | — | 56 / 917 | 3 | 2 s |
| `Q7n_paymax` | **违例** `InvBootOutflowRate` | — | 88 / 1567 | 4 | 3 s |
| `Q7n_nog` | **违例** `InvBootPerCkpt` | — | 41 / 851 | 4 | 2 s |
| `Q7_nh7` | 无违例（穷尽） | — | 4608 / 221186 | 14 | 5 s |
| `Q7_n4` | 无违例（穷尽） | — | 6336 / 1216516 | 14 | 19 s |
| `Q7_breach` | 无违例（穷尽） | — | 3012 / 218161 | 35 | 6 s |
| `Q7_breach_dep` | 无违例（穷尽） | — | 26532 / 1911601 | 36 | 33 s |
| `Q7o_breach_dep_loss` | **违例** `InvLossBound` | — | 43 / 937 | 4 | 2 s |
| `Q7p_breach_loss` | **违例** `ProbeNoLoss` | — | 36 / 837 | 4 | 2 s |
| `Q7_base_nh2` | 无违例（穷尽） | — | 71604 / 10310979 | 14 | 133 s |
| `Q7n_flooralways_dep_nh2` | 无违例（穷尽） | — | 143208 / 20621955 | 16 | 253 s |
| `Q7o_breach_dep_lossq` | **违例** `InvLossQuota` | — | 7160 / 418237 | 14 | 9 s |
| `Q7_breach_nodep_lossq` | 无违例（穷尽） | — | 3012 / 218161 | 35 | 5 s |

- 负控：`n̂` 取当窗 n 且 n 一窗内暴涨（`Q7n_ncur`）、`n̂` 取最大值（`Q7n_nmax`）、保底在 n̂ < 10 也生效（`Q7n_flooralways`：`InvNHatSmoothing` 违例；但 `InvBootDepositCap` 不违例——入金闸另有 `n̂ ≥ 10`，`Q7n_flooralways_dep_nh2` 穷尽）、日额取 `Q(n̂)/10`（`Q7n_dq`：n 跌到 4 时出金能力低于 `min(R, C/10)`）、热库日额取较大者（`Q7n_paymax`）、去掉 (g)（`Q7n_nog`）。
- 伪造场景（`Q7_breach*`、`Q7o_*`）：见 L-4。`Q7_base`（`n̂` 取 3 集、n ∈ {4, 20, 232}）状态空间约 40 万、每状态 190 余个后继，600 s 内跑不完；穷尽的是 `Q7_base_nh2`（2 集）、`Q7_n4`、`Q7_nh7`（7 集、无出金请求）。

**不可变侧（`CoreV7Vault`；C.3 第 19 项、C.7 第 35 项、`firstDepositAt`）**

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `U7n_v6exit` | **违例** `InvNoPreOpenExit` | — | 32826 / 483379 | 37 | 3 s |
| `U7n_v6exit_neveropen_35` | 无违例（穷尽） | — | 1327 / 15218 | 101 | 3 s |
| `U7n_v6exit_neveropen_49` | **违例** `ProbeNoExitBefore49` | — | 497 / 7473 | 42 | 2 s |
| `U7n_preonly` | **违例** `InvNoPreOpenExit` | — | 46893 / 697729 | 42 | 3 s |
| `U7n_v6cap` | **违例** `InvVaultCeiling` | — | 2 / 4 | 2 | 2 s |
| `U7n_v6ramp` | **违例** `InvRampFromDeposit` | — | 267 / 1910 | 24 | 2 s |
| `U7o_reglie` | **违例** `InvVaultCeiling` | — | 2 / 3 | 2 | 2 s |
| `U7p_exit` | **违例** `ProbeNoExit` | — | 48591 / 724035 | 42 | 3 s |
| `U7p_lift` | **违例** `ProbeNoLift` | — | 11 / 213 | 6 | 3 s |
| `U7_exit` | 无违例（穷尽） | — | 177887 / 2613753 | 65 | 6 s |
| `U7_neveropen` | 无违例（穷尽） | — | 926 / 14817 | 100 | 2 s |
| `U7_ceil` | 无违例（穷尽） | — | 13 / 833 | 6 | 2 s |
| `U7_ramp` | 无违例（穷尽） | — | 1951 / 15609 | 65 | 3 s |

- v6 构造器（`U7n_v6exit*`）：开放之前即可进入退出；最早第 35 天（存活联署一次也没落地时），存活联署照 ALIVE-2 签到第 14 天则为第 49 天——文稿“约第 49–55 天”是后一种。只加前置而两钟不取 max（`U7n_preonly`）：首笔入金当天即可退出。
- `U7o_reglie`：锚登记谎报 `bridgeFinalAll()` 时 `liftBoot` 可被调（`InvVaultCeiling` 的“只在 `bridgeFinalAll` 为真时置”一半不成立）——文稿 §4.3.3 说明 13 已写明这一点及其理由（可换部件被全域俘获时本来就能换库），列为观察。

**门限的确定性计数（`CoreV7Cold`；第 42、43、45 项）**

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `C7n_draft` | **违例** `InvColdLiveness` | — | — | （进度） | 2 s |
| `C7n_draft_thirty` | **违例** `InvThirty` | — | — | （进度） | 2 s |
| `C7n_half` | **违例** `InvColdSafety` | — | — | （进度） | 2 s |
| `C7n_fsign` | **违例** `InvFoundationNeutral` | — | — | （进度） | 2 s |
| `C7_star` | 无违例（穷尽） | — | 382506 / 765012 | 1 | 5 s |
| `C7_star97` | 无违例（穷尽） | — | 11542804 / 23085608 | 1 | 32 s |

**算术与探针（`ba_stats7.py`，无 JVM；C.5 第 29–31 项、P-5、P-6）**

```
== T*(n) = min(T_BFT(n), T(n)), n = 4 .. 512 ==
smallest n with T(n) defined: 26 (text: 26)
T* monotone non-decreasing: True
T* >= floor(n/2) + 1 for all n: True
n <= 97 => T* = T_BFT: True ; n >= 98 => T* = T(n): True
n in 26..512 with T(n) > T_BFT(n): all of 26..95 and [97]
n with T(n) = T_BFT(n): [96, 98, 99, 100] (text: 96 equal, 97 the only later point with T > T_BFT)
T*(n) / blocking number n - T* + 1, n = 4 .. 40:
  4:3/2  5:4/2  6:5/2  7:5/3  8:6/3  9:7/3  10:7/4  11:8/4  12:9/4  13:9/5  14:10/5  15:11/5  16:11/6  17:12/6  18:13/6  19:13/7  20:14/7  21:15/7  22:15/8  23:16/8  24:17/8  25:17/9  26:18/9  27:19/9  28:19/10  29:20/10  30:21/10  31:21/11  32:22/11  33:23/11  34:23/12  35:24/12  36:25/12  37:25/13  38:26/13  39:27/13  40:27/14
spot values (text: T*(20) = 14, T*(47) = 32, T*(100) = 67, T*(129) = 80, T*(232) = 128, T*(262) = 141): {10: 7, 15: 11, 20: 14, 40: 27, 47: 32, 100: 67, 129: 80, 232: 128, 262: 141}

== C.7 #42 / #43 deterministic bounds, n = 4 .. 40 ==
adversary + offline <= n - T* => witness reachable (honest online >= T*): True
adversary < T* => no forged witness; any two witnesses share >= 2T* - n >= 1 seats: min 2T* - n = 1
n in 4..40 where floor(0.3 n) adversaries can block alone (>= n - T* + 1): none
   with the first-draft formula max(ceil(2n/3) + 1, T_BFT): [4, 5, 7, 8, 10, 11, 14, 17, 20]
   with T = floor(n/2): two disjoint quorums exist (2T <= n) for every n; forging needs only {10: 5, 20: 10, 40: 20}

== section 3.4 table (binomial; forge = P[adv >= T], block = P[adv >= n - T + 1]) ==
  n  formula   T  blk#  forge30  block30  forge1/3 block1/3
   7 draft     6    2   3.8e-03  6.7e-01  6.9e-03  7.4e-01 
   7 T*        5    3   2.9e-02  3.5e-01  4.5e-02  4.3e-01 
  13 draft    10    4   6.5e-04  5.8e-01  1.6e-03  6.8e-01 
  13 T*        9    5   4.0e-03  3.5e-01  8.8e-03  4.5e-01 
  20 draft    15    6   4.3e-05  5.8e-01  1.7e-04  7.0e-01 
  20 T*       14    7   2.6e-04  3.9e-01  8.8e-04  5.2e-01 
  40 draft    28   13   2.1e-07  4.2e-01  2.4e-06  6.0e-01 
  40 T*       27   14   1.1e-06  3.0e-01  1.0e-05  4.7e-01 
 129 BFT      87   43   2.1e-18  2.3e-01  2.7e-15  5.3e-01 
 129 T*       80   50   5.8e-14  2.1e-02  2.6e-11  1.1e-01 
 232 BFT     155   78   8.0e-31  1.3e-01  2.4e-25  4.9e-01 
 232 T*      128  105   1.5e-15  6.9e-07  7.2e-12  1.1e-04 
 262 BFT     175   88   1.5e-34  1.2e-01  2.2e-28  4.9e-01 
 262 T*      141  122   9.1e-16  1.3e-08  7.7e-12  6.1e-06 

== C.5 #30 BA_GRAD_N: smallest n such that for all m in n..512, P[Bin(m, 0.3) >= m - T*(m) + 1 - ceil(x m)] <= 1e-6 ==
  x =    0%: 232    (v6 BA_OPEN_N_MIN: 232)
  x =    2%: 262    (text: 2% => 262, 5% => 314)
  x =    5%: 314    (text: 2% => 262, 5% => 314)

== section 5.2: Q / D / I / S (USDC) ==
  n-hat   4  T*   3  Q 0.862 M  D 0.086 M  I 0.172 M  S 0.017 M
  n-hat   9  T*   7  Q 1.940 M  D 0.194 M  I 0.388 M  S 0.039 M
  n-hat  10  T*   7  Q 10.000 M  D 1.000 M  I 2.000 M  S 0.200 M
  n-hat  15  T*  11  Q 10.000 M  D 1.000 M  I 2.000 M  S 0.200 M
  n-hat  20  T*  14  Q 10.000 M  D 1.000 M  I 2.000 M  S 0.200 M
  n-hat  40  T*  27  Q 10.000 M  D 1.000 M  I 2.000 M  S 0.200 M
  n-hat  46  T*  31  Q 10.000 M  D 1.000 M  I 2.000 M  S 0.200 M
  n-hat  47  T*  32  Q 10.129 M  D 1.013 M  I 2.026 M  S 0.203 M
  n-hat 100  T*  67  Q 21.552 M  D 2.155 M  I 4.310 M  S 0.431 M
  n-hat 129  T*  80  Q 27.802 M  D 2.780 M  I 5.560 M  S 0.556 M
  n-hat 232  T* 128  Q 50.000 M  D 5.000 M  I 10.000 M  S 1.000 M
  n-hat 262  T* 141  Q 50.000 M  D 5.000 M  I 10.000 M  S 1.000 M
  first n-hat above the floor: 47  step per expert above it: 0.2155 M

== C.5 #29: R(d) = min(100 000 + 5 000 (d - 1), 1 000 000) from the first deposit ==
  day R reaches 1 M: 181 (text: 181)
  10 M paid out after 47 days (text: 47); malicious hot swap: + 21 d time lock + 14 d = day 82 after queueing (text for 50 M: about 159)
  50 M paid out after 124 days (text: 124); malicious hot swap: + 21 d time lock + 14 d = day 159 after queueing (text for 50 M: about 159)

== P-5: witness formation, n in 4..40, foundation share 50 - 90 %, foundation seats offline 0 - 5 ==
  all external seats sign  formed in 960 / 1090 cells (88.1 %); failures by offline count: {2: 15, 3: 29, 4: 39, 5: 47}
  no external seat signs   formed in 375 / 1090 cells (34.4 %); failures by offline count: {0: 72, 1: 94, 2: 124, 3: 136, 4: 142, 5: 147}
  foundation offline seats tolerated with all externals signing = n - T*:  {4: 1, 7: 2, 10: 3, 13: 4, 15: 4, 20: 6, 30: 9, 40: 13}
  n = 20, n_F = 15: F_CAN_SIGN True  F_CAN_BLOCK True  EXT_CAN_SIGN False ; 7 foundation seats offline => signers 13 < T* = 14

== P-6: n-hat = min of the last 7 installed n under churn of +-2 per window (uniform step in -2..2 inside a band; 200 000 windows, seed 7) ==
  band        deposits closed (n-hat < 10)   open/close flips per 100 windows   Q above the floor   mean Q
  n in [ 6, 10]    98.9 %                          0.91                                0.0 %            1.530 M
  n in [ 8, 12]    77.0 %                          6.41                                0.0 %            3.661 M
  n in [ 9, 13]    61.6 %                          7.32                                0.0 %            5.037 M
  n in [10, 14]     0.0 %                          0.00                                0.0 %            10.000 M
  n in [12, 16]     0.0 %                          0.00                                0.0 %            10.000 M
  n in [43, 47]     0.0 %                          0.00                                1.1 %            10.001 M
  n in [45, 49]     0.0 %                          0.00                               23.0 %            10.047 M
  n in [46, 50]     0.0 %                          0.00                               38.4 %            10.116 M
  n in [47, 51]     0.0 %                          0.00                              100.0 %            10.279 M
  n in [49, 53]     0.0 %                          0.00                              100.0 %            10.710 M
  (uniform churn inside a band is an illustration, not a forecast: the seven-window minimum makes the gate follow the LOW edge of the band)

== C.1 #2 / K-2 (c) arithmetic at D1 size (n 129, T_stop 44, majority 65) ==
  A = 64, honest signers 44: void needs  1 honest signatures from outside the set (21 honest seats outside); available by RESUME-1 whenever the reason reads false: True
  A = 44, honest signers 44: void needs 21 honest signatures from outside the set (41 honest seats outside); available by RESUME-1 whenever the reason reads false: True
  A =  0, honest signers 44: void needs 65 honest signatures from outside the set (85 honest seats outside); available by RESUME-1 whenever the reason reads false: True
  A =  0, honest signers 64: void needs 65 honest signatures from outside the set (65 honest seats outside); available by RESUME-1 whenever the reason reads false: True
```

#### R5-4.6 C.3：见证闸未建模的 6 条与 v7 改动

**第 13、16、17 项与 C.5 第 28 项、P-3（`CoreV7BA`，一步一天）**

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `R7_B6_ttl` | 无违例（穷尽） | PV=49 ANCH=30 REC=27 STALL=48 | 3584 / 5910 | 50 | 3 s |
| `R7_B13_fences_wl0` | 无违例（穷尽） | PV=49 ANCH=29 REC=27 STALL=48 | 718 / 800 | 51 | 2 s |
| `B7n_nod2_nottl_wl4` | **违例** `InvAnchorAge` | PV=49 ANCH=32 REC=27 STALL=48 | 6495 / 11536 | 50 | 2 s |
| `B7n_nod2_nottl_forge` | **违例** `InvAnchorAge` | PV=42 ANCH=33 REC=30 STALL=41 | 10149 / 13435 | 42 | 3 s |
| `B7_d2_nottl_wl4` | 无违例（穷尽） | PV=49 ANCH=30 REC=27 STALL=48 | 6633 / 11710 | 50 | 3 s |
| `B7_d2_nottl_forge` | 无违例（穷尽） | PV=49 ANCH=30 REC=27 STALL=48 | 37752 / 45454 | 51 | 3 s |
| `B7_d2_ttl_wl4` | 无违例（穷尽） | PV=49 ANCH=30 REC=27 STALL=48 | 9237 / 16534 | 50 | 3 s |
| `B7_d2_ttl_forge2` | 无违例（穷尽） | PV=49 ANCH=30 REC=28 STALL=48 | 2007513 / 2319759 | 53 | 48 s |
| `B7_d2_matured_nottl_wl4` | 无违例（穷尽） | PV=49 ANCH=30 REC=27 STALL=48 | 10698 / 18591 | 54 | 3 s |
| `B7_fences_d2_wl0` | 无违例（穷尽） | PV=49 ANCH=29 REC=27 STALL=48 | 718 / 800 | 50 | 2 s |
| `B7_fences_nod2_wl0` | 无违例（穷尽） | PV=49 ANCH=29 REC=27 STALL=48 | 718 / 800 | 50 | 2 s |
| `B7_fences_d2_wl1` | 无违例（穷尽） | PV=49 ANCH=29 REC=27 STALL=48 | 1705 / 2666 | 50 | 3 s |
| `B7_fences_nod2_wl1` | 无违例（穷尽） | PV=49 ANCH=29 REC=27 STALL=48 | 1705 / 2666 | 51 | 2 s |
| `B7_fences_d2_wl2` | 无违例（穷尽） | PV=49 ANCH=30 REC=27 STALL=48 | 3374 / 5525 | 51 | 2 s |
| `B7_fences_nod2_wl2` | 无违例（穷尽） | PV=49 ANCH=30 REC=27 STALL=48 | 3374 / 5525 | 51 | 3 s |
| `B7_fences_d2_wl4` | 无违例（穷尽） | PV=49 ANCH=30 REC=27 STALL=48 | 8757 / 15589 | 50 | 2 s |
| `B7_fences_nod2_wl4` | 无违例（穷尽） | PV=49 ANCH=30 REC=27 STALL=48 | 8757 / 15589 | 50 | 3 s |
| `B7n_strict_wl2` | 无违例（穷尽） | PV=49 ANCH=30 REC=27 STALL=48 | 3374 / 5525 | 51 | 2 s |
| `B7_skip_wl2` | 无违例（穷尽） | PV=49 ANCH=30 REC=27 STALL=48 | 3374 / 5525 | 51 | 3 s |
| `B7n_strict_wl4` | 无违例（穷尽） | PV=49 ANCH=30 REC=27 STALL=48 | 8757 / 15589 | 50 | 2 s |
| `B7_skip_wl4` | 无违例（穷尽） | PV=49 ANCH=30 REC=27 STALL=48 | 8757 / 15589 | 50 | 3 s |
| `B7n_autoinst` | **违例** `InvNoAutoRecover` | PV=11 ANCH=11 STALL=10 | 12 / 12 | 12 | 2 s |
| `B7n_v6swap` | **违例** `InvInheritLive` | PV=32 STALL=31 | 465 / 465 | 32 | 2 s |
| `B7n_v6swap_exit` | **违例** `InvNoExit` | PV=49 STALL=48 | 1036 / 1085 | 50 | 2 s |
| `B7_norepin` | 无违例（穷尽） | PV=49 STALL=48 | 50 / 51 | 50 | 3 s |
| `B7_repin` | 无违例（穷尽） | PV=49 ANCH=49 STALL=48 | 3962 / 4281 | 72 | 2 s |
| `B7_repin_lag9` | 无违例（穷尽） | PV=49 ANCH=49 STALL=48 | 18118 / 20400 | 73 | 4 s |
| `B7p_repin_recovers` | **违例** `ProbeNoRepinMat` | PV=39 ANCH=36 STALL=38 | 1195 / 1195 | 39 | 2 s |
| `B7_repin_sameblockers` | 无违例（穷尽） | PV=49 STALL=48 | 4141 / 4542 | 50 | 3 s |
| `B7p_repin_sameblockers` | 无违例（穷尽） | PV=49 STALL=48 | 4141 / 4542 | 50 | 2 s |
| `B7_repin_at1` | 无违例（穷尽） | PV=24 ANCH=24 STALL=23 | 62 / 63 | 62 | 3 s |
| `B7_repin_at10` | 无违例（穷尽） | PV=33 ANCH=33 STALL=32 | 71 / 72 | 71 | 2 s |
| `B7_repin_at20` | 无违例（穷尽） | PV=43 ANCH=43 STALL=42 | 81 / 82 | 81 | 2 s |
| `B7_repin_at24` | 无违例（穷尽） | PV=47 ANCH=47 STALL=46 | 85 / 86 | 85 | 2 s |
| `B7_repin_at25` | 无违例（穷尽） | PV=48 ANCH=48 STALL=47 | 86 / 87 | 86 | 3 s |
| `B7_repin_at26` | 无违例（穷尽） | PV=49 ANCH=49 STALL=48 | 87 / 88 | 87 | 2 s |
| `B7_repin_at27` | **违例** `InvNoExit` | PV=49 STALL=48 | 50 / 50 | 50 | 2 s |
| `B7_repin_at28` | **违例** `InvNoExit` | PV=49 STALL=48 | 50 / 50 | 50 | 3 s |
| `B7_repin_at29` | **违例** `InvNoExit` | PV=49 STALL=48 | 50 / 50 | 50 | 2 s |
| `B7_repin_at30` | **违例** `InvNoExit` | PV=49 STALL=48 | 50 / 50 | 50 | 2 s |
| `B7_repin_at20_lag9` | **违例** `InvNoExit` | PV=49 ANCH=49 STALL=48 | 93 / 99 | 81 | 3 s |
| `B7n_repinfree` | **违例** `InvBASetsFromWitnessed` | PV=32 ANCH=29 STALL=31 | 457 / 457 | 32 | 2 s |
| `B7n_repinfree_forge` | **违例** `InvConsumeWitnessed` | PV=26 ANCH=25 STALL=25 | 6638 / 6640 | 26 | 3 s |
| `B7_repin_forge` | 无违例（穷尽） | PV=49 ANCH=49 STALL=48 | 513724 / 568853 | 72 | 60 s |

- 回归：`R7_B6_ttl`（3 584）、`R7_B13_fences_wl0`（718）与第四轮 `B6_ttl`、`B13_fences_wl0` 的不同状态数相同。
- **第 16 项**：见 L-5。`ANCH` = 成熟发生时“上一条已成熟状态”的最大龄：不重钉时 ≤ 30。
- **第 17 项**：持续阻断、对手不放签、池在第 10 天换成可签的人：不重钉则什么都不成熟、约第 49 天退出（`B7_norepin`：50 个状态）；把“池组成变化即装入新集”写进模型即出现无重钉的成熟（`B7n_autoinst`）。
- **第 13 项**：重钉后恢复可达（`B7p_repin_recovers`）；重钉装入的是 `c*` 处的池，仍是同一批阻断者时不恢复（`B7_repin_sameblockers`、`B7p_repin_sameblockers`：探针不可达）；v6 换锚路径下新实例一条推进也收不进、随后退出（`B7n_v6swap`、`B7n_v6swap_exit`）；动作体可填任意集摘要（`B7n_repinfree`、`B7n_repinfree_forge`，说明见 L-9 末条）。
- **C.5 第 28 项 / P-3**（`B7_repin_at<P>`：池第 1 天起已可签、现集持续阻断、在停滞第 P 天提案）：P ≤ 26 不退出，P ≥ 27 退出先到；执行拖延 9 天时 P = 20 也来不及。提案后第 22–23 天首条成熟；`ANCH` = P + 23（L-6）。

**第 16 项在 12 h 步长下的复核（`CoreV7LQ` = `CoreV6LQ` + (d2)）**

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `R7_L29_out49_fl0_d2` | 无违例（穷尽） | LIVE=59 SERVED=60 WAIT=59 | 6449 / 7188 | 73 | 2 s |
| `R7_L29_out50_fl0_d2` | **违例** `InvNoDoom` | LIVE=59 SERVED=60 WAIT=59 | 6421 / 7121 | 65 | 3 s |
| `R7_L29_out48_fl0_d4` | 无违例（穷尽） | LIVE=59 SERVED=60 WAIT=59 | 7077 / 7808 | 77 | 2 s |
| `R7_L29_out49_fl0_d4` | **违例** `InvNoDoom` | LIVE=61 SERVED=61 WAIT=61 | 7228 / 7967 | 77 | 3 s |
| `L7_out41_fl0_d2` | 无违例（穷尽） | LIVE=51 SERVED=52 WAIT=51 | 5441 / 6060 | 65 | 2 s |
| `L7_out42_fl0_d2` | 无违例（穷尽） | LIVE=51 SERVED=52 WAIT=51 | 5563 / 6197 | 65 | 3 s |
| `L7_out43_fl0_d2` | 无违例（穷尽） | LIVE=53 SERVED=54 WAIT=53 | 5693 / 6342 | 67 | 3 s |
| `L7_out44_fl0_d2` | 无违例（穷尽） | LIVE=53 SERVED=54 WAIT=53 | 5815 / 6479 | 67 | 2 s |
| `L7_out45_fl0_d2` | 无违例（穷尽） | LIVE=55 SERVED=56 WAIT=55 | 5945 / 6624 | 69 | 3 s |
| `L7_out46_fl0_d2` | 无违例（穷尽） | LIVE=55 SERVED=56 WAIT=55 | 6067 / 6761 | 69 | 3 s |
| `L7_out47_fl0_d2` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 6197 / 6906 | 71 | 2 s |
| `L7_out48_fl0_d2` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 6319 / 7043 | 71 | 3 s |
| `L7_out49_fl0_d2` | 无违例（穷尽） | LIVE=59 SERVED=60 WAIT=59 | 6476 / 7215 | 75 | 3 s |
| `L7_out50_fl0_d2` | **违例** `InvNoDoom` | LIVE=59 SERVED=60 WAIT=59 | 6428 / 7126 | 65 | 3 s |
| `L7_out41_fl1_d2` | 无违例（穷尽） | LIVE=53 SERVED=54 WAIT=53 | 6208 / 6827 | 68 | 2 s |
| `L7_out42_fl1_d2` | 无违例（穷尽） | LIVE=55 SERVED=56 WAIT=55 | 6417 / 7051 | 69 | 2 s |
| `L7_out43_fl1_d2` | 无违例（穷尽） | LIVE=55 SERVED=56 WAIT=55 | 6639 / 7288 | 71 | 2 s |
| `L7_out44_fl1_d2` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 6862 / 7526 | 72 | 3 s |
| `L7_out45_fl1_d2` | 无违例（穷尽） | LIVE=59 SERVED=60 WAIT=59 | 7107 / 7786 | 75 | 2 s |
| `L7_out46_fl1_d2` | **违例** `InvNoDoom` | LIVE=59 SERVED=60 WAIT=59 | 7029 / 7649 | 64 | 3 s |
| `L7_out47_fl1_d2` | **违例** `InvNoDoom` | LIVE=58 SERVED=58 WAIT=58 | 6976 / 7570 | 62 | 2 s |
| `L7_out48_fl1_d2` | **违例** `InvNoDoom` | LIVE=57 SERVED=57 WAIT=57 | 6839 / 7417 | 60 | 3 s |
| `L7_out49_fl1_d2` | **违例** `InvNoDoom` | LIVE=56 SERVED=56 WAIT=56 | 6713 / 7278 | 59 | 3 s |
| `L7_out50_fl1_d2` | **违例** `InvNoDoom` | LIVE=57 SERVED=56 WAIT=57 | 6552 / 7103 | 59 | 3 s |
| `L7_out41_fl0_d4` | 无违例（穷尽） | LIVE=53 SERVED=54 WAIT=53 | 6026 / 6652 | 67 | 2 s |
| `L7_out42_fl0_d4` | 无违例（穷尽） | LIVE=53 SERVED=54 WAIT=53 | 6164 / 6805 | 67 | 3 s |
| `L7_out43_fl0_d4` | 无违例（穷尽） | LIVE=55 SERVED=56 WAIT=55 | 6310 / 6966 | 69 | 2 s |
| `L7_out44_fl0_d4` | 无违例（穷尽） | LIVE=55 SERVED=56 WAIT=55 | 6448 / 7119 | 69 | 3 s |
| `L7_out45_fl0_d4` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 6635 / 7321 | 75 | 3 s |
| `L7_out46_fl0_d4` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 6793 / 7494 | 75 | 2 s |
| `L7_out47_fl0_d4` | 无违例（穷尽） | LIVE=59 SERVED=60 WAIT=59 | 6980 / 7696 | 77 | 3 s |
| `L7_out48_fl0_d4` | 无违例（穷尽） | LIVE=59 SERVED=60 WAIT=59 | 7138 / 7869 | 77 | 3 s |
| `L7_out49_fl0_d4` | **违例** `InvNoDoom` | LIVE=61 SERVED=60 WAIT=61 | 7280 / 8014 | 75 | 2 s |
| `L7_out50_fl0_d4` | **违例** `InvNoDoom` | LIVE=61 SERVED=60 WAIT=61 | 7053 / 7731 | 64 | 3 s |
| `L7_out41_fl1_d4` | 无违例（穷尽） | LIVE=55 SERVED=56 WAIT=55 | 6675 / 7301 | 69 | 3 s |
| `L7_out42_fl1_d4` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 6935 / 7576 | 75 | 2 s |
| `L7_out43_fl1_d4` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 7159 / 7815 | 75 | 2 s |
| `L7_out44_fl1_d4` | 无违例（穷尽） | LIVE=59 SERVED=60 WAIT=59 | 7426 / 8097 | 77 | 3 s |
| `L7_out45_fl1_d4` | **违例** `InvNoDoom` | LIVE=61 SERVED=60 WAIT=61 | 7656 / 8331 | 75 | 3 s |
| `L7_out46_fl1_d4` | **违例** `InvNoDoom` | LIVE=60 SERVED=60 WAIT=60 | 7460 / 8075 | 64 | 2 s |
| `L7_out47_fl1_d4` | **违例** `InvNoDoom` | LIVE=57 SERVED=56 WAIT=57 | 7200 / 7776 | 60 | 3 s |
| `L7_out48_fl1_d4` | **违例** `InvNoDoom` | LIVE=57 SERVED=56 WAIT=57 | 7196 / 7768 | 60 | 2 s |
| `L7_out49_fl1_d4` | **违例** `InvNoDoom` | LIVE=57 SERVED=56 WAIT=57 | 7251 / 7823 | 60 | 3 s |
| `L7_out50_fl1_d4` | **违例** `InvNoDoom` | LIVE=56 SERVED=56 WAIT=56 | 7197 / 7766 | 59 | 3 s |
| `L7_eth54_fl0` | 无违例（穷尽） | LIVE=43 SERVED=44 WAIT=43 | 1219 / 1982 | 70 | 2 s |
| `L7_eth55_fl0` | 无违例（穷尽） | LIVE=45 SERVED=46 WAIT=45 | 1255 / 2032 | 71 | 3 s |
| `L7_eth56_fl0` | 无违例（穷尽） | LIVE=45 SERVED=46 WAIT=45 | 1269 / 2060 | 71 | 2 s |
| `L7_eth57_fl0` | 无违例（穷尽） | LIVE=47 SERVED=48 WAIT=47 | 1305 / 2110 | 73 | 2 s |
| `L7_eth66_fl0` | 无违例（穷尽） | LIVE=55 SERVED=56 WAIT=55 | 1519 / 2450 | 81 | 3 s |
| `L7_eth67_fl0` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 1555 / 2500 | 84 | 2 s |
| `L7_eth68_fl0` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 1569 / 2528 | 83 | 2 s |
| `L7_eth69_fl0` | 无违例（穷尽） | LIVE=59 SERVED=60 WAIT=59 | 1611 / 2584 | 86 | 3 s |
| `L7_eth70_fl0` | **违例** `InvNoDoom` | LIVE=59 SERVED=60 WAIT=59 | 1593 / 2549 | 82 | 2 s |
| `L7_eth54_fl1` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 5878 / 6641 | 84 | 3 s |
| `L7_eth55_fl1` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 6113 / 6890 | 86 | 2 s |
| `L7_eth56_fl1` | 无违例（穷尽） | LIVE=59 SERVED=60 WAIT=59 | 6374 / 7165 | 89 | 3 s |
| `L7_eth57_fl1` | **违例** `InvNoDoom` | LIVE=59 SERVED=60 WAIT=59 | 6491 / 7256 | 81 | 2 s |
| `L7_eth66_fl1` | **违例** `InvNoDoom` | LIVE=57 SERVED=56 WAIT=57 | 6781 / 7499 | 76 | 2 s |
| `L7_eth67_fl1` | **违例** `InvNoDoom` | LIVE=56 SERVED=56 WAIT=56 | 6735 / 7445 | 76 | 3 s |
| `L7_eth68_fl1` | **违例** `InvNoDoom` | LIVE=56 SERVED=56 WAIT=56 | 6550 / 7251 | 75 | 2 s |
| `L7_eth69_fl1` | **违例** `InvNoDoom` | LIVE=56 SERVED=56 WAIT=56 | 6946 / 7664 | 77 | 3 s |
| `L7_eth70_fl1` | **违例** `InvNoDoom` | LIVE=56 SERVED=56 WAIT=56 | 7060 / 7785 | 78 | 2 s |
| `L7x_out140_fl0` | **违例** `InvNoExit` | LIVE=70 SERVED=60 WAIT=82 | 9101 / 10245 | 84 | 3 s |
| `L7x_out140_fl1` | **违例** `InvNoExit` | LIVE=70 SERVED=60 WAIT=77 | 11716 / 12524 | 80 | 3 s |
| `L7x_out140_fl0_d4` | **违例** `InvNoExit` | LIVE=70 SERVED=60 WAIT=82 | 10022 / 11173 | 84 | 2 s |
| `L7x_eth140_fl0` | **违例** `InvNoExit` | LIVE=70 SERVED=60 WAIT=110 | 2627 / 4292 | 126 | 3 s |
| `L7x_eth140_fl1` | **违例** `InvNoExit` | LIVE=70 SERVED=60 WAIT=110 | 22452 / 24117 | 126 | 2 s |
| `L7_out43_fl0_d5` | 无违例（穷尽） | LIVE=56 SERVED=57 WAIT=56 | 6665 / 7326 | 76 | 3 s |
| `L7n_out43_fl0_d5_nod2` | 无违例（穷尽） | LIVE=56 SERVED=57 WAIT=56 | 6623 / 7284 | 70 | 3 s |
| `L7_out44_fl0_d5` | 无违例（穷尽） | LIVE=56 SERVED=57 WAIT=56 | 6825 / 7501 | 76 | 2 s |
| `L7n_out44_fl0_d5_nod2` | 无违例（穷尽） | LIVE=56 SERVED=57 WAIT=56 | 6769 / 7445 | 70 | 2 s |
| `L7_out45_fl0_d5` | 无违例（穷尽） | LIVE=58 SERVED=59 WAIT=58 | 7021 / 7712 | 78 | 3 s |
| `L7n_out45_fl0_d5_nod2` | 无违例（穷尽） | LIVE=58 SERVED=59 WAIT=58 | 6965 / 7656 | 78 | 2 s |
| `L7_out46_fl0_d5` | 无违例（穷尽） | LIVE=58 SERVED=59 WAIT=58 | 7181 / 7887 | 78 | 3 s |
| `L7n_out46_fl0_d5_nod2` | 无违例（穷尽） | LIVE=58 SERVED=59 WAIT=58 | 7125 / 7831 | 78 | 2 s |
| `L7_out47_fl0_d5` | **违例** `InvNoDoom` | LIVE=61 SERVED=60 WAIT=61 | 7342 / 8056 | 78 | 3 s |
| `L7n_out47_fl0_d5_nod2` | 无违例（穷尽） | LIVE=60 SERVED=61 WAIT=60 | 7321 / 8042 | 80 | 3 s |
| `L7_out48_fl0_d5` | **违例** `InvNoDoom` | LIVE=61 SERVED=60 WAIT=61 | 7407 / 8113 | 69 | 2 s |
| `L7n_out48_fl0_d5_nod2` | 无违例（穷尽） | LIVE=60 SERVED=61 WAIT=60 | 7481 / 8217 | 80 | 3 s |
| `L7_out43_fl0_d6` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 7059 / 7726 | 77 | 3 s |
| `L7n_out43_fl0_d6_nod2` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 6998 / 7665 | 77 | 2 s |
| `L7_out44_fl0_d6` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 7219 / 7901 | 77 | 3 s |
| `L7n_out44_fl0_d6_nod2` | 无违例（穷尽） | LIVE=57 SERVED=58 WAIT=57 | 7158 / 7840 | 77 | 2 s |
| `L7_out45_fl0_d6` | 无违例（穷尽） | LIVE=59 SERVED=60 WAIT=59 | 7436 / 8133 | 79 | 3 s |
| `L7n_out45_fl0_d6_nod2` | 无违例（穷尽） | LIVE=59 SERVED=60 WAIT=59 | 7375 / 8072 | 79 | 3 s |
| `L7_out46_fl0_d6` | 无违例（穷尽） | LIVE=59 SERVED=60 WAIT=59 | 7596 / 8308 | 79 | 2 s |
| `L7n_out46_fl0_d6_nod2` | 无违例（穷尽） | LIVE=59 SERVED=60 WAIT=59 | 7535 / 8247 | 79 | 3 s |
| `L7_out47_fl0_d6` | **违例** `InvNoDoom` | LIVE=61 SERVED=60 WAIT=61 | 7750 / 8463 | 75 | 2 s |
| `L7n_out47_fl0_d6_nod2` | **违例** `InvNoDoom` | LIVE=61 SERVED=61 WAIT=61 | 7704 / 8424 | 79 | 2 s |
| `L7_out48_fl0_d6` | **违例** `InvNoDoom` | LIVE=61 SERVED=60 WAIT=61 | 7783 / 8478 | 69 | 3 s |
| `L7n_out48_fl0_d6_nod2` | **违例** `InvNoDoom` | LIVE=61 SERVED=61 WAIT=61 | 7745 / 8446 | 69 | 2 s |
| `R7_L32_out140_fl0_d4` | **违例** `InvNoExit` | LIVE=70 SERVED=62 WAIT=82 | 9889 / 11040 | 84 | 3 s |
| `R7_L32_out140_fl0` | **违例** `InvNoExit` | LIVE=70 SERVED=60 WAIT=82 | 9074 / 10218 | 84 | 2 s |
| `L7x_out140_fl1_d4` | **违例** `InvNoExit` | LIVE=70 SERVED=60 WAIT=78 | 12742 / 13563 | 82 | 3 s |
| `L7y_out140_fl0_le69` | **违例** `OutLE69` | LIVE=70 SERVED=60 WAIT=74 | 8390 / 9312 | 79 | 3 s |
| `L7y_out140_fl0_le70` | **违例** `OutLE70` | LIVE=70 SERVED=60 WAIT=75 | 8531 / 9473 | 81 | 2 s |
| `L7y_out140_fl0_le76` | **违例** `OutLE76` | LIVE=70 SERVED=60 WAIT=82 | 9073 / 10191 | 84 | 3 s |
| `L7y_out140_fl0_le82` | 无违例（穷尽） | LIVE=70 SERVED=60 WAIT=82 | 9101 / 10246 | 84 | 2 s |
| `L7y_out140_fl0_le83` | 无违例（穷尽） | LIVE=70 SERVED=60 WAIT=82 | 9101 / 10246 | 84 | 3 s |
| `L7y_out140_fl0_le84` | 无违例（穷尽） | LIVE=70 SERVED=60 WAIT=82 | 9101 / 10246 | 84 | 3 s |
| `L7y_out140_fl0_d4_le70` | **违例** `OutLE70` | LIVE=70 SERVED=60 WAIT=78 | 9485 / 10430 | 81 | 2 s |
| `L7y_out140_fl0_d4_le83` | 无违例（穷尽） | LIVE=70 SERVED=60 WAIT=82 | 10022 / 11174 | 84 | 3 s |
| `L7y_out140_fl0_d4_le84` | 无违例（穷尽） | LIVE=70 SERVED=60 WAIT=82 | 10022 / 11174 | 84 | 2 s |
| `L7y_eth140_fl0_le111` | **违例** `EoLE111` | LIVE=70 SERVED=60 WAIT=109 | 2529 / 4071 | 126 | 3 s |
| `L7y_eth140_fl0_le112` | **违例** `EoLE112` | LIVE=70 SERVED=60 WAIT=110 | 2544 / 4108 | 127 | 2 s |
| `L7y_eth140_fl0_le118` | **违例** `EoLE118` | LIVE=70 SERVED=60 WAIT=110 | 2612 / 4251 | 126 | 2 s |
| `L7y_eth140_fl0_le124` | 无违例（穷尽） | LIVE=70 SERVED=60 WAIT=110 | 2627 / 4293 | 127 | 2 s |
| `L7y_eth140_fl0_le125` | 无违例（穷尽） | LIVE=70 SERVED=60 WAIT=110 | 2627 / 4293 | 126 | 2 s |
| `L7y_eth140_fl0_le126` | 无违例（穷尽） | LIVE=70 SERVED=60 WAIT=110 | 2627 / 4293 | 127 | 2 s |
| `L7y_eth140_fl1_le112` | **违例** `EoLE112` | LIVE=70 SERVED=60 WAIT=105 | 21221 / 22525 | 124 | 3 s |
| `L7y_eth140_fl1_le125` | 无违例（穷尽） | LIVE=70 SERVED=60 WAIT=110 | 22452 / 24118 | 126 | 3 s |
| `L7y_eth140_fl1_le126` | 无违例（穷尽） | LIVE=70 SERVED=60 WAIT=110 | 22452 / 24118 | 126 | 3 s |

- `R7_L29_*`（`FenceD2 = 0`）重现第四轮边界（49 / 50、48 / 49）。`L7_out<步数>_fl<灌队>_d<Delay>`：停链 `步数 / 2` 天后能否恢复（`InvNoDoom`）；`d2` = 见证及时、`d4` = 晚一窗、`d5` = 晚一窗半、`d6` = 晚两窗。`L7_eth*` = 证明者断供。`L7x_*` / `L7y_*` 见 L-9（表中“深度”一栏对违例运行是 TLC 的搜索深度，不是反例长度）。

**第 10、11、12、14、15 项（专用小模型）**

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `E7n_exo_c_only` | **违例** `InvExonerate` | — | 121 / 399 | 17 | 2 s |
| `E7n_guardian32` | **违例** `InvGuardianLocked` | — | 775 / 2933 | 41 | 2 s |
| `E7n_notforced` | **违例** `InvExonerate` | — | 114 / 368 | 17 | 2 s |
| `E7n_and_halt3` | **违例** `InvEvNotRunOut` | — | 3193 / 21119 | 39 | 2 s |
| `E7n_conflict_nottl` | **违例** `InvConflictHorizon` | — | 672 / 2505 | 37 | 2 s |
| `E7p_slash` | **违例** `ProbeNoSlash` | — | 115 / 376 | 16 | 2 s |
| `E7p_exo` | **违例** `ProbeNoExo` | — | 120 / 392 | 17 | 2 s |
| `E7_honest_c_halt0` | 无违例（穷尽） | — | 1566 / 6157 | 61 | 2 s |
| `E7_honest_c_halt3` | 无违例（穷尽） | — | 6602 / 44987 | 61 | 3 s |
| `E7_honest_c_halt9` | 无违例（穷尽） | — | 18101 / 133994 | 61 | 4 s |
| `E7_honest_xb_halt0` | 无违例（穷尽） | — | 1566 / 6157 | 61 | 2 s |
| `E7_honest_xb_halt3` | 无违例（穷尽） | — | 6602 / 44987 | 61 | 2 s |
| `E7_honest_xb_halt9` | 无违例（穷尽） | — | 18101 / 133994 | 61 | 4 s |
| `E7_liar_halt0` | 无违例（穷尽） | — | 1566 / 6157 | 61 | 2 s |
| `E7_liar_halt3` | 无违例（穷尽） | — | 6602 / 44987 | 61 | 2 s |
| `E7_liar_halt9` | 无违例（穷尽） | — | 18101 / 133994 | 61 | 5 s |
| `P7n_consume` | **违例** `InvPoolNoEvict` | AGE=14 | 377 / 8922 | 16 | 2 s |
| `P7n_consume6` | **违例** `InvPoolNoEvict` | AGE=14 | 73 / 2229 | 16 | 2 s |
| `P7n_grace1_noforce` | **违例** `InvPoolNoEvict` | AGE=1 | 3 / 3 | 3 | 2 s |
| `P7n_grace14_noforce` | **违例** `InvPoolNoEvict` | AGE=14 | 16 / 16 | 16 | 2 s |
| `P7n_grace6` | **违例** `InvPoolNoEvict` | AGE=6 | 64 / 1205 | 8 | 2 s |
| `P7_v7` | 无违例（穷尽） | AGE=7 | 65 / 1460 | 8 | 2 s |
| `P7_grace7` | 无违例（穷尽） | AGE=7 | 65 / 1460 | 8 | 2 s |
| `X7n_global` | **违例** `InvXsCouple` | — | 4 / 10 | 4 | 2 s |
| `X7n_intoclosed` | **违例** `InvNoIntoClosed` | — | 21 / 25 | 7 | 2 s |
| `X7_direct` | 无违例（穷尽） | — | 67 / 269 | 14 | 2 s |
| `X7_direct_noxfer` | 无违例（穷尽） | — | 13 / 53 | 13 | 2 s |
| `X7o_direct_xfer_stall` | **违例** `ObsSNotStalled` | — | 47 / 140 | 13 | 2 s |
| `V7n_totals_only` | **违例** `InvPvBound` | — | 262154 / 262157 | 2 | 3 s |
| `V7n_read_nonpv` | **违例** `InvPvBound` | — | 262151 / 262573 | 2 | 2 s |
| `V7n_v6pv_newfields` | **违例** `InvPvBound` | — | 262156 / 262242 | 2 | 2 s |
| `V7_pv` | 无违例（穷尽） | — | 262152 / 524304 | 2 | 5 s |

**探针 P-2（`p2_stats.py`，无 JVM）**：现集处于阻断区、对手不放签，池每日按比例换人（新人 30% 为对手）；`D_fix` = 派生池首次不再处于阻断区的天数。v7 下这不改变装入集（第 17 项），恢复须对手放签，或在 `D_fix` 之后提案重钉（再 21 天）。

```
  n   T*  block#  churn/day  start adv   D_fix median  p90   p99   P[D_fix <= 27]  P[still blocked at day 120]
  20   14     7       1 %        7           20          121   121    57.5 %          11.8 %
  20   14     7       1 %        9           81          121   121    11.8 %          33.6 %
  20   14     7       2 %        7           10           68   121    74.1 %           3.4 %
  20   14     7       2 %        9           41          116   121    33.5 %           9.1 %
  20   14     7       3 %        7            6           44   118    82.3 %           0.9 %
  20   14     7       3 %        9           28           79   121    48.7 %           2.7 %
  40   27    14       1 %       14           10           82   121    72.7 %           6.4 %
  40   27    14       1 %       16           50          121   121    28.1 %          17.4 %
  40   27    14       2 %       14            5           40   121    85.3 %           1.4 %
  40   27    14       2 %       16           25           82   121    54.2 %           4.1 %
  40   27    14       3 %       14            4           26    81    90.5 %           0.1 %
  40   27    14       3 %       16           17           55   118    69.3 %           0.8 %
 129   80    50       1 %       50            3           22    86    92.8 %           0.4 %
 129   80    50       1 %       52           14           53   112    73.8 %           0.8 %
 129   80    50       2 %       50            2           12    42    97.5 %           0.0 %
 129   80    50       2 %       52            7           26    62    90.8 %           0.0 %
 129   80    50       3 %       50            2            9    28    99.0 %           0.0 %
 129   80    50       3 %       52            6           19    45    95.5 %           0.0 %
 232  128   105       1 %      105            2            8    24    99.5 %           0.0 %
 232  128   105       1 %      107            6           19    40    96.6 %           0.0 %
 232  128   105       2 %      105            1            5    14   100.0 %           0.0 %
 232  128   105       2 %      107            3           10    21    99.8 %           0.0 %
 232  128   105       3 %      105            1            4    10   100.0 %           0.0 %
 232  128   105       3 %      107            3            7    14   100.0 %           0.0 %
 262  141   122       1 %      122            2            7    21    99.8 %           0.0 %
 262  141   122       1 %      124            5           15    30    98.4 %           0.0 %
 262  141   122       2 %      122            1            4    11   100.0 %           0.0 %
 262  141   122       2 %      124            3            8    17    99.9 %           0.0 %
 262  141   122       3 %      122            1            4     9   100.0 %           0.0 %
 262  141   122       3 %      124            2            6    12   100.0 %           0.0 %
```

#### R5-4.7 C.4：模型合成与第四轮转入项

**第 25 项（合成，登记侧）**：`CoreV7BA` 的 `S7_*`——开放闩（10 取 7）+ 首笔入金前置与两钟取 max + (d)(d2) + 集有效期 + 接受栅栏 + 只成熟被直接见证条目 + (g) + 长停 / 阻断 / 伪造 / 见证钥失守 / 重钉

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `S7n_v6exit_blocked` | **违例** `InvNoPreOpenExit` | PV=49 STALL=48 | 50 / 50 | 50 | 2 s |
| `S7n_nocapg` | **违例** `InvBootPerCkpt` | PV=3 ANCH=3 | 75 / 125 | 29 | 2 s |
| `S7p_open` | **违例** `ProbeNoOpen` | PV=2 ANCH=2 | 9 / 16 | 9 | 2 s |
| `S7p_deposit` | **违例** `ProbeNoDeposit` | PV=2 ANCH=2 | 10 / 19 | 9 | 3 s |
| `S7p_keyslost_pay` | **违例** `InvConsumeWitnessed` | PV=4 ANCH=4 | 54 / 100 | 24 | 2 s |
| `S7_base` | 无违例（穷尽） | PV=2 ANCH=2 | 69 / 79 | 68 | 2 s |
| `S7_halt45_wl2` | 无违例（穷尽） | PV=60 ANCH=30 REC=27 STALL=47 | 130089 / 237766 | 68 | 6 s |
| `S7_blocked_never` | 无违例（穷尽） | PV=60 | 116 / 233 | 116 | 2 s |
| `S7_lucky3_tb2` | 未跑完（有界） | PV=31 ANCH=30 STALL=26 | 3,092,309 / 8,905,920 | 35（进度） | 398 s |
| `S7_keyslost_forge1` | 无违例（穷尽） | PV=4 ANCH=4 STALL=2 | 1440 / 2245 | 70 | 3 s |
| `S7_repin` | **违例** `InvUnbondM` | PV=37 ANCH=35 | 1007 / 2010 | 37 | 3 s |
| `S7_forge1_halt20` | 无违例（穷尽） | PV=24 ANCH=24 REC=20 STALL=22 | 227476 / 351912 | 69 | 8 s |
| `S7_lucky1_tb1` | 无违例（穷尽） | PV=60 ANCH=30 STALL=47 | 5617 / 11403 | 123 | 3 s |

- `S7_blocked_never`：见证自始被挡 ⇒ 永不开放、无入金、**不退出**（v6 的退出规则下同一场景在开放之前退出：`S7n_v6exit_blocked`）。`S7_keyslost_forge1`：见证钥失守时伪造条目可成熟（`S7p_keyslost_pay`），但带超限出金的条目被 (g) 挡住；去掉 (g) 即被消费（`S7n_nocapg`）。`S7_repin`：见 L-6。`S7_lucky3_tb2` 约 8 分钟未收敛（有界），换成 `S7_lucky1_tb1` 穷尽。

**第 20–24、26 项（主模型与 `CoreV6LQ`）**

| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |
|---|---|---|---|---|---|
| `L30_D1_d4` | 无违例（穷尽） | LIVE=70 SERVED=74 WAIT=124 | 29153444 / 174920660 | 182 | 260 s |
| `L30_D2_d2` | 未跑完（有界） | LIVE=70 SERVED=74 WAIT=78 | 31,027,150 / 296,343,691 | 76（进度） | 422 s |
| `G2_M01c_hm_rr` | 未跑完（有界） | maxstall=8 maxlive=2 maxrec=8 maxshard=8 | 1,155,968 / 5,813,160 | 44（进度） | 481 s |
| `RM_C12_M_coop1w_alivemax` | 未跑完（有界） | maxstall=54 maxlive=35 maxrec=53 maxshard=54 | 502,038 / 1,914,771 | 64（进度） | 121 s |
| `RM_C12_M_coop1w` | 未跑完（有界） | maxstall=46 maxlive=35 maxrec=45 maxshard=46 | 392,465 / 2,319,449 | 47（进度） | 122 s |
| `G4_M_coop_stall_am` | 未跑完（有界） | maxstall=21 maxlive=22 maxrec=20 maxshard=21 | 730,358 / 7,030,011 | 31（进度） | 242 s |
| `G4_M_coop_duty_am` | 未跑完（有界） | maxstall=0 maxlive=0 maxrec=20 maxshard=0 | 730,696 / 7,165,294 | 31（进度） | 241 s |
| `P_A11_cap_A_halt` | 未跑完（有界） | maxstall=16 maxlive=18 maxrec=15 maxshard=16 | 579,298 / 8,581,831 | 22（进度） | 242 s |


### R5-5 发现与建议

（无盗取、多付、改去向类问题。L-1、L-3、L-4、L-6 须主会话裁定；L-2、L-7、L-8 交对应工作包；L-5、L-9 为订正。）

#### L-1（中；CRV `resume` / `voidVeto` 作废窗的口径；须裁定）“窗 < 原因翻转最短间隔”不是 `InvNoStaleVoid` 成立的条件

- **性质与结果**（`CoreV7WdSet`，R5-4.1 的 `WS7w_*` 表；轨迹 `traces/WS7w_hold2_w1_stalevoid.txt`）：作废窗取“同一刻”时 `InvNoStaleVoid` 穷尽成立；窗 ≥ 1 刻时，**不论原因的假期最短保持多久（1 / 2 / 3 刻）都违例**。签名可以签在假期的最后一刻：`hold = 2`、窗 = 1：第 1 刻原因转假，第 2 刻（仍为假）集合外诚实席签出作废，第 3 刻原因复真，攻击者以自己两席加这一份 1 刻前的签名凑满过半数，作废条件成立的诚实叫停并封禁其签名人。
- **含义**：v7 §4.1、§4.5.3、§8.8 把 `VOID_ISSUE_WINDOW` = 1 h 的效果写成“只剩原因在 1 h 内由假复真”，这一句本身是对的（残余 = **诚实席签出作废之后 1 h 内原因复真**）；但 §8.8 / 附录 C.1 第 2 项的判据“窗长与‘原因由假复真’最短间隔之比”不对——原因的翻转间隔再长，也不保证签名不落在假期末尾。只有加上“每个假期只在开头签一次”（探针 `VoidAtStart`，不是文稿规则）才得到 `窗 <` 假期最短长度。
- **量级**（D1，`ba_stats7.out` 末段）：RESUME-1 没有持有时长，原因一读为假，集合外全部诚实席即签作废。A = 64 的 m 届只需其中 1 份、A = 44 需 21 份、A = 0 时任何人拿 65 份诚实签名即可提交（那是诚实方自己在原因为假的那一刻作废，属既有设计，不是旧签名问题）。所以残余的实际形态是：**原因在一次诚实叫停期间出现一次短暂的假读数**——假读数持续期间或其后 1 h 内，该叫停可被作废、其签名人被封禁；若诚实未封禁席位不足 `T_stop`，本届不能再叫停（其它届仍可）。v6 无时效时是“此后任何时刻”，v7 收到 1 h，方向正确，未归零。
- **建议（按三不原则；都不改合约）**：
  1. 订正文字：§4.1 / §4.5.3 / §8.8 / 附录 C 把判据改为“签出后 `VOID_ISSUE_WINDOW` 内原因不复真”，并把“原因在一次叫停期间出现假读数 ⇒ 该叫停可在假读数期间及其后 1 h 内被作废”写入 I-14b 的前提与 §11.2。
  2. 节点规则 RESUME-1 给“本机在该叫停实例（同一 `stopSeq`）期间曾求值为真”的叫停加持有时长（与 RESUME-4 的 `STOP_WITHDRAW_HOLD` 同值）：短于持有时长的假读数既不产生撤回签名也不产生作废签名。对纯攻击者叫停（原因从未为真）不加持有，RESUME-3 的余量不变。它把残余从“任何假读数”收到“假读数 ≥ 持有时长且随后 1 h 内复真”，不归零。
  3. `VOID_ISSUE_WINDOW` 只许缩短的方向与 L-2 的活性约束相反，冻结前须两头一起定。
- 同样适用于 `voidVeto` 作废支（`VS7n_noissuedat` 与 `WS7w_*` 同构）。

#### L-2（低中；实现口径，未机检；交 ES-D6 / ES-C1）`issuedAt` 进了被聚合的消息：须规定取值，端到端超过窗长即永远落不了地

- `resume` / `voidVeto` 的 `W`、`V` 各带**一个** `issuedAt`，它在 BLS 被签消息里；同一笔里的全部签名人必须签同一个值。§9.6 RESUME-1 写“作废签名带 `issuedAt`（当前块时间）”——各席签名时刻不同、取到的块时间不同，签出的消息就不同，**聚不成一份**。须规定确定性取值（例如按 NiuMeta 块高或块头时间取整到固定格），并规定诚实席在原因持续为假期间每格重签（附录 C.6 的“重签次数”即“凑齐并上链所跨的格数”）。`stop` 的“当前块时间所在日内”是同一问题的已有写法，撤回支（1 d 窗）同理。
- 后果：v6 的作废签名永久有效，RESUME-3 的硬上限 `min(24 h, 42 h / S)` 是节点规则；v7 之后**合约**要求“同一格的过半数签名在其 `issuedAt` 起 1 h 内上链”，凑不齐或上链慢于 1 h 的那一格作废——不是迟到，是落不了地。于是作废的端到端时延上限实际成了“1 h − 取整格内的相位”，比 S ≤ 39 时的节点硬上限都紧；“ES-D6 冻结前只许缩短”会进一步压缩。少数派叫停作废不了的后果是 I-30 的前提失效（叫停站满宽限）。
- 建议：ES-D6 定 `issuedAt` 的取整规则与格长（建议格长 ≤ 窗长的 1 / 6），把“单格内凑齐过半数 + 以太坊上链”的 P99 时延与 `VOID_ISSUE_WINDOW` 的关系列为台架实测项（§12.4）；窗长的下限由该实测决定，上限由 L-1 决定。

#### L-3（K-1 的闭合条件；订正 + 须裁定一处数值）v7 关掉 K-1 靠的是 `stopSeq` 绑定与时延上界，不是同笔；“先起”残余 = 一个作废时延

- **闭合**（R5-4.2、R5-4.3）：`CoreV7Wd` 在 D1（A ∈ {1, 43, 44, 64}）与 D2 各规模、`VL` ∈ {1, 2, 6, 23} h 下 `InvNoNewLever` / `InvRelease` / `InvBrake` / `InvOnce` 穷尽成立；主模型 `J7q_*` 的 `liveAge` 上界回到 2（v6 为 11 / 19–20 / 29），与“没有诚实叫停”的基线相同；`v6` 开关下第四轮数值逐值重现。**第四轮 K-1 的反例在 v7 下无违例，退回 v6 开关即重现**。
- **闭合的条件**（由 `late` 的定义直接读出）：不留痕 ⇔ “原因消失时叫停自 `stopSince` 起的龄 + max(`STOP_WITHDRAW_HOLD`, 作废端到端时延) < 24 h”。
  - 相对“诚实方独自也会留痕”，多出来的区间宽 max(0, 作废时延 − 持有时长)：目标时延 1 h 时为空。
  - “先起”变体把 `stopSince` 提前至多一个作废时延：目标 1 h 时只有持续 22–23 h 的原因受影响；**作废时延 ≥ (24 h − 持有) / 2 ≈ 11.5 h 时，任何时长的诚实原因都可被留痕**（先起的叫停在被作废前一刻诱发诚实原因 → 并入 → 原因消失后再收一轮）：原因只持续 1 h 时，作废时延 11 h 无留痕、12 h 违例、不先起时 12 h 无留痕（`W7r_V7_n129_a44_vl11_cm1_base` / `_vl12_cm1_base` / `_vl12_cm1_base_noprestart`）。
- **须裁定的一处**：§9.6 RESUME-3 的一般硬上限 `min(24 h, 42 h / S)` 在 S ≤ 3 时 ≥ 12 h，与“先起 / 并入情形自 `stopSince` 起 < 24 h”不能同时满足（对手已预先消耗掉一个作废时延）。建议把一般硬上限改为 `min(11 h, 42 h / S)`（或写成“纯攻击者叫停的作废时延 < (24 h − `STOP_WITHDRAW_HOLD`) / 2”）；配合 L-2（合约窗 1 h）后这条在正常运行下自动满足，写明是为了让门禁负例有据。
- **订正**：§4.5.3 说明 12“撤回之后对手没有插入自撤的时机”不是 K-1 闭合的原因——两笔提交（`SEQ2`）在同样前提下同样无违例，同笔而沿用 v6 的时延读法则仍违例（`W7n_V7_n129_a44_h1_vl23_voidable`）。同笔保留无害（不出现“诚实签名人已封禁、作废未落地”的中间态）。

#### L-4（中低；§4.6.6 §6 第 3 行与“总结”句的措辞；须裁定披露口径）伪造场景的累计损失不以“攻破时余额”或 `Q(n̂)` 为界

`CoreV7Quota`（R5-4.5；轨迹 `traces/Q7o_breach_dep_loss.txt`）：伪造出金被付出后 `PN` 增加、`C = TN − PN − Σ burned` 下降，入金闸的额度条件 `C + A ≤ Q(n̂)` 随之重新放开；诚实用户在链上看不到任何信号，继续入金，新入金再被付走。模型里“攻破后不再有入金”时 `InvLossBound`（累计伪造出金 ≤ 攻破时余额）与 `InvLossQuota`（≤ `Q(n̂)`）成立（`Q7_breach`、`Q7_breach_nodep_lossq`）；允许继续入金时两条都违例（`Q7o_breach_dep_loss`、`Q7o_breach_dep_lossq`：满库 10 被攻破，付走 10 之后又付第 11）。在两种情形下都成立的是：**任一时刻敞口 ≤ `Q(n̂)`（`InvBootDepositCap`）、每个被消费检查点新增 ≤ `I`（`InvBootPerCkpt`）、每天 ≤ `min(R(d), D)`（`InvBootOutflowRate`）**（`Q7_breach_dep` 穷尽）。文稿第 2 行已对公开换库写了“期间新存入的资金另计”，第 3 行（隐蔽伪造）与“总结”句“损失 ≤ `Q(n̂)`”没有写。建议改为“任一时刻敞口 ≤ `Q(n̂)`；累计损失 = 攻破时余额 + 攻破后至被发现期间的新入金，速率 ≤ `min(R(d), D)`”，并在 §11.11 写明冷启动期没有链上的外部叫停方、发现靠链下。不改合约。

#### L-5（低；C.3 第 16 项的口径订正）(d2) 与集有效期是同一只钟，(d2) 比它再紧一个 `T_PEND`

- **成立的**：加 (d2) 后去掉集有效期，“任何成熟发生时锚龄 < 32 d”仍成立（`B7_d2_nottl_wl4`、`B7_d2_nottl_forge`；`ANCH` 最大 30）；去掉 (d2) 且去掉集有效期即破（`B7n_nod2_nottl_wl4`、`_forge`，复现第四轮 `B6n_nottl_*`）；两读法（PV-2 / 已成熟状态）下相同（`B7_d2_matured_nottl_wl4`）。长停可恢复窗在一天步长下有 / 无 (d2) 都是 27 天（`B7_fences_d2_wl0…4` 对 `B7_fences_nod2_*`，状态数逐项相同）；12 h 步长下见证及时 24.5 d（灌队 22.5 d）、晚一窗 24 d（22 d）、断供 34.5 d（28 d），与第四轮相同（`L7_*`）。
- **订正的**：(d2) 的锚与集有效期的 `τ_origin` 是同一个时刻（上一条已成熟检查点的块头时间）；集有效期要求**见证**在 30 d 内，(d2) 要求**成熟时刻** `tm = max(接受 + T_PEND, 见证)` 在 30 d 内。所以它不是与集有效期“独立的第二道闸”，而是同一界再紧至多一个 `T_PEND`。在见证晚一窗的边界上两者恰好重合（`L7_out48_fl0_d4`：成熟时锚龄正好 30 d）；**见证晚一窗半时 (d2) 先到，可恢复窗少至少 1 天**（`L7_out47_fl0_d5` 不可恢复，同配置去掉 (d2) 的 `L7n_out47 / out48_fl0_d5_nod2` 可恢复）；晚两窗时集有效期自己已先到，又相同。锚龄一旦越过 30 d，其后每条条目都同样越界（锚不前进），“越界跳过”不起作用，只剩重钉——“严格按序”的负控因此仍不可复现。
- 建议：§4.6 第 8 条、§0 与 §4.6.5 把“使锚龄与集有效期成为两道独立的闸”改为“(d2) 在集有效期之外给出锚龄的直接上界，二者同钟，(d2) 紧一个 `T_PEND`”；“可恢复窗不变”加限定“见证不晚于一窗时”。若要 (d2) 完全不先于集有效期触发，把它的界写成 `N + 2 × T_PEND + DAY`（31 d，`InvAnchorAge` 的界相应为 < 33 d，须与解绑关系式一并核）。可不裁定。

#### L-6（中；K-3 (3)、C.3 第 13 项；须裁定）重钉之后首条成熟所依据的“旧已成熟状态”可老到退出线

- **结果**（`CoreV7BA`；轨迹 `traces/S7_repin_oldanchor.txt`）：重钉把 (d2) 的 `t_anchor` 换成 `τ*`，所以 `InvAnchorAge` 成立；但首条在重钉集下成熟的条目，其 D2 名册、`crv` 根、`t_seen` 仍取自重钉之前的那条已成熟状态。该状态的龄 = 提案时的停滞天数 + 21 d 时间锁 + 约 2 d：第 1 / 10 / 20 / 25 / 26 天提案时为 24 / 33 / 43 / 48 / 49 d（`B7_repin_at*` 的 `ANCH`）。**上界就是退出线（模型里 49 d）**；自停滞第 9 天起提案即 ≥ 32 d（`InvUnbondM` 在带重钉的合成运行 `S7_repin` 里违例），自第 21 天起提案即超过 D3 v9 的守卫者解绑期 43 d。
- **含义**：K-3 关心的“任何成熟发生时，名册等的来源不老于解绑期”，(d2) 在不重钉时保证（L-5），重钉之后的第一步不保证。此时挡住“已解绑的旧 D2 钥 + 伪造证明”的只剩重钉集的见证（集是新鲜的、由当前联署席位复算）。文稿第 8 条已写“该步的风险靠 CRV-NODE-7 复算承担”，但没有给出龄的上界，也没有把它与 43 d 对上。
- **建议（二选一）**：(a) `executeRepin` 增加判定 `now − latestMatured(s).t ≤ GUARDIAN_BRIDGE_UNBOND − 余量`（合约侧现成可读；等价于“重钉须在停滞约 18 天内提案”，比按退出线算的 26 天早 8 天——更晚的只能走退出）；(b) 不加判定，把“重钉后首条成熟的名册来源龄可达 49–55 d，此步的安全依赖重钉集 ≥ `T*` 诚实见证”写入 I-39 前提、§11.10 与 D3 §10.2 的关系式说明。按三不原则 ① 倾向 (a)。

#### L-7（多片；交 ES-D10；§12.4 第 6 项的暂定口径）一笔来自见证停滞片的跨片转入即把接收片的成熟一并挂住

`CoreV7Xs`：按暂定口径“只推迟含来自 t 的新流入、且超出 t 已见证 `Xout[t→s]` 的条目”，`InvXsCouple` 成立、“全片同步”负控被查出、向 `tier < Cold` 的片转入的负控被查出。但片 s 的状态是累计的：t 的见证停滞期间只要发生过**一笔** t → s 的转入，s 此后每一条检查点条目都“含 t 的新流入”，全部推迟，直到 t 恢复（`X7o_direct_xfer_stall`）。也就是能挡住一个片见证的一方，再加一笔跨片转账，就能把收款片的成熟一并挂住，并可逐片传递。Phase 0 单片不适用。建议 ES-D10 在两者中取一：把推迟的粒度从“条目”改为“该笔流入对应的叶”（s 的条目照常成熟，只是来自 t 的那部分余额不可出金）；或 L3 拒绝从“见证停滞超过 k 窗”的片转出（L3 须先能读到见证回执）。

#### L-8（低；例外 83 的块内顺序；交登记包）应诉窗满与强制出罪到期落在同一块时的先后

`CoreV7Ev`：`InvExonerate`（诚实见证人不被 EV-1 罚）、`InvGuardianLocked`（转成的守卫者证据落在仍锁定的钥上，43 d）、`InvAdmitInLock`（受理时质押仍锁定）、`InvEvNotRunOut`（“或”受理下停链耗不掉证据）在停链 0 / 3 / 9 天下成立，四个负控（出罪只认 c、守卫者 32 d、证据不入强制闭集、受理“且”+ 停链 3 d）各被查出。成立用到一条文稿没有写的顺序：应诉窗 8 d = `FQ_DEADLINE` + 1 d 是紧的，停链跨过窗尾时，复链后的第一块里“强制出罪请求到期被消费”与“挂起罚没到期执行”同时成立，**须先消费强制请求、后执行罚没**。建议写入 ex-83 文本与门禁负例。

#### L-9（低；订正，含对第四轮的订正）

- **“越过栅栏到退出”的读数**。第四轮 R4-0 表第 32 项的“第 84 层 ⇒ 约 41.5 d ⇒ 约 17 d”“第 126 层 ⇒ 约 62.5 d”取的是 TLC 在违例时打印的搜索深度（多线程下它超前于反例长度），不是进入退出的时刻。本轮按反例长度与上界不变量重读（`CoreV7LQ`，v6 开关下相同）：
  - 全停链：反例 71 个状态 ⇒ **最早在停链起第 35 天进入退出**（停链前最后一次存活联署恰在停链时刻）；持续停链时“停链步数 ≤ 82”恒成立而“≤ 76”违例 ⇒ **最晚约第 41–41.5 天**（取决于停链落在存活联署周的哪一天）。相对可恢复窗 24.5 d：**10.5–17 d**；见证晚一窗（24 d）：11–17.5 d；灌队（22.5 d）：最早 12.5 d。
  - 证明者断供：反例 113 个状态 ⇒ 最早第 56 天；“断供步数 ≤ 124”恒成立而“≤ 118”违例 ⇒ 最晚约第 62–62.5 天。相对不可恢复点 34.5 d / 灌队 28 d：**21.5–28 d / 28–34.5 d**。
  - v7 §0、§4.6.5、§4.9 说明 8、§6.5、§11.2 采用的“约 17 d”“约 28–34.5 d”“约 62.5 d”是区间的上端，应写成区间（对用户披露的是“多久之后可以走退出”，下端同样要紧）。
- §4.3.3 说明 12 的“约第 49–55 天任何人可调 `enterExit`”：v6 构造器下最早是第 35 天（存活联署一次也没有落地时，`U7n_v6exit_neveropen_35 / _49`），49 天是存活联署按 ALIVE-2 签到第 14 天的情形。结论（须加前置、两钟取 max）不变；只加前置而不取 max 时首笔入金当天即可退出（`U7n_preonly`）。
- §4.6.1“97 为唯一的 `T > T_BFT` 点”：n = 26…95 与 97 上 `T(n) > T_BFT(n)`，96、98、99、100 相等，其后 `T(n) < T_BFT(n)`；`T*` 的取值与文稿逐值相符（`ba_stats7.out`）。§3.4 概率表逐值相符（n = 13 初拟式“伪造 1/3”为 1.6e-3，文稿 1.7e-3）。
- 高度日落与以太坊镜像（`T7o_fastchain`）：只有出块快于 6 s 时高度一支才会先到；那时到下一条被见证条目之前锚登记仍放行入金。`liftBoot` 读可换部件（`U7o_reglie`）：文稿已披露。
- 冷启动 P-6：`n̂` 取七窗最小使入金闸跟随波动带的**下沿**——n 在 [8, 12] 内波动时约 77% 的窗关入金、每百窗约 6 次开关；n 在 [10, 14] 内则不关。运营上应把“≥ 10”理解为“七窗内最低值 ≥ 10”。P-5：n = 20、基金会 15 席时基金会离线 ≥ 7 席即签不出；外部席位全签时可容忍的基金会离线数 = n − `T*`（n = 10 / 15 / 20 / 40 为 3 / 4 / 6 / 13）。
- 附录 C.3 第 13 项负控“动作体可填任意集摘要”：单靠它（无伪造推进）不产生任何被消费的假状态——伪造者的集只见证了真条目，随即被最后成熟条目带出的集替换；危害要与“证明可伪造”合用才出现（`B7n_repinfree_forge`）。门禁负例应按“钉的集 ≠ 复算值即拒签”来钉，而不是按链上后果。


### R5-6 局限、未闭合与操作记录

- 前四轮的局限全部继承（抽象模型；一步之内的竞态判给对手；届组成取最坏情形、不带概率；诚实叫停在主模型里是环境事件）。
- **消息层只在小界内穷尽**：N = 5（至 5 刻、至多三次叫停）、N = 7（至 4 刻）；N = 9 与 N = 7 至 5 刻以表中结果为准。席位按角色对称、诚实席同类同签、原因只随刻变、不可能再被接受的签名回收（含出窗签名）——后三处仍是纸面论证。真实规模的结论来自类计数模型，它没有消息层；两者之间的对应（“`seq` 绑定 ⇒ 收集不被清零”）是把消息层的 `InvNoInval` 当作类计数模型的建模前提，不是机检过的精化。
- **`CoreV7Wd` 的作废时延是参数**（`VL`：原因为假起满 `VL` 步即可提交），不是聚合与上链过程的模型；`VOID_ISSUE_WINDOW` 对聚合的约束（同一 `issuedAt` 的签名才能聚合、端到端超过窗长即永远落不了地，L-2）只做了分析，没有机检。带逐席并入 / 离开的 v6 绑定负控在 1 h 步长下 10 分钟只到第 21 层（有界），违例取自 6 h 步长的同一配置。
- **主模型的 `V7Same`** 把“并入情形下作废与诚实撤回同日落地”当作开关；它成立的条件由 `CoreV7Wd` 给出，两者没有合成。
- **冷启动档拆在四个模块里**，`Tier` 用缩小的窗数（4 取 3、`n̂` 2 集；10 取 7 的运行以表中结果为准），`Quota` 的金额单位是 100 万 USDC、`R(d)` 是两档爬坡、`n̂` 取 2–3 集（7 集的运行不带出金请求），`Vault` 的锚登记只是一位 `bridgeFinalAll`，且按性质分维度运行（退出 / 天花板 / 爬坡各一组）。`InvTierDeterministic`、`InvNHatSmoothing`、`InvBootDepositCap`、`InvBootOutflowRate`、`InvBootPerCkpt`、`InvDrainCapacity`、`InvPvBound` 是“实现开关不偏离条文函数”型的性质：正例几乎是构造性的，价值在负控被查出；它们不替代对实现的门禁对拍。
- **合成只到登记侧**（C.4 第 25 项）：`CoreV7BA` 把接受栅栏、集有效期、(d)(d2)、只成熟被直接见证条目、开放闩、首笔入金前置与两钟、(g)、重钉放进了一个模型；**没有合进来的**：`ForceQueue` / D4-9 / 判据 L、Q（仍在 `CoreV6LQ` / `CoreV7LQ`）、主模型的叫停 / 否决 / 轮换 / 按片退出、多片、额度算术。所以 C.3 第 1–5、11、13、21 项与本轮 C.3 / C.7 的结论，在“登记侧合成模型”上复验过的以 `S7_*` 为准，其余仍只在各自子模型上成立——附录 C 的这句话继续有效。
- **C.3 第 10、11、12、14、15 项是专用小模型**：各自只有该条性质所需的最少状态（一份签名、一个席位、三个片、一组字段）。第 12 项假定“同一块内先消费到期的强制请求、再执行挂起的罚没”（L-8）；第 15 项只有耦合骨架。
- **未运行 / 未做**：C.4 第 24 项的第二轮遗留清单（`lists/C4b.txt` 16 项，以及未列入清单的 `L03` 活性模式、`G4_W1w`、`G2_E1x / E1n`、`V4_2_live_b0_coop`、`Q7_LQ_D2`、`Q2_Q_D1_serve`）本轮仍未运行；`noalive` 的机检精化（仍是纸面论证 + 对拍）；按片情形的“越过栅栏到退出”；C.6 的“D4-9(b) 期限按在场时长顺延”与“40 片余量”只有分析；探针 P-4 按规约语义推演、未单独运行。Apalache 本轮未运行。
- **运行条件**：TLC 2.19。**全程一个队列、任一时刻一个 JVM**（`run7.sh` 一把 `flock`；清单之间另一把）：8 个工作线程、`taskset` 钉在 8 个核（8–15）、`nice 15`、堆 6 GiB + 堆外指纹集 6 GiB、`ParallelGCThreads = 2`、`CICompilerCount = 2`；单次上限见各清单（实际最长约 10 分钟）。`ba_stats7.py`、`p2_stats.py` 为单线程 Python。等待一律靠后台任务的结束通知，没有用 `pgrep` 轮询。
- **操作记录**（逐条见 `results.log` 的 `NOTE` 行）。**没有修改过任何正在执行或正在等锁的脚本**（清单、封装脚本的改动一律在其未被任何运行使用时做，或另起新文件）；规约文件（`.tla`）有三次是在别的清单排队期间改的，见末条。
  - **整份清单启动即失败一次**：`lists/07_ba.sh` 的 56 个运行全部在启动时失败、没有做任何模型检查——配置文件里写了负常量（`RpAt = -1`，TLC 的 cfg 不接受），模块文首注释里有两处 `*)` 提前结束了注释。改后以 `lists/07b_ba.sh` 重跑；失败行已删。
  - **按 PID 停止的清单与运行**（都是因为单个运行或整份清单会把后面优先级更高的清单堵住）：`lists/02_wd.sh`（1 h 步长带逐席并入的 v6 负控每分钟只出约 2 万个新状态；余下改写为 `02b`）；`lists/03_main.sh`（尚在等队列锁，未启动；改为 `03a`）；`lists/05_tier.sh` 的最后两项及 `T7_k7m10_n2` 的 JVM（改到队尾）；`lists/06_boot.sh` 及 `Q7n_flooralways_dep` 的 JVM、随后 `Q7_base` 的 JVM（`CoreV7Quota` 原金额单位下状态空间过大，改为 100 万 USDC 单位后以 `06b` 重跑）；`lists/06b_boot.sh` 及 `U7n_v6exit` 的 JVM（`CoreV7Vault` 带绝对日计数与 8 个布尔输入、每状态 256 个后继；加维度开关后以 `06c` 重跑）；`lists/04_veto.sh`（两项 1 500 s 的运行会堵住队列；余下为 `04b`）；`lists/13_wd_fine.sh` 及 `W7_V7_n129_a64_h1_vl6_fine` 的 JVM（有界）；`lists/07b_ba.sh` 及 `S7_lucky3_tb2` 的 JVM（约 8 分钟未收敛，有界；余下为 `07c`）；`lists/09_c4.sh`、`lists/10_tail.sh`、`lists/14_tail.sh` 没有运行过（入队过早被撤回或被更小上限的 `14b` 取代）；一个“等其它清单结束后再入队”的等待进程被停。被停 JVM 留下的、不作数的结果行已从 `results.log` 删去，只留 `NOTE`；作有界结果保留的两行在表中标“未跑完（有界）”。
  - **两个负控第一次没有按原意建好**，都已重做并在表里只留重做后的结果：`V7_CUR_*`（v6 合约应配 `Same = FALSE`；第一次配了 `TRUE`，不违例，作废，重做为 `V7_CUR_*_v6`）；`B7n_repinfree`（任意钉摘要的集在同一步内被替换、无伪造推进时不产生任何可观察的坏状态；模块的 `badSet` 增加“钉的集不是复算值”后重做，并加 `B7n_repinfree_forge`）。
  - 一次按进程名取 PID 时取到了“03 → 04 两份清单串行”的外层 shell 而不是清单本身；后果只是该外层 shell 结束（04 当时已在运行，其 JVM 不受影响），随后按计划重排，没有多出 JVM。
  - 队列锁的副作用：清单脚本取得的队列锁被其子进程（含 JVM）继承，清单脚本被停后锁要等当时的 JVM 结束才释放——只会更“串行”。`flock` 不保证先来先得：清单的实际先后与入队先后不同（见时间戳），不影响“任一时刻一个 JVM”。
  - 规约文件在有清单排队时的三次改动：`CoreV7Quota.tla` 增加一条不变量定义 `InvLossQuota`（当时 `lists/16`、`17` 在等锁；只增定义，不改已有语义）；`CoreV7BA.tla` 的 `badSet` 增项（在 `07b` 被停、其最后一个 JVM 已载入旧文件之后；之后启动的运行都用新文件）；`CoreV7Tier.tla` 追加 `InvOpenLive`（在 `lists/05` 入队之前）。没有任何已启动的运行读到过半写的文件。

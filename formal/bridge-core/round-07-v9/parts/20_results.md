### R7-4 逐项结果

状态数取自 `v9/results.log`（“不同状态数 / 深度 / 用时”见 R7-7 的表）。“成立”一律指该配置内**穷尽**无违例；未跑完的写“有界”。

#### R7-4.1　C.1 第 1 项：N-1 空撤回集跳过 —— **闭合**

- **回归**：`CoreV9WdSet` 的 v9 开关全关时与第六轮 `CoreV8WdSet2` 逐值相同（`WS9r_bind_holdall2_blip2_i2` 20 942、`WS9r_sign_holdall2_blip2_i2` 17 831、`WS9r_bind_hold2_blip1_i2` 17 689 个不同状态）。
- **正控（v9 预设 = 容忍式 + 撤回须多数 + RESUME-4 (a) + 空撤回集跳过 + `STOP_NEW / STOP_JOIN` + 时间线持有）**：`InvTolerant`、`InvNoReplay / InvNoReplayV / InvNoRejoin / InvNoHarm / InvNoStaleVoid / InvNoHoard / InvBanned / InvQuorumV8 / InvNoAdvEnd / InvJoinBound` 在 N = 5 至 5 刻（`WS9_n5_t5_nolag` 205 651 个状态；`WS9_n5_t4_nolag` 另含 `InvNoInval`；4 诚实 + 1 对手的 `WS9_n5_h_t4`；三次叫停的 `WS9_n5_inst3_t5`）与 N = 7 至 4 刻（`WS9_n7_t4_nolag`，270 964 个状态，171 s）穷尽成立；否决格同形 `VS9_n5_t4`（104 102）成立。**N = 7 至 5 刻也跑完**（`WS9_n7_t5_nolag`，557 254 个状态，约 5 分钟；第六轮 C.3 的结转项）。文稿字面读法（集内席位不再签并入）下 N = 5 的两项（`WS9x_M2_i49_lit_n5` 678 828、`_n5b` 186 880，前者含一名迟到签名席）与 N = 7 至 4 刻（`WS9_lit_n7_t4_nolag`，265 318）同样成立。N = 9 本轮未跑。
- **负控**：`EmptyWd = "revert"`（v8 文稿）⇒ `InvTolerant` 违例（`WS9n_emptyrevert_n5`，7 步，`traces/C1-1_neg_empty_withdrawal_reverts.txt`，即第六轮 `WS8t_text_tol_n5`）；不照 RESUME-4 (a)（`Leftover = FALSE`）⇒ 违例（`WS9n_noleft_n5`）。“只给撤回支且空集仍回退”是 `InvTolerant` 里接受谓词 `Acc` 的定义本身（`wSkp` 须 `Rv ≠ ∅`），不单列运行。
- 类计数模型的容忍式回归：`M9r_v8_n129_hs30_a43`、`M9r_v8_n129_hs43_a64_spd4`（R7-4.10）。

#### R7-4.2　C.1 第 2 项：N-2 `STOP_NEW / STOP_JOIN` + 逐实例持有（原因时间线）+ RESUME-5 —— **饵形态 (α) 消除，闭合；残余只剩“假读数 > 持有”一种（含迟落地）**

N = 5（3 诚实 + 2 对手，`T_stop` = 2、过半数 3），作废窗 1 刻，叫停签名有效 2 刻（迟落地可达），至 6–7 刻。

| 配置 | 结果 |
|---|---|
| 前提内：真读数之后的假读数 ≤ 持有（持有 1 / 假 1；持有 2 / 假 1；持有 2 / 假 2；另三次实例、作废窗 2 刻；N = 7 的持有 2 / 假 2） | `InvNoStaleVoid`、`InvNoHarm`、`InvNoReplay(V)`、`InvJoinBound`、`InvRelease`、`InvNoStaleAlpha` 全部成立（`WS9h_h1_b1`、`WS9h_h2_b1`、`WS9h_h2_b2` 72 411、`WS9h_h2_b2_i3`、`WS9h_h2_b2_vw2`、`WS9h_n7_h2_b2` 98 524） |
| 残余 (γ)：假读数 > 持有（持有 1 / 假 2；持有 2 / 假 3） | `InvNoStaleVoid` 违例（`WS9g_h1_b2`、`WS9g_h2_b3`）；同配置及原因任意变化时 `InvJoinBound / InvRelease / InvNoStaleAlpha / InvNoReplay(V)` 成立（`WS9a_h1_b2` 346 988、`WS9a_h2_b3` 356 724、`WS9a_h2_free`、`WS9a_h1_free` 477 321） |
| 负控：不绑序号（v8 并入） | `InvNoStaleVoid` 违例（`WS9n_nobind_h2_b2`，饵形态复现，`traces/C1-2_neg_no_binding_bait_alpha.txt`）；`InvJoinBound` 违例（`WS9n_nobind_join`，5 步） |
| 负控：绑序号但无 RESUME-5 | 违例（`WS9n_noR5_h2_b2`） |
| 负控：持有按实例起点计 | `InvRelease` 违例（`WS9n_holdinst_h2`，5 步：纯攻击者叫停的作废被多拖一个持有时长，RESUME-3 余量消失） |
| 负控：v8 的持有口径（“从未为真”的实例豁免） | 违例（`WS9n_v8hold_h2_b2`） |
| 观察：只有节点规则 (A) / 只有 v8 的并入绑定，配时间线持有 | 成立（`WS9o_signonly_h2_b2`、`WS9o_v8bind_h2_b2`）——在这个小模型里两者各自都够，v9 取合取 |

- **残余的形态**（`traces/C1-2_residual_gamma_false_reading_longer_than_hold.txt`，8 步）：原因为真时诚实席签出 `STOP_NEW(1)` → 原因转假 → 对手把其中两份提交上链（迟落地）→ 假读数超过持有，诚实席签作废 → 原因复真 → 对手凭窗内的诚实作废签名加自己的两席作废该实例，两名诚实签名人封禁。即文稿的 (β) 在时间线持有下总是同时满足 (γ)：**残余可以只写成一条——“某实例上的诚实作废 / 撤回签名签出后 `VOID_ISSUE_WINDOW` 内原因由假转真，而此前的假读数长于持有时长”**；模型里没有不经 (γ) 的 (β)。
- `InvJoinBound`（I-65）在 v9 口径下的全部配置成立；`R5 = "prenew"`（持有窗内作废签名时预签下一序号的 `STOP_NEW`）在第二版模块里重跑（`WS9h_pre2_h2_b2`，R7-7；清单 01 的 `WS9h_h2_b2_pre` 报的 `InvJoinBound` 违例是幽灵量把“签名时的合约状态”当成了“签的是哪一种”，作废）。
- 文稿字面读法（集内席位不再签 `STOP_JOIN`）与带迟到签名席的重跑：`WS9h_lit_*`、`WS9g_lit_*`、`WS9a_lit_*`（R7-7）；该读法下迟到诚实席并不进去，见 N7-6。
- 真实规模：消息层只到 N = 5 / 7；类计数模型没有建“窗内陈旧作废”，与第六轮同（R7-6）。

#### R7-4.3　C.1 第 3 项：D1 授权模型 —— **I-48 (a)–(d) 字面闭合；按其目的不闭合（N7-1 = R9-H2）**

- **正控**（`InvAuthBound`、`InvNoReEnable`、`InvChainAlive`、`InvNoTransientEnd`、`InvNoPostEndSmallTo129`、`BootLatch`；天步长至第 70 天）：兜底高度与 `BOOT_SUNSET_ETH` 三种先后（第 28 / 35 / 42 天对第 35 天）× Working 每届界任取 {6, 10, 129} 或 {7, 128, 129}，带 / 不带毕业（毕业在届界或其后一天锁存），以及“小届被俘获、可按 7 天节拍自签伪造记录（n = 10 或 129）”的配置（`D9_auth_h*_e35_a / _b / _grad_a / _grad_cap`、`D9_auth_h35_e35_grad_b`、`D9_auth_h28_e56_cap`）——逐项结果见 R7-7；其中被俘获配置约 7 900 万个状态。原计划的五值合一配置（{6, 7, 10, 128, 129}）跑不完，拆成上述两组三值（`D9_auth_h28_e35` 的那一行是被截断的有界结果）。
- **负控（全部查出）**：v8 `windowClosed` ⇒ `InvChainAlive` 违例（`D9n_v8wc_dropstuck`，`traces/C1-3_neg_v8_windowClosed_chain_dies.txt`，即第六轮 `D8p_dropstuck`）与 `InvNoTransientEnd` 违例（`D9n_v8wc_transient`：首个 129 席届即关窗，R8-H2）；无 `bootEnded` ⇒ `InvNoReEnable` 违例（`D9n_nolatch`）；无 `deadline` 判定 ⇒ `InvAuthBound` 违例（`D9n_nodl`，R8-M1 复现）；无带证明要求 ⇒ `InvNoPostEndSmallTo129` 违例（`D9n_noproof`）。
- **本轮加的性质 `InvAuthHardCap` 在 v9 文本上违例**：见 N7-1。字面 I-48 (b) 把“签名届 n == 129”当成充分条件，而 n 是记录自述的；窗内小届到 129 席记录的轮换不带证明。

#### R7-4.4　C.1 第 4 项：G-REC（带证明轮换 + 恢复重锚 P-iii + 超龄重锚）—— **I-64 按文稿违例（N7-2 = R9-H1，N7-3 = R9-M1 及变体）；带前提成立；其余四条性质与五个负控符合预期；`vo` 容量引理在恢复入区下不成立，根因是 P-iii 执行时不复核 `k*`（N7-4）**

- **`InvRecoverReach`（I-64 原式）违例**，三种成因各有最短轨迹：被俘获小届自签伪造记录使 `k* > act[0].k` 恒假（N7-2）；格被 P-i 占（N7-3）；格被更早一份执行不了的 P-iii 提案占（N7-3 变体）。
- **带前提的 `InvRecoverReachP` 成立**（窗在第 14 天终止、至第 84 天；Working 每届界任取 {10, 129}）：见证链可在任一天断（`D9r_text_prem`）、金库可在任一天退出（`D9r_text_prem_exit` = `InvRecoverAfterExit`）、小届被俘获并自签伪造小届记录（`D9r_text_prem_cap`）。见证链完好且小届按 CRV-NODE-10 / 12 配合时 t₀ + 3 天（`D9r_text_coop_fast`，`InvRecoverFast` 与无前提的 `InvRecoverReach` 都成立）。这些运行用的是订正后的前提幽灵量（见 R7-6 操作记录），以 `lists/07_follow.sh` 的重跑为准（149 万 / 17.5 万 / 460 万个状态）。
- `InvRecoverTwoDomain`、`InvRecoverNoDisplace` 成立（同上各配置；final 读口可出伪造记录而 D2 诚实时伪造提案提不进去，`D9r_regbug_d2honest`）。**自证签名不增加防伪强度**：模型里伪造记录的自证由伪造者自己的钥给出，挡住它的只有 D2 联署（与复审 v9 R9-M4 的判断一致）；自证只保证被写入的届是活的（`D9n_rec_noself`）。
- **负控（全部查出）**：无 D2 联署 ⇒ `InvRecoverTwoDomain` 违例（`D9n_rec_nod2`，final 读口出错时伪造记录写入）；无自证 ⇒ 违例（`D9n_rec_noself`，写入一届无人在线的记录）；不要求 `¬hasAuth` ⇒ `InvRecoverNoDisplace` 违例（`D9n_rec_displace`）；v8 规则 4（退出后拒推进）⇒ `InvRecoverReachP` 违例（`D9n_rule4`，永久锁死复现）；恢复读成熟证明 ⇒ 违例（`D9n_rec_matured`，见证链断即互等复现）。
- **`vo` 容量引理**：`C9_vo5_recover2` 违例、`C9_vo5_recover2_newer`（写入值新于 `act[0]`）穷尽成立，见 N7-4。

#### R7-4.5　C.1 第 5 项：R8-H1（D1 终局按名册门限）—— **闭合**

- 窗在第 14 天终止、Working 恒为 10 / 40 / 128、无其它停滞源、至第 98 天：`InvNoForcedExitByEnd`（两只退出时钟不同时陈旧，已证状态不停滞 ⇒ 出金照付）成立（`D9e_roster_n10 / n40 / n128`，各 179 447 个状态）。其间无 `signAlive`（小届无授权），第二只时钟自行陈旧——方向是“退出更容易”，与文稿所述一致。
- **负控**：D2-3 字面（窗外按 99 / 129）⇒ 违例（`D9n_fix99_n10 / n40 / n128`）；`D9n_fix99_n10_exitday`：窗终止后第 34 天（第 48 天）两只时钟都陈旧，落在文稿所说“约 35–42 天迫退”的下沿（`traces/C1-5_neg_D2-3_literal_forced_exit.txt`）。
- `InvNoFreeze` 回归（任意时刻可出现其它停滞源）：窗在第 14 天终止的配置穷尽成立（`D9e_nofreeze`，7 449 万个状态）；毕业任意时刻锁存的配置有界（`D9e_nofreeze_grad`，600 s，1.4 亿个状态，无违例）。毕业触发窗终止的 `InvNoForcedExitByEnd`：Working 恒为 10 时穷尽成立（`D9e_roster_grad_n10`，481 万个状态）；Working 任取 {10, 129} 时有界（`D9e_roster_grad`，300 s，6 200 万个状态，无违例）。

#### R7-4.6　C.1 第 6 项：N-9 / N-8（`firstVoidAt` + 提案 ≤ 16 d）—— **闭合（I-30 口径：每链每周 1 组、库存 ≤ 4，单链与两链都至少一份钉生效）**

`CoreV9Repin`，4 格，提案在旧状态龄第 2 / 9 / 16 天，执行窗 `[p + 21, min(p + 30, 39)]`，作废后延迟自该提案**首个**被作废的否决起算一次（72 h）。

| 否决组供给 | 作废当天完成 | 作废晚 12 h（≥ RESUME-3 的 11 h 硬上限；12 h 步长） | 作废晚 1 天（超出 RESUME-3） |
|---|---|---|---|
| 1 条链，自停滞起从零累积 | 成立 `P9w_chain1_vl0` | 成立 `P9w_chain1_h12` | 成立 `P9w_chain1_vl1` |
| 1 条链，停滞开始时库存已满（4 组） | 成立 `P9w_chain1_vb4_vl0` | 成立 `P9w_chain1_vb4_h12` | 成立 `P9w_chain1_vb4_vl1` |
| 2 条链（单片的 D1 + D2），从零 / 库存满（8 组） | 成立 `P9w_chain2_vl0`、`P9w_chain2_vb8_vl0` | 成立 `P9w_chain2_h12`、`P9w_chain2_vb8_h12`（2 618 万个状态） | 成立 `P9w_chain2_vl1`、`P9w_chain2_vb8_vl1` |
| 3 / 4 条链，库存满 | — | 成立 `P9c_vl12h_chains3`、`P9c_vl12h_chains4`（1.0 亿个状态） | **落空** `P9c_vl1d_chains3`、`_chains4` |
| 6 / 8 条链，库存满 | — | **落空** `P9c_vl12h_chains6`、`_chains8` | 落空 `P9c_vl1d_chains6` |

- **“挡掉全部重钉所需的被作废否决组数”**（固定库存、不补给）：作废当天完成时**任意多组都挡不住**（40 组仍成立，`P9t_vl0_vb40`：首个作废只推迟一次 72 h，其后的否决在同一天被作废、执行不受阻）；作废晚 12 h 时须 **27 组**（26 组成立、27 组落空，`P9t_vl12h_vb26 / vb27`）；作废晚 1 天时须 **14 组**（13 组成立、14 组落空，`P9t_vl1d_vb13 / vb14`）。v8 计法下是 5–6 组（第六轮）。按每链每周 1 组、库存 ≤ 4 折算：作废时延守 RESUME-3（≤ 11–12 h）时须 5–6 条各届都到叫停门限的链（4 条成立、6 条落空，5 条未跑）；作废晚到 1 天（节点规则已破）时 3 条链即够。Phase 0 只有 2 条链。
- **负控**：v8 的 `lastVoidAt` 计法 + 提案上限 18 d ⇒ 两链落空（`P9n_last_chain2_vl0 / _vl1`，即第六轮 `P8w_chain2_*`）、单链作废晚 1 天落空（`P9n_last_chain1_vl1`）、单链库存满落空（`P9n_last_chain1_vb4_vl0`）；同计法下单链从零累积且当天作废仍成立（`P9r_last_chain1_vl0`，与第六轮 `P8w_chain1_vl0` 同）。
- **余量（N-8）**：第 16 天的提案在第 37 天生效（`P9m_at16_by36` / `_by37`：到第 37 天的状态里钉已生效），距 39 天线余 2 天；第 18 天的提案（v8）到第 38 天仍未生效、第 39 天当天才生效（`P9n_at18_by37` 违例、`P9n_at18_by38` 成立 = 零余量）；v9 下第 18 天的提案被拒（`P9n_at18_refused`）。`CoreV8BA`（把旧状态龄记成停滞天数 + 1，且时间锁多计一步）里：龄 16 天提案不退出、`InvUnbondM`（旧状态龄 ≤ 41 d）与 `InvAnchorAge` 成立（`B9_repin_at15`），执行晚 1 天仍成立（`B9_repin_age16_lag1`），晚 2 天在该模型里退出（`B9o_repin_age16_lag2`，该模型偏保守一天，与第六轮 `B8_repin_at15_lag2` 同）；龄 17 天的提案被拒、随后走退出线（`B9_repin_at16*`、`B9n_repin_at17`——清单 03b 里名为 `at16` 的四行实为龄 17 天，不是“龄 16 天违例”）。
- 复审 v9 R9-L6（首次作废满 72 h 后“作废 + 执行”可同块）在模型里就是“作废当天完成”一列：其后的否决对该提案不再有任何阻挡，这是 v9 计法的本意，也意味着晚到的同届否决失去作用——如实记入，不判违例。

#### R7-4.7　C.1 第 7 项：R8-M3（对手占多数的混合叫停）—— **闭合**

`CoreV8Wd2`（类计数、真实规模），诚实叫停靠对手席补足门限才落地、集内对手多于诚实：D1 `(a, hs)` = (22, 22)、(30, 14)、(43, 1)，6 h 步长（整组与逐席离开）与 1 h 步长；D2 n = 24 的 (5, 4)、(8, 1) 与 n = 59 的 (10, 10)、(19, 1)。`InvRelease`（诚实全撤 + 同届作废在宽限内结束）、`InvNoNewLever2`、`InvBrake`、`InvOnce`、`InvBelow`、`InvNoAdvEnd`、`InvNoTraceless`（每届至多一组不留痕实例，I-49 的 v9 组数界在 `A < 2·T_stop − 1` 一支）全部穷尽成立（`M9_n129_hs*_a*_spd4 / _spd4_fine / _1h`、`M9_n24_*`、`M9_n59_*`，各 94–2 639 个状态）。负控：v7 结束规则 ⇒ `InvNoAdvEnd` 违例（`M9n_v7_n129_hs30_a14`、`M9n_v7_n129_hs22_a22`）。观察：去掉人数前提的 `InvNoAdvEndAny` 在这个区里违例（`M9o_v8_n129_hs14_a30_any`）——即 I-49 的残余区 `hs < T_stop ∧ A > hs`，与第六轮 N-10 同，RESUME-4 v9 订正（诚实席同签撤回与作废）正是为它而设。该模块按 v8 的并入方式建对手（并入能力是 v9 合约的超集，R7-2 (4)）。

#### R7-4.8　C.1 第 8 项：N-3 类界 `2a < n` —— **闭合**

`CoreV8Class2`、`MDef = "strict"`：n = 7…128（8 357 个 `(n, a)`）、21…385（74 460）、D1 的 129（130）上门限有序可达、五类恰分一类、h / m 互斥、各类性质（含 `InvVoidable`：m 届诚实多数能作废）全部成立（`K9_strict_7_128`、`K9_strict_21_385`、`K9_strict_d1_129`，与第六轮逐值相同）。负控：文稿旧式 `a < maj` ⇒ `InvVoidable` 违例（`K9n_text_7_128`，偶数 n 的 `a = n/2`）。`InvBrakeReachM`（“M 届里诚实刹车存在”）在新类界下仍是预期违例的探针（`K9o_brakeM_strict`）：`a = n/2` 并入 M 类后，M 类照旧没有“诚实方必凑得出 `T_stop`”的保证，披露口径（§11.2）应按此写。机制模型的持平届 `S8t_*_tie`（第六轮已违例 `InvRelease`）在 v9 下读作 M 类行为，未重跑。

#### R7-4.9　C.1 第 9 项：N-5 悬垂界 —— **对不伪造的小届闭合；对被俘获的小届不成立（并入 N7-1 (b)）**

- 兜底高度（第 15 天）或毕业先于 `BOOT_SUNSET_ETH`，真实小届 `act[0]` 在窗真实终止后仍有授权的天数（`OvhC`）：按 CRV-NODE-10 配合时最大 6 天（`D9o_ovh_coop`；`≤ 7` 成立，`D9o_ovh_coop_bound7`）；名册不足 7 人而无新记录可轮换时回到合约界（`D9o_ovh_coop_n6`：25 天）；不守 CRV-NODE-10 时最大 25 天（`D9o_ovh_nocoop`、`D9o_ovh_grad`；`≤ 25` 成立、`≤ 24` 违例 = 负控“悬垂到 26 d”，`traces/C1-9_overhang_25d_without_CRV-NODE-10.txt`；天步长下“届龄 ≤ 26 d”对应窗终止后 25 天）；`BOOT_SUNSET_ETH` 更近时以它为界（`D9o_ovh_nocoop_e30`：14 天）。
- 以上只对**不伪造**的小届成立。被俘获的小届轮换到伪造的 `d1Boot = 1` 记录后，“其轮换”与“届龄 26 天”两项都不再约束它（N7-1 (b)）；轮换到伪造的 129 席记录后连 `BOOT_SUNSET_ETH` 也不约束（N7-1 (a)）。

#### R7-4.10　C.1 第 10 项：第六轮已闭合项的回归 —— **代表配置逐值相同；`C4b` 16 项只重跑了第六轮跑完的两项**

| 第六轮项 | v9 运行 | 结果 |
|---|---|---|
| 17 五类划分 | `K9_strict_7_128 / _21_385 / _d1_129` | 8 357 / 74 460 / 130，与第六轮逐值相同 |
| 18 D1 窗（v9 改写） | `CoreV9D1Auth` 全部运行 | 见 R7-4.3 / 4.5；v8 规则作负控复现（`D9n_v8wc_*`） |
| 22 混合法定数 | `M9r_v8_n129_hs30_a43`、`M9r_v8_n129_hs43_a64_spd4` | 2 568 / 3 515，逐值相同 |
| 23 容忍式 | `WS9r_*`（v9 开关全关）；`VS9_n5_t4` | 20 942 / 17 831 / 17 689，逐值相同；否决格 104 102（`CoreV8WdSet2` 的幽灵位比第六轮 `VS8_n5_t4` 所用的 `CoreV8WdSet` 多，状态数不可比，性质同样成立） |
| 29 `pkRoot` | `R9r_v8`、负控 `R9n_v7bind_replay` | 3 381 654，逐值相同；负控查出 |
| 2 轮 `vo` 容量 | `C9r_vo5_lag26_re47`（`RecoverOn = FALSE`） | 6 679 958，逐值相同 |
| `C4b` 16 项（主模型） | `G2_E3b_ms4_halt_advalive`、`G2_B05s4_ad4_M_b2`（`lists/07_follow.sh`） | 407 / 424 578，逐值相同；其余 14 项第六轮即有界，本轮未重跑（主模型没有 v9 开关，v9 的 CRV 改动不进类型层；R7-6） |

“v9 开关全开时性质不变”：消息层见 R7-4.1 / 4.2；类计数模型与主模型没有 v9 开关。

#### R7-4.11　C.2 第 11 项：毕业计数（`CoreV9Grad`，缩小常量）—— **成立；一处锚登记交叉核的活性缺口（N7-5）**

- **正控**（G = 4 代 183 窗、4 取 3 代 10 取 7、`NH` = 2、兜底窗 9、`BOOT_SUNSET_ETH` 第 11 步、至 14 步；每步对手任选：停链与否、该窗集的 n ∈ {3, 9, 262} 与 `F_CAN_SIGN`、该窗条目是否被装入、是否有人入金）：`InvGradMonotone`、`InvGradNeedsRun`（置位 ⇒ 以该窗结尾的连续 G 个合格窗）、`InvNoClockGrad`（这 G 个窗都是实际出块形成的，停链期间以太坊时间照走而计数不动）、`InvGradCross`（锚登记翻 `Grad` ⇒ L3 位为真 ∧ 亲见不合格窗不在最近 G 窗内）成立：`Gr9_base`（300 万个状态）、以太坊一支先到（`Gr9_sune_first`）、高度一支先到（`Gr9_height_first`）、新片（`Gr9_newshard`）、G = 5 / 5 取 4（`Gr9_g5_m5k4`，947 万）。
- **负控（全部查出）**：按“近 M 窗中 K 窗”判毕业（`Gr9n_kofm`）、不合格窗不清零（`Gr9n_noreset`）⇒ `InvGradNeedsRun` 违例；按以太坊时间计（`Gr9n_clock`）⇒ `InvNoClockGrad` 违例；锚登记无 `lastBadW`（`Gr9n_nolastbad`）⇒ `InvGradCross` 违例。L3 毕业位被伪造呈给锚登记（PV 整体被攻破）时交叉核挡不住翻档（`Gr9n_forged_cross`）——交叉核只是“亲见的不合格窗不在段内”，文稿亦未声称更多；该情形下入金闸仍只按现值放行（`Gr9_forgedbit`：`InvDepositPostGrad / InvNoRestart / InvBackstopDepositOnly` 有界 420 s 无违例）。
- **N7-5**：`InvFlipNotBlockedByLaterBad` 违例（`Gr9x_flip_laterbad`、`Gr9x_flip_laterbad_newshard`），见 R7-5。

#### R7-4.12　C.2 第 12 项：入金闸三支 —— **成立**

- `InvDepositPostGrad`（毕业后入金 ⇒ 现值 `n̂ ≥ 262 ∧ F̂ = 0`）、`InvNoRestart`（`bootEnd` 为锚登记所知之后无 `Cold` 一支入金）、`InvBackstopDepositOnly`（兜底未毕业 ⇒ 入金恒假；出金开放闩不变）、`InvNoColdForNewShard`（`bootEligible = false` 的片不进 `Cold`）、档位单调，在上述五个正控配置里成立。可达性：兜底之后再毕业 ⇒ 入金重新可为真（`Gr9p_lategrad_dep`，探针“违例”即可达 = `InvLateGradResume`）；`Grad` 可达（`Gr9p_grad`），新片由 `Closed` 直接到 `Grad` 可达（`Gr9p_newshard_grad`）。
- **负控（全部查出）**：毕业后 n̂ 下跌重开 `Cold` 一支（`Gr9n_restart` / `Gr9n_restart2`）；兜底停出金（`Gr9n_bspay`）；`bootEligible` 恒真（`Gr9n_eligalways`）。
- **观察（不判违例）**：L3 的毕业位置位之后、下一条被装入的条目把它带到锚登记之前，`Cold` 一支的入金仍被接受（`Gr9p_lagdep`，`traces/C2-12_obs_…txt`）。兜底一支没有这个时差的实际意义（`BOOT_SUNSET_ETH` 按 6 s 出块折算，不晚于高度一支的真实到达时刻）；毕业一支的时差 = 到下一条装入条目为止，见证停摆时可以很长，其间入金仍在冷启动额度之内。建议 §4.6.6 §7.3 写明“锚登记所知的 `bootEnd`”这一口径。
- 未含：额度算术（`ΣQ(n̂)`、`tvlCap`）、`G2` / `liftBoot`、多片；`T8_multi / T8_fastchain / T8_k7m10_n2 / T8_k5m7_n3` 没有以 v9 口径重跑（`CoreV8Tier` 的 v8 `runoff` 视图已被 v9 取代，本轮另写了 `CoreV9Grad`，真实窗数未跑）。

#### R7-4.13　C.2 第 13 项（部分）：双层见证闸 —— **所查三条成立**

`CoreV9Dual`：至多一层被俘获到门限时被消费的摘要是真的（`InvDualGate`：`U9_dual_advE`、`U9_dual_advG`）；两条集链同笔推进、同有效期（`InvSetTtlPair`）；两层曾离线致停滞、重钉恢复两层后下一窗即成熟（`InvNoFrozenDual`：`U9_dual_off`）。负控：单层（`U9n_single_advE`）、两个互不绑定摘要的标志位（`U9n_flags_advG`）⇒ 伪造摘要被消费；重钉只恢复一层（`U9n_repin_Eonly_pair`、`U9n_repin_Eonly_frozen`）⇒ 冻结而不成熟。合取的代价（任一层可单独拖停，`U9p_stall_advG` 可达）是文稿已披露的。第 13 项其余性质（`InvSetCustodyG`、`InvUnbondG`、`InvExonerateG`、`InvCrossConflictStopOnly`、`InvNoNewLeverG`、`InvIndexAppendOnly / InvDrawFrozen`、`InvAdvanceOrder`、冷启动收紧位）未做。

#### R7-4.14　C.2 其余与 C.3

- 第 15 项（退出后治理读面）：只查了其中“`Vault` 已退出时恢复重锚仍可达”（`D9r_text_prem_exit`；负控 `D9n_rule4`）；“随后换库可达”没有建。
- 第 14、16、17、18 项未做。C.3 结转项：消息层 N = 7 至 5 刻在 v9 口径下跑完（`WS9_n7_t5_nolag`，R7-4.1）；其余未做（R7-6）。

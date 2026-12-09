### R4-4 逐项结果

表中“生成 / 不同状态”取自 TLC 末行；“未跑完（有界）”的行只对已到达的深度有内容，不得当闭合结论引用。

#### R4-4.0 回归

@@TABLE R0_,L0_reg

- `CoreV6.tla`（`hon=0`）三项与第三轮逐位相同：`R0_A01c_m` = `R1_A01c_m`（124 530 / 25 459）、`R0_m_only` = `P16_m_only_noexit`（719 / 424）、`R0_C12_M` = `C12_M`（4 568 857 / 1 193 114）。
- `CoreV6LQ.tla` 关掉三项新开关后与第三轮 `Q5_out49 / out50_fl0_d2_fence` 的结论相同（49 步可恢复、50 步 `InvNoDoom` 违例）；状态数因多一个度量寄存器的打印顺序不参与比较。

#### R4-4.1 C.1 第 1 项：J-1 进主模型

@@TABLE J1 --params

- **J-1 原反例在 `REMAIN`（v5 开关）下重现**：`J1n_m_hon1_REMAIN` 第 45 层 `InvNoExit` 违例——m 届第 7 天入环，第 8 天诚实叫停，第 9 天攻击者并入，此后每周单方续签，第 42 天进入退出（轨迹 `traces/J1n_m_hon1_REMAIN.txt`；第三轮代理运行 `P16_m_honstop_proxy` 为第 46 层）。`J1n_m_hon1_REMAIN_hold`：`InvHold` 第 12 层违例。配合轮换、三片下同样重现（`J1n_m_coopr_hon1_REMAIN` 第 44 层；`J1n_ms3_m_hon1_REMAIN` 第 64 层）。带 `coopr` 的运行取 `coopalive=FALSE`（m 届头不签存活：对退出最有利的取法，状态也少；带存活联署选择的 `J1n_m_coop_hon1_REMAIN` 13 分钟只到第 38 层，已停）。
- **`PARTIAL`（v6）下无违例**：单链（`J1_m_hon1` / `hon2` / `hon3`：1–3 次诚实叫停）、配合轮换（`J1_m_coop_hon1`，含存活联署选择；`J1_m_coopr_hon1`）、三片（`J1_ms3_m_hon1`）、三片 + 配合轮换（`J1_ms3_m_coopr_hon1`），`InvNoExit`（`coopr` 运行为 `InvLive20`，按 R4-2 (2) 推出不退出）/ `InvHold` / `InvConfirm` / `InvConfirmP` 成立；最大停滞与 `liveAge` 见表。含 M 届的配置见 `J1_hmM_hon1`（`InvStall ≤ 55`）与 `J1x_hmM_hon1_exit`（退出可达）两行。
- 诚实叫停本身会留下 G-8 尾巴（`HonQuick = FALSE` 的保守取整下每次都留）：没有对手时 `J1_h_hon1` 的 `liveAge` 最大 9；这是设计内的代价（§11.2），不是对手的手段。**对手的增量见 K-1（R4-5）**：`HonQuick = TRUE`（诚实撤回落在宽限内、本不留痕）时，没有对手 `liveAge` 最大 2（`J1q_h_hon1`，与无叫停相同）；m 届并入而不自撤 4（`J1q_m_hon1_nowd`）；并入后再自撤 11（`J1q_m_hon1`、`J1q_m_coop_hon1`）；两次 19–20（`J1q_m_hon2`、`J1qr_m_hon2`）；三次的有界结果已到 29（`J1qr_m_hon3`，第 44 层）；四次见 `J1qx_m_hon4`（受限对手：不回签，m 届头不签存活；只作可达性见证）。

#### R4-4.2 C.1 第 2、5 项：签名集合级，真实规模（`CoreV6Wd`）

@@TABLE W6_

- **`PARTIAL`**：D1（n = 129）A ∈ {0, 1, 30, 43, 44, 64} × HS ∈ {44, 65}，D2 n = 21 / 59 / 257 / 385 各取 A ∈ {0, 1, `T_stop` − 1, `T_stop`, 过半数 − 1}，`InvBrake` / `InvRelease` / `InvOnce` 全部成立；作废时延 1 天（`_vl1`）与逐人并入 / 逐人离开（`_vl1_fine`：n = 21 / 59 / 129 穷尽，n = 257 有界，n = 385 未运行）下同样成立。
- **负控 `REMAIN`**：A ≥ `T_stop` 时 `InvRelease` 违例、`InvHold`（60 天）违例（各规模都重现）；A < `T_stop` 无违例（与第三轮一致）。
- **负控 `NOBAN`（撤回不封禁）**：A ≥ `T_stop` 时 `InvOnce` 违例——攻击者在作废落地前撤回自己、不被封禁，次日再起一次叫停，循环（“离开再并入”）。A < `T_stop` 时不出现。
- **`InvNoNewLever`**（`_lever_*`，条件只成立一天、作废时延 1 天）：见 K-1。A < `T_stop`（`a1`）时允许与不允许对手撤回的两个度量相同；A ≥ `T_stop` 且诚实撤回落在宽限内（`qTRUE`）时，对手撤回使“条件为假而 `observe` 被挡”的最长连续天数由 1（`awFALSE`）升到 7（`awTRUE`），D1 与 D2 的 n = 21 / 59 / 385 相同；作废时延为 0（`_vl0_`）时两者相同（都不被挡）；`qFALSE`（诚实撤回本来就留尾巴的保守取整）下两者相同（8）。`REMAIN` 下为 40（计数上限）。
- **观察（C.1 第 4 项）**：`_chg` 三项的 `NEWCHG` 是诚实签名人离开之后对手还能改变 `stopSet`（从而使已收集的作废签名失效）的调用次数上界，实测为 `2 × (A − T_stop)`（逐人并入到 A、再逐人离开到 `T_stop`），大于文稿的 `A − T_stop + 1`：D1 为 40（文稿 21），n = 385 的 D2 为 126（文稿 64）。见 K-2。
- **观察（`_batch_weak`）**：条件反复时，诚实签名人已有人离开、条件又成立，对手撤回自己可使剩余不足 `T_stop` 而结束叫停。不并入时第一名诚实离开者已使叫停结束（HS = `T_stop`），所以对手只改变了结束的时刻；不计违例。

#### R4-4.3 C.1 第 2–4 项：具体位图与签名消息（`CoreV6WdSet` / `CoreV6WdSet2`，小模型）

@@TABLE WS_,WX_

N = 5（`T_stop` 2、过半数 3）：3 诚实 + 2 攻击者（m 届）或 4 + 1（h 届，名带 `_h`）；N = 7（3、4）：4 + 3。`_s`：`TMAX` 3 刻、`STOP_TTL` 2、`STOP_GRACE` 1；`_t4` / `_t5`：`TMAX` 4 / 5、`STOP_TTL` 3、`STOP_GRACE` 2；同届至多两次叫停；`_nolag`：诚实席位可在叫停建立的同一刻签撤回 / 作废（含“同一时间戳的块被重组”）。“无违例”的行是该配置内全状态空间穷尽；“未跑完”是有界结果。

- **v6 文本（撤回绑定 `(k, stopSince)`、作废绑定 `stopSetHash`、撤回即封禁）**：`InvNoReplay`（撤回签名不重放、不二次生效）、`InvNoRejoin`、`InvBanned`、`InvQuorum` 成立（`WS_v6_n5_s`、`WS_v6_n5_t4`、`WS_v6_n5_t4_nolag`、`WS_v6_n5_h_s`、`WS_v6_n5_h_t4`；更大的见表）。
- **负控（撤回不封禁）**：`InvNoRejoin`（`WS_noban_since_n5`）、`InvNoReplay`（`_replay`）、`InvNoHarm`（`_harm`）各被查出——离开者的叫停签名仍在 1 天签发窗内，对手把它再并入；其旧撤回签名随后可被任何人再次提交；条件复发、该席位重新签了叫停时，旧撤回签名把它再次移出。
- **作废签名（本轮新增的三个观察，见 K-2）**：(a) v6 文本下 `InvNoReplayV` 被查出（`WS_v6_n5_voidreplay`：自然到期后同集合再次叫停，`stopSetHash` 相同），并可伤到诚实叫停（`WS_v6_n5_s_voidharm`）；(c) `InvNoStaleVoid` 被查出，与绑定方式无关（`WX_v6_stalevoid`、`WX_seq_stalevoid`）；签发窗取“同一刻”时成立（`WX_seq_voidw0_s`、`_nolag`），取一刻仍被查出（`WX_seq_voidw1`）。
- **替代绑定**：两类消息都绑届项内的叫停序号——`WS_seq_seq_n5_s`、`_s_nolag`、`_t4_nolag` 穷尽无违例（含 `InvNoReplayV`、`InvNoHarm`）。作废绑 `(k, stopSince)`：诚实席位按已确认状态签名时穷尽无违例（`WS_since_since_n5_s`），`_nolag` 下 `InvNoReplayV`、`InvNoHarm` 被查出。
- **观察（撤回绑定 `stopSetHash`，v5）**：`WS_hash_hash_n5_s` 的 `InvNoReplay` 违例（同 (a) 的机制作用于撤回签名）；`NEWSELFINVAL` > 0 为分批撤回互相使对方已收集的签名失效，`NEWINVAL` 为对手并入 / 部分离开造成的失效（小模型里的值，真实规模见 R4-4.2）。

#### R4-4.4 C.2：`veto / voidVeto` 的 J-1 同构（`CoreV6VetoWd`、`CoreV6VetoCap`）

@@TABLE V6_,C8

- **第 6 项（现行合约）：初判成立，且条件比文稿写的更宽。** `InvVetoRelease`（原因消失满 3 天后诚实提案不被撤销）在 D1 届违例当且仅当 `HV + A > 64`（集合外诚实席 < 65）：HV = 44 时 A ≥ 21；HV = 64 时 A ≥ 1；**HV ≥ 65 时 A = 0 即违例**——过半数诚实席因同一暂时性原因（例如数据未到）否决时，届内没有任何攻击者也作废不了，72 h 后任何人（不必是届成员）可撤销该提案。攻击者并入与否不改变结论（不并入已经违例）。D2 的 n = 21、n = 385 同（边界 `HV + A` = 过半数 − 1 无违例、= 过半数即违例）。
- **第 7 项（候选改法 `WD`）**：(a) `InvVetoRelease` 在所跑的全部 (HV, A) 上成立（负控 = 现行合约，上条）；(b) `InvVetoBrake` 成立；(c) `InvVoidDelay` 成立，负控 `WD_NOLV`（撤回致废不写 `lastVoidAt`）被查出；择时见下一张表与 K-4。可达性：`WD` 下提案仍可执行、原因持续满 72 h 时仍可被撤销（`_reach` 两行各自违例即可达）。`_fine`（对手逐席并入 / 离开）两项见表。
- **第 8 项（容量引理）**：`C8_veto6_lag26_re47_wd`——在第二轮的容量模型上加“任一有效格可在任意时刻消失（且同届可再否决）”，每链有效格 ≤ 6 仍成立，不同状态数与不加该动作的回归 `C8r_*` 相同（12 223 579，亦即第三轮 `C1_veto6_lag26_re47`）；5 格负控仍被查出（`C8n_*`）。撤回只会把有效格变为作废格，不增加有效格。

`CoreV6VetoWd2`（加“原因成立的天数”；`NEWDELAYONE` = 原因至多成立一天的运行里最晚的执行时刻）：

@@TABLE V7_

#### R4-4.5 C.3：平衡见证闸（特性 248，v6）——**小模型 / 有界**

`CoreV6BA.tla`：**单片、一步一天（= 一个窗口 = `T_PEND`）**；对手在每个真实的集里 < `T(n)`（不能独自作证），可按预算得到“≥ n − T(n) + 1”的集（`Lucky`）、暂时不可见证的检查点（`TBud`）、一次停链（`HaltMax`）、见证迟到（`WLag`）、伪造推进（`Forge`，两套证明同破：伪造的状态、自称的块头时间）。每次运行只开一到两个维度（合开即状态爆炸，见 R4-6）。表中各行在其配置内是全状态空间穷尽的，但配置本身是小界：**结论只在这个子模型上成立，未进合成模型（C.4 第 28 项）**。

@@TABLE B --params

`CoreV6Open.tla`（开放闩）：

@@TABLE O1

`ba_stats6.py`（整数精确，无 JVM）：

@@FILE ba_stats6.out

逐条（编号 = 附录 C.3）：

| # | 性质 | 结果 | 负控 | 界 |
|---|---|---|---|---|
| 1 | `InvConsumeWitnessed` | 成立（`B1_*`） | `B1n_cover`（v5“覆盖即成熟”）被查出：伪造的中间推进在其后一个真检查点被见证后成熟 = 反例 A | 小模型：伪造 ≤ 2 条 |
| 2 | `InvPvBound` | **未建模**（字段级读路径；需 ES-D4 接口定稿） | — | — |
| 3 | `InvBASetsFromWitnessed` | 成立（`B1_*`、`B3_direct_coversets`） | `B3n_coversets` 被查出 = 反例 C | 同 1 |
| 4 | `InvForgeryNeedsT` | 成立（同 1；对手 < `T(n)` 是模型前提） | `B4n_nowit`（去掉 `witnessed`）被查出；“去掉 PV 覆盖”未建模 | 同 1 |
| 5 | `InvBlockPersistent` | 持续阻断下 `InvBAStall`（≤ 52 天）成立、退出可达（`B5_block`、`B5x_block_exit`、`B5_block_halt`）；20 天以内的停链可恢复（`B5_rec_halt20`） | `B5n_alive3`（见证缺席列为 ALIVE-3 原因）被查出；`B5n_wincap3`（按窗数延任 3 窗）被查出 | 单片；换登记恢复见第 14 项 |
| 6 | `InvSetTTL` | `InvUnbondM`（任何成熟发生时，上一条已成熟状态龄 < 32 天）成立（`B6_ttl`、`B6_ttl_forge`、`B6_ttl_wl4`） | 去掉集有效期：`B6n_nottl_forge`（伪造推进）、`B6n_nottl_wl4`（见证迟 4 天）被查出；`B6n_nottl`（见证迟 ≤ 2 天、无伪造）不被查出 | 见 K-3 |
| 7 | `InvUnbondE` | 算术成立（31 < 35；33 ≤ 35） | `U_E = 32`：受理期 33 天越出锁定期；`BA_EV_HORIZON` 不设：越出 | 算术 |
| 8 | `InvConflictHorizon` | **未建模** | — | — |
| 9 | `InvQuorumIntersect` | 成立：n ∈ 26…512 上 `2T(n) − n` 最小为 1 | 去掉过半约束：n = 408 起 `2T − n < 1`（102 个 n） | 精确枚举 |
| 10 | `InvExonerate` | **未建模** | — | — |
| 11 | `InvNoOneWay` | 成立（`O11_v6`） | `O11n_twobits` 被查出 | 小模型 |
| 12 | `InvOpenDeterministic` | 成立（`O11_v6` 的动作性质） | `O12n_govset` 被查出 | 小模型 |
| 13 | `InvStallFences` | 三道同建：一天一步的模型里停链 ≤ 27 天可恢复（`B13_fences_wl0 / 1 / 2`，度量 `NEWREC`）；12 h 一步、计入第 14 项在场与强制队列的模型里 24.5 / 22.5 天，见证晚一窗 24 / 22 天（R4-4.6） | 去掉接受栅栏：28 天（`B13n_noaccfence*`）；12 h 模型见 R4-4.6 | 两个模型都不含出证时延与停前滞后 |
| 14 | `InvInheritLive` | 成立（`B14_live*`：执行可晚至时间锁后 30 天） | `B14n_deploy`（部署时抄入）被查出，但只在执行晚于时间锁届满若干天时；恰在届满执行不被查出（`B14n_deploy_lag0`：抄入的集还剩约 9 天有效期）。v6 的集有效期下，R5-M1(a) 的“21 天后已过期”不再成立，断链发生在约第 30 天 | 小模型；`inheritBA` 前不成熟为结构性 |
| 15 | `InvRepinRecompute` | **未建模** | — | — |
| 16 | `InvPoolNoEvict` | **未建模**（只核了常量关系 `G_BA = FQ_DEADLINE + 7 d`） | — | — |
| 17 | `InvPoolNoSelfSelect` | 负控的算术重现：休息区池 196 人、对手 98 席 ≥ 阻断数 85 | 同左 | 算术；池规则本身未建模 |
| 18 | `InvN1″` | 一窗 / 两窗未见证：峰值龄 3 / 4 天 < 5，成立（`B18_t1`、`B18_t2`）；三窗：5 天，`InvN1` 违例（`B18_t3`，预期：入金按龄关闭） | `B18n_n1_3`（`N1 = 3 d`）被查出 | 整天（文稿 3.2 / 4.2 / 5.2 d 的小数部分是出证与见证时延，未建模） |
| 19 | `InvDegradedDeposit` | 成立（`O11_v6`） | `O19n_degpay`、`O19n_degclose` 被查出 | 小模型 |
| 20 | `InvXsCouple′` | **未建模**（单片） | — | — |
| 21 | `InvFenceSkip` | `InvUnbond`、`InvLatch`、`InvBAStall`、`InvRecover`（22 天内停链可恢复）成立（`B21_skip`、`B21_skip_tb`）；**但模型里没有条目越界**（K-3：v6 常量下 (d) 不先于接受栅栏与集有效期触发） | `B21n_strict`（严格按序）**未复现**（无违例，与“跳过”不可区分）；`B21n_call`（按调用时刻判）被查出 | 小模型；每天至多一条推进（没有断供后的成批追平） |
| 22 | `InvTauBase` | 两种读法下 `InvUnbond`（字面）、`InvUnbondT`、`InvUnbondM` 都成立（`B22_pv2*`、`B22_matured*`）；可恢复窗相同（`B13_fences_*` 与 `B13_fences_matured*` 都是 27 天）。**两读法的安全含义不同，见 K-3** | `B22n_claimed`（取未经见证的前驱公开值、无集有效期）被查出；有集有效期时不被查出（`B22n_claimed_ttl`） | 小模型 |

探针：P-1 见上方 `ba_stats6.out`（与表 BA-T 逐值相符；“+2%”一列的口径见 K-5）；P-2、P-3、P-4 未做（P-3 的换登记组合见 `B14_*`；P-4 的分钟级追平在一天一步的模型里不可分辨）。

#### R4-4.6 C.3 第 13 项、C.5：三道栅栏与数值复核（`CoreV6LQ`，12 h 一步）

@@TABLE L --params

`Ckpt = 2`（只成熟检查点条目）、`TTLs = 60`（集有效期 30 d）、`FenceM = 60`（成熟时栅栏）为 v6 默认；`_d2` / `_d4` = 见证及时 / 晚一窗；`fl0` / `fl1` = 强制队列无灌队 / 被持续灌满；`out` / `eth` 后的数字是停链 / 证明者断供的最长步数（一步 12 h）。`InvNoDoom` 违例 = 该长度的停顿之后已不可恢复。结论与 C.5 各行的对照见 R4-0 的表。

#### R4-4.7 C.4：G-2 / RESUME-3 闭合与其余转入项

@@TABLE G2,RA --params

- **第 23 项 G-2 闭合**：两片各一条 D1 链 m 届、攻击者配合轮换与存活联署、作废时延 `42 h / S` = 21 h（模型 1 天）：`G2_M01c_rr` 全空间穷尽（1 147 268 个不同状态，第 105 层），最大停滞 8 天、`liveAge` ≤ 2、不退出，`InvConfirm` / `InvConfirmP` 成立。单片两域 `G2_A02c_rr`：2 292 201 个不同状态、第 105 层，度量相同。两项都用约简 `noalive`（R4-2 (2)）与 `d1=m`（R3-2 (4)）。不用 `d1=m` 的 `G2_M01c_hm_rr`（对手也可装 h 届）在 18 分钟上限内未跑完（有界，见表；`G2_A02c_hm_rr` 未运行）；不用 `noalive` 的原配置 `G2_M01c_r` 本轮跑到第 44 层（1.84 M 个不同状态，度量相同）后停止。所以**闭合结论依赖两处纸面约简**，各有一次单链对拍。
- **两片负控**（两条链都受攻击，约简 `noalive`）：作废时延 144 h / S = 72 h（`G2n_M01c_rr_vlat3`）与 96 h / S = 48 h（`G2n_M01c_rr_vlat2`）各在第 20 / 19 层 `InvLive10` 违例（`liveAge` 超过 10 天；第三轮两片负控因状态增长未能跑到）。
- `RA_*`：约简 `noalive` 的对拍（单链，度量与 `R0_A01c_m` 相同）。
- **第 24–27 项**：`lists/C4rest.txt`（17 项）、`lists/G4m.txt`（M 届 + 配合轮换在“存活联署取最大”约简下的闭合尝试，含 `InvDuty`）**未运行**（时间用在前四档上）；清单与约简的论证留在 `lists/` 里可直接续跑。
- **第 28 项（模型合成）未做。**

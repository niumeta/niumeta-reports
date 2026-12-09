### R8-6 局限、未做与操作记录

**仅有界（不得当闭合结论引用）**：`D10_1_stay_elen`（届长 {7, 8, 9}，240 s，3 040 万个状态，无违例）；`D10_10_veto2_lat1_fallback`（346 s，4 830 万）；`D10_11_d2open_nofoundation`（395 s，7 860 万）、`D10_11_d2closed_d2cap`（164 s，2 040 万）；`Gr10_cross_segment`、`Gr10o_v9_forged_cleanG`（各 420 s）；`Sd10_side_base`（215 s）、`Sd10_side_3acct_1tag`（未起跑）。各有缩小配置代之（R8-7 的 `*_e79`、`*_fallback`、`D10_11b_*`、`*_s`、`Sd10b_*`）；量出的最大值（`TrackRec`、`TrackLeft`、`TrackOvh`）在有界行里只是下界。

**局限**

- `CoreV10D1Auth` 仍是一片一条 D1 链：P-ii / P-iii 的否决只以“被作废的否决”出现（第 10 项），多片的 `okCount`、叫停本身、P-ii 被其它片同域链否决都不在内；诚实方的紧迫步是“当天完成”，ES-D6 的收集时延（C.5 第一条）未建；天步长（12 h 的作废时延取整为 1 天）。真实届长可变只跑了 {7, 9}（至第 70 天）与有界的 {7, 8, 9}。带前提的结论依赖 `T0Stay / Mono` 这一前提的写法（R8-2 (2)）；I-64 原式的违例是 N8-2。
- P-ii 的提案前置按“成熟状态里须已有 `act[0].k` 号记录”读（D4-8“只对已成熟状态出证明”）；`crvRecord` 对头记录之后的届号如何应答属 ES-D4 实现口径，本轮未读实现（复审 v10 §6 同此）。执行条件两种读法都跑了（`pii_xhash`）。
- `RForge` 只判“伪造名册能否写进 CRV”，不建伪造名册接管 NiuMeta 共识之后的世界；`D2Cap` 对窗开与窗关取同一常量。
- 消息层仍只在 N = 5 / 7 穷尽；类计数模型（真实规模）没有按 v10 的“少于 `T_stop` 人的并入”重写——文稿称其效果与 v8 并入逐项相同，消息层的 I-49 全套在 v10 并入下成立，真实规模上未机检。两层之间仍不是机检过的精化。
- `CoreV10VetoCap` 沿第二轮的最坏口径；P-ii 入区的违例需要写入届逐届追赶（R8-5 N8-3）。`DevNewer` 开关存在于模块内但从未置真（没有跑任何改法）。
- B 组小模型都是缩小常量 / 抽象：锁存（宇宙 ≤ 13、BFT 门限、无抽样与钥龄）、毕业（G = 4）、方案 C（一条时间线）、侧树（2 窗、≤ 4 个账户、金额 ≤ 2；根一致性为构造）、信标（4 名成员、一个钉高、后继只到第 2 / 3 轮）。其中 `InvRerollUnknown`、`InvWithholdNoSlash`、`InvKeyOneWindow`、I-38 付款读面不变基本是规则的直接转写。

**未做**

- A 组：第 4 项的“真实届长 7–9 天 + P-ii”只做了 {9} 与 {7, 9}；第 8 项的类计数模型重写；第 15 项里主模型 `C4b` 两项与 `pkRoot` 未重跑（无 v10 开关，沿 R7-4.10）。
- B 组：第 18 项的 6 条性质；第 21 项全部；第 24 项的 `InvDrawFrozen`、钥龄、`Draining` 剔除；第 16 项的“锁存前复核集规模随时间增长下的冲突举证”只做了 R10-M5 (a) 的一种形态。
- C.2 第 25–27 项、C.3 全部结转项（消息层 N = 9、类计数的 M / 持平届与 `hs = 43` 逐席、D2 n = 21 / 59 的 `A > hs`、小届 n = 40 / 128、`pkRoot` 14 席、`C4b` 其余项、第五轮结转的第 33–41 项、精化检查、`CoreV9Repin` 的 5 条链）、C.5 观察项——本轮都没有碰。
- 复审 v10 的 R10-M2（字节码）、R10-M3（26 天保险丝，须用户裁定）不是模型问题；R10-L3 / L4 / L5 / L6 未单独建（R10-L5 与 N8-2 同一场景）。
- 没有跑任何候选改法（N8-1、N8-3、N8-5 的改法都须下一轮验证）。

**操作记录**

- 运行条件：一把运行锁（`run10.sh` 的 `flock`）+ 一把队列锁（`runlist.sh`），任一时刻一个 JVM；8 个工作线程钉在核 8–15、`nice 15`、`-Xmx6g` + 堆外 6 GiB、`ParallelGCThreads = 2`；`run10.sh` 内单次上限 1 800 s。等待用 `sleep` 与 `tail --pid`，没有 `pgrep` 轮询；清理只有 `run10.sh` 里限定本运行目录 `states / jtmp` 的 `find -delete`。`stats10.py` 是单线程 Python（约 1 分钟），不是 JVM。
- **按 PID 停止的运行**（各有 `NOTE`，结果行是有界结果）：`lists/01` 的 `D10v_regbug_nod2`（回归配置选得不当，> 6 分钟；清单随之停止，余下一对移入 `lists/07`）；`D10_1_stay_elen`、`D10_10_veto2_lat1_fallback`、`D10_11_d2open_nofoundation`、`D10_11_d2closed_d2cap`（状态空间过大）；`Sd10_side_base`、`Sd10_side_3acct_1tag`（规模估错）。
- **运行途中对模块的改动**（模块在每次运行开始时复制，进行中的运行不受影响；各有 `NOTE`）：`CoreV10D1Auth.tla`——(i) 20:07–20:09（`lists/01` 进行中）加执行时候选集 `c129`、`XSelf`、`minLeft`，并删去 `pii_any / pii_nodead` 两个开关（协调方：不放候选改法；二者从未被任何运行使用）；(ii) 20:30（`lists/04` 之前）加幽灵量 `xblk`。`lists/01` 的前七对回归因此出自较早版本，定稿模块的回归在 `lists/07`（`D10v2_* / D10r2_*`）。`CoreV10Grad.tla` 在 `lists/06` 的毕业运行之后加 `segFlip`；`CoreV10Side.tla` 把常量 `XLo` 换成 `XNeg`（TLC 配置文件不收负数）。
- **作废 / 不作数的结果**：`D10_4_dev_e7_nodeadrule`、`D10x_R10H1b_k_leads_e9 / _e79`（挡住 P-ii 的是格内遗留的 P-iii，不是所问机制；`lists/07` 的 `*_isolated*` 代之）；`D10n_4_v9order_e79`（同配置，`_isolated` 代之）；`D10_20_replace_after_exit`、`D10n_20_rule4`（性质触发在瞬态；`D10_20b_* / D10n_20b_*` 代之）；`L10_24_fill_slow`（界多要了一窗）、`L10n_clearable`、`L10n_inherit_drop`（没有查到性质）、`L10o_run_block_after`（探针恒真）；`Gr10n_nolastbad_forged`、`Gr10o_v10_forged_segment`（性质在 `ForgePV` 下恒违例）；`Sd10n_negative_amount`（配置文件错误，`Sd10nb_*` 代之）；`D10n_13_rec_displace`（成立——不是失败的负控，见 R8-4.13）、`D10n_7_nodead_ownrec`（成立，见 R8-4.7）、`D10n_6_nodisp_witok`（成立，见 R8-4.6）。
- 生成状态数（不是不同状态数）在 `CoreV10D1Auth`（`V10 = {}`）与 `CoreV9D1Auth` 之间有 0–1% 的差（例：1 992 028 对 1 982 546），不同状态数逐对相同。按动作的覆盖计数比对（`D10v3_cov_* / D10r3_cov_*`，`-coverage`）：各动作的“不同 : 生成”逐项相同，只有 `ExecRec` 是 21 : 42 对 21 : 21——恰两倍、不同后继数相同，即同一后继被生成两次；推断是新模块执行前置 `VetoOK` 里两支同真的析取（`lva = -1 ∨ now ≥ lva + 3`）被 TLC 逐支展开所致（这一成因没有再单独验证）。

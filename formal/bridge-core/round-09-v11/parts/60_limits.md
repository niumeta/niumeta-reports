### R9-6 局限、未做与操作记录

**仅有界（不得当闭合结论引用）**：真实届长可变的 P-ii 配置——`D11_2_pii2_isolated_e79`（1 800 s，1.29 亿）、`D11_2_pii2_isolated_e789`（1 800 s，1.36 亿）、`D11_2b_ns_lt_e79`（900 s，6 424 万）、`D11_7b_dev_e79`（1 200 s，8 646 万）、`D11_7_dev_e789`（1 800 s，1.40 亿）、`D11a_13_text_e79`（900 s，1.17 亿）；`vo` 容量的全范围 `C11_vo5_dev`（1 800 s，3.94 亿）；毕业 14 窗的诚实 PV `Gr11b_base`（900 s，1 031 万）与带伪造 PV 的 `Gr11c_forged_t7 / _t8 / _t8_nohalt / _t9`（至 1 200 s，169–476 万）、`Gr11_forged_cleanG_s / _seg_s / Gr11_forged_cleanG`（各 420 s）；两片额度的较大实例 `Q11_two_tiers`、`Q11_two_money`、`Q11b_two_money`。全部无违例；各有穷尽的缩小 / 相邻配置（恒 7 天与恒 9 天、`lag20`、`Gr11c_base_t12` / `Gr11b_newshard` / `Gr11_cross_segment_s` / `Gr11c_forged_t6`、`Q11c_*`）。量出的最大值（`NEWDEV`、`NEWREC`、`NEWROTAGE` 等）在有界行里只是下界。按 PID 停止的两行（`C11o_vo5_dev_rotnoage_lag19`、`C11o_vo5_reguard_blk`）同为有界行。

**局限**

- `CoreV11D1Auth` 仍是一片一条 D1 链、天步长：叫停本身、P-ii 被其它片同域链否决、多片 `okCount` 不在内；诚实方的紧迫步“当天完成”，执行时 D2 在线的时延只以 GBC-29 (e3)(e4) 的读取点差出现（O9-3）。**块头时间的“一个粒度”在模型里是一天**：`<` 与 `≤`、严格与非严格之间量出的差是天数，对真实系统只说明“差一个粒度”。真实届长可变只穷尽了恒 7 天 / 恒 9 天，`{7, 9}`、`{7, 8, 9}` 有界。带前提的结论仍依赖 `T0Stay / Mono` 的写法（R8-2 (2)）。
- `CoreV11VetoCap` 沿第二轮的最坏口径；P-ii 写入值龄 21–26 d 的一段只有有界结果。附录 C.1 第 5 项要求的“`CoreV11D1Auth` 里加 `act[j]` 发叫停”没有建。
- `RForge = d212` 是“约束成立 ⇒ 伪造名册不产生”的转写，不检验 D2-12 的实现。
- 接手后新写的六个模块都是缩小常量 / 抽象，且**没有第二人复核**：`CoreV11Dual`（层签名二值、锁存条件抽象成一位许可、假定冲突总有人举证）、`CoreV11Adv`、`CoreV11GrSet`（≤ 4 格、每集 2 席）、`CoreV11GrBond`（一名成员、一份签名、一份证据；真实天数）、`CoreV11Quota`（两片、G = 2 或 3、金额以 1 000 万为单位、负债 = 余额；毕业交叉核、加片时间锁、跨片子集合成不在内）、`CoreV11Latch` 的三个新幽灵量。其中 `InvAdvanceOrder`、`InvIndexAppendOnly`、`InvCapBound` 的若干合取项基本是规则的直接转写，靠负控说明判别力。
- `CoreV11Grad` 带伪造 PV 的配置分支数大，穷尽只在缩小实例上；`CoreV11Pin` 同 R8-6。
- 模型里的候选开关（**不是文稿**，结论不作为对任何改法的验证，只用来确认成因）：`CoreV11D1Auth` 的 `Mode = d2_final`（O9-3）；`CoreV11Grad` 的 `CrossMode = v11b`（首位代理所留）。`CMP = lt` 是说明 23 自己写明的退路，按文稿对待。

**未做**

- C.1 第 5 项的 D1 侧叫停动作；第 10 项 (a) 的 `WS10_i49_lit_n5`、`A10_add_twostep_fall_4`（模块无 v11 开关、SHA-256 与 v10 相同，未重跑）；第 10 项 (b) 里 TLA-8 A 组第 8、9 项（消息层、加片）同理未重跑。
- C.2 第 15 项的跨片子集合成、`identity_id` 判重；第 16 项两片下的 `T8_k7m10_n2 / T8_k5m7_n3` 形状（只跑了单片）与较大常量。
- C.3 全部（第 17–21 项）；C.4 的结转项（消息层 N = 9、类计数真实规模、`pkRoot`、`C4b`、精化检查、`CoreV9Repin` 的 5 条链等）；C.6 里不在模型内的观察项（`RecheckAbsent` 频率、供数带宽、`bootEnd` 时差）。
- 联合复审 v11 未读（按任务要求保持独立），所以本节没有与它的对照表。

**操作记录**

- 运行条件：一把运行锁（`run11.sh` 的 `flock .lock`）+ 一把队列锁（`runlist.sh` 的 `.qlock`），任一时刻一个 JVM；8 个工作线程钉在核 8–15、`nice 15`、`-Xmx6g` + 堆外 6 GiB、`ParallelGCThreads = 2`；单次上限 1 800 s。等待只用 `tail --pid`（对自己记录的 PID 或其子进程）；没有 `pgrep / pkill`；清理只有 `run11.sh` 里限定本运行目录 `states / jtmp` 的 `find -delete`。`stats10.py`（单线程 Python）原样重跑一次，输出 `stats11.out`。
- **首位代理的中断点**：`lists/01_c1_pii.sh` 跑到 `D11_2_pii2_ns_lt_isolated_e9` 时两次“已终止”（01:43），`results.log` 当时 21 条。W108r 没有重跑已完成的 21 条；被打断的两条与其后各条在 `lists/01b` 原样重跑（同名运行取最后一次）。
- **W108r 的清单**：`01b`（P-ii 续）、`02`–`04`（首位代理所写，原样跑）、`06`（C.2 第 14–16 项）、`07`（C.2 第 11–13 项与 P-ii 按次计法）、`08`（C.1 第 10 项）、`09` / `09c`（额度缩小实例）、`11b` / `23` / `25` / `27` / `29` / `31`（毕业：较长上限与较短时域）、`12`、`15`、`17`、`19`、`21`（补跑与成因确认）；`05 / 10 / 13 / 14 / 16 / 18 / 20 / 22 / 24 / 26 / 28 / 30 / 32` 只是串接脚本（等前一个结束再入队）。
- **按 PID 停止的**（各有 `NOTE`）：尚未起跑、只是在等队列锁的 `runlist.sh`（`lists/08`、`09`、`11`、串接脚本 `10`）——为调整先后顺序，随后重新入队；运行中的：`C11o_vo5_dev_rotnoage_lag19`（与穷尽的 `C11_vo5_dev_lag20` 重复）、`C11o_vo5_reguard_blk`（对文稿未采用规则的观察）两个 JVM，以及 `Gr11c_forged_t8_nohalt`、`Gr11c_forged_t7`（带伪造 PV 的毕业配置，预计跑不完，改跑 6 窗实例），结果行为有界行；`lists/09` 在 `Q11b_two_money_a1` 运行中整体停止（清单脚本、其 `gen11 / run11` 与 JVM；该运行无结果行，`lists/09c` 代之）。
- **运行途中对模块的改动**（模块在每次运行开始时复制，进行中的运行不受影响；各有 `NOTE`）：`CoreV11D1Auth.tla` 两处——(i) 16:59 加 `Mode = d2_final`（只改定义 `D2Loc` 在该 `Mode` 下的取值，其余不变）；(ii) **17:30:41 订正幽灵量 `xblk`**：第八轮的写法把“已被 v11 死判据判死（`provGen` 变过）的 P-ii”也算作“被次序判据挡住”，`V11 ∋ pgen` 时误报。受影响而**作废**的结果行：`D11_7_dev_e7_isolated`、`D11_7_dev_e7`、`D11_7_dev_e7_fn`、`D11_7_dev_e79`（`lists/04`，四条 `InvReanchorNotBlockedByK` 违例都停在同一种状态：背离方把链轮换回已提交小届记录、小届再带证明轮换，格里那份 P-ii 已死）；`lists/17` 的 `D11_7b_*` 代之。此前跑完且带该不变量的 `D11_7_cap129_small_stay` 成立、不受影响；`V11 = {}` 的回归不受影响（改动只在 `pgen` 开时生效）。`CoreV11Latch.tla` 在其首次运行前加了 `leverBad`（未影响任何结果）。
- **作废 / 不作数的结果**：上条四行；`lists/06` 的 `Q11_two_tiers`、`Q11_two_money` 与 `lists/09` 的 `Q11b_two_money`（两片、较大常量，未跑完，`Q11b_two_tiers` 与 `lists/09c` 的 `Q11c_*` 代之）；`lists/07` 里 420 s 的毕业有界行（`Gr11_base`、`Gr11_newshard`、`Gr11_forged_*`，`lists/11b / 23 / 25 / 27 / 29 / 31` 代之或补充）；`Gr11b_forged_t9`（清单里未加引号的 `NSet={9,262}` 被 shell 展开成 `NSet = 262`，TLC 报错，`Gr11c_forged_t9` 代之）；`D11c_3_d2final_fallback`（调用时漏了定义 `PD2` 的 `MCEXTRA`，`D11c_3_d2final_fallback2` 代之）；`D11_2b_ns_lt_cancel_live`（900 s 有界，`lists/12` 的 `D11_2c_*` 代之）。`D11_2_pii2_lt_isolated_e9` 的 `InvDevProposable` 违例是计法问题（R9-4.2），不是失败的正控。`Gr11n_no3_cleanG`、`Gr11n_noseen_cleanG` 无违例——不是失败的负控（见 R9-4.11：这两个变异破的是段覆盖）。

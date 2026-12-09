## 第三轮（v5）：ES-D11-CORE v5 的 TLA+ 复验

> 任务：T4 形式化验证第三轮 · 2026-11-27 · 只写 `〈模型目录〉/**`（本轮新增全部在 `v5/`），未改设计稿、未改仓库、未派子代理。
> 对象：`〈内部文稿 es-d11-core-v5〉`（附录 C、§4.3.3、§4.5.3、§4.6、§4.10）、`〈内部文稿 es-d3-v7〉`（§5.6、§10.2、§24）；信标 v2.3 与平衡见证评估（SG）只读了与桥相接的口径。
> **范围变更（协调方中途下达，第一批 248 运行期间）**：v5 联合复审（`〈源机器数据盘〉/niumeta-joint-review-v5.md`，本轮未读原文，只按协调方转述）认定平衡见证闸（特性 248）须再做一轮设计（R5-H1：自链 + 延任使挡签的集粘住而不是逐窗重抽；R5-H2：“被覆盖 ⇒ 成熟”让未见证的值被消费），SG / 248 的性质将重写。本轮优先级因此改为：**① 附录 C.2 第 12 项与 C.3（四个不可变合约 + `ForceQueue`）；② G-1 / G-3 / G-8 与配合轮换的组合、其余 v5 核心项（成熟时栅栏、`confirmLive` 作废）；③ 248 专属项（3 窗延任、96 下限）降级**——已跑出的 248 结果只作记录（R3-4.8），不作结论。
> 全部数字取自 `v5/results.log` 与 `v5/runs/<名称>/tlc.log`；反例在 `v5/traces/`。前两轮各节原样保留，凡与本节冲突处以本节为准。
> 运行条件：TLC 2.19（同前，`tools/tla2tools.jar`）。**全程只有一个 JVM**（`gen5.sh` / `run5.sh` 每次运行取同一把 `flock`），`taskset` 钉在 8 个核上，工作线程 ≤ 8（小模块 2–6），`ParallelGCThreads = 2`、`CICompilerCount = 2`，堆 ≤ 5 GiB + 堆外指纹集 ≤ 6 GiB（合计 ≤ 11 GiB）；`nice 15`；单次 ≤ 2 h（大配置 45 min 封顶）。

### R3-0 结论

**闭合的（全状态空间穷尽、无时间上界；括号内为运行名）**

1. **C.2 第 12 项（`confirmLive` 在 `observeBlocked()` 时作废暂定）**：`InvConfirmP`（记录暂定时在期、其后满宽限被自撤的叫停 ⇒ 该暂定不被确认）在单链 M 届、h / m / M 混合、对手择时确认（`LAZY_CONFIRM`）、适应性收买下成立，原 `InvConfirm`、最大停滞 54 天、退出可达不变（`C12_M`、`C12_hmM`、`C12_M_lazy`、`C12_bribe_mM_b2`）；三片下同样成立（`C17_ms3_M`）；SI 窗口 + 少数派 + 配合轮换下成立（`C4_S06c`）。M 届 + 配合轮换下只有 27 天以内的有界结果（见“仅有界”）。**负控被查出**（单链、三片、配合轮换三种配置各一次）：保留 G-8 尾巴而去掉该条件，第 16 层即出现“M 届记暂定 → 次日满宽限自撤 → 暂定被确认”（`C12n_M_noblk`、`C12n_M_lazy_noblk`、`C12n_ms3_M_noblk`、`C12n_M_coop_noblk`）。
2. **C.3 第 15 项（G-1 容量 6 / 5）**：`InvCap`（每链有效否决格 ≤ 6）与 `InvVo`（挤出只可作废区的项无在期叫停，5 格）在“任一届随时可轮换（含对手配合）、当日追赶、超龄重锚写入陈旧头记录”下对 `MaxProofLag ∈ {26, 6}` × `ReanchorAt ∈ {47, 48}` 全部成立；5 / 4 格负控各被查出（`C1n_veto5_lag26_re47`、`C2n_vo4_lag26_re48`）。两条引理都是按链的（`vetoTab` 按 `(h, c)` 分格、`vo` 区按链），多片不增加情形。
3. **C.3 第 16 项（G-3 `REMAIN`），限于届内攻击者 < `T_stop`**：`InvBrake` / `InvRelease` 在 D1 届（n = 129，攻击者 0…43，诚实叫停集合 44 / 86 / 99 席）与 D2 届（n = 59：0…19；n = 257：0…85）下成立，含 G-8 的满宽限尾巴；`FULL`（v4 文本）与 `ANY` 负控各被查出。**攻击者 ≥ `T_stop` 的届不成立，见违例 J-1。**
4. **C.3 第 17 项（G-8 尾巴），不含配合轮换**：单链 M 届下“两次 ≥ 30 天冻结之间付款日 ≤ 3 天”不可达（`C17_W5f`），三片下同样不可达、最大停滞 54 天、退出可达（`C17_ms3_M`、`C17_ms3_M_duty`）；v4 的“一律抹去”负控在单链与三片下各重现（`C17n_W5_v4erase` 第 88 层，与第二轮 `G4_W5` 同深度；`C17n_ms3_M_duty_v4erase` 第 87 层）。**与配合轮换的组合未闭合**（见“仅有界”）。
5. **附录 C.4 的 `G1_S06c`**（SI 正常窗口 + 少数派 + 配合轮换；F-2 修复在更强对手下是否成立）：全空间穷尽，不退出，最大停滞 41 天（`C4_S06c`，3 127 188 个不同状态）。
6. **C.3 第 19 项（G-6 的 v5 数值）**：`CoreV5LQ.tla` 各配置全空间穷尽；数值见下方估算表，口径订正见 J-2。
7. **`ForceQueue`**（v5 无改动）：第二轮的算术引理原样重跑通过，负控被查出（`F1_*`）。
8. **回归**：`CoreV5.tla` 用 v4 / v3 开关重跑 4 项，状态数与第二轮逐项相同；`CoreV5LQ.tla` 用 `Delay = 0`、无栅栏重跑 2 项，同样逐项相同（R3-4.0）。

**违例与订正（R3-5；无盗取、多付、改去向类问题）**

| # | 级别 | 内容 | 建议 | 须裁定 |
|---|---|---|---|---|
| J-1 | 中（合约；I-30 / I-14b 的适用范围） | **G-3 的 `REMAIN` 只对攻击者 < `T_stop` 的届成立。** m 届（攻击者 44…64 / 129）在诚实叫停在期时用自己的 ≥ `T_stop` 个签名再调一次 `stop`，被并入 `stopSet`：诚实签名人撤不掉（撤后剩余 ≥ `T_stop`），同届作废也凑不齐（已签叫停的诚实席不计入确认，剩下的不到过半数），攻击者此后单方即可每周续签。一届少数派由此得到 M 届的叫停能力；代理运行里约第 42 天进入退出（`W_REMAIN_n129_a44_*`、`*_hold60`、`P16_m_honstop_proxy`） | `resume` 自撤分支改为“撤回人**总是离开** `stopSet` 并封禁；剩余 < `T_stop` 才结束 / 抹去叫停”，离开者按非签名人计入同届作废（候选 `PARTIAL`：全部 A < 过半数下两条性质成立） | **是**（CRV 不可变合约的 `resume`；开工前须定） |
| J-2 | 订正（第二轮口径）+ 披露 | **接受栅栏 N = 28 d（D3 §5.6 第 1 条）第二轮的 `CoreV4LQ` 没有建模**，G-4 / G-6 的数字因此偏大：加上它之后，长停后可恢复的上限是 24.5 天（灌队 22.5 天），证明者断供的不可恢复点是 34.5 天（灌队约 28 天），强制请求最坏 36–37 天进入已成熟状态、否则退出；“停约 55 天再恢复”的循环不可达（停过 28 天即不可恢复，退出仍在约第 49–55 天） | 改 CORE §4.9 说明 7、§6.5、I-18(e3)、§11.2 与 D3 第 14 项说明 7、§12 第 13 条的数字与措辞；不改参数 | 否（披露数值）；若认为 24.5 天的可恢复窗太短，才涉及 N |
| J-3 | 低（估算） | 作者四组估算的复核结果见下表 | 按表改 | 否 |

**作者估算复核（附录 C.5；一步 12 h 或 1 天，出证时延未计）**

| 估算 | 文稿 | 机检（不计栅栏 N，即文稿的算法） | 机检（计入栅栏 N = 28 d） | 是否成立 |
|---|---|---|---|---|
| I-18(c) 迫退“约 49、至多 55 天”，v5 各提前至多约 2 天 | 约 47–55 | 静态组成 54 → 53 → 52 天（已证状态平时旧 0 / 1 / 2 天；`E20_A03_pvlag0/1/2`）；适应性收买一届 M（三片）55 → 53 → 52 天（`E20_B05_ad3_M_b2_pvlag0/1/2`） | 同左（栅栏不影响退出时刻） | **成立**：最大值提前 1–3 天（文稿“至多约 2 天”；`T_PEND` 24 h 对应旧 1–2 天）。“至多 55 天”在 v5 下仍是上界，不紧 |
| 强制请求最坏“约 64.5 天” | 62.5 + 2 | **63 天**（126 步；`T_PEND` 24 h 与见证晚一窗都不再加：已证时间平时就旧 1–2 天，退出线同步提前）（`Q2s_D1_d2_nofence`、`Q2s_D1_d4_nofence`、`Q3s_D2_d2_nofence`） | **36 天**（见证晚一窗 37 天），否则退出（`Q2s_D1_d2_fence`、`Q2s_D1_d4_fence`、`Q3s_D2_d2_fence`） | **不成立**（偏大约 1.5 天；按设计自己的栅栏则应为约 36–37 天） |
| 长停不误入退出“约 30 → 约 28 天；灌队 28 → 约 26 天” | 28 / 26 | 30.5 / 27 天（见证晚一窗：29.5 / 26.5 天）（`Q5_out61_fl0_d2_nofence`、`Q5_out54_fl1_d2_nofence`） | **24.5 / 22.5 天**，与 `T_PEND` 无关（`Q5_out49_fl0_d2_fence`、`Q5_out45_fl1_d2_fence`） | **不成立**：按文稿算法偏保守 1–2.5 天；但先到的约束是栅栏 N，实际可恢复上限比文稿小 3.5 天 |
| 证明者断供退出边界“56 / 44 天，v5 约再减 1–2 天” | 约 54–55 / 42–43 | 55 / 43 天（`Q6_eth110_fl0_d2_nofence`、`Q6_eth86_fl1_d2_nofence`） | 退出时刻同左；**不可恢复点 34.5 天 / 约 28 天**（`Q6_eth69_fl0_d2_fence`、`Q6_eth56_fl1_d2_fence`） | 退出时刻**成立**；须补“断供过约 35 / 28 天即不可恢复” |

**仅有界 / 未运行的**（详见 R3-6；**有界结果不得当闭合结论引用**）：C.3 第 17 项与配合轮换的组合（M 届每周配合入环，前沿不收敛；27 天内的结果对 `InvDuty` / `InvStall` 没有内容）；**C.3 第 18 项（G-2 / RESUME-3）整项未闭合**——两片（`C18_M01c_r`）与两域（`C18_A02c_r`）少数派 + 配合轮换只有 37 / 35 天以内的有界结果（最大停滞 8 天、`liveAge` ≤ 2、不退出），负控（作废时延 72 h、48 h）在单链上被查出。汇总：G-8 与 C.2 第 12 项在“M 届 + 配合轮换”下（27 天内）；G-2 的两片 / 两域配合轮换（37 / 35 天内）；A 类届（26 天内）。附录 C.4 中只闭合了 `G1_S06c`，其余未运行。248 专属项降级。

### R3-1 文件清单（`v5/`）

| 文件 | 内容 |
|---|---|
| `CoreV5.tla` | 主规约 = `../v4/CoreV4.tla` + v5 开关（`WdTail`、`ConfBlk`、`PvLag`、`HaltFence`、`GhostTw`），由脚本逐处替换生成，其余逐字相同；v4 / v3 开关全部保留 |
| `CoreV5Wd.tla` | 诚实叫停的自撤（接 `../v4/CoreV4Wd.tla`）：任意届规模与攻击者席数、攻击者单方续签、G-8 尾巴、候选规则 `PARTIAL` |
| `CoreV5LQ.tla` | CENSOR / DRIP / 长停 / 证明者断供（接 `../v4/CoreV4LQ.tla`）：加“接受 → 成熟”时延 `Delay` 与接受栅栏 `FenceN`，加“请求进入已成熟状态时的龄”度量 `NEWSERVED` |
| `CoreV5BA.tla` | 平衡见证闸的登记侧模型（队列、见证、自链、延任、成熟时栅栏、换登记、按片退出钉住）；**248 已降级，只作记录** |
| `../v4/CoreV4VetoCap.tla`、`../v4/CoreV4FQ.tla` | 原样复用（v5 只改常量 / 无改动） |
| `mk5.py` / `run5.sh` / `batch5.sh` | 主规约的模型生成、运行、批量（默认值即 v5 规则；参数 `v4` / `v3` 一次退回旧文本） |
| `gen5.sh`、`wd.sh`、`lq.sh`、`ba.sh` | 小模块的运行脚本（各带 v5 默认值） |
| `lists/*.txt`、`master1.sh`、`master2.sh` | 各批清单与两条串行队列，可原样重跑 |
| `ba_stats.py`、`ba_stats.out` | 见证集数字的有理数精确核对（无 JVM；248，只作记录） |
| `summ5.py`、`build_readme5.py`、`README_v5.head.md` | 结果转表与本节的生成（`README_v5.md` 为生成物，并拼入上级 `README.md`） |
| `trace5.py`、`traces/` | 反例压缩；违例与负控的反例 |
| `results.log` | 每次运行一行；`NOTE` 行记手动停止的运行与原因 |

### R3-2 规约相对第二轮的改动

**(1) 主规约 `CoreV5.tla`（括号内为退回 v4 文本的取值）**

| v5 改动（§4.10） | 规约中的写法 | 开关 |
|---|---|---|
| `resume` 自撤效果（G-8） | 自撤（模型里恒为“已满宽限”：未满宽限即撤是空操作）当日起 72 h 补给等待与 7 d `LIVE_STREAK`，签名人封禁；即第二轮的候选 `WD_TAIL`，现为默认 | `wdtail=TRUE`（`FALSE` = 抹去） |
| `confirmLive` 作废条件加 `observeBlocked()` | `confOK` 另须“无已满宽限的在期叫停，且 `LIVE_STREAK` 尾巴已尽” | `confblk=TRUE`（`FALSE`） |
| `resume` 自撤条件（G-3） | 主模型只有对手的叫停，“撤自己的全部签名”在 `FULL` / `REMAIN` 下相同；诚实叫停一侧在 `CoreV5Wd.tla` | — |
| 容量 6 / 5（G-1） | 主模型的只可作废区是集合、无容量；容量引理在 `CoreV4VetoCap.tla` | — |
| `T_PEND` 24 h（D4-13） | 已证状态最新也旧 `PvLag` 天；付款前置相应放宽 | `pvlag=0`（估算复核用 1、2） |
| 接受栅栏 N / 成熟时栅栏 | 被扣住推进的片，已证龄 > `HaltFence` 后不可再恢复 | `haltfence=0`（= 前两轮：任意长的停顿后都可恢复） |

幽灵量 `badConf2`（`InvConfirmP`）：暂定记录 `lp` 加一位 `tw`，在“当日被自撤的某个叫停于暂定记录时已在期”时置位；确认成功而 `tw` 已置（或当日置）即违例。`ghosttw=FALSE` 时不记，专用于与第二轮对拍状态数。

**(2) `CoreV5Wd.tla`**：第二轮只查了 A ≤ 30。本轮放开到任意 A；加“攻击者在 `stopSet` 内的席数 ≥ `T_stop` 时可单方续签”（合约的 `stop` 允许：`|S| ≥ T_stop`、在期时 `stopSet ∪= S`、`stopUntil = max`）；同届作废按合约条件写（确认集合与 `stopSet` 不相交、人数 > `stopCount` 且 ≥ 过半数）；自撤满宽限留尾巴。`brakeLost` 只在被抹掉的叫停仍带诚实签名时记（诚实签名人离开之后，攻击者撤掉自己剩下的叫停不算丢刹车）。

**(3) `CoreV5LQ.tla`**：`Delay` = 接受到成熟的步数（0 = 第二轮；2 = `T_PEND` 24 h、见证及时；4 = 见证晚一窗）；`FenceN` = 56 步（28 天）：基底（上一条已接受状态）块头时间旧过 N 的推进被拒收，此后永不可能再有推进被接受（`InvNoDoom`）。`NEWSERVED`：最老的未成熟请求在它成熟那一步的龄；第二轮的 `NEWWAIT` 把“一直没成熟、最后退出”的轨迹也计在内。

**(4) 约简 `d1=m`（只在 `cooprot ∧ coopalive` 同开时用）**：这两个选项打开后，m 届能做 h 届的一切——轮换（h 届到点必轮换，m 届由对手逐周选择配合与否）、签存活（h 届照规则签，m 届在同一规则成立时由对手选择）、不叫停——所以让对手“在 h 与 m 之间任选新届的类型”不比“新届一律 m”多出任何行为，后者的可达状态里少掉届类型的组合。在能闭合的配置上对拍：`R1_A01c_hm`（`d1=h,m`）与 `R1_A01c_m`（`d1=m`）的最大停滞 / `liveAge` / 最长停后恢复相同（R3-4.5）。它是纸面论证 + 一次对拍，不是机检过的精化关系；用到它的运行名带 `_r`。

**(5) 没有建模的（与前两轮相同者不重复）**：平衡见证的 v6 形态；`BalanceAttestVerifier`；B-3 等式；信标各支；主模型与 `CoreV5LQ` 仍未合成（R3-6）。

### R3-3 性质（前两轮之外新增的）

| 名称 | 定义 | 模块 |
|---|---|---|
| `InvConfirmP` | 记录暂定时在期、其后满宽限被自撤的叫停 ⇒ 该暂定不被确认（C.2 第 12 项） | `CoreV5` |
| `InvHold` | 诚实叫停的条件消失 `HoldMax` 天后叫停不再在期 | `CoreV5Wd` |
| `InvTail` | 同上，但把 `LIVE_STREAK` 尾巴也算作“仍阻 `observe`”（观察项） | `CoreV5Wd` |
| `InvNoDoom` | 基底未越过接受栅栏 N（越过即永不可恢复） | `CoreV5LQ`、`CoreV5BA` |
| `InvUnbond` | 没有推进在基底龄 ≥ 32 天时成熟（C.2 第 10 项） | `CoreV5BA` |
| `InvBalGate`、`InvBAStall`、`InvPv`、`InvN1`、`InvPin`、`InvXs` | 248 专属（只作记录，R3-4.8） | `CoreV5BA` |

### R3-4 逐项结果

#### R3-4.0 回归（v5 模块退回旧开关，状态数须与第二轮逐项相同）

| 运行 | 结果 | 度量 | 状态：生成 / 不同 | 深度 | 耗时 | 参数（其余为默认） |
|---|---|---|---|---|---|---|
| R0_G5_A01c_v4 | 无违例 | maxstall=4 maxlive=2 maxrec=4 maxshard=4 | 141430 / 28544 | 105 | 10s | `v4 adv=s1:1 d1=h,m cooprot=TRUE coopalive=TRUE inv=TypeOK,InvStall,InvConfirm,InvNoExit prop=ExitLatch` |
| R0_G0_A02_v3 | 无违例 | maxstall=4 maxlive=5 maxrec=4 maxshard=4 | 136759 / 35701 | 105 | 9s | `v3 adv=s1:1,s1:2 d1=h,m d2=h,m inv=TypeOK,InvStall,InvConfirm,InvNoExit` |
| R0_G4_A03_v4 | 无违例 | maxstall=54 maxlive=35 maxrec=54 maxshard=54 | 4666759 / 1159309 | 105 | 130s | `v4 adv=s1:1 d1=h,m,M inv=TypeOK,InvStall,InvConfirm prop=ExitLatch stallmax=54` |
| R0_G4_A03f_v4wdtail | 无违例 | maxstall=54 maxlive=35 maxrec=53 maxshard=54 | 5115540 / 1337761 | 105 | 142s | `v4 wdtail=TRUE adv=s1:1 d1=h,m,M inv=TypeOK,InvStall,InvConfirm prop=ExitLatch stallmax=54` |
| Q0_reg_out56_flood1 | 无违例 | NEWLIVE=69 NEWWAIT=69 | 9439 / 8653 | 84 | 2s | `Adv="none" GateL=TRUE Flood=1 OutMax=56 EthOutMax=0 Delay=0 FenceN=0` |
| Q0_reg_Q2_D1 | 无违例 | NEWLIVE=70 NEWWAIT=125 | 6698450 / 1116409 | 126 | 15s | `Adv="D1" GateL=FALSE Flood=1 OutMax=0 EthOutMax=0 Delay=0 FenceN=0` |

第二轮对应值：`G5_A01c` 141 430 / 28 544；`G0_A02_v3_recheck` 136 759 / 35 701；`G4_A03` 4 666 759 / 1 159 309；`G4_A03f`（`WD_TAIL`）5 115 540 / 1 337 761；`Q5_hon_out56_LQ_flood1` 9 439 / 8 653；`Q2_Q_D1` 6 698 450 / 1 116 409。全部相同。

#### R3-4.1 C.2 第 12 项：`confirmLive` 在 `observeBlocked()` 时作废暂定

| 运行 | 结果 | 度量 | 状态：生成 / 不同 | 深度 | 耗时 | 参数（其余为默认） |
|---|---|---|---|---|---|---|
| C12_both_lag26_re47 |  |  |  | 0(trace) | 192s | `Slots = 6 VoSlots = 5 MaxProofLag = 26 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = TRUE` |
| C12n_M_noblk | **违例** `InvConfirmP` | maxstall=5 maxlive=6 maxrec=0 maxshard=5 | 125 / 82（队列余 34） | 16 | 2s | `adv=s1:1 d1=h,M confblk=FALSE inv=TypeOK,InvConfirmP prop=` |
| C12_M | 无违例 | maxstall=54 maxlive=35 maxrec=53 maxshard=54 | 4568857 / 1193114 | 105 | 120s | `adv=s1:1 d1=h,M inv=TypeOK,InvStall,InvConfirm,InvConfirmP prop=ExitLatch stallmax=54` |
| C12_hmM | 无违例 | maxstall=54 maxlive=35 maxrec=53 maxshard=54 | 4968783 / 1295543 | 105 | 140s | `adv=s1:1 d1=h,m,M inv=TypeOK,InvStall,InvConfirm,InvConfirmP prop=ExitLatch stallmax=54` |
| C12_M_lazy | 无违例 | maxstall=54 maxlive=35 maxrec=53 maxshard=54 | 10719705 / 2504139 | 105 | 270s | `adv=s1:1 d1=h,M mut=LAZY_CONFIRM inv=TypeOK,InvStall,InvConfirm,InvConfirmP prop=ExitLatch` |
| C12n_M_lazy_noblk | **违例** `InvConfirmP` | maxstall=4 maxlive=5 maxrec=0 maxshard=4 | 143 / 87（队列余 48） | 15 | 3s | `adv=s1:1 d1=h,M mut=LAZY_CONFIRM confblk=FALSE inv=TypeOK,InvConfirmP prop=` |
| C12_A_d1 | 未跑完（有界） | maxstall=17 maxlive=18 maxrec=16 maxshard=17 | 8,880,636 / 536,678（队列余 216,561） | 28(progress) | 225s | `adv=s1:1 d1=h,A inv=TypeOK,InvStall,InvConfirm,InvConfirmP prop=ExitLatch stallmax=54` |
| C12_bribe_mM_b2 | 无违例 | maxstall=40 maxlive=35 maxrec=39 maxshard=40 | 1935072 / 592345 | 98 | 61s | `budget=2 bribeto=m,M inv=TypeOK,InvStall,InvConfirm,InvConfirmP prop=ExitLatch stallmax=55` |
| C12o_M_lazy_confhi6 | 无违例 | maxstall=54 maxlive=35 maxrec=53 maxshard=54 | 11732910 / 2694751 | 105 | 303s | `adv=s1:1 d1=h,M mut=LAZY_CONFIRM confhi=6 inv=TypeOK,InvConfirm,InvConfirmP prop=` |
| C12o_M_lazy_confhi6_v4 | **违例** `InvConfirm` | maxstall=8 maxlive=9 maxrec=0 maxshard=8 | 1253 / 429（队列余 119） | 19 | 2s | `adv=s1:1 d1=h,M mut=LAZY_CONFIRM confhi=6 confblk=FALSE wdtail=FALSE selfwd=FALSE inv=TypeOK,InvConfirm prop=` |
| C12n_M_coop_noblk | **违例** `InvConfirmP` | maxstall=3 maxlive=4 maxrec=0 maxshard=3 | 188 / 83（队列余 40） | 14 | 2s | `adv=s1:1 d1=h,M cooprot=TRUE coopalive=TRUE confblk=FALSE inv=TypeOK,InvConfirmP prop=` |

- 负控 `C12n_M_noblk` 的反例（`traces/C12n_M_noblk.txt`）：第 8 天 M 届入环；第 9 天发叫停，当日 `observe` 走暂定分支；第 10 天满 24 h 后自撤（留尾巴、封禁），v4 判据看不到它，暂定被确认，`lastLiveAt` 前进到叫停期间的已证时间。加条件后同一配置全空间无违例（`C12_M`，1 193 114 个不同状态）。
- `C12_M_lazy`：把 `confirmLive` 的提交时刻交给对手（窗口 [24 h, 5 d] 内任选）仍成立。
- `C12o_*`（观察）：把确认窗上界退回 6 天（F-4 的原问题）：v4 规则下 `InvConfirm` 第 2 秒即被查出（`C12o_M_lazy_confhi6_v4`，即第一轮 `N07`）；v5 规则下同一配置全空间无违例（`C12o_M_lazy_confhi6`，2 694 751 个不同状态）。也就是加了 `observeBlocked()` 之后，“站满全程后自然到期再确认”同样被 7 天尾巴挡住，5 天上界不再是唯一防线。不建议因此放宽 5 天（两道独立的闸）。
- A 类届（`C12_A_d1`）只跑到第 28 层即手动停止（与第二轮 `P_A11` 同族，约 15 万不同状态 / 分钟、队列持续增长）：26 天内无违例，**有界**。A 类届的叫停与 M 类在自撤 / 确认路径上相同，差别只在它能自行轮换。

#### R3-4.2 C.3 第 15 项：G-1 容量 6 / 5

| 运行 | 结果 | 度量 | 状态：生成 / 不同 | 深度 | 耗时 | 参数（其余为默认） |
|---|---|---|---|---|---|---|
| C1_veto6_lag26_re47 | 无违例 |  | 23850907 / 12223579 | 135 | 71s | `Slots = 6 VoSlots = 5 MaxProofLag = 26 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = FALSE WithVetoes = TRUE` |
| C2_vo5_lag26_re47 | 无违例 |  | 25076588 / 6679958 | 135 | 33s | `Slots = 9 VoSlots = 5 MaxProofLag = 26 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` |
| C1_veto6_lag26_re48 | 无违例 |  | 23079014 / 11859640 | 154 | 73s | `Slots = 6 VoSlots = 5 MaxProofLag = 26 ReanchorAt = 48 VIM = 26 AgedIss = 47 VCM = 1 WithStops = FALSE WithVetoes = TRUE` |
| C2_vo5_lag26_re48 | 无违例 |  | 23058986 / 6142891 | 154 | 30s | `Slots = 9 VoSlots = 5 MaxProofLag = 26 ReanchorAt = 48 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` |
| C1_veto6_lag6_re47 | 无违例 |  | 22111486 / 11384963 | 197 | 67s | `Slots = 6 VoSlots = 5 MaxProofLag = 6 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = FALSE WithVetoes = TRUE` |
| C2_vo5_lag6_re47 | 无违例 |  | 21426290 / 5704494 | 196 | 28s | `Slots = 9 VoSlots = 5 MaxProofLag = 6 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` |
| C1_veto6_lag6_re48 | 无违例 |  | 22109061 / 11383861 | 197 | 67s | `Slots = 6 VoSlots = 5 MaxProofLag = 6 ReanchorAt = 48 VIM = 26 AgedIss = 47 VCM = 1 WithStops = FALSE WithVetoes = TRUE` |
| C2_vo5_lag6_re48 | 无违例 |  | 21423810 / 5703618 | 197 | 29s | `Slots = 9 VoSlots = 5 MaxProofLag = 6 ReanchorAt = 48 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` |
| C1n_veto5_lag26_re47 | **违例** `InvCap` |  | 4268048 / 2320254（队列余 168446） | 61 | 15s | `Slots = 5 VoSlots = 5 MaxProofLag = 26 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = FALSE WithVetoes = TRUE` |
| C2n_vo4_lag26_re48 | **违例** `InvVo` |  | 4010527 / 1142603（队列余 68970） | 64 | 8s | `Slots = 9 VoSlots = 4 MaxProofLag = 26 ReanchorAt = 48 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` |

- `CoreV4VetoCap.tla` 的轮换动作不看届的类型：任一未超龄的头届在任一天都可轮换到任一更新的已提交届（可跳届、可一天多次）。这是“对手配合轮换”的超集；v5 的重锚映射（`head += 3`、旧 `act[0..2] → vo[0..2]`、原 `vo[0..1] → vo[3..4]`）即模块里 `VoSlots = 5` 的 `Push`。
- 叫停与否决同开的合并运行（`C12_both_lag26_re47`）在第 21 层手动停止：否决格从不读叫停、叫停从不读否决格，合并只是两个已分别闭合的子模型的乘积（4 200 万不同状态时队列仍在涨）。

#### R3-4.3 C.3 第 16 项：G-3 `REMAIN`（含 G-8 尾巴、D2 届规模）

| 运行 | 结果 | 度量 | 状态：生成 / 不同 | 深度 | 耗时 | 参数（其余为默认） |
|---|---|---|---|---|---|---|
| W_REMAIN_n129_a0_hs44 | 无违例 |  | 241 / 15 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 0 HS = 44 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a0_hs86 | 无违例 |  | 689 / 43 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 0 HS = 86 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a1_hs44 | 无违例 |  | 545 / 17 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 1 HS = 44 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a1_hs86 | 无违例 |  | 1441 / 45 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 1 HS = 86 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a20_hs44 | 无违例 |  | 913 / 19 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 20 HS = 44 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a20_hs86 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 20 HS = 86 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a30_hs44 | 无违例 |  | 2257 / 47 | 13 | 2s | `N = 129 T_STOP = 44 MAJ = 65 A = 30 HS = 44 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a30_hs86 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 30 HS = 86 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a31_hs44 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 31 HS = 44 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a31_hs86 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 31 HS = 86 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a43_hs44 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 43 HS = 44 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a43_hs86 | 无违例 |  | 2257 / 47 | 13 | 2s | `N = 129 T_STOP = 44 MAJ = 65 A = 43 HS = 86 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a1_hs99 | 无违例 |  | 1441 / 45 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 1 HS = 99 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a30_hs99 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 30 HS = 99 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_FULL_n129_a1_hs99 | **违例** `InvRelease` |  | 130 / 10（队列余 4） | 4 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 1 HS = 99 Rule = "FULL" TailOn = TRUE HoldMax = 10` |
| W_ANY_n129_a1_hs44 | **违例** `InvBrake` |  | 59 / 8（队列余 4） | 3 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 1 HS = 44 Rule = "ANY" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a44_hs44 | **违例** `InvRelease` |  | 243 / 14（队列余 5） | 4 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 44 HS = 44 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a44_hs44_hold60 | **违例** `InvHold` |  | 62019 / 1316（队列余 20） | 62 | 2s | `N = 129 T_STOP = 44 MAJ = 65 A = 44 HS = 44 Rule = "REMAIN" TailOn = TRUE HoldMax = 60` |
| W_PARTIAL_n129_a44_hs44 | 无违例 |  | 3553 / 74 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 44 HS = 44 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a44_hs65 | **违例** `InvRelease` |  | 243 / 14（队列余 5） | 4 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 44 HS = 65 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a44_hs65_hold60 | **违例** `InvHold` |  | 62067 / 1316（队列余 19） | 62 | 2s | `N = 129 T_STOP = 44 MAJ = 65 A = 44 HS = 65 Rule = "REMAIN" TailOn = TRUE HoldMax = 60` |
| W_PARTIAL_n129_a44_hs65 | 无违例 |  | 3553 / 74 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 44 HS = 65 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a64_hs44 | **违例** `InvRelease` |  | 243 / 14（队列余 5） | 4 | 2s | `N = 129 T_STOP = 44 MAJ = 65 A = 64 HS = 44 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a64_hs44_hold60 | **违例** `InvHold` |  | 62020 / 1317（队列余 21） | 62 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 64 HS = 44 Rule = "REMAIN" TailOn = TRUE HoldMax = 60` |
| W_PARTIAL_n129_a64_hs44 | 无违例 |  | 3553 / 74 | 13 | 2s | `N = 129 T_STOP = 44 MAJ = 65 A = 64 HS = 44 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a64_hs65 | **违例** `InvRelease` |  | 243 / 14（队列余 5） | 4 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 64 HS = 65 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a64_hs65_hold60 | **违例** `InvHold` |  | 62020 / 1317（队列余 21） | 62 | 2s | `N = 129 T_STOP = 44 MAJ = 65 A = 64 HS = 65 Rule = "REMAIN" TailOn = TRUE HoldMax = 60` |
| W_PARTIAL_n129_a64_hs65 | 无违例 |  | 3553 / 74 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 64 HS = 65 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_PARTIAL_n129_a0_hs44 | 无违例 |  | 241 / 15 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 0 HS = 44 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_PARTIAL_n129_a0_hs86 | 无违例 |  | 689 / 43 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 0 HS = 86 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_PARTIAL_n129_a1_hs44 | 无违例 |  | 545 / 17 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 1 HS = 44 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_PARTIAL_n129_a1_hs86 | 无违例 |  | 1441 / 45 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 1 HS = 86 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_PARTIAL_n129_a30_hs44 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 30 HS = 44 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_PARTIAL_n129_a30_hs86 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 30 HS = 86 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_PARTIAL_n129_a43_hs44 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 43 HS = 44 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_PARTIAL_n129_a43_hs86 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 43 HS = 86 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n59_a0_hs20 | 无违例 |  | 241 / 15 | 13 | 1s | `N = 59 T_STOP = 20 MAJ = 30 A = 0 HS = 20 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n59_a0_hs40 | 无违例 |  | 689 / 43 | 13 | 1s | `N = 59 T_STOP = 20 MAJ = 30 A = 0 HS = 40 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n59_a1_hs20 | 无违例 |  | 545 / 17 | 13 | 1s | `N = 59 T_STOP = 20 MAJ = 30 A = 1 HS = 20 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n59_a1_hs40 | 无违例 |  | 1441 / 45 | 13 | 1s | `N = 59 T_STOP = 20 MAJ = 30 A = 1 HS = 40 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n59_a19_hs20 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 59 T_STOP = 20 MAJ = 30 A = 19 HS = 20 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n59_a19_hs40 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 59 T_STOP = 20 MAJ = 30 A = 19 HS = 40 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_FULL_n59_a1_hs40 | **违例** `InvRelease` |  | 162 / 12（队列余 5） | 5 | 1s | `N = 59 T_STOP = 20 MAJ = 30 A = 1 HS = 40 Rule = "FULL" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n59_a20_hs20 | **违例** `InvRelease` |  | 243 / 14（队列余 5） | 4 | 1s | `N = 59 T_STOP = 20 MAJ = 30 A = 20 HS = 20 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_PARTIAL_n59_a20_hs20 | 无违例 |  | 3553 / 74 | 13 | 1s | `N = 59 T_STOP = 20 MAJ = 30 A = 20 HS = 20 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n59_a29_hs20 | **违例** `InvRelease` |  | 243 / 14（队列余 5） | 4 | 1s | `N = 59 T_STOP = 20 MAJ = 30 A = 29 HS = 20 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_PARTIAL_n59_a29_hs20 | 无违例 |  | 3553 / 74 | 13 | 2s | `N = 59 T_STOP = 20 MAJ = 30 A = 29 HS = 20 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n257_a0_hs86 | 无违例 |  | 241 / 15 | 13 | 1s | `N = 257 T_STOP = 86 MAJ = 129 A = 0 HS = 86 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n257_a0_hs171 | 无违例 |  | 689 / 43 | 13 | 1s | `N = 257 T_STOP = 86 MAJ = 129 A = 0 HS = 171 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n257_a1_hs86 | 无违例 |  | 545 / 17 | 13 | 1s | `N = 257 T_STOP = 86 MAJ = 129 A = 1 HS = 86 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n257_a1_hs171 | 无违例 |  | 1441 / 45 | 13 | 1s | `N = 257 T_STOP = 86 MAJ = 129 A = 1 HS = 171 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n257_a85_hs86 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 257 T_STOP = 86 MAJ = 129 A = 85 HS = 86 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n257_a85_hs171 | 无违例 |  | 2257 / 47 | 13 | 1s | `N = 257 T_STOP = 86 MAJ = 129 A = 85 HS = 171 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_FULL_n257_a1_hs171 | **违例** `InvRelease` |  | 162 / 12（队列余 5） | 5 | 2s | `N = 257 T_STOP = 86 MAJ = 129 A = 1 HS = 171 Rule = "FULL" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n257_a86_hs86 | **违例** `InvRelease` |  | 243 / 14（队列余 5） | 4 | 1s | `N = 257 T_STOP = 86 MAJ = 129 A = 86 HS = 86 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_PARTIAL_n257_a86_hs86 | 无违例 |  | 3553 / 74 | 13 | 1s | `N = 257 T_STOP = 86 MAJ = 129 A = 86 HS = 86 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n257_a128_hs86 | **违例** `InvRelease` |  | 243 / 14（队列余 5） | 4 | 1s | `N = 257 T_STOP = 86 MAJ = 129 A = 128 HS = 86 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |
| W_PARTIAL_n257_a128_hs86 | 无违例 |  | 3553 / 74 | 13 | 1s | `N = 257 T_STOP = 86 MAJ = 129 A = 128 HS = 86 Rule = "PARTIAL" TailOn = TRUE HoldMax = 10` |
| W_REMAIN_n129_a1_hs44_tail9 | 无违例 |  | 513 / 16 | 12 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 1 HS = 44 Rule = "REMAIN" TailOn = TRUE HoldMax = 9` |
| W_REMAIN_n129_a1_hs44_tail10 | 无违例 |  | 545 / 17 | 13 | 1s | `N = 129 T_STOP = 44 MAJ = 65 A = 1 HS = 44 Rule = "REMAIN" TailOn = TRUE HoldMax = 10` |

- 成立范围：攻击者 A < `T_stop`。诚实签名人撤回后剩下的只有并入的攻击者，不足 `T_stop`，叫停结束（`InvRelease`）；诚实签名人不撤时攻击者撤不掉（`InvBrake`）。
- **A ≥ `T_stop` 不成立（J-1）**。`W_REMAIN_n129_a44_hs44` 的反例：第 1 天诚实 44 席叫停；第 2 天条件消失，同日攻击者 44 席以自己的签名再调 `stop` 并入；`stopSet` = 88 席，诚实签名人自撤后剩余 44 ≥ `T_stop` ⇒ 回退；同届作废需要与 `stopSet` 不相交的 ≥ 65 席且 > 88，而集合外只剩 41 席。`*_hold60`：攻击者每周续签，60 天后仍在期。
- 与多片、配合轮换的组合：这两条性质只涉及单个届项的 `stopSet` 算术，届项在 `act` 与 `vo` 之间移动不改 `stopSet`（`resume` 的下标 `i ∈ 0..7` 覆盖两区），所以按届项成立即按全局成立；未另建多片模型。J-1 的后果则与届项位置有关（见 R3-5）。
- `*_tail9 / tail10`（观察）：诚实签名人晚于 24 h 才撤时，`observe` 被尾巴再挡 7 天——条件消失后至多第 8 天恢复；这是 G-8 的设计代价（§11.2 已披露）。

#### R3-4.4 C.3 第 17 项：G-8 尾巴与配合轮换、多片

| 运行 | 结果 | 度量 | 状态：生成 / 不同 | 深度 | 耗时 | 参数（其余为默认） |
|---|---|---|---|---|---|---|
| C17n_W5_v4erase | **违例** `InvDuty` | maxstall=0 maxlive=0 maxrec=44 maxshard=0 | 5423583 / 1519397（队列余 99817） | 88 | 158s | `adv=s1:1 d1=h,M wdtail=FALSE confblk=FALSE reclen=30 svcmax=3 inv=TypeOK,InvDuty prop= track=0` |
| C17_W5f | 无违例 | maxstall=0 maxlive=0 maxrec=53 maxshard=0 | 13850505 / 3617031 | 154 | 363s | `adv=s1:1 d1=h,M reclen=30 svcmax=3 inv=TypeOK,InvDuty,InvConfirmP prop= track=0` |
| C17_M_coop_stall | 未跑完（有界） | maxstall=16 maxlive=17 maxrec=15 maxshard=16 | 5,844,093 / 449,221（队列余 193,193） | 27(progress) | 126s | `adv=s1:1 d1=h,M cooprot=TRUE coopalive=TRUE inv=TypeOK,InvStall,InvConfirm,InvConfirmP prop=ExitLatch stallmax=55` |
| C17_ms2_M | 无违例 | maxstall=54 maxlive=35 maxrec=53 maxshard=54 | 4568857 / 1193114 | 105 | 172s | `shards=2 adv=s1:1 d1=h,M inv=TypeOK,InvStall,InvConfirm,InvConfirmP prop=ExitLatch stallmax=55` |
| C17_M_coop_stall2 | 未跑完（有界） | maxstall=17 maxlive=18 maxrec=0 maxshard=0 | 14,932,335 / 943,587（队列余 341,036） | 29(progress) | 328s | `adv=s1:1 d1=h,M cooprot=TRUE coopalive=TRUE inv=TypeOK,InvStall,InvConfirm,InvConfirmP prop=ExitLatch stallmax=55` |
| C17_ms3_M | 无违例 | maxstall=54 maxlive=35 maxrec=53 maxshard=54 | 5503120 / 1471056 | 106 | 275s | `shards=3 adv=s1:1 d1=h,M inv=TypeOK,InvStall,InvConfirm,InvConfirmP prop=ExitLatch stallmax=54` |
| C17_ms3_M_duty | 无违例 | maxstall=0 maxlive=0 maxrec=53 maxshard=0 | 17922605 / 4764622 | 154 | 875s | `shards=3 adv=s1:1 d1=h,M reclen=30 svcmax=3 inv=TypeOK,InvDuty,InvConfirmP prop= track=0` |
| C17n_ms3_M_duty_v4erase | **违例** `InvDuty` | maxstall=0 maxlive=0 maxrec=54 maxshard=0 | 6502469 / 1798321（队列余 88996） | 87 | 329s | `shards=3 adv=s1:1 d1=h,M wdtail=FALSE confblk=FALSE reclen=30 svcmax=3 inv=TypeOK,InvDuty prop= track=0` |

- **多片（闭合）**：三片、一条链为 M 届（另两片保住存活法定数，即 F-1 的情形）：最大停滞 54 天、退出可达、`InvConfirm` / `InvConfirmP` 成立（`C17_ms3_M`，1 471 056 个不同状态）；“两次 ≥ 30 天冻结之间付款日 ≤ 3 天”不可达（`C17_ms3_M_duty`，4 764 622 个不同状态）；v4 的“一律抹去”在三片下同样被查出（`C17n_ms3_M_duty_v4erase`，第 87 层），C.2 第 12 项的负控在三片下同样被查出（`C12n_ms3_M_noblk`，第 15 层）。两片配置 `C17_ms2_M` 与单片同构（两片时另一片凑不成过半数法定数，状态数与 `C12_M` 逐位相同），不算独立证据。
- **配合轮换（未闭合）**：`C17_M_coop_stall` / `stall2`（M 届 + `cooprot` + `coopalive`）分别在第 26、29 层手动停止：前沿每层增长 1.2–1.6 倍、约 16–25 万不同状态 / 分钟，而“停滞 ≤ 55 天”“两次 30 天冻结”这类性质要到第 60 层以后才有内容，45 分钟内到不了；`C17_W4f_coop_duty` 因此没有运行。已得到的只是：**自创世起 27 天内** `InvConfirm` / `InvConfirmP` 无违例；同一配置去掉 `observeBlocked()` 条件，负控在第 14 层被查出（`C12n_M_coop_noblk`），说明这一有界结果对 C.2 第 12 项是有效的探测，对 G-8 的 `InvDuty` / `InvStall` 则不是。
- **纸面论证（未机检）**：G-8 的尾巴挂在 Vault 一侧的全局量上（72 h 补给等待、7 d `LIVE_STREAK`），不分届。配合轮换只增加 M 届的供给（每周一届），每届至多一次“站满宽限后自撤”，每次自撤都留 7 天尾巴；尾巴期内 `observe` 不刷新，所以两次长冻结之间要让 `lastLiveAt` 前进，至少得空出尾巴的 7 天，其中补给等待之后的 4 天以上是付款日——与不配合轮换时同一个界。它不能代替机检。

#### R3-4.5 C.3 第 18 项：G-2 供给率与 RESUME-3（两链 / 两片配合轮换）

| 运行 | 结果 | 度量 | 状态：生成 / 不同 | 深度 | 耗时 | 参数（其余为默认） |
|---|---|---|---|---|---|---|
| P16_m_only_noexit | 无违例 | maxstall=2 maxlive=2 maxrec=2 maxshard=2 | 719 / 424 | 105 | 3s | `adv=s1:1 d1=h,m inv=TypeOK,InvStall,InvNoExit,InvConfirmP prop= stallmax=20` |
| C18n_M01c_vlat3 | 未跑完（有界） | maxstall=11 maxlive=12 maxrec=10 maxshard=11 | 14,058,975 / 625,310（队列余 374,997） | 23(progress) | 400s | `shards=2 adv=s1:1,s2:1 d1=h,m sym=s1,s2 cooprot=TRUE coopalive=TRUE vlat=3 inv=TypeOK,InvStall,InvConfirm,InvNoExit prop=ExitLatch stallmax=20` |
| C18n_A01c_vlat3 | **违例** `InvStall` | maxstall=20 maxlive=24 maxrec=18 maxshard=20 | 10714064 / 886141（队列余 265948） | 33 | 231s | `adv=s1:1 d1=m cooprot=TRUE coopalive=TRUE vlat=3 inv=TypeOK,InvStall,InvNoExit prop= stallmax=20` |
| C18_M01c_r | 未跑完（有界） | maxstall=8 maxlive=2 maxrec=8 maxshard=8 | 10,517,213 / 681,961（队列余 183,292） | 39(progress) | 617s | `shards=2 adv=s1:1,s2:1 d1=m sym=s1,s2 cooprot=TRUE coopalive=TRUE inv=TypeOK,InvStall,InvConfirm,InvConfirmP,InvNoExit prop=ExitLatch stallmax=20` |
| C18n_A01c_vlat2 | **违例** `InvStall` | maxstall=20 maxlive=28 maxrec=20 maxshard=20 | 11781713 / 1110466（队列余 278154） | 38 | 269s | `adv=s1:1 d1=m cooprot=TRUE coopalive=TRUE vlat=2 inv=TypeOK,InvStall,InvNoExit prop= stallmax=20` |
| C18_A02c_r | 未跑完（有界） | maxstall=8 maxlive=2 maxrec=8 maxshard=8 | 14,547,033 / 907,643（队列余 273,187） | 37(progress) | 744s | `adv=s1:1,s1:2 d1=m d2=m cooprot=TRUE coopalive=TRUE inv=TypeOK,InvStall,InvConfirm,InvConfirmP,InvNoExit prop=ExitLatch stallmax=20` |
| C18_M01c_r2 | 未跑完（有界） | maxstall=8 maxlive=2 maxrec=7 maxshard=8 | 3,159,245 / 263,246（队列余 93,824） | 33(progress) | 190s | `shards=2 adv=s1:1,s2:1 d1=m cooprot=TRUE coopalive=TRUE inv=TypeOK,InvStall,InvConfirm,InvConfirmP,InvNoExit prop=ExitLatch stallmax=20` |

- 一天一步的模型里作废时延只能取整天：`42 h / S` 在 S = 1、2 时都 ≤ 24 h，对应 `vlat=1`（默认）；负控 `144 h / S` 在 S = 2 时为 72 h，对应 `vlat=3`。
- **有界（未闭合）**：两片各一条 D1 链为 m 届（`C18_M01c_r`，第 39 层，自创世起 37 天）与单片两域各为 m 届（`C18_A02c_r`，第 37 层，35 天），攻击者配合轮换与存活联署：无违例，已见最大停滞 8 天，`liveAge` 从未超过 2 天，不退出。两者前沿仍在增长（每周轮换日成批展开），45 分钟内到不了闭合所需的第 105 层左右，分别在 10、12 分钟时手动停止；去掉对称集重跑（`C18_M01c_r2`）速率相同，同样停止。比第二轮（29 / 35 天）各多 8 / 0 天，**仍不能当闭合结论引用**。
- 这两个有界结果的探测力：负控在同样的时间尺度内能被查出——单链、每周一届 m 届、作废时延 72 h 时第 33 层出现停滞 > 20 天（`C18n_A01c_vlat3`，`liveAge` 已到 24），48 h 时第 38 层（`C18n_A01c_vlat2`，`liveAge` 28）；而 24 h 下两个配置在 35–37 天内 `liveAge` ≤ 2。两片的 72 h 负控 `C18n_M01c_vlat3` 太慢（第 23 层、最大停滞 11 天时手动停止），以单链负控代替。
- 单链在 v5 规则下闭合且与 v4 逐位相同（`R1_A01c_hm` = 第二轮 `G5_A01c`：141 430 / 28 544）：v5 的两处改动（自撤尾巴、`confirmLive` 条件）在纯少数派对手下不触发，G-2 的供给率结论（每链每周 1 次）不变。

#### R3-4.6 C.3 第 19 项与 C.5 第 21–23 项：灌队、长停、证明者断供、强制请求（`CoreV5LQ.tla`，一步 12 h）

长停（诚实链停 `OutMax` 步后恢复；`fl1` = 停链期间 `ForceQueue` 被以合约上限持续灌队；`d2` = `T_PEND` 24 h、见证及时，`d4` = 见证晚一窗）：

| 运行 | 结果 | 度量 | 状态：生成 / 不同 | 深度 | 耗时 | 参数（其余为默认） |
|---|---|---|---|---|---|---|
| Q5_out63_fl0_d0_nofence | 无违例 | NEWLIVE=69 NEWWAIT=69 | 7533 / 6649 | 83 | 1s | `Adv="none" GateL=TRUE Flood=0 OutMax=63 EthOutMax=0 Delay=0 FenceN=0` |
| Q5_out64_fl0_d0_nofence | **违例** `InvNoExit` | NEWLIVE=70 NEWWAIT=70 | 7644 / 6747 | 84 | 2s | `Adv="none" GateL=TRUE Flood=0 OutMax=64 EthOutMax=0 Delay=0 FenceN=0` |
| Q5_out56_fl1_d0_nofence | 无违例 | NEWLIVE=69 NEWWAIT=69 | 9439 / 8653 | 84 | 1s | `Adv="none" GateL=TRUE Flood=1 OutMax=56 EthOutMax=0 Delay=0 FenceN=0` |
| Q5_out57_fl1_d0_nofence | **违例** `InvNoExit` | NEWLIVE=70 NEWWAIT=71 | 9662 / 8863 | 85 | 2s | `Adv="none" GateL=TRUE Flood=1 OutMax=57 EthOutMax=0 Delay=0 FenceN=0` |
| Q5_out61_fl0_d2_nofence | 无违例 | NEWLIVE=69 NEWWAIT=69 | 8825 / 7967 | 83 | 2s | `Adv="none" GateL=TRUE Flood=0 OutMax=61 EthOutMax=0 Delay=2 FenceN=0` |
| Q5_out62_fl0_d2_nofence | **违例** `InvNoExit` | NEWLIVE=70 NEWWAIT=70 | 8964 / 8093 | 84 | 1s | `Adv="none" GateL=TRUE Flood=0 OutMax=62 EthOutMax=0 Delay=2 FenceN=0` |
| Q5_out49_fl0_d2_fence | 无违例 | NEWLIVE=57 NEWWAIT=57 | 7133 / 6443 | 71 | 1s | `Adv="none" GateL=TRUE Flood=0 OutMax=49 EthOutMax=0 Delay=2 FenceN=56` |
| Q5_out50_fl0_d2_fence | **违例** `InvNoDoom` | NEWLIVE=57 NEWWAIT=57 | 6816 / 6208（队列余 82） | 60 | 2s | `Adv="none" GateL=TRUE Flood=0 OutMax=50 EthOutMax=0 Delay=2 FenceN=56` |
| Q5_out45_fl1_d2_fence | 无违例 | NEWLIVE=57 NEWWAIT=57 | 7433 / 6799 | 73 | 1s | `Adv="none" GateL=TRUE Flood=1 OutMax=45 EthOutMax=0 Delay=2 FenceN=56` |
| Q5_out46_fl1_d2_fence | **违例** `InvNoDoom` | NEWLIVE=57 NEWWAIT=57 | 7045 / 6500（队列余 99） | 60 | 1s | `Adv="none" GateL=TRUE Flood=1 OutMax=46 EthOutMax=0 Delay=2 FenceN=56` |
| Q5_out54_fl1_d2_nofence | 无违例 | NEWLIVE=69 NEWWAIT=69 | 9479 / 8719 | 84 | 2s | `Adv="none" GateL=TRUE Flood=1 OutMax=54 EthOutMax=0 Delay=2 FenceN=0` |
| Q5_out55_fl1_d2_nofence | **违例** `InvNoExit` | NEWLIVE=70 NEWWAIT=70 | 9719 / 8946 | 85 | 1s | `Adv="none" GateL=TRUE Flood=1 OutMax=55 EthOutMax=0 Delay=2 FenceN=0` |
| Q5_out59_fl0_d4_nofence | 无违例 | NEWLIVE=69 NEWSERVED=70 NEWWAIT=69 | 10019 / 9182 | 83 | 2s | `Adv="none" GateL=TRUE Flood=0 OutMax=59 EthOutMax=0 Delay=4 FenceN=0` |
| Q5_out60_fl0_d4_nofence | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=71 NEWWAIT=70 | 10186 / 9336 | 84 | 2s | `Adv="none" GateL=TRUE Flood=0 OutMax=60 EthOutMax=0 Delay=4 FenceN=0` |
| Q5_out53_fl1_d4_nofence | 无违例 | NEWLIVE=69 NEWSERVED=70 NEWWAIT=69 | 10057 / 9304 | 84 | 1s | `Adv="none" GateL=TRUE Flood=1 OutMax=53 EthOutMax=0 Delay=4 FenceN=0` |
| Q5_out49_fl0_d4_fence | 无违例 | NEWLIVE=59 NEWSERVED=60 NEWWAIT=59 | 8329 / 7632 | 73 | 2s | `Adv="none" GateL=TRUE Flood=0 OutMax=49 EthOutMax=0 Delay=4 FenceN=56` |
| Q5_out50_fl0_d4_fence | **违例** `InvNoDoom` | NEWLIVE=57 NEWSERVED=57 NEWWAIT=57 | 7809 / 7221（队列余 109） | 60 | 1s | `Adv="none" GateL=TRUE Flood=0 OutMax=50 EthOutMax=0 Delay=4 FenceN=56` |
| Q5_out54_fl1_d4_nofence | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=72 NEWWAIT=71 | 10322 / 9556 | 85 | 1s | `Adv="none" GateL=TRUE Flood=1 OutMax=54 EthOutMax=0 Delay=4 FenceN=0` |

证明者断供（链照常出块；`EthOutMax` 步）：

| 运行 | 结果 | 度量 | 状态：生成 / 不同 | 深度 | 耗时 | 参数（其余为默认） |
|---|---|---|---|---|---|---|
| Q6_eth110_fl0_d2_nofence | 无违例 | NEWLIVE=70 NEWWAIT=98 | 5873 / 4329 | 127 | 1s | `Adv="none" GateL=TRUE Flood=0 OutMax=0 EthOutMax=110 Delay=2 FenceN=0` |
| Q6_eth111_fl0_d2_nofence | **违例** `InvNoExit` | NEWLIVE=70 NEWWAIT=99 | 5928 / 4371 | 127 | 2s | `Adv="none" GateL=TRUE Flood=0 OutMax=0 EthOutMax=111 Delay=2 FenceN=0` |
| Q6_eth86_fl1_d2_nofence | 无违例 | NEWLIVE=70 NEWWAIT=97 | 16409 / 15201 | 126 | 1s | `Adv="none" GateL=TRUE Flood=1 OutMax=0 EthOutMax=86 Delay=2 FenceN=0` |
| Q6_eth87_fl1_d2_nofence | **违例** `InvNoExit` | NEWLIVE=70 NEWWAIT=99 | 16803 / 15582 | 127 | 2s | `Adv="none" GateL=TRUE Flood=1 OutMax=0 EthOutMax=87 Delay=2 FenceN=0` |
| Q6_eth69_fl0_d2_fence | 无违例 | NEWLIVE=57 NEWWAIT=57 | 3536 / 2566 | 86 | 1s | `Adv="none" GateL=TRUE Flood=0 OutMax=0 EthOutMax=69 Delay=2 FenceN=56` |
| Q6_eth70_fl0_d2_fence | **违例** `InvNoDoom` | NEWLIVE=56 NEWWAIT=56 | 3318 / 2421（队列余 38） | 76 | 1s | `Adv="none" GateL=TRUE Flood=0 OutMax=0 EthOutMax=70 Delay=2 FenceN=56` |
| Q6_eth56_fl1_d2_fence | 无违例 | NEWLIVE=57 NEWWAIT=57 | 6839 / 6051 | 86 | 1s | `Adv="none" GateL=TRUE Flood=1 OutMax=0 EthOutMax=56 Delay=2 FenceN=56` |
| Q6_eth58_fl1_d2_fence | **违例** `InvNoDoom` | NEWLIVE=56 NEWWAIT=56 | 6775 / 6058（队列余 95） | 75 | 2s | `Adv="none" GateL=TRUE Flood=1 OutMax=0 EthOutMax=58 Delay=2 FenceN=56` |
| Q6_eth57_fl1_d2_fence | **违例** `InvNoDoom` | NEWLIVE=57 NEWSERVED=57 NEWWAIT=57 | 6717 / 5992（队列余 73） | 76 | 1s | `Adv="none" GateL=TRUE Flood=1 OutMax=0 EthOutMax=57 Delay=2 FenceN=56` |

强制请求的最坏成熟时间（D1 或 D2 被俘获；`NEWSERVED` = 请求进入已成熟状态时的龄，步）：

| 运行 | 结果 | 度量 | 状态：生成 / 不同 | 深度 | 耗时 | 参数（其余为默认） |
|---|---|---|---|---|---|---|
| Q2s_D1_d0_nofence | 无违例 | NEWLIVE=70 NEWSERVED=126 NEWWAIT=125 | 6698450 / 1116409 | 126 | 17s | `Adv="D1" GateL=FALSE Flood=1 OutMax=0 EthOutMax=0 Delay=0 FenceN=0` |
| Q2s_D1_d2_nofence | 无违例 | NEWLIVE=70 NEWSERVED=126 NEWWAIT=125 | 8467832 / 1411306 | 126 | 17s | `Adv="D1" GateL=FALSE Flood=1 OutMax=0 EthOutMax=0 Delay=2 FenceN=0` |
| Q2s_D1_d4_nofence | 无违例 | NEWLIVE=70 NEWSERVED=126 NEWWAIT=125 | 21415868 / 3569312 | 126 | 44s | `Adv="D1" GateL=FALSE Flood=1 OutMax=0 EthOutMax=0 Delay=4 FenceN=0` |
| Q2s_D1_d0_fence | 无违例 | NEWLIVE=70 NEWSERVED=70 NEWWAIT=125 | 7521716 / 1253620 | 126 | 19s | `Adv="D1" GateL=FALSE Flood=1 OutMax=0 EthOutMax=0 Delay=0 FenceN=56` |
| Q2s_D1_d2_fence | 无违例 | NEWLIVE=70 NEWSERVED=72 NEWWAIT=125 | 9075404 / 1512568 | 126 | 19s | `Adv="D1" GateL=FALSE Flood=1 OutMax=0 EthOutMax=0 Delay=2 FenceN=56` |
| Q2s_D1_d4_fence | 无违例 | NEWLIVE=70 NEWSERVED=74 NEWWAIT=125 | 20741828 / 3456972 | 126 | 44s | `Adv="D1" GateL=FALSE Flood=1 OutMax=0 EthOutMax=0 Delay=4 FenceN=56` |
| Q3s_D2_d2_nofence | 无违例 | NEWLIVE=70 NEWSERVED=126 NEWWAIT=125 | 112196812 / 11219682 | 126 | 187s | `Adv="D2" GateL=FALSE Flood=1 OutMax=0 EthOutMax=0 Delay=2 FenceN=0` |
| Q3s_D2_d2_fence | 无违例 | NEWLIVE=70 NEWSERVED=72 NEWWAIT=125 | 102491722 / 10249173 | 126 | 168s | `Adv="D2" GateL=FALSE Flood=1 OutMax=0 EthOutMax=0 Delay=2 FenceN=56` |

- **不计栅栏**（文稿的算法）：`T_PEND` 24 h 使长停容忍各减 1 天（31.5 → 30.5、28 → 27），见证晚一窗再减 1 / 0.5 天；证明者断供的退出边界各减 1 天（55 / 43）。强制请求最坏仍是 63 天：`T_PEND` 让成熟晚 2 步，但 `lastLiveAt` 平时就旧 2 步，退出线同样早 2 步，两者相消，文稿的“再加约 2 天”不成立。
- **计入接受栅栏 N = 28 d**（D3 v7 §5.6 第 1 条；D3 §10.2 自己写着“链停过 N 就只能退出”）：恢复后的第一条推进以停链前的状态为基底，须在基底块头时间之后 28 天内被接受，而第 14 项要求先在场 3.5 天（灌队时还要先把积压清到 7 天线内，约 (D − 7) / 3 天）。于是 `D + 3.5 d ≤ 28 d` ⇒ **24.5 天**；灌队 `D + (D − 7 d) / 3 ≤ 28 d` ⇒ **22.5 天**。这两个数与 `T_PEND`、见证时延无关（它们只影响成熟，不影响接受）。证明者断供：第 7 天起推进被 D4-9 拒收，基底自此变旧，第 34.5 天越过栅栏（灌队约第 28 天）。越过栅栏之后桥不可恢复，但退出要到两个时钟各满 35 天（约第 49–55 天）：其间约三周既不能服务也不能退出，是既有设计（v4 即如此），文稿未写。
- 强制请求计入栅栏后：最坏 36 天进入已成熟状态（请求在最后一条被接受的推进之后 7 天内不必被消费；其后基底最多再撑 28 天；加成熟 1 天），见证晚一窗 37 天；否则落入退出。I-18(e3) 的“已证状态停约 55 天再恢复”在有栅栏时不可达。

#### R3-4.7 第二优先级：成熟时栅栏 D4-10(d)（C.2 第 10 项；`CoreV5BA.tla`，一步一天）

| 运行 | 结果 | 度量 | 状态：生成 / 不同 | 深度 | 耗时 | 参数（其余为默认） |
|---|---|---|---|---|---|---|
| B10_unbond |  | NEWPV=23 NEWMAX=22 |  | 0(trace) | 517s | `Lucky=1 TBud=4 TRun=4 HaltMax=30` |
| B10_unbond_lucky | 无违例 | NEWPV=40 NEWMAX=53 | 1059 / 627 | 57 | 2s | `Lucky=1` |
| B10_unbond_halt | 无违例 | NEWPV=40 NEWMAX=53 | 1133 / 802 | 56 | 1s | `HaltMax=33` |
| B10n_nofence | **违例** `InvUnbond` | NEWPV=34 NEWMAX=32 | 738 / 479（队列余 18） | 36 | 1s | `Lucky=1 Fence=0` |
| B10n_nofence_noacc | **违例** `InvUnbond` | NEWPV=35 NEWMAX=33 | 748 / 487（队列余 19） | 37 | 2s | `Lucky=1 Fence=0 AccFence=0` |
| B10_normal_nodoom | 无违例 | NEWPV=4 NEWMAX=3 | 541 / 314 | 19 | 1s | `TBud=6 TRun=3 PvMax=4` |
| B10_strict_doom | **违例** `InvNoDoom` | NEWPV=32 NEWMAX=30 | 729 / 470（队列余 12） | 36 | 1s | `Lucky=1` |
| B10_skip_doom | 无违例 | NEWPV=40 NEWMAX=53 | 1097 / 665 | 58 | 2s | `Lucky=1 Strict=FALSE` |
| B10_skip_unbond | 无违例 | NEWPV=40 NEWMAX=53 | 1097 / 665 | 58 | 1s | `Lucky=1 Strict=FALSE StallMax=55` |
| B10_halt26_doom | 无违例 | NEWPV=28 NEWMAX=27 | 840 / 565 | 35 | 1s | `HaltMax=26` |
| B10_halt27_doom | 无违例 | NEWPV=29 NEWMAX=28 | 865 / 582 | 36 | 2s | `HaltMax=27` |
| B10_halt28_doom | **违例** `InvNoDoom` | NEWPV=29 NEWMAX=28 | 841 / 572（队列余 9） | 33 | 1s | `HaltMax=28` |
| B10_halt29_doom | **违例** `InvNoDoom` | NEWPV=29 NEWMAX=28 | 847 / 576（队列余 9） | 33 | 1s | `HaltMax=29` |
| B10_halt30_doom | **违例** `InvNoDoom` | NEWPV=29 NEWMAX=28 | 842 / 574（队列余 11） | 33 | 1s | `HaltMax=30` |

- `InvUnbond`：有 (d) 时没有推进在基底龄 ≥ 32 天时成熟（见证被扣住后再放、链停 33 天两种情形）；去掉 (d) 即被查出（见证扣到第 32 天后再给，该推进成熟）。正常运行与“连续 3 个检查点见证不出”下栅栏从不触发（`B10_normal_nodoom`）。
- **(d) 之后队列怎么处置，文稿没有写（须裁定，随 248 的 v6 一并定）**：队首推进越过 (d) 后永不成熟。若成熟严格按队列顺序（`Strict`），其后全部推进同样永不成熟，该片在队首基底龄越过 30 天后不可恢复（`B10_strict_doom`）；若跳过越界的队首（其后推进的状态已含它的内容），第 31 天之后见证恢复仍可恢复服务，且 `InvUnbond` 仍成立（`B10_skip_*`）。两种读法下都没有“冻结而不退出”。
- 接受栅栏在本模型里的边界：链停 27 天可恢复、28 天不可（`B10_halt27 / 28`；本模型没有第 14 项的 3.5 天，故比 R3-4.6 的 24.5 天多 3 天左右）。
- 模型把 τ_base 读成“队列里前一条推进的段终点块头时间”（队列为空时为已成熟状态）。若实现取“接受时的已成熟状态”，见证停滞期间新推进的基底不随队列前移，28 天后新推进即被接受栅栏拒收，结论更紧；两种读法须在 ES-D4 里写明。

#### R3-4.8 平衡见证闸（特性 248）：已降级，只作记录

协调方下达范围变更前已跑完的 `CoreV5BA.tla` 运行（`lists/BA1.txt`）。v6 将替换这部分设计，下表**不作为任何性质已验证的依据**；列出是因为其中三处与联合复审 R5-H1 相互印证、一处是文稿估算的订正。

| 运行 | 结果 | 度量 | 状态：生成 / 不同 | 深度 | 耗时 | 参数（其余为默认） |
|---|---|---|---|---|---|---|
| B0_base | 无违例 | NEWPV=2 NEWMAX=1 | 20 / 19 | 19 | 1s | `` |
| B1_forge | 无违例 | NEWPV=40 NEWMAX=53 | 2228440 / 704364 | 57 | 83s | `Forge=TRUE Lucky=1 TBud=3 TRun=3` |
| B1n_forge_noC | **违例** `InvBalGate` | NEWPV=2 NEWMAX=1 | 15 / 15（队列余 2） | 6 | 1s | `Forge=TRUE GateC=FALSE` |
| B2_lucky1_stall | 无违例 | NEWPV=40 NEWMAX=53 | 1059 / 627 | 57 | 1s | `Lucky=1 StallMax=55` |
| B2_lucky1_noexit | **违例** `InvNoExit` | NEWPV=40 NEWMAX=53 | 1057 / 627 | 57 | 2s | `Lucky=1` |
| B2_lucky1_pv | **违例** `InvPv` | NEWPV=3 NEWMAX=1 | 22 / 22（队列余 3） | 7 | 1s | `Lucky=1` |
| B2n_alive3 | **违例** `InvBAStall` | NEWPV=40 NEWMAX=56 | 1077 / 627（队列余 3） | 62 | 1s | `Lucky=1 Alive3BA=TRUE StallMax=55` |
| B2n_alive3_long | 无违例 | NEWPV=40 NEWMAX=70 | 1262 / 711 | 77 | 1s | `Lucky=1 Alive3BA=TRUE StallMax=120` |
| B2f_fresh_lucky1 | 无违例 | NEWPV=2 NEWMAX=1 | 320 / 175 | 19 | 2s | `Lucky=1 FreshOver=TRUE StallMax=4` |
| B2f_fresh_lucky3 | 无违例 | NEWPV=4 NEWMAX=2 | 11874 / 2699 | 19 | 2s | `Lucky=3 FreshOver=TRUE StallMax=4` |
| B2f_fresh_lucky4 | **违例** `InvNoExit` | NEWPV=40 NEWMAX=53 | 42597 / 7462 | 57 | 3s | `Lucky=4 FreshOver=TRUE` |
| B4_tb3 | 无违例 | NEWPV=4 NEWMAX=3 | 541 / 314 | 19 | 1s | `TBud=6 TRun=3 StallMax=3 PvMax=4` |
| B4_tb3_stall2 | **违例** `InvBAStall` | NEWPV=4 NEWMAX=3 | 52 / 42（队列余 15） | 7 | 1s | `TBud=6 TRun=3 StallMax=2` |
| B4_tb4_noexit | **违例** `InvNoExit` | NEWPV=40 NEWMAX=53 | 783 / 619 | 56 | 2s | `TBud=4 TRun=4` |
| B4_tb4_stall | 无违例 | NEWPV=40 NEWMAX=53 | 784 / 619 | 56 | 1s | `TBud=4 TRun=4 StallMax=55` |
| B4n_perwindow | **违例** `InvNoExit` | NEWPV=40 NEWMAX=53 | 489 / 470 | 56 | 1s | `PerWindow=TRUE TBud=1 TRun=1` |
| B4n_noover | **违例** `InvNoExit` | NEWPV=40 NEWMAX=53 | 489 / 470 | 56 | 2s | `Overstay=0 TBud=1 TRun=1` |
| B4o_unbounded | 无违例 | NEWPV=13 NEWMAX=12 | 1781 / 936 | 20 | 1s | `Overstay=40 TBud=12 TRun=12 StallMax=20 PvMax=20` |
| B3_minority | 无违例 | NEWPV=2 NEWMAX=1 | 20 / 19 | 19 | 1s | `PvMax=2` |
| B6_n1_5_tb3 | 无违例 | NEWPV=4 NEWMAX=3 | 541 / 314 | 19 | 1s | `TBud=6 TRun=3` |
| B6n_n1_5_tb4 | **违例** `InvN1` | NEWPV=5 NEWMAX=4 | 69 / 54（队列余 17） | 8 | 1s | `TBud=4 TRun=4` |
| B6_n1_3_tb1 | 无违例 | NEWPV=2 NEWMAX=1 | 164 / 112 | 19 | 2s | `N1=3 TBud=3 TRun=1` |
| B6n_n1_3_tb2 | **违例** `InvN1` | NEWPV=3 NEWMAX=2 | 23 / 21（队列余 6） | 6 | 1s | `N1=3 TBud=2 TRun=2` |
| B5n_accepted | **违例** `InvBalGate` | NEWPV=3 NEWMAX=2 | 14 / 14（队列余 3） | 6 | 1s | `Forge=TRUE SetSrc="accepted"` |
| B5_swap_inherit | 无违例 | NEWPV=40 NEWMAX=53 | 47448 / 19074 | 57 | 3s | `Forge=TRUE Lucky=1 Swap="inherit"` |
| B5n_swap_none | 无违例 | NEWPV=2 NEWMAX=1 | 57 / 37 | 19 | 1s | `Forge=TRUE Swap="none"` |
| B5_swap_fresh | 无违例 | NEWPV=40 NEWMAX=53 | 45900 / 18826 | 57 | 3s | `Forge=TRUE Lucky=1 Swap="fresh"` |
| B5_inherit_norecover | **违例** `InvNoRecover` | NEWPV=27 NEWMAX=25 | 5855 / 3737（队列余 342） | 29 | 2s | `Lucky=1 Swap="inherit"` |
| B5_fresh_recover0 | **违例** `InvNoRecover` | NEWPV=26 NEWMAX=24 | 5837 / 3719（队列余 338） | 29 | 2s | `Lucky=1 Swap="fresh"` |

- **与 R5-H1 一致**：一次“当窗三集都被对手占到 > n − T(n) 席”（模型里 `Lucky = 1`）就够了——延任的是**同一个**被挡的集，新集的摘要在未见证的状态里装不进来，所以见证链自此永久断开，约第 56 天退出（`B2_lucky1_noexit`），`InvPv`（“一窗 + `T_PEND`”）第 7 层即破。文稿的“30% 对手连挡 35 窗 ≤ `F*`”按逐窗独立重抽计算，机制不对；按粘住计算，n = 129 三集独立时每窗 8.9e-6（40 片约 7.7 年一次），33% 对手约 1e-3 / 窗，池接近 129、三集重合时 30% 对手即 2% / 窗（`ba_stats.out`，有理数精确）。文稿表 BA-T 的 `T(n)`、单集被挡率、“最小 n = 96”按其自己的口径逐值算对了。
- 探索过的一种改法（延任各窗改用同一已见证状态预先带出的、相互独立的后继集，`FreshOver`）：1–3 次被挡不退出，4 次连续被挡才断链（`B2f_*`）。仅供 v6 参考，未做安全侧分析。
- 负控：去掉 D4-10(c)、见证集取自待生效推进、把见证缺席列为 ALIVE-3 原因、逐窗独立见证、去掉延任，各被查出（`B1n_*`、`B5n_accepted`、`B2n_alive3`、`B4n_*`）。
- `N1`：模型里单个检查点见证不出不增加已成熟状态的峰值龄（后一检查点的见证到达时前一条推进已满 `T_PEND`）；连续 2 个时峰值约 74 h，3 个约 98 h，4 个即延任用尽。文稿的“单窗约 74 h、两窗约 98 h”各多算一窗（偏保守）；`N1 = 3 d` 的负控要连续 2 个检查点才触发（`B6n_n1_3_tb2`），`N1 = 5 d` 下连续 3 个不关入金（`B6_n1_5_tb3`）。
- **不作结论的两项**：`B5n_swap_none`（换登记不继承）未出现违例，是因为该配置里换登记的前提不可达，负控没有被真正执行；`B5_inherit_norecover` 的“违例”来自对手自己放签，不是继承的效果。`B10_unbond`（带 30 天停链）与 `B11_*`（池回落）未运行。

#### R3-4.9 附录 C.4（第二轮有界 / 未跑项）

| 运行 | 结果 | 度量 | 状态：生成 / 不同 | 深度 | 耗时 | 参数（其余为默认） |
|---|---|---|---|---|---|---|
| E20_A03_pvlag0 | 无违例 | maxstall=54 maxlive=35 maxrec=53 maxshard=54 | 4968783 / 1295543 | 105 | 136s | `adv=s1:1 d1=h,m,M pvlag=0 inv=TypeOK,InvStall prop=ExitLatch stallmax=54` |
| E20_A03_pvlag1 | 无违例 | maxstall=53 maxlive=35 maxrec=52 maxshard=53 | 4560157 / 1190602 | 105 | 126s | `adv=s1:1 d1=h,m,M pvlag=1 inv=TypeOK,InvStall prop=ExitLatch stallmax=54` |
| E20_A03_pvlag2 | 无违例 | maxstall=52 maxlive=35 maxrec=51 maxshard=52 | 4176063 / 1090926 | 105 | 115s | `adv=s1:1 d1=h,m,M pvlag=2 inv=TypeOK,InvStall prop=ExitLatch stallmax=54` |
| E20_bribe_M_b2_pvlag0 | 无违例 | maxstall=40 maxlive=35 maxrec=39 maxshard=40 | 1896072 / 578495 | 64 | 61s | `budget=2 bribeto=M pvlag=0 inv=TypeOK,InvStall prop=ExitLatch stallmax=55` |
| E20_bribe_M_b2_pvlag2 | 无违例 | maxstall=40 maxlive=35 maxrec=39 maxshard=40 | 1686318 / 514159 | 64 | 54s | `budget=2 bribeto=M pvlag=2 inv=TypeOK,InvStall prop=ExitLatch stallmax=55` |
| E20_B05_ad3_M_b2_pvlag0 | 无违例 | maxstall=55 maxlive=35 maxrec=54 maxshard=55 | 1286088 / 424578 | 64 | 77s | `shards=3 budget=2 bribeto=M sym=s1,s2,s3 pvlag=0 inv=TypeOK,InvStall,InvConfirm,InvConfirmP prop=ExitLatch stallmax=55` |
| E20_B05_ad3_M_b2_pvlag1 | 无违例 | maxstall=53 maxlive=35 maxrec=52 maxshard=53 | 1308672 / 425708 | 64 | 80s | `shards=3 budget=2 bribeto=M sym=s1,s2,s3 pvlag=1 inv=TypeOK,InvStall,InvConfirm,InvConfirmP prop=ExitLatch stallmax=55` |
| E20_B05_ad3_M_b2_pvlag2 | 无违例 | maxstall=52 maxlive=35 maxrec=51 maxshard=52 | 1234359 / 401329 | 64 | 74s | `shards=3 budget=2 bribeto=M sym=s1,s2,s3 pvlag=2 inv=TypeOK,InvStall,InvConfirm,InvConfirmP prop=ExitLatch stallmax=55` |
| C4_S06c_r | 无违例 | maxstall=41 maxlive=35 maxrec=41 maxshard=41 | 21529438 / 2615713 | 105 | 665s | `simode=window adv=s1:1 d1=m cooprot=TRUE coopalive=TRUE inv=TypeOK,InvStall,InvConfirm,InvConfirmP,InvNoExit prop=ExitLatch` |
| C4_S06c | 无违例 | maxstall=41 maxlive=35 maxrec=41 maxshard=41 | 25982279 / 3127188 | 105 | 810s | `simode=window adv=s1:1 d1=h,m cooprot=TRUE coopalive=TRUE inv=TypeOK,InvStall,InvConfirm,InvConfirmP,InvNoExit prop=ExitLatch` |

- **`G1_S06c` 闭合**（附录 C.4 点名“F-2 修复在更强对手下是否成立的唯一结果，不能算闭合”的那一项）：SI 正常窗口 + D1 少数派 + 攻击者配合轮换与存活联署，v5 规则，全空间穷尽——不退出、`InvConfirm` / `InvConfirmP` 成立、最大停滞 41 天（即 SI 窗口本身）。不用约简的 `C4_S06c`：3 127 188 个不同状态、第 105 层、810 s；用约简 `d1=m` 的 `C4_S06c_r`：2 615 713 个，度量逐项相同。第二轮只到第 39 层是因为 3 分钟即被叫停，不是规模问题。
- `E20_*`（C.5 第 20 项）：见 R3-0 的估算表；`E20_bribe_M_b2_*`（单片、预算 2）最大停滞 40 天，不是 55 天的情形，仅列出。
- 其余 C.4 项本轮未运行（R3-6）。

### R3-5 发现与建议

#### J-1（中；CRV `resume` 自撤条件；须裁定）`REMAIN` 不覆盖攻击者 ≥ `T_stop` 的届

- **现象**（R3-4.3）。v5 §4.5.3 说明 12 写“对 m / M 届无变化：攻击者自己就有 `T_stop`，其叫停归同届作废或其自身的自撤”。这句话在**诚实成员也签了同一次叫停**时不成立：合约的作废要求确认集合与 `stopSet` 不相交，已签叫停的诚实席不能再参与作废；m 届里攻击者 44…64 席并入后，集合外的诚实席 ≤ 41 < 65，作废凑不齐；诚实签名人自撤又因“剩余 ≥ `T_stop`”回退。攻击者之后用自己的签名单方续签（`|S| ≥ T_stop`，`stopUntil = max`），直到届龄限。
- **后果**。一届少数派（过不了半数）得到 M 届的叫停能力，前提是该届在期内出现过一次诚实叫停。I-30（少数派迫使不了退出）与 I-14b 对这种届不成立。主模型代理运行 `P16_m_honstop_proxy`（单链，对手只可装 m 届，另给一次“m → M”升级代表这次并入）约第 42 天进入退出；同配置不给升级时最大停滞 2 天、不退出（`P16_m_only_noexit`）。能否走到退出取决于该届是否在 `act[0]`（龄限 51 天）且诚实叫停出现得早；位于 `act[1..2]` 时龄限 30 天，单凭这一届不够，但仍是约四周作废不了的停付。它不涉及资金去向。
- **与第二轮 G-3 的关系**。G-3 报的是 h 届（攻击者 ≤ 30）下 `FULL` 被阻断；当时模型只查到 A ≤ 30，改法 `REMAIN` 也只在这个范围验过。本轮把范围放到全部 A 才看到剩下的一半。
- **改法（候选 `PARTIAL`，已机检；须主会话裁定）**：`resume` 自撤分支取消“剩余 < `T_stop`”作为前置，改为效果的分支——`R ⊆ stopSet` 即可执行：`stopSet \= R`、`stopCount` 重算、`banned ∪= R`；若剩余 < `T_stop` ⇒ 按 G-8 结束或抹去该叫停（同现行）；否则叫停继续在期，但已离开的成员不再属于 `stopSet`，可以签同届作废。于是诚实签名人先撤、再与其余诚实席一起作废：m 届里诚实 ≥ 65 > 攻击者席数，必成（`W_PARTIAL_*`：n = 129 的 A ∈ {0, 1, 30, 43, 44, 64}、n = 59 的 {20, 29}、n = 257 的 {86, 128}，`InvBrake` / `InvRelease` 全部成立）。攻击者自己“离开”只会让自己被封禁、让作废更容易，没有新手段；M 届（≥ 过半数）不受影响（它本来就作废不了，也本来就能作废别人的）。gas 同量级（位图与非、计数）。
- 不改合约的替代（弱）：节点规则规定诚实成员不与本届攻击者同签——做不到，并入是攻击者单方动作。

#### J-2（订正第二轮 + 披露）接受栅栏 N = 28 d 是先到的约束

- **第二轮的缺口**。`CoreV4LQ.tla` 与主模型的 `halt` 都允许“任意长的停顿之后恢复”，没有 D3 §5.6 第 1 条的栅栏。安全性结论不受影响（少了栅栏只是多给对手一些行为，`InvStall` 等上界照样成立），但 G-4 / G-6 报的三组**可达性数字**偏大，v5 文稿又在其上各加减了 1–2 天。
- **改后的数字**（R3-4.6）：长停后可恢复 ≤ 24.5 天（灌队 22.5 天）；证明者断供不可恢复点 34.5 天（灌队约 28 天）；强制请求 ≤ 36–37 天进入已成熟状态，否则退出；退出时刻本身不变（约第 49–55 天）。
- **须改的文字**：CORE §4.9 说明 7、§6.5 两行、I-18(e3)（“停约 55 天再恢复……约 62.5 天……可无限重复”应改为“停至多 28 天再恢复……约 36 天”）、§11.2；D3 v7 §6.3 第 14 项说明 7、§12 第 13 条（“停链约 30 天以上即可能进入退出”应为约 24.5 天起不可恢复）、§10.2 理由一（“灌队下……余量只剩约 28 天”应为 22.5 天；该条“不降 N”的结论因此更强，不是更弱）。
- **披露**：越过栅栏到退出之间约三周“不可恢复、也未退出”。按片时同理（按片退出约第 53 天）。这是既有设计，不是 v5 引入。
- 不建议动 N：它与 `SHARD_EXIT_N`、解绑期同出一源（D3 §10.2）。

#### J-3（低）估算订正

见 R3-0 的表。另：文稿 §4.6.1“单窗被挡约 74 h、两窗约 98 h”各多算一窗（R3-4.8，248 降级项，随 v6 重算）。

### R3-6 局限与未闭合

- 前两轮的局限全部继承（抽象模型；一天或 12 h 之内的竞态判给对手；届组成取最坏情形、不带概率；作废时延取 24 h 硬上限）。
- **范围**：248 专属项（C.1 八条、C.2 第 9 / 11 / 13 / 14 项、C.5 第 24 项）按协调方口径降级，已跑的只作记录；v6 定稿后须重写性质重跑。C.2 第 10 项（成熟时栅栏）只在登记侧小模型里查了，且依赖 τ_base 与队列处置的两处读法（R3-4.7）。
- **仅有界的**（结论只对“BFS 深度 − 2”天以内的行为成立）：`C17_M_coop_stall2`（M 届 + 配合轮换，第 29 层 = 27 天；对 `InvStall` / `InvDuty` 没有内容，只对 `InvConfirm` / `InvConfirmP` 有）、`C18_M01c_r`（37 天）、`C18_A02c_r`（35 天）、`C12_A_d1`（A 类届，26 天）、`C18n_M01c_vlat3`（负控未触发即停，21 天）。`C17_W4f_coop_duty` 未运行。
- **未运行**：附录 C.4 的 `P_A05`、`P_A10`、`P_A11`、三片预算 4 的 `P_B05`、活性模式 `L03`、`G2_deferred` 的 8 项、`G4_W1 / W1w / W4w`、`Q7_LQ_D2`、`G2_E1 / E1x / E1n / E4`、`G2_M05a`、`V4_2_live_b0_coop`、`Q2_Q_D1_serve`；C.6 两个观察项。协调方的优先级里没有它们；A 类届一族在 8 线程下 2 小时内只能再推进几层（本轮 `C12_A_d1` 的速率：约 15 万不同状态 / 分钟）。
- **J-1 的后果是用代理量化的**：主模型没有诚实叫停，`P16_m_honstop_proxy` 以一次 m → M 升级代表“并入诚实叫停”，比真实情形多给了对手自撤的选项；`CoreV5Wd.tla` 只数人数、不建具体签名集合，也没有届龄限（所以 `InvHold` 的 60 天只说明“续签不受作废约束”，真实上界由届龄限给出）。
- 主模型与 `CoreV5LQ.tla` 仍未合成一个模型（复审 v4 M-2 所指）；`haltfence` 开关已加进主模型，但本轮没有用它重跑带 `halt` 的配置。
- **操作记录**：手动停止的运行共 9 次（`B10_unbond`、`C12_both_lag26_re47`、`C12_A_d1`、`C17_M_coop_stall`、`C17_M_coop_stall2`、`C18n_M01c_vlat3`、`C18_M01c_r`、`C18_A02c_r`、`C18_M01c_r2`），队列重排 2 次（`master2.sh` 的后半改为 `lists/M6.txt`–`M8.txt`），原因都记在 `results.log` 的 `NOTE` 行；`C17_M_coop_stall2` 的结果行是队列脚本被停后按同一格式手工补记的（数字取自其 `tlc.log` 最后一条进度行）。两次用 `pkill -f` 时模式串匹配到了发命令的 shell 本身，杀掉的是清单脚本与等待脚本，没有影响任何已写入的结果行；之后一律按 PID 停。一次清理临时目录的 `rm -rf` 被权限拒绝，未绕过（`runs/B10_unbond/` 下可能留有空的元数据目录）。21:24 前后会话因服务端过载中断一次，队列未受影响，恢复后先核对了 `results.log` 与 `master*.out` 再继续。`CoreV5Wd.tla` 的 `brakeLost` 口径在首批运行中途收紧过一次（R3-2 (2)），之后整份 `lists/W1.txt` 重跑，表中为重跑结果；`CoreV5Wd.tla` / `CoreV5BA.tla` 末次改动只动了注释里的交叉引用，改后各重跑一项确认可解析。
- **未查的相邻面**：`veto` 与 `stop` 同样是“在期时并入签名集合”，`voidVeto` 同样要求确认集合与签名集合不相交；诚实否决被攻击者并入后能否被同届作废（J-1 的否决版）本轮没有建模。
- 约简的可靠性：沿用第一轮 R-1；片对称性只用于地位相同的片。Apalache 本轮未运行。

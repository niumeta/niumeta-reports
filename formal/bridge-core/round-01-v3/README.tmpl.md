# ES-D11-CORE v3：TLA+（TLC / Apalache）形式化检查

> **第二轮（v4，2026-11-27）在文末“第二轮（v4）”一节**：对 CORE v4 / D3 v6 的复验、新发现 G-1…G-8 与未闭合项；本页以下 §0–§8 是第一轮（v3）的记录。

> 任务 A2 · T4 形式化验证 · 2026-11-27 · 只写 `〈模型目录〉/**`，未改仓库、未改 v3 稿、未派子代理。
> 对象：`〈内部文稿 es-d11-core-v3〉`（差量，基线 v2）；对照：显式枚举模型 `〈模型目录〉/../v3/d11core_v3_mc.py`（下称 Python 模型）。
> 全部数字来自本目录 `results.log` 与 `runs/<名称>/tlc.log`；反例在 `traces/`。

## 0. 结论

1. **L22 已闭合**。v2 式变异体（调用方自选叫停期限 `FREE_UNTIL`，两域少数派）作为负控**被查出**：出金停滞到第 101 天仍未退出（`N02_L22_free`，@@N02@@），并在该变异体的全状态空间上确认退出不可达（`N02b`），即冻结是永久的。v3 规则下同一场景**穷尽无违例**，且不带时间上界：停滞 ≤ 4 天、退出不可达（`A02_min_d1d2`，35 701 状态）。Python 模型在此处是 H = 30 截断于 600 万状态。
2. **v3 在其声明前提内成立的性质**（均为全状态空间穷尽、无时间上界，见 §5）：届内少数派在 1–3 片、@@NCH@@ 条对手链、或 ≤ 4 次适应性收买下迫使不了退出，停滞有界（不含 SI 事件；含 SI 事件时见 F-2）；单届过半数（M）在单片 / 两片下约 49 天、至多 54 天迫使退出（与 I-18(c) 的“至多 56 天”相容）；SI 永不终定时经退出解冻；退出闩、D2 下限闩、按片退出闩不可逆；否决的 72 h 撤销宽限、27 / 30 天龄限、作废后 72 h 延迟、共用封禁表各自的变异体都被查出。
3. **发现 4 项 v3 稿的问题**（§7，均附反例轨迹与改法验证）：
   - **F-1（高，多片）**：≥ 3 片时，某条链的在任届为 M（过半数、不到动作门限）即可**永久冻结而不退出**。原因是 ALIVE-3 的“存在待生效的超龄重锚”没有上界，其它片的诚实席在每个 21 天重锚时间锁里照签存活联署。I-18(c) / I-19 的“M 约 49 天迫使退出”只在单片、两片成立。
   - **F-2（中）**：SI 正常窗口（72 h + 30 d）结束后的 2 天整定期挡不住“两次相邻的新鲜少数派叫停 + `observe` 覆盖暂定刷新”：作废时延接近 24 h 硬上限时，届内少数派在 SI 正常窗口刚结束时**迫使退出**（违反 A-M1 的目的与 I-30）。
   - **F-3（中）**：§9.6 ALIVE-3 的 SI 原因与合约闸同界（30 d + 35 d），使“SI 永不终定”时的实际退出时点从约第 73 天推迟到约第 108 天；Python 模型实现的是 30 d，文稿与模型不一致。
   - **F-4（低，稳健性）**：`confirmLive` 的窗口上界（`liveProvAt + 6 d`）与可回签 1 天的 `issuedAt` 不相容；若前 5 天没有诚实方调用，站住的不可作废叫停下的暂定刷新会被确认。
4. **一项量化披露（F-5）**：I-30“少数派阻不住补给、迫使不了退出”成立的前提是“少数派叫停的供给率 × 作废时延 < 1”。模型给出供给率：无收买时每链每个重锚周期（48 天）至多 2 次，每次收买 +1 次。作废时延取 RESUME-3 硬上限（< 24 h）时，约 24 条链（12 片）即可持续停付而不退出；v3 文本下对手还可改为让 `lastLiveAt` 停住，约第 55 天迫使退出。这是 v2 起就有的前提，建议写入披露。
5. **未闭合的**：@@BOUNDED@@ Apalache：@@APA@@。

## 1. 文件清单

| 文件 | 内容 |
|---|---|
| `CoreV3.tla` | 主规约：叫停 / 作废 / 封禁、届环与龄限、超龄重锚、`observe / confirmLive`、补给与付款、存活联署、SI 退出闸（上界与 `recoveredAt`）、退出闩；多片、适应性收买、各变异体与候选改法开关。带 Apalache 类型注解 |
| `CoreV3Veto.tla` | 否决、同届 `voidVeto`、撤销、执行竞速（H-1 / R-18），多链，叫停与否决共用封禁表 |
| `CoreV3Latch.tla` | 不可逆闩：D2 委员会下限的 `windowClosed`（R-19）、`exitAt`、`shardExited` 与同笔退役 |
| `mk.py` / `run.sh` / `batch.sh` | 生成 TLC 模型（`runs/<名称>/MC_<名称>.tla/.cfg`）、运行（日志 `runs/<名称>/tlc.log`）、批量并汇总到 `results.log` |
| `mkv.py` / `vbatch.sh` | 否决模型的同类脚本 |
| `mka.py` / `runa.sh` | 生成并运行 Apalache 模型（`APA_<名称>.tla`，常量由 `CInit` 给定） |
| `maxstall.sh` | 二分求某配置的最大停滞并保留见证反例（`tlc_stall_viol.log`）；终版改用 `TrackStall` 一次得出，脚本留作取见证用 |
| `README.tmpl.md` / `notes.py` / `build_readme.py` | 本文件的模板、随结果变化的段落、生成脚本 |
| `trace.py` / `collect.sh` / `summ.py` | 把 TLC 反例压成“一天一行”；收集反例到 `traces/`；`results.log` 转表 |
| `lists/F_*.txt` | 终版各批的运行清单（名称；方式；参数）。`F_pending.txt` 是未跑完、可在内存宽裕时原样重跑的大配置；`F_A / F_B / F_S2` 里个别行（`A05`、`B05_*_b4_*`、旧名 `S09*`）因此没有结果 |
| `results.log` | 终版结果（每次运行一行）。`results_exploratory*.log`、`results_veto_singlechain_v0.log` 是建模过程中较早版本规约的结果，**已被终版取代**，仅留作过程记录 |
| `traces/*.tlc.log` / `*.trace.txt` | 反例：TLC 原始输出与压缩版 |
| `tools/` | `tla2tools.jar`（TLC 2.19，tlaplus v1.7.4 发布）、`apalache-0.47.2/`；下载包在 `tools/dl/` |

## 2. 工具与运行条件

- 本机原有：OpenJDK 17.0.21；`〈源机器数据盘〉/tla2tools.jar`（版本 2026.05.18 的夜间构建，来源不明，**未使用**）；无 Apalache。
- 按任务要求从官方 GitHub release 下载固定版本到 `tools/`：
  - `https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar`，sha256 `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`（TLC 2.19，2024-08-08）。
  - `https://github.com/apalache-mc/apalache/releases/download/v0.47.2/apalache-0.47.2.tgz`，sha256 `de2e8ae4cbb38d74bd329cb77e6433289f2a149d1e6d2cbc51055a8ca80b2fb4`。
- 运行：`./mk.py <名称> k=v ... && ./run.sh <名称> <workers> <Xmx>`；批量 `./batch.sh lists/F_A.txt 18 10g`。`run.sh` 固定 `nice -n 10`、`timeout 7200`（单次 ≤ 2 h）；单次 `-Xmx` ≤ 20 g，另可用 `FPG=` 给指纹集堆外内存，单次合计 ≤ 32 GiB。若干批次并发运行（机器 96 核）。13:39 起按协调方要求把全部 JVM 合计压到 ≤ 24 GiB，当时未完成的大配置被中止（§8）。实际最长的一次完成运行是 @@LONGEST@@。
- `mk.py` 的参数键与默认值（对应 `CoreV3.tla` 的常量）：`shards=1`、`adv=`（对手链，如 `s1:1,s2:2`，`:1` = D1、`:2` = D2）、`opsfail=`、`d1=h` / `d2=h`（对手链上新届可选的类型）、`canhalt=FALSE`、`budget=0`、`bribeto=`、`vlat=1`、`backdate=TRUE`、`mut=`、`simode=none`、`alive3si=gate`、`alive3recap=0`、`confhi=6`、`obsoverwrite=TRUE`、`recoverresets=FALSE`、`relay=FALSE`、`hardhead=FALSE`、`reanchor=TRUE`、`nmdeath=FALSE`、`weekoff=0`、`stallcap=120`、`stallmax=119`、`inv=`、`prop=`、`sym=`、`spec=Spec`、`track=1`。
- 对称性约简：片是模型值，`SYMMETRY Permutations(...)`（参数 `sym=`），只在各片地位相同的配置上使用（表中参数含 `sym=` 的行）。
- 状态约束：不需要。全部时钟是相对量并饱和（见 §3.1），可达状态空间本身有限。
- TLC 求值性能的两处写法（不改语义）：一天的转移拆成若干顶层算子（上下文链短）；`Force(f) == IF f = f THEN f ELSE f` 让 TLC 把惰性函数值物化一次。

## 3. 规约与抽象

### 3.1 `CoreV3.tla`

**时间抽象**。一步 = 一天。v3 用到的常量全部是整数天（24 h = 1、72 h = 3、7、14、21、26、30、35、51），所以门限都精确表示，不做 Python 模型那种不等比缩放（那里 1 刻约为 1.75–7 天，`STOP_GRACE` 与 `T_COLD` 同为 1 刻）。被抽象掉的是一天之内的事件顺序，固定为：

```
对手（收买、叫停）→ 诚实方（作废、轮换、签存活）→ 无许可角色（超龄重锚、SI poke、
〔可选：抢跑 enterExit〕、confirmLive、observe、markAlive、enterExit、replenish、付款）→ 时钟前进
```

全部时钟是**相对量**（龄、剩余天数），并在“比它参与比较的最大门限大 1”处饱和。因此可达状态空间有限且**没有时间上界 H**：不变量在这里成立，即对任意长的运行成立（Python 模型的结论都带 H = 30–50 的截断）。“活性”用两种方式表达：停滞计数器 `stall` 的上界不变量（比 `[]<>` 更强），以及小配置上真正的时序性质 `LiveService == []<>(stall = 0 \/ exited)`（公平性 `WF_vars(Next)`）。

**状态**（17 个变量）。每条链 `ring[c] = <<act[0], act[1], act[2]>>`，每项 `(typ, age, su, sa, ban)`：届组成类型、届龄、叫停剩余天数（0 = 无 / 已作废）、`stopSince` 的龄、封禁位；`tail[c]` = 只可作废区里尚在期的叫停。全局：`phase`（7 天届周期内第几天）、`liveAge = now − lastLiveAt`、`ptAge = now − 已证时间`、`lp`（暂定刷新：`liveProvisional` 的龄、`liveProvAt` 的龄）、`aliveAge = now − lastAliveAt`、`wq`（本周已凑齐存活联署）、`si`（H / W / P、`badSince` 或 `provisionalSince` 的龄、`recoveredAt` 的龄）、`coldRem`（未作废叫停结束后 72 h 的剩余）、`streakRem`（站住的叫停结束后 7 天的剩余）、`hotFull`、`stall`（距上次付款的天数）、`budget`、`exited`、`nmDead`、`badConf`（幽灵量）。

**届组成类型**（v2 §1.3）：`h` 诚实可动作、对手不能叫停；`m` 对手 ≥ 叫停门限、不到过半数（叫停可被同届作废）；`M` 对手过半数、不到动作门限（叫停不可作废、无人可动作）；`A` 对手到动作门限。`b`（无人可动作、对手不能叫停）的行为被 `m` 包含，不单列。

**规则对应**（括号内为 v3 / v2 条款）：

| 机制 | 规约中的写法 |
|---|---|
| 叫停期限固定（①，§4.5.3 `stop`） | `su := 7 − sbd`，`sbd ∈ {0, 1}` 为回签的天数（`issuedAt ∈ [now − 1 d, now]`）；续签取 max、`sa` 不变；龄限 `act[0]` ≤ 51 天（L-2）、其余 ≤ 30 天；封禁位为真则不能再叫停 |
| 同届作废与封禁（R-15） | `m` 型的在期叫停在 `sa ≥ VLAT` 时由诚实多数作废：抹去、不入历史、`ban := TRUE`；`M / A` 型不可作废 |
| 补给闸、付款闸（§4.3.3、H-3） | 补给：无在期叫停且 `coldRem = 0`；付款：热库有额度、无在期叫停、SI 为 Healthy、已证时间龄 ≤ 1 |
| `observe`（④′） | SI Healthy、无“站住 ≥ 24 h 的在期叫停”、`streakRem = 0`、已证时间比 `lastLiveAt` 与暂定值都新；有在期叫停 ⇒ 只记暂定，否则直接刷新。`ObsOverwrite = TRUE`（v3 文本）时新的暂定覆盖未确认的旧暂定并重置 `liveProvAt` |
| `confirmLive`（④′） | `GRACE ≤ 暂定龄 ≤ ConfHi`（v3 文本 6）；存在 `sa ≥ 暂定龄` 的在期叫停（即 `inEffectSinceMin ≤ liveProvAt`）⇒ 作废刷新，否则确认 |
| 轮换、超龄重锚（§4.5.4） | 届界日 `h / A` 型且龄 ≤ 26 的 `act[0]` 轮换；龄 ≥ 48（26 + 1 + 21）执行超龄重锚：无联署、无否决，`act[0..2]` 进只可作废区，新届类型由对手在允许集合内选 |
| 存活联署（§9.6 ALIVE-2 / 3） | `h` 型未超龄的 `act[0]` 在 `liveAge ≤ 14`、或 SI 原因、或“存在待生效的超龄重锚”时签；`A` 型由对手决定；过半数片两域都签 ⇒ 本周内 `lastAliveAt` 每天刷新 |
| SI 闸（③、L33） | `enterExit`：`liveAge ≥ 35 ∧ aliveAge ≥ 35`；Watching 须龄 ≥ 38，Provisional 须龄 ≥ 65；`now − recoveredAt ≥ 2 d` |
| 退出闩 | 进入退出后为吸收态（规范化到一个状态），`ExitLatch == [][exited => exited']_vars` |

**对手**（每天）：至多一次收买（把某个 `h / m` 届项升为 `m / M`，耗预算 1 / 2 / 1，预算不补充）；至多一次叫停（任意链、任意合格届项、可回签）；每个新届的组成类型（在 `AllowD1 / AllowD2` 内，只对 `AdvChains` 中的链）；`A` 型是否签存活；`CanHalt` 时是否阻断已证时间推进；是否抢在当日 `confirmLive / observe` 之前调用 `enterExit`；是否用带新鲜叫停的 `observe` 覆盖未确认的暂定刷新。SI 事件（变坏、恢复）与 NiuMeta 停摆是环境的不确定选择。

**抽象与约简的依据**：

- A-1 一天之内的顺序固定。对手先于诚实方与无许可角色（抢跑）；`enterExit` 另可抢在当日其它无许可调用之前。没有建模“对手在当日无许可调用之后再叫停”（与次日一早叫停只差 `stopSince` 一天）。
- A-2 作废时延 `VLAT` 以天计，默认 1：叫停当天整天生效、次日一早被作废。这是 RESUME-3 硬上限（< 24 h）允许的最坏情形；目标时延 1 h 在天粒度下不可区分，结论对它偏保守。
- A-3 各链的届在同一 7 天界上提交；能签轮换的 `act[0]` 当天轮换（`A` 型也当天轮换，同 Python 模型）；卡住的链只在重锚时取“当时最新已提交届”，其间的届不入环。
- A-4 只可作废区不设 4 格容量，只保留尚在期的叫停。依据是 v2 §4.5.3 说明 4 的容量引理（被挤出的届其叫停必已到期），本检查**未重验**该引理。
- A-5 资金只留一位 `hotFull`：金库视为无限、每日需求 ≥ 日额度，`stall` 即“有余额而未付款的天数”。Python 模型的 `maxgap` 与“终态有余额”都由 `stall` 的上界覆盖。
- A-6 存活联署：当日能签的链同日签，不跨日累积签名；周界在 `phase = WeekOff`（默认 0，另跑 3）。
- A-7 SI 至多一次事件；`poke` 及时；`window` 档在暂定满 30 天时终定（或之前任意时刻恢复），`forever` 档永不终定。
- A-8 无许可角色“当天即调用”。例外：变异体 `LAZY_CONFIRM` 把 `confirmLive` 的调用时机交给对手。
- R-1 对手每天至多一次叫停、一次收买。理由：同日的第二次叫停要么与第一次同时被作废（`m`），要么被第一次的覆盖期包含（`M / A`），都不增加可达的观测；叫停是一次性资源，同日并用只会浪费。
- R-2 `b ⊂ m`，新届类型集合不含 `b`。
- R-3 `HardHeadOnly`（只用于 `A` 型运行）：同一条链上 `act[0]` 能发不可作废叫停时，`act[1..2]` 的不可作废届项不再叫停。理由：已有站住的在期叫停时，另起一次“新鲜”叫停不改变 `observe / confirmLive` 的任何判定。
- R-4 片对称性（§2）。
- R-5 `RelaySupply`（只用于 `R*` 运行）：用“对手每天可另发一次新鲜 `m` 型叫停”抽象“很多片”的少数派接力，不展开那些片的届环。

**没有建模的**：按片退出与自动退役（`provenAt / aliveAt / arm`，Python 的 M 模型）；`pendingHot` 与换库、上限上调（否决竞速在 `CoreV3Veto.tla` 单独建）；诚实域自己的叫停与 ALIVE-1；背离重锚与 CRV 链归属（B 模型）；退出权益与取整（X 模型）；M-3 的概率退化；资金数额与偿付指数；v1 / v2 的旧变异体（`NO_GRACE`、`V1RESUME`、`VOID_COUNTS`、`NO_TAIL`、`REANCHOR_CLEARS`、`V1REANCHOR`）。

### 3.2 `CoreV3Veto.tla`

一个已入队的提案、`NC` 条链；一步 = 一天；提案寿命至多 `HOT_TIMELOCK + PENDING_EXPIRY` = 51 天，所以绝对时间 0..52 是自然上界而非截断。常量：届长 7、`CRV_UNBOND` 30、`VETO_GRACE` 3、`VOID_DELAY` 3、时间锁 21、过期 30、作废时延 1。
- `live` 档：诚实提案；对手可为新届选 `m`（静态少数）、可收买已轮出仍在绑定期的旧届（收买与否决合为一步，预算 `Budget`）、`WithStop` 时少数届还可叫停。诚实方在 `VLAT` 后作废（只在否决有效期内），签名人封禁。
- `safe` 档：恶意且已授权的提案（最新两届为 `A`）；一届诚实旧届在龄 `HonAge0` 时否决；对手可用已解绑（龄 > 30 天）的买来的旧钥作废诚实否决。
- 性质：V1 少数派撤销不了诚实提案；V2 诚实旧届在发出龄限内时恶意提案不执行；V3 作废后 72 h 内不执行；V4 某届的叫停或否决一经作废，该届不再有任何动作（共用封禁表）；`InvNoExpiry` 探针：诚实提案不被拖过过期。

### 3.3 `CoreV3Latch.tla`

对手任意提出 D2 届记录（规模分四类：< 21、21–58、59–385、> 385；`genesisOnly` 位在 NiuMeta 侧单调，D3-8）与任意顺序的退出 / 加片操作，合约守卫决定是否接受。性质：信任窗关闭后被接受的 D2 届恒 ≥ 59 席（`InvFloor`）；`windowClosed`、`exitAt`、`shardExited`、退役各自不可逆；已退出的片必已退役。

## 4. 性质

| 名称 | 定义 | 对应 |
|---|---|---|
| `InvNoExit` | `~exited` | I-30：届内少数派迫使不了退出；A-M1：SI 正常窗口内不误入退出 |
| `InvStall` | `stall <= StallMax`（默认 119，计数器在 120 饱和） | 不存在“冻结而不退出”；违例 = 有余额、连续 ≥ 120 天不付款且未退出 |
| `TrackStall` / `TrackLive` | 恒真；借 TLC 寄存器打印 `stall`、`liveAge` 出现过的最大值 | 一次穷尽即得精确的最大停滞、最大 `lastLiveAt` 陈旧度（表中两列；运行因违例提前结束时为下界） |
| `InvConfirm` | `~badConf`：站住的不可作废叫停下取得的暂定刷新不被确认 | I-18(b′) |
| `ExitLatch` | `[][exited => exited']_vars` | 退出不可逆 |
| `LiveService` | `[]<>(stall = 0 \/ exited)`，在 `FairSpec` 下 | 无界活性：付款反复发生，或进入退出 |
| V1–V4、`InvNoExpiry` | 见 §3.2 | H-1 / R-18 |
| `InvFloor`、`Latch*`、`InvRetired` | 见 §3.3 | R-19、退出闩、C5-2 |

## 5. 结果

列说明：“最大停滞 / 最大 liveAge”为该配置全部可达状态上的最大值（天；`liveAge` 在 35 饱和，35 即“≥ 35”）；“状态”为 TLC 的生成数 / 不同状态数；全部为 BFS 穷尽（“在首个违例处停止”的行除外）。参数未列出的取默认：1 片、无对手链、`VLAT = 1`、允许回签、v3 文本语义（`ObsOverwrite = TRUE`、`Alive3SI = gate`、`Alive3ReCap = 0`、`ConfHi = 6`、`RecoverResets = FALSE`）。

### 5.1 单片（Phase 0），静态组成

@@TABLE:A@@

- `A00–A02`、`A06`、`A12`：少数派（D1、两域、D2 运维失误）迫使不了退出，停滞 ≤ 2 / 4 天。对应 Python 的 L0–L2、L17。
- `A03 / A04 / A13`：某届过半数（M）可迫使退出，最大停滞 54 天（I-18(c)：约 49 天，至多 56 天）。对应 L10 / L27，这里不需要“最劣叫停项”抽象，也没有 H。
- `A07 / A07b`：NiuMeta 停摆 ⇒ 经退出解冻，停滞 ≤ 40 天（L16）。
- `A08 / A08b`：作废时延 2 天（超过宽限）。**天精确刻度下单片仍迫使不了退出**（停滞 4 / 8 天）。Python 的 L3 / L4 / L28 在缩比刻度下得到退出，是因为那里届长只有 2 刻；按 v2 §4.5.3 说明 3 的条件“作废延迟 × 每周可叫停的届数 ≥ 1 周”，单片两条链远不满足。链多时才可达，见 §7 F-5。
- `A09`：超龄重锚不可进行时（L-2），M 届的叫停止于届龄 51 天；单片在约第 35 天已退出。
- @@A10@@

### 5.2 SI 退出闸

@@TABLE:S@@

- `S01–S04`：SI 永不终定 ⇒ 经退出解冻（H-2）。最大停滞 108–109 天（ALIVE-3 按 v3 文本）对 73–74 天（按 Python 模型的写法），见 F-3。
- `S05`：正常窗口内、无对手：不退出，停滞 33 天（= 72 h + 30 d）。
- `S06 / S07`：正常窗口 + 届内少数派：**v3 文本下退出可达**，见 F-2。`S06r / S07r`（退出时钟 (a) 自 `recoveredAt` 重新起算）与 `S06f / S07f`（暂定刷新不被覆盖）下不可达；`S09t / S09` 是没有静态对手、只有两次少数派级收买时的同一对比（文本下退出可达，不覆盖时不可达）。

### 5.3 负控（变异体须被查出）

@@TABLE:N@@

- `N01 / N02`（**L21 / L22**）：`FREE_UNTIL` 被查出：停滞到 101 天仍未退出；`N01b / N02b` 在同一变异体的全状态空间上（停滞计数器在 12 饱和以缩小空间）确认退出不可达，即冻结是永久的。`N08` 是同一变异体在两片、对手跨片时的结果。
- `N03s`（L29，`GRACE_IMMEDIATE`，即 v2 的 `observe`）：被查出，13 步：M 届叫停当天 `observe` 直接刷新了 `lastLiveAt`（`InvConfirm` 违例）。v3 规则下 `InvConfirm` 在全部带 M 的运行中无违例。@@N03@@
- `N04`（L24，`SI_UNBOUNDED`）：被查出，永久冻结。
- `N05 / N05f`（L33，`NO_RECOVER_W`）：被查出（反例与 v3 §8 的叙述一致：SI 刚恢复、暂定刷新未确认时退出抢先）。
- `N06*`（L32，`NO_SI_GATE`）：v3 文本下基线本身就有退出（F-2），所以要在“暂定刷新不被覆盖”的基线上比较（`*f` 各行）：`N06f / N06bf` **天精确刻度下未被查出**，`N06cf`（作废时延 2 天）被查出，@@N06df@@。原因：正常窗口 33 天内 `lastLiveAt` 的陈旧至多 34 天，到不了 35 天，SI 合约闸只在窗口起点已陈旧 ≥ 2 天时才起作用；Python 的 L15 / L32 用的是 6 刻 > `N_EXIT` 5 刻的缩比。v3 §4.3.3 的“72 h + 30 d 加 2 d 仍小于 `N_EXIT`”在数值上**等于** 35 天，没有余量。
- `N07 / N07b / N07c`（`LAZY_CONFIRM`）：见 F-4。

### 5.4 多片（对手跨片）

@@TABLE:M@@

- `M01 / M03`：D1 少数派分布在 2 / 3 片：不退出，停滞 4 / 6 天（每条对手链每个重锚周期 2 次叫停）。`M02`：@@M02@@
- `M04`：两片、一条链为 M：迫使退出，最大停滞 54 天（两片时过半数联署须两片都签，同单片）。
- `M05 / M05b`：**三片、一条链为 M：停滞 ≥ 120 天且不退出**，见 F-1。`M06 / M06b / M06c / M09`：给 ALIVE-3 的重锚原因加上界后退出恢复。

### 5.5 适应性收买（运行中改变俘获集合，总预算约束）

@@TABLE:B@@

- 少数派级收买（`bribeto=m`，每次耗 1）：预算 k 给出至多 k 天连续停付，退出不可达（`B01`、`B03`、`B06`；与静态少数叠加见 `B02`）。
- 含过半数级收买（`bribeto=m,M`，`h → M` 耗 2）：单片下一次 M 级收买即迫使退出，最大停滞 40 天（`B04`）；这与静态 M 相同，属 I-19 已声明的能力。
- 三片下（`B05`）：@@B05@@

### 5.6 少数派接力的极限（`RelaySupply` 抽象）

@@TABLE:R@@

见 F-5。

### 5.7 时序活性（`FairSpec`，TLC 活性检查，不用对称性）

@@TABLE:L@@

TLC 的活性模式在本规约上每分钟只有约 1–5 千状态，只用于小配置；其余配置的活性以 `InvStall`（有界响应，强于 `[]<>`）表达。@@LIVE@@

### 5.8 否决模型

@@TABLE:V@@

- v3 规则在 1、2 条链下 V1、V3、V4 无违例；`CANCEL_ANY`（v2：见否决即可撤销）、`NO_ISSUE_LIMIT + NO_LAPSE + VOID_BONDED`（只给作废加龄限）、`NO_VOID_DELAY`、`SEPARATE_BAN`（叫停与否决不共用封禁）各自被查出。
- `safe27` 无违例、`safe28` 违例：诚实旧届过了 27 天发出龄限即发不出否决，这是 v3 §8 已披露的预期残余。
- **拖过过期**：@@VEXP@@

### 5.9 不可逆闩

@@LATCH@@

### 5.10 Apalache 有界符号检查

@@APAFULL@@

## 6. 与 Python 模型 L 各行的对照

| Python | 本目录 | 说明 |
|---|---|---|
| L0、L1、L2、L17 | `A00`、`A01`、`A02`、`A06` | 结论相同；本处无 H |
| L3、L4、L28（作废慢于宽限） | `A08`、`A08b` | 天精确刻度下单片不退出（§5.1）；多链时见 F-5 |
| L10、L27（M） | `A03`、`A04`、`A05`、`A13` | 最大停滞 54 天；不需“最劣叫停项”抽象 |
| L11、L26（A 型、可阻断推进） | — | @@L26@@ |
| L29（`GRACE_IMMEDIATE`） | `N03s` | 负控被查出（以 `InvConfirm`） |
| L12、L14、L30、L31（SI 窗口） | `S05`、`S06`、`S07` | L31 的“0 退出”在 v3 文本下**不成立**（F-2）：Python 的无许可角色顺序固定、暂定刷新不会被覆盖 |
| L13、L15、L32（`NO_SI_GATE`） | `N06`、`N06b`、`N06c` | 天刻度下只在作废时延 2 天时查出 |
| L33（`NO_RECOVER_W`） | `N05` | 查出 |
| L16 | `A07` | 相同 |
| L21、**L22**（`FREE_UNTIL`） | `N01`、**`N02`**、`N01b`、`N02b`、`N08` | 查出；L22 不再截断 |
| L23、L25 | `S01–S04` | 经退出解冻；时点见 F-3 |
| L24（`SI_UNBOUNDED`） | `N04` | 查出 |
| L5–L9、L18–L20（v1 / v2 旧变异体） | — | 未移植 |
| V 各行 | §5.8 | 另见“拖过过期” |
| B、M、X | — | 未移植（§3.1 末） |

## 7. 发现与对 v3 稿的修改建议

### F-1（高）多片下 M 届可永久冻结而不退出

- **现象**：`M05_ms3_M_d1_text`（3 片；片 1 的 D1 每次入环的届都是 M；其余 5 条链全诚实）：`InvStall` 违例，停滞 ≥ 120 天且未退出；`M05b` 把 M 放在 D2 链上结果相同。反例 `traces/M05_ms3_M_d1_text.trace.txt`。
- **机理**（对照反例）：M 届自入环起持续叫停（不可作废），`lastLiveAt` 自次日停住。其它两片的诚实席在 `lastLiveAt` 陈旧 ≤ 14 天时照签（ALIVE-2）；该链届龄 27 天起超龄，重锚待生效 21 天，这期间 ALIVE-3 第二条“存在待生效的超龄重锚”成立，其它两片继续签，两片即过半数（`2 × bothShards > shardCount`）。重锚在届龄 48 天写入新届，若仍为 M，同样的过程在其届龄 27–48 天重演。相邻两段存活联署的间隔至多约 27 天，小于 `N_EXIT`（35 天），退出时钟 (b) 永不到期。
- **为何此前未见**：Python 的 L 只有单片，卡住的链自己签不了，凑不齐联署（`A03`：54 天内退出）；两片时过半数须两片都签，同样退出（`M04`）。按片退出（本模型未建）按规则也兜不住：`armShardExit` 要求 `provenAt[s]` 与 `aliveAt[s]` 都陈旧 28 天，而对手可以让该片照常出块、`provenAt[s]` 保持新鲜（这一句是按 v2 §4.5.6 的推断，不是机检结果）。
- **与文稿的冲突**：I-18(c)、I-19 M 行、§11.2 M 行“约 49 天，至多 56 天迫使退出”；v2 §4.5.3 说明 6 明确把“持续叫停 + 照签存活而永不退出”列为要排除的情形。静态抽样下同一条链连续抽到 M 的概率很小，但适应性收买使它成为确定性的：每约 48 天收买一届的过半数（D2 n = 59 时 30 席）。单独一届 M 的后果也与文稿不同：多片下是约 55–58 天的冻结而**不**退出。`B05`：@@B05b@@
- **改法（已验证）**：给 ALIVE-3 的换库 / 重锚原因加上界，与 ③ 给 SI 原因加上界同理：仅在 `now − lastLiveAt ≤ X` 时成立。模型结果：X = 14 天（即陈旧超过 ALIVE-2 门限后不再以重锚为由续签）⇒ 最大停滞 54 天、退出恢复（`M06`、`M09`）；X = 28 天 ⇒ @@M06b@@；X = 54 天（容一个完整重锚周期）⇒ @@M06c@@。建议取 X = 14 天，使多片与 I-18(c) 一致；若要保留“一次重锚即可修复则不退出”，取 X = 54 天并把 I-18(c) 改为相应的上界。落点：§9.6 ALIVE-3、I-18(c)、§11.2 M 行；并在 §8“模型没覆盖的”里去掉“多于两片的接力”一条的相应部分。

### F-2（中）SI 正常窗口结束后 2 天整定期不足，少数派可迫使退出

- **现象**：`S06_si_window_min_d1`、`S07_si_window_min_d1d2`（静态少数）与 `S09t_si_window_b2_text`（无静态对手、两次少数派级收买）：`InvNoExit` 违例。反例 `traces/S07_si_window_min_d1d2.trace.txt`（43 步）：SI 观察 + 暂定共 33 天，第 39 天恢复；当天 D1 的少数届叫停，`observe` 只记暂定；第 40 天 D2 的少数届再发一次新鲜叫停，对手带着它再调一次 `observe`，**覆盖**前一天的暂定刷新并把 `liveProvAt` 重置为当天；第 41 天 `recoveredAt` 已满 2 天、`lastLiveAt` 陈旧 35 天、存活联署因卡住的届早已陈旧 35 天，`enterExit` 成立。
- **前提**：
  - SI 事件走满正常窗口（真实损失的终定路径就是满 30 天）。
  - 有一条链卡住 ≥ 35 天（b / m 届在 `act[0]`，等超龄重锚要 48 天），存活联署因此陈旧。
  - 恢复后的 48 h 内始终有“未满宽限、尚未作废”的少数派叫停在期。作废时延取 RESUME-3 硬上限（接近 24 h，即模型的 `VLAT = 1`）时两次相邻的叫停即可（两域各一届，或同一条链重锚前后的旧届与新届，`S06`）；作废时延为 L 时需要约 48 h ÷ L 次首尾相接的新鲜叫停，目标时延 1 h 下单片做不到。中间只要出现一段无叫停在期的空档，诚实方的 `observe` 就直接刷新 `lastLiveAt`。
- **与文稿的冲突**：A-M1 的目的（正常窗口内不误入退出）、I-30、§8 的 L31“0 退出”。L33 加 2 天整定期时已按最坏作废时延考虑，但假定暂定刷新 24 h 后必被确认，没有计入 `observe` 对未确认暂定值的覆盖（§4.3.3 `observe` 的写法是无条件覆盖）。Python 模型里无许可角色的顺序固定为先 `confirm` 后 `observe`，覆盖不会发生。
- **改法（两种都已验证，`InvNoExit` 无违例）**：
  - 乙（建议）：`observe` 在已有未确认的暂定刷新时**不覆盖**，保留较早的 `(liveProvisional, liveProvAt)`，待它被确认或作废后再记新的（`S06f`、`S07f`、`S09`；另 `A02f`、`M01f` 下最大 `liveAge` 由 5 降到 2）。这恢复了 ④′ 的原意：少数派叫停只要在 24 h 内被作废，就不影响退出时钟。它不会让“冻结而不退出”更容易：v3 文本下对手本来就可以选择不覆盖（`R04`，见 F-5），覆盖只给对手多了一个“迫使退出”的选项。
  - 甲（备选，可与乙并用）：`enterExit` 的时钟 (a) 改为自 `max(lastLiveAt, SI.recoveredAt)` 起算，取代 2 天整定期（`S06r`、`S07r`）。SI 窗口内的时间已由 SI 闸单独限界；SI 永不终定时 `recoveredAt` 不写入，退出路径不变（`S08`）。代价：若 SI 能被反复触发并恢复，退出时钟随之反复重置（模型里 SI 至多一次事件，未覆盖这一点）。
  - 落点：§4.3.3 `observe`（乙）或 `enterExit`（甲）；I-18(b′)；§8 L31 / L33 的说明。

### F-3（中）ALIVE-3 的 SI 原因上界与文稿自述的退出时点不一致

- **现象**：SI 永不终定、无对手：ALIVE-3 按 v3 §9.6 文本（暂定期未满 30 d + 35 d 仍成立）时最大停滞 108 天（`S01`）；按 Python 模型的写法（只在 30 天内成立，`x.t - SI_FROM < PROV_W`）时 73 天（`S02`）。加 D1 少数派为 109 / 74 天（`S03` / `S04`）。
- **原因**：合约闸在暂定满 65 天（约第 68 天）放开，但诚实席按文本一直签到那一天，`lastAliveAt` 还要再陈旧 35 天。§0 第 3 条、§6.1、§11.3 的“暂定期满 30 + 35 天后允许退出”因此实际是约第 103–110 天。
- **改法**：§9.6 ALIVE-3 的 SI 原因上界改为正常窗口本身（`badSince` 未满 72 h；`provisionalSince` 未满 30 d），合约闸不变。这样闸放开时两个时钟都已陈旧 35 天。文稿里“与合约闸同界，否则诚实方会无限期挡住退出”一句相应改写。

### F-4（低）`confirmLive` 窗口与回签的 `issuedAt` 不相容

- **现象**：`N07_lazy_M_confhi6`（`confirmLive` 的调用时机交给对手）：`InvConfirm` 违例；不允许回签（`N07b`）或窗口上界改为 5 天（`N07c`）时无违例。反例 `traces/N07_lazy_M_confhi6.trace.txt`。
- **机理**：M 届在第 s 天叫停并回签 1 天（`until = s + 6 d`），同日 `observe` 记暂定（`liveProvAt = s`）。确认窗口到 `liveProvAt + STOP_TTL − STOP_ISSUE_WINDOW = s + 6 d`，而该叫停恰在 `s + 6 d` 到期，届时 `inEffectSinceMin` 已看不到它，确认成立。§4.3.3 的“当时在期而未作废的叫停在确认窗口内必仍在期”对回签的叫停不成立（连续时间下：`observe` 晚于叫停 δ、回签 1 天，则窗口最后 δ 一段内该叫停已到期）。
- **影响**：只在窗口的前 4–5 天没有任何诚实方调用 `confirmLive` 时可利用；可利用时，不可作废的叫停下取得的刷新被确认，④′ 要堵的“冻结而不退出”重新可达（这一后果按机理推断，对应的 M + 阻断推进的大配置未跑完，见 §8）。
- **改法**：窗口上界改为 `liveProvAt + STOP_TTL − STOP_ISSUE_WINDOW − STOP_GRACE`（5 天）；或判据同时看 `stoodEndedMax ≥ liveProvAt`。

### F-5（披露）I-30 的量化前提：供给率 × 作废时延 < 1

- **供给率**（穷尽结果）：无收买时每条对手链每个重锚周期（48 天）至多 2 次少数派叫停（卡住的旧届一次、重锚写入的新届一次）；k 条对手链 ⇒ 至多 2k 天连续停付（`A01` 2、`A02 / M01` 4、`M03` 6）；每单位收买预算 +1 天（`B01`：预算 k ⇒ k 天）。作废时延按 1 天计时，每次叫停停付一整天；v3 文本下 `lastLiveAt` 的陈旧随之线性增长（最大 `liveAge` = 连续叫停天数 + 1）。
- **极限**（`RelaySupply`：每天都有一次新鲜少数派叫停，且作废时延接近 24 h）：
  - v3 文本，对手每天覆盖暂定刷新（`R01`）：`lastLiveAt` 不再前进；诚实方第 14 天后停签，**第 55 天退出**（`InvNoExit` 违例，`traces/R01_relay_text_noexit.trace.txt`）。v2 §4.5.3 说明 3 的“即使多片同时接力也不受届数影响”在 v3 的暂定刷新下不再成立。
  - v3 文本，对手不覆盖（`R04`），或采用 F-2 的乙式改法（`R02 / R03`）：`lastLiveAt` 保持新鲜、退出不可达，付款被**无限期压住**（`InvStall` 违例，`traces/R04_relay_text_stall.trace.txt`）。v2 的写法在这一极限下也是如此。
- **含义**：“少数派阻不住补给”（I-30；v3 §0 第 1 条）要求（少数派叫停的供给率）×（作废时延）< 1。取 RESUME-3 硬上限（< 24 h）时，无收买的最坏组成下约 24 条链（12 片）即达到 1；取目标时延 1 h 时约 576 条链。这是 v2 起就有的前提，不是 v3 引入的；v3 文本只是在这一极限下另给了对手“迫使退出”的选项。
- **建议**：不改合约。把上述前提写入 I-30、RESUME-3 与 §11.2 m 行的披露，并让 RESUME-3 的硬上限与片数挂钩；“少数派叫停只停本片的叶”这类根治方向交 ES-D3 / D6 评估（余-13）。

### 其它核对（非问题）

- v3 §8 模型 V 第 3 行“持续收买每一届时可把提案拖过 30 天过期”：@@VEXP2@@
- v3 §4.3.3“正常窗口 72 h + 30 d 加 2 d 仍小于 `N_EXIT`”：数值上等于 35 天（§5.3 `N06` 的说明）。

## 8. 局限

- 结论是对 §3 的抽象模型而言。天粒度把一天内的竞态统一判给对手（抢跑），作废时延取硬上限；所以“无违例”偏保守，而 F-2、F-5 的可利用性还取决于真实的作废时延与少数派叫停的供给。
- 届组成是“对手在允许集合内任选”的最坏情形，不带抽样概率；R-19 的频率表、M-3 的退化不在本检查范围。
- §3.1 末列出的未建模部分（按片退出、换库与上限、背离重锚、退出权益）仍以 Python 模型 B / M / X 的结果为准。
- 只可作废区的容量引理、`HardHeadOnly` 与“每天一次叫停”的约简是论证而非机检。
- @@LIMITS@@

<!-- V4-BEGIN -->

---

## 第二轮（v4）：ES-D11-CORE v4 / ES-D3 v6 的 TLA+ 复验

> 任务：T4 形式化验证第二轮 · 2026-11-27 · 只写 `〈模型目录〉/**`（本轮新增全部在 `v4/`），未改设计稿、未改仓库、未派子代理。
> 对象：`〈内部文稿 es-d11-core-v4〉`（§4.10、§9.6、附录 A）、`〈内部文稿 es-d3-v6〉`（§6.3 第 14 / 15 项、§4.3）。信标 v2.2 只读了与桥相接的口径（位 4 / 位 5 只告警），**未建模**。
> 全部数字取自 `v4/results.log` 与 `v4/runs/<名称>/tlc.log`；反例在 `v4/traces/`。第一轮各节（上文 §0–§8）原样保留，凡与本节冲突处以本节为准。
> 运行条件：TLC 2.19（同第一轮的 `tools/tla2tools.jar`）；**全部 JVM 合计 ≤ 16 GiB**（两个大运行各 `-Xmx4g` + 2 GiB 堆外指纹集，另至多一个 `-Xmx1500m` 的小运行；实测驻留合计 12.7–14.3 GiB）；单次运行 `timeout` ≤ 7 100 s；大运行两路串行队列，小运行单路串行。每次运行的标准模块解压目录改到各自的 `runs/<名称>/jtmp`（两个 TLC 同时启动时共用 `/tmp` 会互相覆盖）。
> **CPU 上限（协调方中途下达）**：16:25 起全部运行合计 ≤ 16 个工作线程，18:15 起 ≤ 8 个（`WORKERCAP`、`taskset`，`ParallelGCThreads = 2`）。此前两路大运行各 16–28 线程。受此影响而只有有界结论或未运行的配置列在 R2-6。

### R2-0 结论

**闭合的（全状态空间穷尽、无时间上界；括号内为运行名）**

除第 2 条注明者外，主模型的这些结论是在对手**不**使用“配合轮换 / 配合签存活”两个新选项时得到的；打开后的较大配置未跑完（R2-6）。

1. **F-1…F-4 的 v3 反例在 v4 规则下全部无违例，对应开关退回 v3 即重现**（R2-4.0 对照表）：F-1 三片 / 四片 M 届最大停滞 54 天、退出可达（`G2_M05`、`G2_M05s4`）；F-2 SI 正常窗口 + 少数派不退出（`G1_S06 / S07 / S09`）；F-3 SI 永不终定 73 天（`G1_S01`）；F-4 确认窗 5 天下 `InvConfirm` 成立（`G1_N07`）。
2. **ALIVE-2 双时钟 / ALIVE-3 上界**：3–4 片下 M 届（含攻击者成员配合签存活）≤ 54 天，适应性收买一届 M 为 55 天；被冻结的片在其它片保持新鲜时约第 53 天按片退出，被俘获域照签存活时亦然（`G2_E2`、`G2_E1b*`）；“只读全局时钟”“只读 `provenAt[s]`”“ALIVE-3 无上界”三个变异体各被查出。
3. **M-4 / L-2 否决规则**：V1–V4 与“可撤销窗 ≥ 1 天”成立；v3 的两处原问题各被查出；M-4 的成立依赖 D2-5(c) 把卡住届的作废义务延到届龄 ≥ 47 天（v4 文本为 51 + 7 天，够）。
4. **`genesisOnly` 按在任名单 + 成形下限 59**：CRV 从不拒收 NiuMeta 侧上任的届，`InvFloor` 与各闩成立；按合格集定义、或成形下限仍为 21，各被查出（`H1_*`）。
5. **`ForceQueue` 灌不出退出**：入队 8 条 / 以太坊块、消费 16 条 / NiuMeta 块时每块清空可见队列（`F1_*`）；在场的诚实链被灌到合约上限的 4 倍也不逾期，5 倍起一个灌队者即可迫退（`Q4_*`），`FQ_MAX_PER_BLOCK` 是承重常量。
6. **DRIP / CENSOR**：v3 规则与“只有判据 L”下链活而审查不闭合；加判据 Q 后闭合——任一请求在 62.5 天内进入已成熟状态，否则退出（`Q2_Q_D1`、`Q3_Q_D2`、L 与 Q 同开的 `Q7_LQ_D1`：80 683 709 个不同状态）。D4-9(b) 是承重的一处，去掉它在“D2 被俘获 + D1 少数审查”下被查出。
7. **上轮未完的 M02**：两片四链全少数派，全空间穷尽（56 495 101 个不同状态），不退出、最大停滞 8 天。
8. **L-4 自撤对 M 级届**：最大停滞仍为 54 天（退出照常可达），最长“停后恢复”多 1 天；自撤不封禁被查出。但自撤让 M 届绕过 `LIVE_STREAK`（G-8），诚实一侧又可被阻断（G-3）——L-4 的现写法两头都有问题。

**仅有界 / 未运行的**（详见 R2-6）：`P_A10`（M + 扣住已证状态，自创世起 58 天内无违例）、`P_A11`（A 类，24 天内）；“攻击者成员配合轮换”的两链及以上配置（`G5_A02c`、`G1_S06c`、`V4_2_live_b0_coop`）；`P_A05`、三片预算 4 的 `P_B05`、活性模式 `L03` 未运行（`L02` 已闭合）。

**新发现（R2-5；无盗取、多付、改去向类问题）**

| # | 级别 | 内容 | 建议 | 须裁定 |
|---|---|---|---|---|
| G-1 | 中 / 低 | 两个容量引理不成立：超龄重锚写入届龄 ≥ 22 天的头记录并当日追赶轮换时，只可作废区 4 格会挤出在期叫停；届龄 26 天的边界上 `vetoTab` 可达 6 个有效格 | 甲：`VO_SLOTS = 5`、`VETO_SLOTS = 6`；乙：保留并把满格 / 挤出写成回退 | 是（合约常量） |
| G-2 | 中 | m 届攻击者配合签轮换时，少数派叫停供给率为每链每周 1 次（第一轮：每 48 天 2 次）；I-30 的触及点由约 12 片变为约 4 片，RESUME-3 公式按同样余量应为 `min(24 h, 42 h / S)` | 改数值与文字，不改合约 | 是（节点规则数值） |
| G-3 | 中 | L-4 的 `R == stopSet` 可被同届任一攻击者“并入签名集合”阻断，诚实叫停的约 13 天停滞杠杆仍在 | 自撤条件改为“`R ⊆ stopSet` 且撤回后剩余签名人数 < `T_stop`”（已验证） | 是（合约） |
| G-4 | 披露 | L + Q 之后仍可“停约 55 天、服务数天”循环而不退出；强制请求最坏约 62.5 天成熟 | 改 I-18(e) 与第 15 项说明 6 的两分法措辞 | 否 |
| G-5 | 订正 | 第 14 项“至多混入一段”只对一次性倒填成立；有锚定时签出 ⇒ 7 天内 ≥ 4 个半天真实出块 | 改 D3 v6 §6.3 说明 4 与 §20 | 否 |
| G-6 | 量化 | 停链期间被持续灌队时，不误入退出的可容忍停链由约 31.5 天降到 28 天；证明者断供的退出边界 | 补披露 | 否 |
| G-7 | 低 | “至多 54 天”在收买场景为 55 天；`confirmLive` 到点提交成为承重节点规则 | 改数值；保留门禁负例 | 否 |
| G-8 | 中 | 自撤把“已站满 24 h”的叫停也整段抹掉：M 届可停到退出线当天再撤，`LIVE_STREAK` 不起算，反复冻结更密 | 已满宽限的自撤按“此刻结束”处理、保留 72 h / 7 天尾巴（见 G-8 表） | 是（合约） |

### R2-1 文件清单（`v4/`）

| 文件 | 内容 |
|---|---|
| `CoreV4.tla` | 主规约（接 `../CoreV3.tla`，同一时间抽象：一步一天、相对量饱和、无时间上界）。v4 的每条改动都有开关，可逐条退回 v3 文本作负控 |
| `CoreV4Veto.tla` | 否决 / 作废 / 撤销 / 执行竞速（接 `../CoreV3Veto.tla`）：M-4、L-2 龄限与有效期，自撤进共用封禁表，新增“卡住的超龄链 + 旧钥”场景 |
| `CoreV4VetoCap.tla` | 两个容量引理：`vetoTab` 每链 5 格（§4.5.3 说明 13）与只可作废区 4 格（说明 4） |
| `CoreV4Latch.tla` | `genesisOnly` 按在任名单 + D3 v6 成形下限 59 的闩模型（H-4） |
| `CoreV4LQ.tla` | 链“活而审查”（CENSOR）与滴灌（DRIP）：判据 L（D3 第 14 项）、判据 Q（第 15 项 + `ForceQueue` + D4-9）；一步 12 h |
| `CoreV4L.tla` | 第 14 项单独：有 / 无首见锚定时“签出 ⇒ 窗口内真实在场”的下界 |
| `CoreV4FQ.tla` | `ForceQueue` 的“诚实链恒追得上”算术引理；一步 6 s |
| `CoreV4Wd.tla` | 诚实叫停的自撤（L-4）：`R == stopSet` 规则、两个对照规则 |
| `mk4.py` / `run4.sh` / `batch4.sh` | 主规约的模型生成、运行、批量（`mk4.py` 的默认值即 v4 规则；参数 `v3` 一次退回 v3 文本） |
| `mkv4.py` / `vbatch4.sh` | 否决模型 |
| `gen.sh` | 其余小模块的通用运行脚本 |
| `small_queue.sh`、`lists/*.txt` | 串行队列与各批清单（名称；方式；参数），可原样重跑 |
| `summ4.py`、`build_readme4.py`、`README_v4.head.md`、`parts/*.md` | 结果转表与本节的生成（`README_v4.md` 为生成物，并拼入上级 `README.md`） |
| `trace4.py`、`collect4.sh`、`fixpartial.py`、`WORKERCAP` | 反例压缩与收集；把手动停止的运行改写成表格可读的结果行；每次运行的工作线程上限 |
| `results.log` | 每次运行一行 |
| `traces/` | 新违例与负控的反例（TLC 原始输出与压缩版） |

### R2-2 规约相对第一轮的改动

**(1) v4 规则与对应开关（`CoreV4.tla`；括号内为退回 v3 文本的取值）**

| v4 改动（§4.10 / §9.6） | 规约中的写法 | 开关 |
|---|---|---|
| `observe` 不覆盖未决暂定 | 暂定分支仅在无未决暂定、或其龄 > `ConfHi` 时记录；未被确认的暂定在龄 > `ConfHi` 时失效（v3 模型在龄 = `ConfHi` 当天即丢弃） | `obsoverwrite=FALSE`（`TRUE`） |
| 确认窗上界 5 d | `ConfHi = 5` | `confhi=5`（`6`） |
| `resume` 自撤分支 | 对手每天可撤回任意若干个“已生效 ≥ 1 天”的自有叫停（届项与只可作废区）：抹去、不入历史（不触发 72 h 与 7 天两个尾巴）、该届封禁 | `selfwd=TRUE`（`FALSE`）；变异体 `WD_NOBAN` |
| ALIVE-2 按链、两钟取或 | 链 `(s, ·)` 的诚实席仅在 `liveAge ≤ 14 ∧ pvAge[s] ≤ 14` 时签 | `alive2=both`（`global`；`shard` = 复审原文只看 `provenAt[s]`） |
| ALIVE-3 (ii) 上界 14 d | 待生效超龄重锚这一原因仅在两钟都 ≤ 14 天时成立 | `alive3recap=14`（`0` = 无上界） |
| ALIVE-3 (i) SI 原因止于正常窗口 | `Alive3SI = "window"` | `alive3si=window`（`gate`） |
| 按片状态与按片退出（§4.5.6） | 每片 `pvAge[s]`（= `now − provenAt[s]`，`observeShard` 及时）、`shAl[s]`（`now − aliveAt[s]`）、`shEx[s]`；两信号各陈旧 28 天 + arm 7 天即退出，同日全部片都满足时留一片；退出片两条链当日末退役 | `shardexit=TRUE`；`halt=s1,…` 指定对手可逐日扣住其已证状态推进的片 |

**(2) 第一轮模型没有、本轮补上的对手选项**

- **`cooprot`：m / M 届的攻击者成员配合签轮换。** `rotate` 只要 `act[0]` 凑够动作门限；m 届（攻击者 44–64 / 129）里诚实席 65–85 < 99，自己签不出，但加上攻击者的签名就够。第一轮的抽象 A-3 把 m / M 届一律当作“卡在 `act[0]` 直到 48 天后重锚”，于是得出“每条对手链每 48 天至多 2 次少数派叫停”。配合轮换时每条链**每周**都有一届新的 m 届入环（见 R2-5 G-2）。
- **`coopalive`：m / M 届的攻击者成员在诚实席照规则签时配合签存活联署**（第一轮：这类届从不签）。A 型届是否签仍由对手逐日选择。两项都是对手的可选项，关掉即回到第一轮的行为。
- **逐片扣住已证状态**（`halt`，取代第一轮的全局 `CanHalt`）。

**(3) 幽灵量 `badConf`（I-18(b′)）的口径随自撤改写。** 第一轮：记录暂定时有不可作废叫停在期，且该暂定后来被确认。v4 下 M 届可以自撤，撤回后确认是合法的（确认时刻确实可付款）。本轮口径：记录暂定时在期的某个叫停**未被抹去而自然到期**，其后该暂定被确认。仍在期的由合约自己的判据挡住；这个幽灵量专查 F-4 一类“自然到期后再确认”。

**(4) 新增度量。** `maxrec`：以付款结束（未退出）的最长停付；`InvDuty`：两次 ≥ `reclen` 天的“停后恢复”之间付款日 ≤ `svcmax`；`InvRate`：连续 `rateweeks` 个届周每周都有停付日；`InvShardStall`：某片“既未按片退出、全局也未退出”的连续停付。

**(5) 性能。** TLC 在枚举后继时不缓存 `LET` 定义、只缓存算子实参；第一版 `CoreV4.tla` 把当日的环与存活联署写成 `LET`，两片四条对手链时每分钟只有 64 万状态。改成逐级以实参下传（`Stage2 / Stage3 / Fin1…Fin5`）后与第一轮同量级。语义不变：`G0_*` 九项用 v3 开关重跑，状态数与第一轮 `results.log` 逐项相同（R2-4.0）。

**(6) 没有建模的（与第一轮相同者不重复）：** 信标各支；换库 / 上限的 `pendingHot` 闸与 `executeCap` 的过期上界（否决模型里时间锁与过期同构，未单列 `executeCap`）；背离重锚；`ForceQueue` 的载荷内容、多片统一序列；第 14 项的 `G = 600 s` 以下的块间隔（`CoreV4L / LQ` 以 12 h 为一步）；D3 v6 的抽签与种子。

### R2-3 性质（第一轮 §4 之外新增的）

| 名称 | 定义 | 模块 |
|---|---|---|
| `InvShardStall` | 每片 `stallS[s] ≤ StallMax`：没有“既未按片退出、全局也未退出”而连续停付的片 | `CoreV4` |
| `InvNoShardExit` / `ShardExitLatch` | 可达性探针（违例 = 按片退出可达）/ `shardExited` 不可逆 | `CoreV4` |
| `InvConfirm`（改写） | 记录暂定时在期的叫停未被抹去而自然到期后，该暂定不被确认 | `CoreV4` |
| `InvDuty`、`InvRate` | 反复长冻结、每周停付的见证探针（R2-2 (4)） | `CoreV4` |
| `InvCancelWin` | 未被作废而失效的否决，失效前至少在相邻两个日点上“有效且可撤销”（I-14c(e)） | `CoreV4Veto` |
| `InvCap`、`InvVo` | 同时有效的否决格 ≤ `Slots`；被挤出只可作废区的项没有在期叫停 | `CoreV4VetoCap` |
| `InvNoReject`、`InvWindow` | CRV 不拒收 NiuMeta 侧上任的届；`windowClosed` 恰在首份混合名单上任时置位 | `CoreV4Latch` |
| `InvServe` | 最老的未成熟请求的龄 ≤ `WaitMax`，或已退出 | `CoreV4LQ` |
| `InvL`、`InvResume` | 第 14 项签出 ⇒ 窗口内真实出块步数 ≥ `RealMin`；连续在场 3.5 天必 Pass | `CoreV4L` |
| `InvEmpty`、`InvBound`、`InvFQ` | 每个 NiuMeta 块后可见队列为空；积压有界；诚实链不逾期 | `CoreV4FQ`、`CoreV4LQ` |
| `InvBrake`、`InvRelease` | 条件成立时攻击者抹不掉诚实叫停；条件消失两天后叫停不再在期 | `CoreV4Wd` |

### R2-4 逐项结果

列说明（主模型的表）：“最大停滞 / 最大 liveAge”同第一轮；“最长停后恢复” = 以付款结束而未退出的最长停付天数（`maxrec`）；“按片最大停滞” = 各片 `stallS` 的最大值。带“≥”者为运行在首个违例处停止或未跑完时已见的值。全部为 BFS；“未跑完”的行在“BFS 深度”列给出已穷尽的层数（即自创世起该天数以内的全部行为）。

#### R2-4.0 移植核对与负控的保留（v3 违例场景在 v4 应消失）

`CoreV4.tla` 把全部 v4 开关退回 v3 文本（`mk4.py … v3`）后，与第一轮 `results.log` 逐项对照：

| 运行 | 参数（其余为 v4 默认） | 性质 | 结果 | 最大停滞（天） | 最大 liveAge | 最长“停后恢复” | 按片最大停滞 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|---|---|
| G0_A02_v3_recheck | `v3 adv=s1:1,s1:2 d1=h,m d2=h,m` | InvStall,InvConfirm,InvNoExit | 无违例 | 4 | 5 | 4 | 4 | 136759 / 35701 | 105 | 6s |
| G0_A03_v3 | `v3 adv=s1:1 d1=h,m,M` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 53 | 54 | 3207939 / 1065474 | 105 | 90s |
| G0_B05n_v3 | `v3 shards=3 budget=2 bribeto=M sym=s1,s2,s3` | InvNoExit | 无违例 | 58 | 35 | 58 | 58 | 882917 / 348824 | 64 | 66s |
| G0_M05_v3 | `v3 shards=3 adv=s1:1 d1=h,M` | InvStall,InvConfirm ; ExitLatch | **InvStall 违例** | ≥119 | ≥35 | ≥119 | ≥119 | 3611961 / 1280266 | 130 | 196s |
| G0_M06_v3 | `v3 shards=3 adv=s1:1 d1=h,M alive3recap=14` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 53 | 54 | 3560374 / 1225604 | 106 | 215s |
| G0_N07_v3 | `v3 adv=s1:1 d1=h,M mut=LAZY_CONFIRM` | InvConfirm | **InvConfirm 违例** | ≥9 | ≥10 | ≥0 | ≥9 | 2356 / 490 | 20 | 2s |
| G0_N07c_v3 | `v3 adv=s1:1 d1=h,M mut=LAZY_CONFIRM confhi=5` | InvConfirm | 无违例 | 54 | 35 | 53 | 54 | 6839701 / 2101040 | 105 | 163s |
| G0_R01_v3 | `v3 relay=TRUE` | InvNoExit | **InvNoExit 违例** | ≥55 | ≥35 | ≥54 | ≥55 | 37396 / 9665 | 59 | 3s |
| G0_S01_v3 | `v3 simode=forever` | InvStall,InvConfirm ; ExitLatch | 无违例 | 108 | 35 | 0 | 108 | 794 / 778 | 112 | 2s |
| G0_S06_v3 | `v3 simode=window adv=s1:1 d1=h,m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | **InvNoExit 违例** | ≥35 | ≥35 | ≥35 | ≥35 | 32070 / 10120 | 61 | 3s |
| G0_S06f_v3 | `v3 simode=window adv=s1:1 d1=h,m obsoverwrite=FALSE` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 35 | 35 | 35 | 35 | 84306 / 28905 | 105 | 4s |

状态数与结论与第一轮逐项相同（`A02` 136 759 / 35 701（`G0_A02_v3_recheck`，取自规约最后一次改动之后）、`A03` 3 207 939 / 1 065 474、`S06f` 84 306 / 28 905、`N07c` 6 839 701 / 2 101 040、`M06` 3 560 374 / 1 225 604、`S01` 794 / 778、`B05n` 882 917 / 348 824；`S06`、`N07`、`M05`、`R01` 四个违例重现，违例前的状态数因多线程调度略有出入）。即 F-1…F-4 的 v3 反例在本规约里仍可复现，下文 v4 规则下的“无违例”不是移植丢了行为。

F-1…F-4 的 v3 反例场景在 v4 规则下的结果（详见各小节）：

| v3 反例 | v4 规则下 | 把对应开关退回 v3 |
|---|---|---|
| F-1 `M05`（三片 M 届冻结不退出） | `G2_M05_ms3_M_d1`：见 R2-4.2 | `G2_M05n_…_recap0`：`InvStall` 违例 |
| F-2 `S06 / S07 / S09t`（SI 窗口后少数派迫退） | `G1_S06 / S07 / S09`：见 R2-4.1 | `G1_S06n / S07n / S09n`（`obsoverwrite=TRUE`）：`InvNoExit` 违例 |
| F-3 `S01`（SI 永不终定 108 天） | `G1_S01_si_forever`：见 R2-4.1 | `G1_S01n_…_gate`：停滞 > 100 天 |
| F-4 `N07`（回签 + 6 天确认窗） | `G1_N07_lazy_M_confhi5`：见 R2-4.1 | `G1_N07n_…_confhi6`：`InvConfirm` 违例 |
| F-5 `R01`（接力极限下第 55 天迫退） | `G1_R01_relay_noexit`：见 R2-4.1 | `G1_R01n_…_OVW`：`InvNoExit` 违例 |

#### R2-4.1 第 1 项：F-2 / F-4 修复（S06 / S07 / S09、N07、R01–R04）

**方式**：`CoreV4.tla`，v4 默认规则，单片，全空间穷尽、无时间上界；带 `n` 后缀的是把相应开关退回 v3 的负控。

| 运行 | 参数（其余为 v4 默认） | 性质 | 结果 | 最大停滞（天） | 最大 liveAge | 最长“停后恢复” | 按片最大停滞 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|---|---|
| G1_A00_none | `-` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 0 | 1 | 0 | 0 | 9 / 8 | 8 | 1s |
| G1_A01_min_d1 | `adv=s1:1 d1=h,m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 2 | 2 | 2 | 2 | 719 / 424 | 105 | 2s |
| G1_A02_min_d1d2 | `adv=s1:1,s1:2 d1=h,m d2=h,m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 4 | 2 | 4 | 4 | 68517 / 29741 | 105 | 8s |
| G1_A07_nmdeath | `nmdeath=TRUE` | InvStall,InvConfirm ; ExitLatch | 无违例 | 40 | 35 | 0 | 40 | 320 / 303 | 42 | 1s |
| G1_A08b_min_d1d2_vlat2 | `adv=s1:1,s1:2 d1=h,m d2=h,m vlat=2` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 8 | 9 | 8 | 8 | 997445 / 176647 | 105 | 52s |
| G1_N02_L22_free | `adv=s1:1 d1=h,m mut=FREE_UNTIL stallcap=101 stallmax=100` | InvStall | **InvStall 违例** | ≥100 | ≥2 | ≥100 | ≥100 | 153115 / 66496 | 112 | 8s |
| G1_N03_M_GRACE_IMMEDIATE | `adv=s1:1 d1=h,M mut=GRACE_IMMEDIATE` | InvConfirm | **InvConfirm 违例** | ≥0 | ≥1 | ≥0 | ≥0 | 22 / 21 | 15 | 1s |
| G1_N04_si_unbounded | `simode=forever mut=SI_UNBOUNDED` | InvStall | **InvStall 违例** | ≥119 | ≥35 | ≥0 | ≥119 | 880 / 878 | 127 | 2s |
| G1_N05_si_norecw_min_d1 | `simode=window adv=s1:1 d1=h,m mut=NO_RECOVER_W` | InvNoExit | **InvNoExit 违例** | ≥34 | ≥35 | ≥34 | ≥34 | 16920 / 6134 | 45 | 2s |
| G1_N07_lazy_M_confhi5 | `adv=s1:1 d1=h,M mut=LAZY_CONFIRM` | InvConfirm,InvStall ; ExitLatch | 无违例 | 54 | 35 | 54 | 54 | 10670601 / 2366627 | 105 | 547s |
| G1_N07m_lazy_min_d1d2 | `adv=s1:1,s1:2 d1=h,m d2=h,m mut=LAZY_CONFIRM` | InvConfirm,InvStall,InvNoExit | 无违例 | 4 | 5 | 4 | 4 | 408841 / 106802 | 105 | 45s |
| G1_N07n_lazy_M_confhi6 | `adv=s1:1 d1=h,M mut=LAZY_CONFIRM confhi=6` | InvConfirm | **InvConfirm 违例** | ≥9 | ≥10 | ≥8 | ≥9 | 2037 / 544 | 20 | 3s |
| G1_R01_relay_noexit | `relay=TRUE` | InvNoExit,InvConfirm | 无违例 | 120 | 2 | 120 | 120 | 1699 / 849 | 133 | 2s |
| G1_R01n_relay_noexit_OVW | `relay=TRUE obsoverwrite=TRUE` | InvNoExit | **InvNoExit 违例** | ≥54 | ≥35 | ≥53 | ≥54 | 37108 / 9590 | 58 | 7s |
| G1_R03_relay_stall | `relay=TRUE` | InvStall | **InvStall 违例** | ≥119 | ≥2 | ≥119 | ≥119 | 1677 / 845 | 127 | 2s |
| G1_R05_relay_lazy | `relay=TRUE mut=LAZY_CONFIRM` | InvNoExit | **InvNoExit 违例** | ≥52 | ≥35 | ≥51 | ≥52 | 158793 / 41124 | 57 | 28s |
| G1_S01_si_forever | `simode=forever` | InvStall,InvConfirm ; ExitLatch | 无违例 | 73 | 35 | 0 | 73 | 551 / 534 | 77 | 1s |
| G1_S01n_si_forever_gate | `simode=forever alive3si=gate stallmax=100` | InvStall | **InvStall 违例** | ≥100 | ≥35 | ≥0 | ≥100 | 750 / 748 | 108 | 1s |
| G1_S03_si_forever_min_d1 | `simode=forever adv=s1:1 d1=h,m` | InvStall,InvConfirm ; ExitLatch | 无违例 | 74 | 35 | 2 | 74 | 124270 / 53573 | 126 | 6s |
| G1_S05_si_window_none | `simode=window` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 33 | 34 | 33 | 33 | 560 / 287 | 41 | 1s |
| G1_S06_si_window_min_d1 | `simode=window adv=s1:1 d1=h,m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 35 | 35 | 35 | 35 | 84306 / 28905 | 105 | 4s |
| G1_S06c_si_window_min_d1_coop | `simode=window adv=s1:1 d1=h,m cooprot=TRUE coopalive=TRUE` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 未跑完（已探索部分无违例） | ≥37 | ≥35 | ≥36 | ≥37 | 5675121 / 767853 | 39 | 202s |
| G1_S06n_si_window_min_d1_OVW | `simode=window adv=s1:1 d1=h,m obsoverwrite=TRUE` | InvNoExit | **InvNoExit 违例** | ≥35 | ≥35 | ≥35 | ≥35 | 31800 / 10035 | 61 | 3s |
| G1_S06v_si_window_min_d1_vlat2 | `simode=window adv=s1:1 d1=h,m vlat=2` | InvNoExit | **InvNoExit 违例** | ≥35 | ≥35 | ≥35 | ≥35 | 89977 / 20227 | 44 | 8s |
| G1_S07_si_window_min_d1d2 | `simode=window adv=s1:1,s1:2 d1=h,m d2=h,m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 37 | 35 | 37 | 37 | 10124208 / 2739392 | 105 | 360s |
| G1_S07n_si_window_min_d1d2_OVW | `simode=window adv=s1:1,s1:2 d1=h,m d2=h,m obsoverwrite=TRUE` | InvNoExit | **InvNoExit 违例** | ≥35 | ≥35 | ≥35 | ≥35 | 491475 / 121298 | 43 | 31s |
| G1_S09_si_window_b2 | `simode=window budget=2 bribeto=m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 35 | 35 | 35 | 35 | 3443582 / 840633 | 98 | 226s |
| G1_S09n_si_window_b2_OVW | `simode=window budget=2 bribeto=m obsoverwrite=TRUE` | InvNoExit | **InvNoExit 违例** | ≥35 | ≥35 | ≥35 | ≥35 | 2971266 / 592174 | 39 | 195s |

- **F-2 闭合**：SI 正常窗口（72 h + 30 d）+ 届内少数派：D1 少数（`G1_S06`）、两域少数（`G1_S07`，2 739 392 个不同状态）、无静态对手两次少数派级收买（`G1_S09`）下 `InvNoExit` 均无违例，最大停滞 35 / 37 / 35 天（即 SI 窗口本身）。三项的负控（`obsoverwrite=TRUE`）各自重现第一轮的迫退反例。
- **F-4 闭合**：`confirmLive` 的调用时机交给对手、允许回签（`G1_N07_lazy_M_confhi5`，M 届并可自撤）：`InvConfirm` 无违例；确认窗退回 6 天（`G1_N07n`）即被查出。两域少数派 + 对手控制确认时机（`G1_N07m`）：不退出，停滞 ≤ 4 天。`GRACE_IMMEDIATE`（v2 的 `observe`）仍被查出（`G1_N03`）。
- **F-3**：SI 永不终定时最大停滞 73 天（`G1_S01_si_forever`；加 D1 少数派 74 天，`G1_S03`），不再是 108 天；ALIVE-3 的 SI 原因退回“与合约闸同界”即超过 100 天（`G1_S01n`）。
- **F-5 / R01–R04**：每天一次新鲜少数派叫停（`relay`）、作废时延取 24 h 硬上限：
  - v4 下 `lastLiveAt` 的陈旧不超过 2 天，**退出不可达**（`G1_R01_relay_noexit`）；v3 的覆盖语义下第 54–55 天迫退（`G1_R01n`）。
  - 付款仍被无限期压住（`G1_R03_relay_stall`，`InvStall` 违例）。这是 I-30 已写明的量化前提“供给率 × 作废时延 < 1”之外的情形，不是新违例；供给率的数值见 R2-5 **G-2**。
  - 再叠加“`confirmLive` 无人到点提交”（`G1_R05_relay_lazy`）：未决暂定挡住其后 5 天内的新暂定，`lastLiveAt` 不再前进，约第 52 天退出。它同时需要接力供给 ≥ 每天一次与全体提交者缺席，两者都在前提之外；它说明 v4 的“不覆盖”把 M-3(c)“`confirmLive` 到点即提交”变成了承重的节点规则（门禁负例须保留）。
- 其余回归：无对手、D1 少数、两域少数（停滞 0 / 2 / 4 天，`liveAge` ≤ 2）、作废时延 2 天的两域少数（`G1_A08b`，停滞 8 天、不退出）、NiuMeta 停摆（40 天退出）与第一轮一致；`FREE_UNTIL`、`SI_UNBOUNDED`、`NO_RECOVER_W` 三个旧变异体仍被查出。
- **前提之外的对照**：`G1_S06v`（SI 窗口 + 少数派 + 作废时延 2 天）有退出。作废时延超过 `STOP_GRACE` 本就在 I-30 的前提之外（第一轮 `N06df` 同）；列出它是为了说明 F-2 的闭合依赖 RESUME-3 的硬上限 < 24 h。
- 未跑完：`G1_S06c`（同 `S06`，另允许攻击者成员配合轮换与配合签存活）在 6 核槽内 5 分钟只到 BFS 第 39 层，已探索部分无违例，已见最大停滞 37 天。

#### R2-4.2 第 2 项：ALIVE-2 双时钟 14 d、ALIVE-3 上界在 3–4 片下（含被俘获域持续签 ALIVE：M05 / B05）

**方式**：主模型，2–4 片，全空间穷尽、无时间上界。`shardexit=TRUE` 的各行启用按片状态与按片退出；`halt=s1` 表示对手可逐日扣住片 1 的已证状态推进；`advalive=s1:1` 表示片 1 的 D1 链是否签存活完全由对手决定（被俘获到动作门限的域，只建它的存活签名、不建它的叫停）；`coopalive=TRUE` 表示 m / M 届的攻击者成员在诚实席签时配合签。`sym` 只用于地位相同的片。

| 运行 | 参数（其余为 v4 默认） | 性质 | 结果 | 最大停滞（天） | 最大 liveAge | 最长“停后恢复” | 按片最大停滞 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|---|---|
| G2_B05_ad3_M_b2 | `shards=3 budget=2 bribeto=M sym=s1,s2,s3` | InvStall,InvConfirm ; ExitLatch | 无违例 | 55 | 35 | 54 | 55 | 1255076 / 393572 | 64 | 90s |
| G2_B05n_ad3_M_b2_recap0_noexit | `shards=3 budget=2 bribeto=M sym=s1,s2,s3 alive3recap=0` | InvNoExit | 无违例 | 58 | 35 | 58 | 58 | 1190861 / 368734 | 64 | 81s |
| G2_B05x_ad3_M_b2_exitreach | `shards=3 budget=2 bribeto=M sym=s1,s2,s3` | InvNoExit | **InvNoExit 违例** | ≥55 | ≥35 | ≥54 | ≥55 | 1253881 / 393103 | 58 | 90s |
| G2_E1b_ms3_halt_advalive | `shards=3 halt=s1 advalive=s1:1 shardexit=TRUE` | InvShardStall,InvStall,InvConfirm,InvNoExit ; ExitLatch,ShardExitLatch | 无违例 | 0 | 1 | 0 | 53 | 1608 / 407 | 63 | 2s |
| G2_E1bd_ms3_halt_advalive2 | `shards=3 halt=s1 advalive=s1:1,s1:2 shardexit=TRUE` | InvShardStall | **InvShardStall 违例** | ≥0 | ≥1 | ≥0 | ≥119 | 30480 / 3861 | 124 | 4s |
| G2_E1bn_ms3_halt_advalive_alive2global | `shards=3 halt=s1 advalive=s1:1 shardexit=TRUE alive2=global` | InvShardStall | **InvShardStall 违例** | ≥0 | ≥1 | ≥0 | ≥119 | 3365 / 850 | 127 | 2s |
| G2_E1bx_ms3_halt_advalive_reach | `shards=3 halt=s1 advalive=s1:1 shardexit=TRUE` | InvNoShardExit | **InvNoShardExit 违例** | ≥0 | ≥1 | ≥0 | ≥53 | 1599 / 401 | 57 | 2s |
| G2_E2_ms3_h_halt_shardexit | `shards=3 halt=s1 shardexit=TRUE` | InvShardStall,InvStall,InvNoExit ; ExitLatch,ShardExitLatch | 无违例 | 0 | 1 | 0 | 53 | 808 / 407 | 63 | 2s |
| G2_E2n_ms3_h_halt_alive2global | `shards=3 halt=s1 shardexit=TRUE alive2=global` | InvShardStall | **InvShardStall 违例** | ≥0 | ≥1 | ≥0 | ≥119 | 1691 / 852 | 129 | 2s |
| G2_E4b_ms2_halt_advalive | `shards=2 halt=s1 advalive=s1:1 shardexit=TRUE` | InvShardStall,InvStall,InvNoExit ; ExitLatch | 无违例 | 0 | 1 | 0 | 53 | 1609 / 408 | 64 | 1s |
| G2_K1_ss_M_coopalive_both | `adv=s1:1 d1=h,M coopalive=TRUE` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 54 | 54 | 25509603 / 3344739 | 105 | 595s |
| G2_K1n_ss_M_coopalive_shardonly | `adv=s1:1 d1=h,M coopalive=TRUE alive2=shard stallcap=61 stallmax=60` | InvStall | **InvStall 违例** | ≥60 | ≥35 | ≥60 | ≥60 | 15485981 / 1959250 | 71 | 289s |
| G2_M05_ms3_M_d1 | `shards=3 adv=s1:1 d1=h,M stallmax=54` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 54 | 54 | 5199160 / 1336597 | 106 | 321s |
| G2_M05a_ms3_A_d1 | `shards=3 adv=s1:1 d1=h,A` | InvStall,InvConfirm ; ExitLatch | 未跑完（已探索部分无违例） | ≥20 | ≥21 | ≥19 | ≥20 | 11258505 / 579289 | 32 | 462s |
| G2_M05c_ms3_M_d1_coopalive | `shards=3 adv=s1:1 d1=h,M coopalive=TRUE` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 54 | 54 | 10226085 / 1336597 | 106 | 461s |
| G2_M05n_ms3_M_d1_recap0 | `shards=3 adv=s1:1 d1=h,M alive3recap=0` | InvStall | **InvStall 违例** | ≥119 | ≥35 | ≥119 | ≥119 | 5268858 / 1391019 | 130 | 314s |
| G2_M05s4_ms4_M_d1 | `shards=4 adv=s1:1 d1=h,M sym=s2,s3,s4 stallmax=54` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 54 | 54 | 5199160 / 1336597 | 106 | 406s |

**(a) F-1 的场景（M05 / B05）**
- 三片、片 1 的 D1 每届 ∈ {h, M}（`G2_M05_ms3_M_d1`，1 336 597 个不同状态）：`InvStall` 以 **54 天**为界无违例，退出可达；第一轮同一场景停滞 ≥ 120 天不退出。四片相同（`G2_M05s4`，其余三片按对称性约简）。把 ALIVE-3 (ii) 的上界去掉（`G2_M05n`，`alive3recap=0`）即重现第一轮的冻结。
- M 届的攻击者成员**配合签存活**（`G2_M05c`）：仍 ≤ 54 天。原因：他们只能在诚实席照规则签的那些天“凑数”，而诚实席在 `lastLiveAt` 陈旧 14 天后停签。
- 适应性收买一届 M（`G2_B05_ad3_M_b2`，三片对称）：最大停滞 **55 天**，退出可达（`G2_B05x`，`InvNoExit` 违例即可达性见证）；去掉上界时退出不可达（`G2_B05n`）。55 天比文稿的“至多 54 天”多 1 天（收买时点相对周界的最坏对齐；第一轮 `B05_ad3_M_b2_recap14` 已是 55）。建议 I-18(c)、I-19、§11.2 的上界写“至多 55 天”，或注明 54 天是静态组成下的数。
- 片 1 的 D1 每届为 A 类（会叫停、会自撤、自行决定是否签存活，`G2_M05a_ms3_A_d1`）：在 6 核槽内未跑完（BFS 第 32 层、58 万个不同状态，已探索部分无违例）。

**(b) M-1：被冻结的片在其它片保持新鲜时能否按片退出**
- 片 1 的已证状态被扣住、该片两条链都诚实（`G2_E2_ms3_h_halt_shardexit`）：片 1 在停滞约 53 天时**按片退出**（`InvShardStall` 无违例，按片最大停滞 53 天），全局时钟与其它片不受影响（全局停滞 0、`InvNoExit` 无违例）。ALIVE-2 退回只读全局 `lastLiveAt`（`G2_E2n`）：片 1 **永久冻结而不退出**（`InvShardStall` 违例），即复审 v4 M-1。
- **被俘获域持续签 ALIVE**（片 1 的 D1 存活签名由对手任意决定，`advalive=s1:1`）：三片（`G2_E1b`）与两片（`G2_E4b`）下 `InvShardStall` 无违例，片 1 最迟在停滞 53 天时按片退出（可达性见证 `G2_E1bx`），全局不退出、其它片照常付款。按片退出须两条链的存活都陈旧；被俘获的一条照签时，另一条诚实链在 `provenAt[s]` 陈旧 14 天后停签，`aliveAt[s]` 仍随之陈旧。ALIVE-2 退回只读全局时钟（`G2_E1bn`）即永久冻结。两条链的存活签名都归对手（`G2_E1bd`，超出“至多一个域被俘获”）时按片退出不可达，作为对照。
- ALIVE-2 只读 `provenAt[s]`（复审原文，`alive2=shard`）：单片 M 届 + 攻击者成员配合签存活时，停付超过 60 天而不退出（`G2_K1n`，`InvStall` 以 60 天为界违例；`provenAt[s]` 不受叫停影响、恒新鲜，诚实席照签，退出时钟 (b) 不再陈旧）；v4 的“两钟取或”下同一场景 ≤ 54 天（`G2_K1`）。CORE §9.6 拒绝复审原文的理由得到机检支持。
- 原清单里“D1 为 A 类 + 扣住已证状态 + 按片退出”的四项（`G2_E1 / E1x / E1n / E4`）状态空间过大，在 CPU 上限下改用上面的 `advalive` 写法，未运行。

**(c) 第一轮多片回归**：两片四链少数派见 R2-4.8（`P_M02`）；SI 永不终定见 R2-4.1（73 天）。

#### R2-4.3 第 3 项：M-4 与 L-2 否决规则，`vetoTab` 5 格容量引理

**方式**：`CoreV4Veto.tla`（一个已入队动作、`nc` 条链、绝对时间 0..52 天，全空间穷尽）；`CoreV4VetoCap.tla`（一条链、相对时间、无时间上界，全空间穷尽）。链操作（背离重锚、加片）的撤销 / 执行条件在 v4 与 `Vault` 一侧同构、时间锁与过期同值，由同一模型覆盖（“见否决即撤销”即变异体 `CANCEL_ANY`）。

| 运行 | 参数 | 性质 | 结果 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|
| V4_1_live_b0 | `nc=1 scen=live withstop=TRUE` | InvV1,InvV3,InvV4,InvNoExpiry | 无违例 | 885 / 695 | 27 | 2s |
| V4_1_live_b0_CANCEL_ANY | `nc=1 scen=live mut=CANCEL_ANY` | InvV1 | **InvV1 违例** | 20 / 20 | 14 | 1s |
| V4_1_live_b0_coop | `nc=1 scen=live cooprot=TRUE withstop=TRUE` | InvV1,InvV3,InvV4,InvNoExpiry | 无违例 | 313882 / 193160 | 43 | 13s |
| V4_1_live_b1_SEPARATE_BAN | `nc=1 scen=live budget=1 mut=SEPARATE_BAN withstop=TRUE` | InvV4 | **InvV4 违例** | 67 / 65 | 9 | 1s |
| V4_1_live_b1_WD_NOBAN | `nc=1 scen=live budget=1 withstop=TRUE vlat=2 mut=WD_NOBAN` | InvV4 | **InvV4 违例** | 554 / 405 | 12 | 1s |
| V4_1_live_b1_wd | `nc=1 scen=live budget=1 withstop=TRUE vlat=2` | InvV1,InvV3,InvV4 | 无违例 | 97977 / 60514 | 33 | 5s |
| V4_1_live_b2_withstop | `nc=1 scen=live budget=2 withstop=TRUE` | InvV1,InvV3,InvV4,InvNoExpiry | 无违例 | 583042 / 374724 | 35 | 15s |
| V4_1_live_b9 | `nc=1 scen=live budget=9` | InvV1,InvV3,InvV4,InvNoExpiry | 无违例 | 39349 / 17198 | 46 | 3s |
| V4_1_live_b9_H1b | `nc=1 scen=live budget=9 mut=NO_ISSUE_LIMIT,NO_LAPSE,VOID_BONDED` | InvV1 | **InvV1 违例** | 32686 / 13584 | 28 | 3s |
| V4_1_live_b9_NO_VOID_DELAY | `nc=1 scen=live budget=9 mut=NO_VOID_DELAY` | InvV3 | **InvV3 违例** | 18525 / 8438 | 23 | 2s |
| V4_1_safe14_lag1 | `nc=1 scen=safe honage=14 cancellag=1` | InvV2,InvV3,InvCancelWin | 无违例 | 7 / 6 | 6 | 1s |
| V4_1_safe26 | `nc=1 scen=safe honage=26` | InvV2,InvV3 | 无违例 | 6 / 5 | 5 | 1s |
| V4_1_safe26_lag1 | `nc=1 scen=safe honage=26 cancellag=1` | InvV2,InvV3,InvCancelWin | 无违例 | 7 / 6 | 6 | 1s |
| V4_1_safe27 | `nc=1 scen=safe honage=27` | InvV2 | **InvV2 违例** | 23 / 23 | 23 | 1s |
| V4_1_safe27_lag0_L2v3 | `nc=1 scen=safe honage=27 cancellag=0 mut=NO_CANCEL_MIN` | InvV2 | 无违例 | 6 / 5 | 5 | 1s |
| V4_1_safe27_lag1_L2v3 | `nc=1 scen=safe honage=27 cancellag=1 mut=NO_CANCEL_MIN` | InvV2 | **InvV2 违例** | 23 / 23 | 23 | 1s |
| V4_1_safe27_lag1_L2v3_win | `nc=1 scen=safe honage=27 cancellag=1 mut=NO_CANCEL_MIN` | InvCancelWin | **InvCancelWin 违例** | 6 / 6 | 6 | 1s |
| V4_2_live_b0 | `nc=2 scen=live withstop=TRUE` | InvV1,InvV3,InvV4,InvNoExpiry | 无违例 | 46353 / 27213 | 31 | 4s |
| V4_2_live_b0_coop | `nc=2 scen=live cooprot=TRUE` | InvV1,InvV3,InvV4 | 未跑完（已探索部分无违例） | 24003015 / 8988954 | 51 | 1140s |
| V4_2_live_b4 | `nc=2 scen=live budget=4` | InvV1,InvV3,InvV4 | 无违例 | 5468369 / 1763697 | 47 | 204s |
| V4_2_live_b7_bribeonly_expiry | `nc=2 scen=live budget=7 staticm=FALSE` | InvNoExpiry | 无违例 | 508745 / 246184 | 51 | 30s |
| V4_2_live_b8_bribeonly_expiry | `nc=2 scen=live budget=8 staticm=FALSE` | InvNoExpiry | **InvNoExpiry 违例** | 811264 / 404889 | 53 | 45s |
| V4_2_safe26 | `nc=2 scen=safe honage=26` | InvV2,InvV3 | 无违例 | 6 / 5 | 5 | 1s |
| V4_2_safe26_lag1 | `nc=2 scen=safe honage=26 cancellag=1` | InvV2,InvV3,InvCancelWin | 无违例 | 7 / 6 | 6 | 1s |
| V4_aged_s10 | `nc=2 scen=aged stuckage=10` | InvV1,InvV3,InvV4 | 无违例 | 280 / 228 | 27 | 1s |
| V4_aged_s100 | `nc=2 scen=aged stuckage=100` | InvV1,InvV3,InvV4 | 无违例 | 280 / 228 | 27 | 1s |
| V4_aged_s100_M4v3 | `nc=2 scen=aged stuckage=100 mut=NO_AGED_LIMIT` | InvV1 | **InvV1 违例** | 58 / 48 | 10 | 2s |
| V4_aged_s26 | `nc=2 scen=aged stuckage=26` | InvV1,InvV3,InvV4 | 无违例 | 280 / 228 | 27 | 2s |
| V4_aged_s26_M4v3 | `nc=2 scen=aged stuckage=26 mut=NO_AGED_LIMIT` | InvV1 | 无违例 | 304 / 228 | 27 | 1s |
| V4_aged_s26_M4v3_bond30 | `nc=2 scen=aged stuckage=26 bond=30 mut=NO_AGED_LIMIT` | InvV1 | **InvV1 违例** | 137 / 87 | 14 | 1s |
| V4_aged_s26_bond30 | `nc=2 scen=aged stuckage=26 bond=30` | InvV1 | **InvV1 违例** | 90 / 76 | 14 | 2s |
| V4_aged_s26_bond46 | `nc=2 scen=aged stuckage=26 bond=46` | InvV1 | **InvV1 违例** | 291 / 253 | 26 | 1s |
| V4_aged_s26_bond47 | `nc=2 scen=aged stuckage=26 bond=47` | InvV1 | 无违例 | 280 / 228 | 27 | 1s |
| V4_aged_s26_bond51 | `nc=2 scen=aged stuckage=26 bond=51` | InvV1 | 无违例 | 280 / 228 | 27 | 1s |
| V4_aged_s40 | `nc=2 scen=aged stuckage=40` | InvV1,InvV3,InvV4 | 无违例 | 280 / 228 | 27 | 2s |
| V4_aged_s45_bond44 | `nc=2 scen=aged stuckage=45 bond=44` | InvV1 | **InvV1 违例** | 42 / 37 | 13 | 1s |
| V4_aged_s48_bond47 | `nc=2 scen=aged stuckage=48 bond=47` | InvV1 | 无违例 | 280 / 228 | 27 | 1s |
| V4_aged_s60 | `nc=2 scen=aged stuckage=60` | InvV1,InvV3,InvV4 | 无违例 | 280 / 228 | 27 | 2s |
| V4_aged_s60_M4v3 | `nc=2 scen=aged stuckage=60 mut=NO_AGED_LIMIT` | InvV1 | **InvV1 违例** | 52 / 44 | 10 | 1s |

- **v4 规则下 V1（少数派撤销不了诚实提案）、V3（作废后 72 h 内不执行）、V4（共用封禁）在 1、2 条链下无违例**；v3 的四个变异体（`CANCEL_ANY`、`NO_ISSUE_LIMIT + NO_LAPSE + VOID_BONDED`、`NO_VOID_DELAY`、`SEPARATE_BAN`）仍各自被查出。
- **L-2**：
  - `safe26` 无违例、`safe27` 违例：诚实旧届的发出龄限由 27 天移到 26 天，残余边界随之移 1 天（预期）。
  - 天粒度下“可撤销时点与失效时点重合”看不出来（`V4_1_safe27_lag0_L2v3`：v3 规则、撤销当刻生效，无违例）。加上“撤销交易须在一个正长度的窗口里落块”（`cancellag=1`）之后：v3 规则（发出 ≤ 27 天、有效期 (b) + 72 h）下恶意提案**执行**（`V4_1_safe27_lag1_L2v3`，InvV2 违例），且存在“未被作废而失效、可撤销窗不足 1 天”的否决（`…_win`，InvCancelWin 违例）；v4 规则下两者都无违例（`V4_*_safe26_lag1`、`V4_1_safe14_lag1`）。I-14c(e)“失效前必有 ≥ 1 天可撤销”成立。
- **M-4**（场景 `aged`：链 1 卡在旧届、不能轮换也不能重锚，对手在该届成员解绑后买到叫停门限的旧钥）：
  - v3 规则（`NO_AGED_LIMIT`）下旧钥的否决撤销诚实提案（`V4_aged_s60_M4v3`、`V4_aged_s100_M4v3`，InvV1 违例）；v4 规则下无违例（`V4_aged_s10 … s100`）。
  - **v4 的成立依赖 D2-5(c)**：把卡住届的绑定 / 作废义务取到届龄 30 天（D3 v5 的口径）时，v4 的龄限（发出 ≤ 47 天、有效至 51 天）仍被旧钥利用（`V4_aged_s26_bond30`，InvV1 违例）；义务覆盖到届龄 ≥ 47 天即无违例（`bond=47 / 51 / 58` 无违例，`bond=46`、`s45_bond44` 违例）。v4 §9.2 D2-5(c) 写的是“届龄达 51 d 之后 7 d”，足够；这一条须在 D3 v6 §10.1 / §10.2 保持逐字一致，不能回到 +30 d。
- **自撤进共用封禁表**：叫停被本届自撤后，该届不再能否决或再叫停（`V4_1_live_b1_wd`，InvV4 无违例）；“自撤不封禁”被查出（`V4_1_live_b1_WD_NOBAN`）。
- **拖过过期**（披露项，L-3）：两条链、7 次收买拖不过，8 次可以（与第一轮相同）。攻击者成员配合轮换（`cooprot`）时：单链、每届都是 m 届、不收买，仍拖不过过期（`V4_1_live_b0_coop`）；两条链的同一配置在小运行槽内未跑完（`PARTIAL V4_2_live_b0_coop`：BFS 到第 51 / 53 层、899 万个不同状态，V1 / V3 / V4 无违例），“两条链每届都是 m 届时无须收买即可拖过过期”这一点**本轮未得到机检结论**。

**容量引理**（`CoreV4VetoCap.tla`：每届都尽可能否决 / 叫停、从不作废；NiuMeta 侧每 7 天提交一届；轮换可跳届、可一日多次；超龄重锚写入“锚登记最新已成熟状态里的头记录”，即任一届龄 ≤ `MaxProofLag` 的已提交届）：

| 运行 | 常量 | 性质 | 结果 | 记录到的最大值 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|
| C1_veto4_lag6_re48_neg | `Slots = 4 VoSlots = 4 MaxProofLag = 6 ReanchorAt = 48 VIM = 26 AgedIss = 47 VCM = 1 WithStops = FALSE WithVetoes = TRUE` | InvCap | **InvCap 违例** | - | 143475 / 93568 | 22 | 2s |
| C1_veto5_lag19_re47 | `Slots = 5 VoSlots = 4 MaxProofLag = 19 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = FALSE WithVetoes = TRUE` | InvCap | 无违例 | - | 13753130 / 7004735 | 142 | 41s |
| C1_veto5_lag20_re47 | `Slots = 5 VoSlots = 4 MaxProofLag = 20 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = FALSE WithVetoes = TRUE` | InvCap | 无违例 | - | 13754675 / 7005125 | 142 | 42s |
| C1_veto5_lag22_re47 | `Slots = 5 VoSlots = 4 MaxProofLag = 22 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = FALSE WithVetoes = TRUE` | InvCap | 无违例 | - | 13760890 / 7006745 | 141 | 45s |
| C1_veto5_lag25_re47 | `Slots = 5 VoSlots = 4 MaxProofLag = 25 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = FALSE WithVetoes = TRUE` | InvCap | 无违例 | - | 13767035 / 7008365 | 141 | 43s |
| C1_veto5_lag26_re47 | `Slots = 5 VoSlots = 4 MaxProofLag = 26 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = FALSE WithVetoes = TRUE` | InvCap | **InvCap 违例** | - | 3573653 / 1926887 | 62 | 12s |
| C1_veto5_lag26_re48 | `Slots = 5 VoSlots = 4 MaxProofLag = 26 ReanchorAt = 48 VIM = 26 AgedIss = 47 VCM = 1 WithStops = FALSE WithVetoes = TRUE` | InvCap | 无违例 | - | 13685650 / 6970309 | 141 | 42s |
| C1_veto6_lag26_re47 | `Slots = 6 VoSlots = 4 MaxProofLag = 26 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = FALSE WithVetoes = TRUE` | InvCap | 无违例 | - | 13959444 / 7092463 | 128 | 42s |
| C2_vo2_lag6_re48_neg | `Slots = 9 VoSlots = 2 MaxProofLag = 6 ReanchorAt = 48 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` | InvVo | **InvVo 违例** | - | 346216 / 105576 | 26 | 3s |
| C2_vo3_lag6_re48 | `Slots = 9 VoSlots = 3 MaxProofLag = 6 ReanchorAt = 48 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` | InvVo | 无违例 | - | 6716757 / 1754539 | 161 | 12s |
| C2_vo4_lag13_re47 | `Slots = 9 VoSlots = 4 MaxProofLag = 13 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` | InvVo | 无违例 | - | 13253759 / 3503630 | 155 | 20s |
| C2_vo4_lag20_re47 | `Slots = 9 VoSlots = 4 MaxProofLag = 20 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` | InvVo | 无违例 | - | 13811362 / 3649698 | 141 | 18s |
| C2_vo4_lag21_re47 | `Slots = 9 VoSlots = 4 MaxProofLag = 21 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` | InvVo | 无违例 | - | 13874015 / 3666598 | 141 | 18s |
| C2_vo4_lag22_re47 | `Slots = 9 VoSlots = 4 MaxProofLag = 22 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` | InvVo | **InvVo 违例** | - | 4047070 / 1152217 | 63 | 6s |
| C2_vo4_lag26_re47 | `Slots = 9 VoSlots = 4 MaxProofLag = 26 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` | InvVo | **InvVo 违例** | - | 2714883 / 757778 | 56 | 5s |
| C2_vo4_lag26_re48 | `Slots = 9 VoSlots = 4 MaxProofLag = 26 ReanchorAt = 48 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` | InvVo | **InvVo 违例** | - | 4012200 / 1143280 | 63 | 7s |
| C2_vo4_lag6_re47 | `Slots = 9 VoSlots = 4 MaxProofLag = 6 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` | InvVo | 无违例 | - | 13111495 / 3463550 | 169 | 20s |
| C2_vo5_lag26_re47 | `Slots = 9 VoSlots = 5 MaxProofLag = 26 ReanchorAt = 47 VIM = 26 AgedIss = 47 VCM = 1 WithStops = TRUE WithVetoes = FALSE` | InvVo | 无违例 | - | 25076588 / 6679958 | 136 | 37s |

- **`vetoTab` 5 格**：在“重锚写入的头记录届龄 ≤ 25 天”或“一切边界向上取整（重锚最早在届龄 48 天）”时成立（`C1_veto5_lag19/20/22/25_re47`、`C1_veto5_lag26_re48`）。在连续时间的边界上不成立：`C1_veto5_lag26_re47` 得到 **6 个同时有效的格**，6 格足够（`C1_veto6_lag26_re47`）。见 R2-5 **G-1**。
- **只可作废区 4 格**：重锚写入的头记录届龄 ≥ 22 天时**不成立**（`C2_vo4_lag22_re47`、`C2_vo4_lag26_re47`、`C2_vo4_lag26_re48` 违例，与边界取整无关）；≤ 21 天成立；5 格在届龄 26 天下成立（`C2_vo5_lag26_re47`）。见 **G-1**。
- 负控：`vetoTab` 4 格、只可作废区 2 格被查出。只可作废区 3 格在“已成熟状态不超过一周旧”时也无违例（`C2_vo3_lag6_re48`），即 4 格在通常情形下有一格余量。

#### R2-4.4 第 4 项：L-4 叫停签名全集自撤——M 级届能造成多久停摆

**方式**：主模型，单片，`selfwd=TRUE`（v4）对 `selfwd=FALSE`（其余规则同 v4）；全空间穷尽、无时间上界。对手每天可撤回任意若干个已生效 ≥ 1 天的自有叫停。诚实叫停一侧的自撤见 G-3（`CoreV4Wd.tla`）。

| 运行 | 参数（其余为 v4 默认） | 性质 | 结果 | 最大停滞（天） | 最大 liveAge | 最长“停后恢复” | 按片最大停滞 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|---|---|
| G4_A03_maj_d1 | `adv=s1:1 d1=h,m,M stallmax=54` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 54 | 54 | 4666759 / 1159309 | 105 | 106s |
| G4_A03f_maj_d1_wdtail | `adv=s1:1 d1=h,m,M mut=WD_TAIL stallmax=54` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 53 | 54 | 5115540 / 1337761 | 105 | 127s |
| G4_A03w_maj_d1_nowd | `adv=s1:1 d1=h,m,M selfwd=FALSE stallmax=54` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 53 | 54 | 3187923 / 1065417 | 105 | 78s |
| G4_W2_M_WD_NOBAN | `adv=s1:1 d1=h,M mut=WD_NOBAN stallcap=61 stallmax=60` | InvStall | **InvStall 违例** | ≥60 | ≥35 | ≥59 | ≥60 | 14143610 / 2362539 | 71 | 578s |
| G4_W3_B04_ad1_mM_b2 | `budget=2 bribeto=m,M` | InvStall,InvConfirm ; ExitLatch | 无违例 | 40 | 35 | 40 | 40 | 1887354 / 545757 | 98 | 47s |
| G4_W3w_B04_ad1_mM_b2_nowd | `budget=2 bribeto=m,M selfwd=FALSE` | InvStall,InvConfirm ; ExitLatch | 无违例 | 40 | 35 | 39 | 40 | 1409098 / 514691 | 98 | 39s |
| G4_W5_M_nocoop_duty | `adv=s1:1 d1=h,M reclen=30 svcmax=3` | InvDuty | **InvDuty 违例** | - | - | - | - | 4876102 / 1333829 | 88 | 114s |
| G4_W5f_M_nocoop_duty_wdtail | `adv=s1:1 d1=h,M mut=WD_TAIL reclen=30 svcmax=3` | InvDuty | 无违例 | - | - | - | - | 14303197 / 3747155 | 154 | 358s |
| G4_W5w_M_nocoop_duty_nowd | `adv=s1:1 d1=h,M selfwd=FALSE reclen=30 svcmax=3` | InvDuty | 无违例 | - | - | - | - | 8907851 / 2945398 | 154 | 231s |
| G4_W6_M_coop_noexit_wk | `adv=s1:1 d1=h,M cooprot=TRUE coopalive=TRUE rateweeks=10 stallmax=1` | InvRate | 未跑完（已探索部分无违例） | - | - | - | - | 19210734 / 1035870 | 29 | 330s |

- **停滞上界不变**：D1 每届 ∈ {h, m, M}（`G4_A03_maj_d1`）：最大停滞 54 天（`InvStall` 以 54 为界无违例），与不允许自撤时相同（`G4_A03w`）；一次 M 级收买（`G4_W3_B04`）40 天，亦同。三片 / 四片见 R2-4.2（54 天）。自撤没有造出“冻结而不退出”：`InvStall` 在全部带 M 的运行里无违例。
- **“停后恢复”的最长时间多 1 天**：`maxrec`（以付款结束、未退出的最长停付）54 对 53（`A03`）、40 对 39（`B04`）。
- **自撤让 M 届绕过 `LIVE_STREAK`，反复冻结更密（新，见 R2-5 G-8）**：检查“两次 ≥ 30 天的停后恢复之间付款日 ≤ 4 天”是否可达（`InvDuty`，`reclen=30 svcmax=3`）。
  - v4（`G4_W5_M_nocoop_duty`）：**可达**（`InvDuty` 违例）。反例 `v4/traces/G4_W5_M_nocoop_duty.trace.txt`：M 届自入环第 12 天起叫停、续签，第 49 天在两次叫停之间放出一笔付款（此时 `observe` 仍被 7 天 `LIVE_STREAK` 挡着），随即再叫停；第 53 天 `lastLiveAt` 与存活联署都已陈旧 35 天、退出即将成立，M 届**当天自撤**：叫停被抹去、不留 `LIVE_STREAK`，`observe` 立刻把 `lastLiveAt` 刷到当天，退出落空；该届封禁。两天后超龄重锚写入的新一届 M 届重新开始。
  - 不允许自撤（`G4_W5w_M_nocoop_duty_nowd`，2 945 398 个不同状态）：**不可达**。站住的叫停只能自然到期，其后 7 天 `observe` 被挡，M 届想不退出就得提前约一周收手，期间付款恢复。
  - 候选改法（已满宽限的自撤保留 72 h / 7 天尾巴，`mut=WD_TAIL`）：同一检查复归不可达（`G4_W5f`，3 747 155 个不同状态），`maxrec` 回到 53（`G4_A03f`）。
  - 即 v4 §4.5.3 说明 12 的结论“自撤所得不超过 v3”对“< 24 h 即撤”成立，对“站满再撤”不成立：停滞上界没变，但每个周期里必须留给用户的付款日变少。
- **“< 24 h 停 + 自撤”逐届接力**：M 届叫停一天后自撤，在模型里与 m 届叫停被 24 h 作废是同一个状态变换（抹去 + 封禁），所以其上界由少数派的结果给出：每届一次、每次至多停一天、不触及退出时钟（R2-4.1 `G1_A01 / A02`、R2-4.8 `P_M02`）；逐届接力的频率是每条链每周一次（G-2，`G5_A01r`），与 §11.2“按每周一届计，至多约每周一天”一致。把“每届都是 M 届、攻击者配合轮换与存活联署”的完整对手直接放进主模型的运行（`G4_W6 / W1 / W4`）在 CPU 上限下跑不完：`G4_W6` 5 分钟只到 BFS 第 29 层（104 万个不同状态、生成 / 不同约 18），其余三项未启动，本轮对这一组合**没有穷尽结论**。
- **负控**：自撤不封禁（`WD_NOBAN`）：同一届 M 届自撤刷新时钟之后还能接着叫停，停付超过 v4 的 54 天上界且不退出（`G4_W2_M_WD_NOBAN`，`InvStall` 以 60 天为界；同一对手在 v4 规则下 ≤ 54 天，见 `G4_A03`）；否决模型里同一变异体破坏共用封禁（`V4_1_live_b1_WD_NOBAN`）。

#### R2-4.5 第 5 项：DRIP / CENSOR 场景——D3 第 14 项（7 天在场 ≥ 3.5 天）与第 15 项（`ForceQueue` 7 天期限）

**方式**：`CoreV4LQ.tla`，一步 12 h（3.5 天 = 7 步精确可表），单片，无叫停、SI 健康；全空间穷尽、无时间上界。按复审 v4 M-2 把“已证时间新鲜”与“此刻能产生新出金”拆开：一个用户每一步都提交出金请求（直接提交；`ForceQueue` 已部署时同时入队），`wait` = 尚未进入已成熟状态的最老请求的龄。对手每步为链选一种模式：`serve`（出块、照收）、`qonly`（出块、不收直接提交、照块有效性规则消费可见队首）、`blind`（出块、不收录以太坊终局记录 ⇒ 队列不可见）、`censor`（无 `ForceQueue` 时的 `blind`）、`halt`（不出块）。`Adv = "D1"`：D1 被俘获到动作门限、D2 诚实；`Adv = "D2"`：D2 被俘获（什么检查点都签）、D1 内有可停链 / 可审查但不能伪造的少数（≥ 31 / 129）。存活联署照 ALIVE-1（D2 席位看本周第 14 项）与 ALIVE-2（14 天），被俘获一侧任意。`InvServe`：`wait ≤ WaitMax ∨ 已退出`（下表 `WaitMax` = 160 步 = 80 天；`NEWWAIT / NEWLIVE` 为已见最大值，单位步）。第 14 项单独的下界见 R2-5 G-5 的 `CoreV4L.tla`。

| 运行 | 常量 | 性质 | 结果 | 记录到的最大值 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|
| Q0_v3_D1 | `GateL = FALSE Anchor = TRUE GateQ = FALSE D49b = FALSE Adv = "D1" Flood = 0 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE WaitMax = 160 RealMin = 0 WCAP = 161` | InvServe | **InvServe 违例** | NEWLIVE=70 NEWWAIT=160 | 3386246 / 568962 | 165 | 5s |
| Q0_v3_D1_censor | `GateL = FALSE Anchor = TRUE GateQ = FALSE D49b = FALSE Adv = "D1" Flood = 0 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {"censor"} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvServe | **InvServe 违例** | NEWWAIT=160 | 1803 / 911 | 162 | 1s |
| Q0_v3_D1_drip | `GateL = FALSE Anchor = TRUE GateQ = FALSE D49b = FALSE Adv = "D1" Flood = 0 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {"serve", "halt"} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvServe | 无违例 | NEWLIVE=70 NEWWAIT=82 | 17870 / 4468 | 84 | 2s |
| Q1_L_D1_censor | `GateL = TRUE Anchor = TRUE GateQ = FALSE D49b = FALSE Adv = "D1" Flood = 0 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {"censor"} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvServe | **InvServe 违例** | NEWWAIT=160 | 1803 / 911 | 162 | 1s |
| Q1_L_D1_drip | `GateL = TRUE Anchor = TRUE GateQ = FALSE D49b = FALSE Adv = "D1" Flood = 0 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {"serve", "halt"} LAbs = TRUE WaitMax = 160 RealMin = 0 WCAP = 161` | InvServe | 无违例 | NEWLIVE=70 NEWWAIT=82 | 6635426 / 887027 | 98 | 14s |
| Q2_Q_D1 | `GateL = FALSE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "D1" Flood = 1 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvServe | 无违例 | NEWLIVE=70 NEWWAIT=125 | 6698450 / 1116409 | 126 | 14s |
| Q2_Q_D1_serve | `GateL = FALSE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "D1" Flood = 1 OutMax = 0 EthOutMax = 0 AllowServe = TRUE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvServe | 未跑完（已探索部分无违例） | NEWWAIT=61 | 202194358 / 27569417 | 63 | 420s |
| Q3_D49b_only_D1 | `GateL = FALSE Anchor = TRUE GateQ = FALSE D49b = TRUE Adv = "D1" Flood = 1 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvServe | 无违例 | NEWLIVE=70 NEWWAIT=125 | 6698450 / 1116409 | 126 | 14s |
| Q3_Q_D2 | `GateL = FALSE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "D2" Flood = 1 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvServe | 无违例 | NEWLIVE=70 NEWWAIT=125 | 53604992 / 5360500 | 126 | 78s |
| Q3_Q_noD49b_D1 | `GateL = FALSE Anchor = TRUE GateQ = TRUE D49b = FALSE Adv = "D1" Flood = 1 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvServe | 无违例 | NEWLIVE=70 NEWWAIT=125 | 6698450 / 1116409 | 126 | 13s |
| Q3_Q_noD49b_D2 | `GateL = FALSE Anchor = TRUE GateQ = TRUE D49b = FALSE Adv = "D2" Flood = 1 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvServe | **InvServe 违例** | NEWLIVE=70 NEWWAIT=160 | 633732158 / 64442477 | 162 | 742s |
| Q7_LQ_D1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "D1" Flood = 1 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = TRUE WaitMax = 160 RealMin = 0 WCAP = 161` | InvServe | 无违例 | NEWLIVE=70 NEWWAIT=125 | 938642336 / 80683709 | 126 | 1129s |

- **v3 规则（无 L、无 Q）不闭合**：`Q0_v3_D1`、`Q0_v3_D1_censor`：链一直出块而从不收出金，已证时间照常新鲜，`wait` 无界且不退出（`InvServe` 违例）。这就是 M-2 撤回的“L26 支持 I-18(c) 在 A 类下成立”。
- **只有判据 L 不闭合 CENSOR**：`Q1_L_D1_censor` 同样违例（满速空块对第 14 项恒 Pass）。
- **纯 DRIP（只在 `serve / halt` 间选）本来就有界**：`Q0_v3_D1_drip`、`Q1_L_D1_drip` 的 `wait` ≤ 82 步（41 天）：停链时本周无终局块 / 无第 14 项 Pass，存活联署随即陈旧，停满 35–41 天即退出；放行的那一步若照收出金，请求就成熟了。v3 的问题不在“停”，而在放行的块可以是空块（即 CENSOR）与放行几块就刷新时钟；后者由第 14 项处置（G-5：签出 ⇒ 窗口内 ≥ 4 步真实出块）。
- **加入判据 Q 后闭合**：
  - `Q2_Q_D1`（D1 被俘获、D2 诚实）、`Q3_Q_D2`（D2 被俘获、D1 少数审查）：`InvServe` 成立，全空间上 `wait` ≤ 125 步（62.5 天），其后要么成熟、要么退出。上界的构成与措辞见 R2-5 **G-4**。
  - 两处判定互为补位：去掉 D4-9(b) 时，D2 被俘获 + D1 少数审查的组合重新可以无限期审查（`Q3_Q_noD49b_D2`，`InvServe` 违例）；D1 被俘获而 D2 诚实时，成员一侧的第 15 项 (b) 单独就够（`Q3_Q_noD49b_D1`），反过来只有 D4-9(b) 也够（`Q3_D49b_only_D1`）。即 D4-9(b) 是承重的那一个，第 15 项 (b) 是它在诚实 D2 一侧的镜像。
  - L 与 Q 同时打开、D1 被俘获（`Q7_LQ_D1`；在场历史用计数抽象，是偏保守的过近似；80 683 709 个不同状态）：`InvServe` 成立，上界同为 125 步。对称的 `Q7_LQ_D2` 未运行：D2 被俘获时第 14 项本来就不被执行，行为与 `Q3_Q_D2` 相同。
- **诚实链不误停**：在场的诚实链（任意慢，只要相邻块头间隔 ≤ G；12 h 粒度下即每步在场）第 14 项恒 Pass、`ForceQueue` 不逾期（R2-4.6 `Q4_hon_flood1`）。一次停链后的误入退出边界见 R2-4.6 与 G-6。
- **没有覆盖**：块间隔 600 s 以下的细节（“每块 60 s 的慢链”在本粒度下与满速链不可区分）；首见账本缺失（成员离线 u）对 Pass 的影响；多片（第 14 项与 D4-9 按片判定，按片退出的时间线由主模型 R2-4.2 的 `G2_E*` 给出）；入队名额被出价挤占（披露项）。

#### R2-4.6 第 6 项：`ForceQueue` 不能被灌满迫使退出（每以太坊块 8 条、2 KiB、每 NiuMeta 块 16 条）

**方式**：(i) `CoreV4FQ.tla`：6 s 一拍的算术模型。以太坊每 2 拍一块、每块入队 `PerBlock` 条（全部由灌队者占用）；NiuMeta 任意拍可出块，间隔 g 拍的块须消费 `min(可见积压, 16 × max(1, g), 4096)` 条；诚实链相邻块间隔 ≤ `GMax` 拍。全空间穷尽。(ii) `CoreV4LQ.tla` 的诚实链配置（`Adv = "none"`，12 h 一步）：灌队 + 一次停链 / 一次以太坊终局证明者断供，看是否误入退出。

| 运行 | 常量 | 性质 | 结果 | 记录到的最大值 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|
| F1_fq_g1 | `PerBlock = 8 CapBase = 16 CapMax = 4096 GMax = 1 Outage = FALSE OutTicks = 0 BMax = 100000` | InvEmpty,InvBound | 无违例 | - | 3 / 2 | 2 | 2s |
| F1_fq_g100 | `PerBlock = 8 CapBase = 16 CapMax = 4096 GMax = 100 Outage = FALSE OutTicks = 0 BMax = 100000` | InvEmpty,InvBound | 无违例 | NEWB=400 | 10498 / 5250 | 202 | 1s |
| F1_fq_g100_per32 | `PerBlock = 32 CapBase = 16 CapMax = 4096 GMax = 100 Outage = FALSE OutTicks = 0 BMax = 100000` | InvEmpty | **InvEmpty 违例** | NEWB=128 | 43 / 31 | 9 | 1s |
| F1_fq_g100_per40_neg | `PerBlock = 40 CapBase = 16 CapMax = 4096 GMax = 100 Outage = FALSE OutTicks = 0 BMax = 100000` | InvEmpty | **InvEmpty 违例** | NEWB=80 | 17 / 16 | 5 | 1s |
| F1_fq_g1100_capmax_neg | `PerBlock = 8 CapBase = 16 CapMax = 4096 GMax = 1100 Outage = FALSE OutTicks = 0 BMax = 100000` | InvEmpty | **InvEmpty 违例** | NEWB=4120 | 537921 / 269473 | 1042 | 2s |
| F1_fq_g256 | `PerBlock = 8 CapBase = 16 CapMax = 4096 GMax = 256 Outage = FALSE OutTicks = 0 BMax = 100000` | InvEmpty,InvBound | 无违例 | NEWB=1024 | 66814 / 33408 | 514 | 1s |

- **引理成立**（`F1_fq_g1 / g100 / g256`）：入队上限 8 条 / 以太坊块时，只要诚实链相邻块间隔 ≤ 1 536 s（256 拍，`FQ_CAP_MAX` 的线性段上限；第 14 项的在场间隔 G = 600 s 在其内），**每个 NiuMeta 块之后可见队列都被清空**（`InvEmpty`），积压从不超过一个最大间隔内的入队量（`InvBound`；已见最大 400 / 1 024 条）。7 天期限对在场的诚实链恒成立。
- **负控**：每块入队上限放到 32、40 条（`F1_fq_g100_per32`、`…_per40_neg`）或块间隔超过 `FQ_CAP_MAX` 的线性段（`F1_fq_g1100_capmax_neg`，约 1.8 h）时队列不再每块清空。前者是“`FQ_MAX_PER_BLOCK` 无上限”的算术面；余量：入队 8 条 / 12 s = 4 条 / 拍，消费 16 条 / 拍，4 倍。
- **2 KiB** 只进入块体大小，不进入上述计数：稳态每块至多 16 × 2 KiB = 32 KiB；长间隔后单块至多 4 096 × 2 KiB = 8 MiB 的强制载荷。后者是否与现有块体 / 系统叶上限相容，本检查不涉及（交 ES-D10 复核负载时一并看）。

**灌队与停链叠加**（`CoreV4LQ.tla`，诚实链；`Flood = 1` = 以合约上限持续灌队，消费是它的 4 倍；`Flood = 0` + `Sparse` = 队列里只有零星请求）：

| 运行 | 常量 | 性质 | 结果 | 记录到的最大值 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|
| Q4_hon_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit,InvFQ | 无违例 | - | 16 / 15 | 15 | 1s |
| Q4_hon_flood4 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 4 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit,InvFQ | 无违例 | - | 16 / 15 | 15 | 1s |
| Q4_hon_flood5_neg | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 5 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=111 | 183 / 183 | 183 | 1s |
| Q4_hon_flood8_neg | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 8 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=111 | 141 / 141 | 141 | 1s |
| Q5_hon_out55_LQ_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 55 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=68 NEWWAIT=68 | 9215 / 8443 | 83 | 2s |
| Q5_hon_out56_LQ_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 56 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=69 NEWWAIT=69 | 9439 / 8653 | 84 | 2s |
| Q5_hon_out57_LQ_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 57 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=71 | 9662 / 8863 | 85 | 1s |
| Q5_hon_out58_LQ_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 58 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=72 | 9881 / 9068 | 85 | 2s |
| Q5_hon_out61_L | `GateL = TRUE Anchor = TRUE GateQ = FALSE D49b = FALSE Adv = "none" Flood = 0 OutMax = 61 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=67 NEWWAIT=67 | 7307 / 6451 | 81 | 1s |
| Q5_hon_out61_LQ_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 61 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=67 NEWWAIT=67 | 7307 / 6451 | 81 | 1s |
| Q5_hon_out61_LQ_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 61 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=76 | 10522 / 9667 | 85 | 1s |
| Q5_hon_out62_L | `GateL = TRUE Anchor = TRUE GateQ = FALSE D49b = FALSE Adv = "none" Flood = 0 OutMax = 62 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=68 NEWWAIT=68 | 7420 / 6550 | 82 | 2s |
| Q5_hon_out62_LQ_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 62 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=68 NEWWAIT=68 | 7420 / 6550 | 82 | 2s |
| Q5_hon_out62_LQ_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 62 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=77 | 10724 / 9855 | 85 | 2s |
| Q5_hon_out63_L | `GateL = TRUE Anchor = TRUE GateQ = FALSE D49b = FALSE Adv = "none" Flood = 0 OutMax = 63 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=69 NEWWAIT=69 | 7533 / 6649 | 83 | 1s |
| Q5_hon_out63_LQ_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 63 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=69 NEWWAIT=69 | 7533 / 6649 | 83 | 1s |
| Q5_hon_out63_LQ_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 63 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=79 | 10921 / 10038 | 85 | 1s |
| Q5_hon_out64_L | `GateL = TRUE Anchor = TRUE GateQ = FALSE D49b = FALSE Adv = "none" Flood = 0 OutMax = 64 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=70 | 7644 / 6747 | 84 | 2s |
| Q5_hon_out64_LQ_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 64 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=70 | 7644 / 6747 | 84 | 2s |
| Q5_hon_out64_LQ_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 64 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=80 | 11107 / 10210 | 85 | 2s |
| Q5_hon_out68_v3 | `GateL = FALSE Anchor = TRUE GateQ = FALSE D49b = FALSE Adv = "none" Flood = 0 OutMax = 68 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=68 NEWWAIT=68 | 1988 / 1034 | 82 | 1s |
| Q5_hon_out69_v3 | `GateL = FALSE Anchor = TRUE GateQ = FALSE D49b = FALSE Adv = "none" Flood = 0 OutMax = 69 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=69 NEWWAIT=69 | 2017 / 1049 | 83 | 1s |
| Q5_hon_out70_v3 | `GateL = FALSE Anchor = TRUE GateQ = FALSE D49b = FALSE Adv = "none" Flood = 0 OutMax = 70 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=70 | 2044 / 1063 | 85 | 1s |
| Q6_hon_ethout100_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 100 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=86 | 2889 / 1487 | 115 | 2s |
| Q6_hon_ethout100_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 100 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=111 | 19269 / 17868 | 127 | 2s |
| Q6_hon_ethout104_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 104 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=90 | 3005 / 1547 | 119 | 1s |
| Q6_hon_ethout108_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 108 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=94 | 3121 / 1607 | 123 | 2s |
| Q6_hon_ethout110_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 110 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=96 | 3179 / 1637 | 125 | 1s |
| Q6_hon_ethout111_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 111 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=97 | 3208 / 1652 | 126 | 2s |
| Q6_hon_ethout112_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 112 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=98 | 3237 / 1667 | 127 | 1s |
| Q6_hon_ethout113_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 113 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=99 | 3264 / 1681 | 127 | 1s |
| Q6_hon_ethout114_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 114 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=100 | 3289 / 1693 | 127 | 2s |
| Q6_hon_ethout116_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 116 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=102 | 3333 / 1714 | 127 | 1s |
| Q6_hon_ethout120_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 120 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=106 | 3397 / 1744 | 127 | 1s |
| Q6_hon_ethout122_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 122 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=108 | 3417 / 1753 | 127 | 2s |
| Q6_hon_ethout123_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 123 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=109 | 3424 / 1756 | 127 | 1s |
| Q6_hon_ethout124_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 124 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=110 | 3429 / 1758 | 127 | 2s |
| Q6_hon_ethout125_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 125 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=111 | 3432 / 1759 | 127 | 1s |
| Q6_hon_ethout126_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 126 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=111 | 3433 / 1759 | 127 | 2s |
| Q6_hon_ethout60_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 60 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=61 NEWWAIT=61 | 6621 / 5779 | 90 | 2s |
| Q6_hon_ethout62_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 62 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=63 NEWWAIT=63 | 7105 / 6235 | 92 | 1s |
| Q6_hon_ethout64_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 64 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=66 NEWWAIT=66 | 7617 / 6719 | 95 | 2s |
| Q6_hon_ethout66_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 66 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=69 NEWWAIT=69 | 8143 / 7217 | 98 | 1s |
| Q6_hon_ethout68_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 68 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=71 | 8683 / 7729 | 100 | 2s |
| Q6_hon_ethout70_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 70 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=74 | 9251 / 8269 | 103 | 2s |
| Q6_hon_ethout72_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 72 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=77 | 9833 / 8823 | 106 | 1s |
| Q6_hon_ethout76_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 76 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=62 NEWWAIT=62 | 2193 / 1127 | 91 | 2s |
| Q6_hon_ethout76_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 76 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=82 | 11053 / 9987 | 111 | 1s |
| Q6_hon_ethout80_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 80 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=66 NEWWAIT=66 | 2309 / 1187 | 95 | 1s |
| Q6_hon_ethout80_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 80 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=87 | 12343 / 11221 | 116 | 2s |
| Q6_hon_ethout82_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 82 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=68 NEWWAIT=68 | 2367 / 1217 | 97 | 1s |
| Q6_hon_ethout83_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 83 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=69 NEWWAIT=69 | 2396 / 1232 | 98 | 2s |
| Q6_hon_ethout84_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 84 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=70 | 2425 / 1247 | 99 | 1s |
| Q6_hon_ethout84_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 84 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=93 | 13717 / 12539 | 122 | 1s |
| Q6_hon_ethout85_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 85 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=71 | 2454 / 1262 | 100 | 1s |
| Q6_hon_ethout85_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 85 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=94 | 14071 / 12879 | 123 | 2s |
| Q6_hon_ethout86_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 86 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=95 | 14425 / 13219 | 124 | 2s |
| Q6_hon_ethout87_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 87 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=97 | 14793 / 13573 | 126 | 1s |
| Q6_hon_ethout88_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 88 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=98 | 15161 / 13927 | 127 | 2s |
| Q6_hon_ethout89_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 89 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=99 | 15527 / 14280 | 127 | 2s |
| Q6_hon_ethout90_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 90 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=101 | 15900 / 14639 | 127 | 1s |
| Q6_hon_ethout91_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 91 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=102 | 16268 / 14993 | 127 | 2s |
| Q6_hon_ethout92_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 92 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=103 | 16631 / 15342 | 127 | 2s |
| Q6_hon_ethout94_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 94 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=106 | 17351 / 16034 | 127 | 2s |
| Q6_hon_ethout95_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 95 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=107 | 17698 / 16367 | 127 | 2s |
| Q6_hon_ethout96_flood0 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 96 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | 无违例 | NEWLIVE=70 NEWWAIT=82 | 2773 / 1427 | 111 | 1s |
| Q6_hon_ethout96_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 96 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=109 | 18038 / 16693 | 127 | 1s |
| Q6_hon_ethout97_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 97 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=110 | 18366 / 17007 | 127 | 2s |
| Q6_hon_ethout98_flood1 | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 98 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161` | InvNoExit | **InvNoExit 违例** | NEWLIVE=70 NEWWAIT=111 | 18681 / 17308 | 127 | 2s |

- 在场的诚实链：灌到合约上限（`Q4_hon_flood1`）乃至 4 倍（`Q4_hon_flood4`）都不逾期、不退出（`InvFQ`、`InvNoExit`）；5 倍、8 倍（相当于去掉每块上限）时**一个不占任何席位的以太坊灌队者即可迫使退出**（`Q4_hon_flood5_neg`、`Q4_hon_flood8_neg`）。`FQ_MAX_PER_BLOCK = 8` 是承重常量。
- 一次诚实停链 D 之后（见 R2-5 **G-6**）：不误入退出的最长停链，无第 14 / 15 项时 34.5 天（69 步），有第 14 项时 31.5 天（63 步），再叠加停链期间被持续灌队时 28 天（56 步）。
- 以太坊终局证明者全体断供（链照常出块、队列不可见；自第 7 天起锚登记拒收推进、出金停）：队列里只有零星请求时断供 ≤ 56 天恢复不误入退出（`Q6_hon_ethout112_flood0` 无违例，`113` 退出）；被持续灌队时 ≤ 44 天（`Q6_hon_ethout88_flood1` 无违例，`89` 退出）。比停链的边界宽，是因为链在出块、第 14 项照常 Pass，存活联署要到 `lastLiveAt` 陈旧 14 天后才停签。

#### R2-4.7 第 7 项：在任名单口径 `genesisOnly` 下的闩模型

**方式**：`CoreV4Latch.tla`，一条 D2 链，一步一个桥纪元，全空间穷尽、无时间上界。NiuMeta 侧：合格集 = 创世席 `Ng`（24 起，可退到 20）+ 外部席 `Ne`（0..90，每纪元净增 ≤ `max(1, ⌈N/16⌉)`，退出不限）；候选名单的票数任取（扣票、掉线不受限，只枚举各门限两侧的取值）；成形规则与 `L_abs` 照 D3 v6 §4.3；`genesisOnly(k) = genesisOnly(k−1) ∧ 在任名单 ⊆ 创世名单`。CRV 侧：n 的合规条件与 `windowClosed` 锁存照 §4.5.4。每个纪元诚实的 `act[0]` 都拿在任记录去 `rotate`。

| 运行 | 常量 | 性质 | 结果 | 记录到的最大值 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|
| H0_latch_v3model_NOLATCH_NONMONO | `Shards = {"s1", "s2", "s3"} Mut = {"NO_LATCH", "GUEST_NONMONO"}` | InvFloor,InvHeadRange,InvRetired,LatchWindow,LatchExit,LatchShardExit,LatchRetired | **LatchWindow 违例** | - | 970 / 249 | 6 | 1s |
| H0_latch_v3model_READD | `Shards = {"s1", "s2", "s3"} Mut = {"READD"}` | InvFloor,InvHeadRange,InvRetired,LatchWindow,LatchExit,LatchShardExit,LatchRetired | **LatchShardExit 违例** | - | 447 / 172 | 5 | 1s |
| H0_latch_v3model_none | `Shards = {"s1", "s2", "s3"} Mut = {}` | InvFloor,InvHeadRange,InvRetired,LatchWindow,LatchExit,LatchShardExit,LatchRetired | 无违例 | - | 14676 / 1750 | 10 | 2s |
| H1_latch_ELIG_DEF | `G0 = 24 GMin = 20 NeMax = 90 Target = 257 Mut = {"ELIG_DEF"}` | InvNoReject,LatchWindow | **InvNoReject 违例** | - | 29 / 16 | 4 | 1s |
| H1_latch_FLOOR21 | `G0 = 24 GMin = 20 NeMax = 90 Target = 257 Mut = {"FLOOR21"}` | InvNoReject,LatchWindow | **InvNoReject 违例** | - | 60 / 28 | 4 | 1s |
| H1_latch_NO_LATCH | `G0 = 24 GMin = 20 NeMax = 90 Target = 257 Mut = {"NO_LATCH"}` | InvFloor,InvHead,LatchWindow | 无违例 | - | 19193797 / 27317 | 28 | 43s |
| H1_latch_v4 | `G0 = 24 GMin = 20 NeMax = 90 Target = 257 Mut = {}` | InvNoReject,InvFloor,InvHead,InvWindow,LatchWindow | 无违例 | - | 19193797 / 27317 | 28 | 44s |

- **v4 口径下（`H1_latch_v4`）**：CRV 从不拒收 NiuMeta 侧上任的届（`InvNoReject`，覆盖爬坡、刀口扣票、回落三类序列）；窗口关闭后接受的届恒 ≥ 59（`InvFloor`）；CRV 所持届恒在 [21, 385] 且非创世届 ≥ 59（`InvHead`）；`windowClosed` 恰在第一份含非创世席的名单上任时置位（`InvWindow`）且不可逆（`LatchWindow`）。
- **负控**：`ELIG_DEF`（v3：`genesisOnly` 按合格集、成形下限 21）4 步即被拒收（复审 v4 H-4 反例 1）；`FLOOR21`（按在任名单定义、但成形下限仍为 D3 v5 的 `max(21, …)`）同样被拒收（反例 2 / 3）。即 H-4 的两处改动（定义 + 成形下限 59）缺一不可。
- `NO_LATCH`（`windowClosed` 不锁存）在 NiuMeta 侧单调时无违例，与第一轮“闩与 D3-8 互为冗余”的结论一致。
- 第一轮的闩模型（`../CoreV3Latch.tla`：`exitAt`、`shardExited`、退役、`ADD` 不复用片号）不受 v4 影响，本轮原样重跑（`H0_*`）。
- 未覆盖：创世席与外部席的具体身份（只计数）；延任届里已退出成员的在线率对检查点活性的影响（D3-SIM-2）；多片之间无耦合，未建。

#### R2-4.8 第 8 项：上轮未完的 M02、A05、A10、A11、L02 / L03（另：三片预算 4 的 B05）

全部改在 v4 规则下重跑（v3 稿已被取代）。

| 运行 | 参数（其余为 v4 默认） | 性质 | 结果 | 最大停滞（天） | 最大 liveAge | 最长“停后恢复” | 按片最大停滞 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|---|---|
| L01_live_min_d1 | `adv=s1:1 d1=h,m spec=FairSpec` |  ; LiveService | 无违例 | - | - | - | - | 719 / 424 | 105 | 12s |
| L02_live_min_d1d2 | `adv=s1:1,s1:2 d1=h,m d2=h,m spec=FairSpec` |  ; LiveService | 无违例 | - | - | - | - | 68517 / 29741 | 105 | 1495s |
| P_A10_MH_halt | `adv=s1:1 d1=h,M halt=s1` | InvStall,InvConfirm ; ExitLatch | 未跑完（已探索部分无违例） | ≥53 | ≥35 | ≥52 | ≥53 | 174388246 / 25556356 | 60 | 1740s |
| P_A11_cap_A_halt | `adv=s1:1 d1=A halt=s1` | InvStall,InvConfirm ; ExitLatch | 未跑完（已探索部分无违例） | ≥19 | ≥21 | ≥18 | ≥19 | 104248863 / 4832029 | 26 | 1020s |
| P_M02_ms2_min_all | `shards=2 adv=s1:1,s1:2,s2:1,s2:2 d1=h,m d2=h,m sym=s1,s2` | InvStall,InvConfirm,InvNoExit | 无违例 | 8 | 2 | 8 | 8 | 201273765 / 56495101 | 105 | 5919s |

- **M02 闭合**（`P_M02_ms2_min_all`）：两片四条链全为少数派（每届 ∈ {h, m}，对称性约简）。**全空间穷尽**：201 273 765 个生成状态、56 495 101 个不同状态，BFS 深度 105，98 分钟（28 线程；16:25 起按 CPU 上限用 `taskset` 压到 10–13 个核）。`InvNoExit`、`InvStall`、`InvConfirm` 无违例；最大停滞 8 天，最大 `liveAge` 2 天（第一轮只到自创世起 86 天，且 `liveAge` 已见 9 天——差别来自“不覆盖未决暂定”）。此配置不含 `cooprot`（见 G-2）。
- **A10 仅有界**（`P_A10_MH_halt`：D1 每届 ∈ {h, M}，对手并可逐日扣住已证状态推进，M 届可自撤）：29 分钟、BFS 到第 60 层、约 2 560 万个不同状态时因 CPU 上限到达而手动停止（离完成尚远，重排到 16 线程以内在 2 小时内跑不完）。结论只对**自创世起 58 天以内的全部行为**成立：`InvConfirm`、`ExitLatch` 无违例，已见最大停滞 53 天、最长停后恢复 52 天；`InvStall`（≤ 119 天）在这一深度内不可判。比第一轮（第 58 层、1 750 万）多两层，仍未闭合。
- **A11 仅有界**（`P_A11_cap_A_halt`：D1 每届为 A，并可扣住已证状态推进）：17 分钟、BFS 第 26 层、483 万个不同状态时手动停止（生成 / 不同之比约 20，队列仍在快速增长，在预算内无望跑完）。只对自创世起 24 天以内的行为成立：`InvConfirm` 无违例。第一轮用的约简 `HardHeadOnly` 在自撤规则下不再可靠（叫停成了每届一次的资源，“先用 `act[0]`”不是最坏策略），本轮未使用。
- A10 / A11 要回答的问题（“M / A + 阻断推进”下是否冻结而不退出）在本轮由两处合起来回答：对手停链 / 审查而不叫停的部分由 `CoreV4LQ.tla` 穷尽（R2-4.5：加判据 Q 后有界，62.5 天内成熟或退出）；叫停而不停链的部分由主模型穷尽（R2-4.4：最大停滞 54 天）。两者同时使用的组合只有上面的有界结论。
- **L02 闭合、L03 未运行**：时序性质 `LiveService == []<>(stall = 0 ∨ exited)`（`FairSpec`，TLC 活性检查，不用对称性）在 D1 少数派（`L01_live_min_d1`）与两域少数派（`L02_live_min_d1d2`，29 741 个不同状态、25 分钟）下成立。`L03`（`FREE_UNTIL` 的套索反例，负控）在 8 线程上限下未启动；同一变异体的安全性版本本轮仍被查出（`G1_N02_L22_free`：停滞 100 天不退出）。
- **A05、三片预算 4 的 B05 未运行**：按第一轮已见的规模（A05 在 BFS 第 53 层已有 1 050 万个不同状态，B05 预算 4 在第 28 层 330 万）与本轮 8 线程下约每分钟 20–30 万个不同状态的速度，两者都无法在单次 2 小时内穷尽，只能再得一个有界结论，故让位给能闭合的运行。A05 的行为由 `G4_A03`（D1 每届 ∈ {h, m, M}）与 `P_M02`（两片四链少数派）各覆盖一半，B05 预算 4 由静态的 `G2_M05`（每次入环都可为 M）覆盖。

### R2-5 新发现与对 v4 稿的修改建议

编号接第一轮的 F-1…F-5，本轮记 G-1…G-8。括号内为严重度；须主会话裁定的是 G-1、G-3、G-8（合约）与 G-2（节点规则数值）。

#### G-1（中 / 低）两个容量引理在“超龄重锚写入陈旧头记录 + 追赶轮换”下不成立

- **现象**：
  - 只可作废区（§4.5.3 说明 4，“`vo[3]` 被挤出时其叫停必已到期”）：`C2_vo4_lag26_re48` 违例，反例 `v4/traces/C2_vo4_lag26_re48.trace.txt`（63 步）。链卡在旧届 E0；E0 在届龄 50 天叫停（超龄 `act[0]` 可叫停到 51 天）；同日超龄重锚写入届龄 22 天的头记录 k\*，E0 进 `vo[0]`；k\* 未超龄，当日连签三次轮换追到最新届（k\*+1、+2、+3，届龄 15、8、1 天），E0 被推到 `vo[3]`；6 天后第四次轮换把 E0 挤出，此时它的叫停还剩 1 天。
  - `vetoTab`（说明 13，“同一链上同时有效的否决格 ≤ 5”）：`C1_veto5_lag26_re47` 违例，反例 `v4/traces/C1_veto5_lag26_re47.trace.txt`（61 步）。E0 在届龄 45 天否决；届龄 47 天重锚写入届龄 26 天的 k\*，当日追赶到 k\*+3，四届各自否决；两天后 k\*+4 入环并否决：E0（届龄 49 天，发出后第 4 天，仍在 96 h 内）、k\*（届龄 28）、k\*+1 … k\*+4 **六格同时有效**。
- **共同前提**：重锚写入值是“锚登记最新已成熟状态里的头记录”，合约只要求它的届龄 ≤ 26 天。已成熟状态若已停滞约三周（正是链会卡到超龄的那类时期：证明者断供、第 14 / 15 项 Defer、D4-9 拒收），k\* 就是一届旧届，而 NiuMeta 侧其后的届早已提交，诚实成员照 ROT-1 会立刻连签追赶。说明 13 的证明写“届龄 ≤ 30 天的届只有重锚写入的新届及其后 ≤ 1 届”，说明 4 写“`vo` 里各项入区都在 26 天之前”，都没有计入“重锚自己推入的三项 + 其后 7 天内至多 4 次轮换”。
- **边界**（机检）：只可作废区在 k\* 届龄 ≤ 21 天时成立，≥ 22 天不成立，与天粒度的取整无关；`vetoTab` 只在 k\* 届龄 = 26 天且“届龄 47 天发出否决”与“47 天 + ε 执行重锚”落在同一天时达到 6（届界间隔比 7 天多出几秒即可），其余情形 ≤ 5。
- **后果**（按机理，未另建模）：
  - `vetoTab`：第 6 个否决无格可写。若实现按“引理保证有格”而不处理满格，后果未定义；若回退，则此刻该动作已被 ≥ 5 个有效格阻止，被拒的届在任一格失效后可重发，不丢安全性。
  - 只可作废区：被挤出的在期叫停并入 `endedMax / stoodEndedMax`，此后不能再被 `resume`，`inEffectSinceMin()` 也不再看见它。对 M / A 届的叫停无实际差别；对 m 届，诚实多数须在被挤出之前（最短约 2 天）作废，RESUME-3 的硬上限（< 24 h）下够用；`confirmLive` 一侧，记录暂定时未满宽限、其后被挤出的叫停会被漏看（I-18(b′) 的一个角落，一次重锚至多一次）。
- **改法（三选一，须主会话裁定）**：
  - 甲（建议）：容量各加一格——`VO_SLOTS = 5`（环 8 项）、`VETO_SLOTS = 6`。机检：`C2_vo5_lag26_re47`、`C1_veto6_lag26_re47` 无违例。不新增失败分支，gas 上界由 640 格变 768 格、`observeBlocked` 由 7 × 128 变 8 × 128 项。
  - 乙：保留 4 / 5，把满格行为写成规范：`veto` 无格即回退；`rotate` 在将被挤出的 `vo` 项仍有在期叫停时回退（至多推迟轮换 5 天，远小于 26 天超龄线）。合约多两条回退分支，且“轮换可被一条在期叫停推迟”须进披露。
  - 丙：给超龄重锚的写入值加新鲜度（如届龄 ≤ 19 天）。不建议：已成熟状态停滞时重锚本身被挡住，链多卡一轮。
  - 无论取哪种，§4.5.3 说明 4、说明 13 与 §5.6 的形式化目标须改写为带上述前提的表述。

#### G-2（中：披露数值与 RESUME-3 公式）少数派叫停的供给率是“每链每周 1 次”，不是“每链每 48 天 2 次”

- **来源**：第一轮模型的抽象 A-3 把 m 届（攻击者 ≥ 叫停门限、不足过半数）一律当作“签不了轮换、卡在 `act[0]` 直到 48 天后重锚”。合约的 `rotate` 只要 `act[0]` 凑够动作门限，m 届里攻击者把自己的签名加上去就够（D1：诚实 65–85 席 + 攻击者 44–64 席 ≥ 99）。攻击者配合轮换时，每周入环一届新的 m 届，每届一次叫停（作废后封禁）。v4 §4.5.3 说明 5、I-30、§11.2、RESUME-3 的数值都取自第一轮的 F-5（“每 48 天 2 次”）。
- **机检**（单片、D1 每届 ∈ {h, m}、作废时延 24 h）：

| 运行 | 参数（其余为 v4 默认） | 性质 | 结果 | 最大停滞（天） | 最大 liveAge | 最长“停后恢复” | 按片最大停滞 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|---|---|
| G5_A01c_min_d1_coop | `adv=s1:1 d1=h,m cooprot=TRUE coopalive=TRUE` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 4 | 2 | 4 | 4 | 141430 / 28544 | 105 | 7s |
| G5_A01q_min_d1_rate | `adv=s1:1 d1=h,m rateweeks=10` | InvRate | 无违例 | - | - | - | - | 991 / 663 | 105 | 1s |
| G5_A01r_min_d1_coop_rate | `adv=s1:1 d1=h,m cooprot=TRUE rateweeks=10` | InvRate | **InvRate 违例** | - | - | - | - | 106062 / 41072 | 81 | 6s |
| G5_A02c_min_d1d2_coop | `adv=s1:1,s1:2 d1=h,m d2=h,m cooprot=TRUE coopalive=TRUE` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 未跑完（已探索部分无违例） | ≥8 | ≥2 | ≥8 | ≥8 | 21166381 / 1907134 | 37 | 720s |
| G5_M01c_ms2_min_d1_coop | `shards=2 adv=s1:1,s2:1 d1=h,m sym=s1,s2 cooprot=TRUE coopalive=TRUE` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 未跑完（已探索部分无违例） | ≥7 | ≥2 | ≥6 | ≥7 | 1677104 / 162702 | 31 | 103s |

  - 不配合轮换（第一轮的行为）：不存在“连续 10 个届周、每周都有停付日”的运行（`G5_A01q_min_d1_rate`，`InvRate` 无违例）。
  - 配合轮换：存在（`G5_A01r_min_d1_coop_rate`，`InvRate` 违例；反例 `v4/traces/G5_A01r_min_d1_coop_rate.trace.txt`：自第 14 天起每 7 天一届新 m 届、每届停付一天，无限持续）。
  - 单链配合轮换时最大连续停付由 2 天升到 4 天（`G5_A01c`：`act[0..2]` 三届各存一次，加当周新届）；两条链、两片的配置见表（`G5_A02c`、`G5_M01c`）。退出仍不可达、`liveAge` ≤ 2（“不覆盖未决暂定”之后退出时钟不受影响）。
- **含义**（由上面的每链速率按线性外推，属推算、非机检）：全部 2S 条链每届都是 m 届时，供给率为每天 2S / 7 次，而不是 S / 12 次。
  - I-30 / §11.2 的“作废时延取硬上限 24 h 时约 24 条链（12 片）即触及前提”应为**约 7 条链（4 片）**；“取目标 1 h 时约 576 条链”应为约 168 条链（超过 `MAX_SHARDS`，目标时延下不可达）。
  - RESUME-3 的硬上限 `min(24 h, 144 h / S)` 按同样的 2 倍余量应为 **`min(24 h, 42 h / S)`**：S = 2 时 21 h，S = 4 时 10.5 h，S = 12 时 3.5 h，S = 40 时约 1 h（即 40 片时目标时延本身已无余量）。
  - 触及前提之后的后果不变：付款被持续压住而不退出（`G1_R03`）。
- **建议**：只改数值与文字（I-30、§9.6 RESUME-3、§11.2、§4.5.3 说明 5 的“只可能来自两类届”一句），不改合约。若 40 片时 1 h 的作废时延做不到，须在开第 N 片的发布闸里加“各片每届 m 类占比”的观测，或回到 F-5 已记的治本方向（少数派叫停只停本片的叶，余-13）。
- 同一选项对否决的影响：单链每届 m 届 + 配合轮换仍拖不过过期（`V4_1_live_b0_coop`）；两条链未跑完（R2-4.3）。

#### G-3（中）L-4 的自撤规则 `R == stopSet` 可被同届任意一名攻击者阻断，诚实叫停的停滞杠杆仍在

- **现象**（`CoreV4Wd.tla`：一届 129 席、`T_stop` = 44、过半数 65，其中 A 席属攻击者；诚实方在条件成立时由 HS 席签叫停，条件消失满一天后按 RESUME-4 签自撤、非签名席按 RESUME-1 签作废；攻击者可随时把自己并入叫停集合）：

| 运行 | 常量 | 性质 | 结果 | 记录到的最大值 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|
| W0_wd_ANY_a1_hs99 | `A = 1 HS = 99 Rule = "ANY"` | InvBrake,InvRelease | **InvBrake 违例** | - | 96 / 7 | 4 | 1s |
| W0_wd_FULL_a0_hs99 | `A = 0 HS = 99 Rule = "FULL"` | InvBrake,InvRelease | 无违例 | - | 41 / 5 | 4 | 1s |
| W0_wd_FULL_a1_hs44 | `A = 1 HS = 44 Rule = "FULL"` | InvBrake,InvRelease | 无违例 | - | 97 / 6 | 4 | 1s |
| W0_wd_FULL_a1_hs99 | `A = 1 HS = 99 Rule = "FULL"` | InvBrake,InvRelease | **InvRelease 违例** | - | 98 / 8 | 4 | 1s |
| W0_wd_FULL_a20_hs44 | `A = 20 HS = 44 Rule = "FULL"` | InvBrake,InvRelease | 无违例 | - | 4201 / 25 | 5 | 1s |
| W0_wd_FULL_a21_hs44 | `A = 21 HS = 44 Rule = "FULL"` | InvBrake,InvRelease | **InvRelease 违例** | - | 1059 / 49 | 5 | 1s |
| W0_wd_FULL_a30_hs44 | `A = 30 HS = 44 Rule = "FULL"` | InvBrake,InvRelease | **InvRelease 违例** | - | 1738 / 66 | 4 | 1s |
| W0_wd_REMAIN_a1_hs99 | `A = 1 HS = 99 Rule = "REMAIN"` | InvBrake,InvRelease | 无违例 | - | 97 / 6 | 4 | 1s |
| W0_wd_REMAIN_a30_hs44 | `A = 30 HS = 44 Rule = "REMAIN"` | InvBrake,InvRelease | 无违例 | - | 8681 / 35 | 4 | 1s |
| W0_wd_REMAIN_a30_hs99 | `A = 30 HS = 99 Rule = "REMAIN"` | InvBrake,InvRelease | 无违例 | - | 8681 / 35 | 5 | 1s |

  - `InvBrake`（条件仍成立时攻击者抹不掉诚实叫停）：v4 规则成立；“任意子集可撤”（`ANY`，§8.5 建议的变异体）被查出。
  - `InvRelease`（条件消失两天后叫停不应仍在期，即 L-4 的目的）：v4 规则下只要该届有**一名**攻击者（`W0_wd_FULL_a1_hs99`）就不成立。反例 4 步：诚实方叫停 → 攻击者以“若干诚实签名 + 自己的签名”再调一次 `stop`，被并入 `stopSet`（§4.5.3 `stop` 行：在期时 `stopSet ∪= S`）→ 条件消失 → 自撤须 `R == stopSet`，攻击者不签即撤不掉，叫停站满 7 天，外加 72 h 补给等待与 7 天 `LIVE_STREAK`。
  - 同届作废（RESUME-1）只在叫停集合取最小（恰 44 席）且攻击者 ≤ 20 席时救得回来（`…_a20_hs44` 无违例，`…_a21_hs44`、`…_a30_hs44` 违例）；监控规则是“条件成立即自动签”，实际集合通常远大于 44。
- **与文稿的关系**：§4.5.3 说明 12 已写“任何一人拒签即撤不掉，回到原状态”，但把它当作安全性说明；它同时意味着 L-4 要消除的“约 13 天停滞杠杆”（复审 v4 L-4）对任何在该届有一席、且能廉价诱发叫停条件的对手仍然成立。这是不可变合约里新加的分支，部署后改不了。
- **改法（已验证，须主会话裁定）**：自撤条件改为 `R ⊆ stopSet ∧ |stopSet \ R| < T_stop`（撤回之后剩下的签名人已凑不成一次叫停），效果不变（抹去、`stopSet` 全体封禁）。`W0_wd_REMAIN_*`：`InvBrake` 与 `InvRelease` 在 A ≤ 30（h 届的全部范围）、HS = 44 / 99 下都成立。理由：诚实签名人不撤时剩余 ≥ `T_stop`，攻击者单方撤不掉；诚实签名人全撤后剩余只有并入的攻击者（h 届里 < `T_stop`），挡不住。对 m / M 届无变化（攻击者自己就有 `T_stop`，其叫停本来就归同届作废或自撤处理）。位图比较由“逐位相等”改为“子集 + 计数”，gas 同量级。
- 主模型里的 `selfwd` 只用到“攻击者撤自己的叫停”，两种写法在那里等价，R2-4.4 的结果不受影响。

#### G-4（披露 / 措辞）判据 L + Q 之后的残余：强制请求最坏约 62.5 天成熟；可无限期“停约 55 天、服务数天”而不退出

- **现象**：`Q2_Q_D1`、`Q3_Q_D2`、`Q7_*`（R2-4.5）：`InvServe` 成立，但已见的最大 `wait` 为 125 步（62.5 天），最大 `liveAge` 70 步（饱和）而未退出。
- **机理**：I-18(e) 与 D3 v6 第 15 项说明 6 写的是两分法——“要么在 `FQ_DEADLINE` 加出证与成熟期内进入已成熟状态，要么已证状态停止前进，落入约 49 天、至多 54 天退出的时间线”。漏了第三种：已证状态停住、但在退出线之前恢复。退出要两个时钟都满 35 天，而存活联署在 `lastLiveAt` 陈旧 14 天之内照签（加一周内的 `markAlive` 续期），所以对手可以让已证状态停约 55 天（模型：110 步）再恢复；恢复那一次推进只须消费“入队满 7 天”的请求。于是一笔请求最坏在入队后 7 + 55.5 天进入已成熟状态，且这一循环可以无限重复。
- **性质**：不是新漏洞。它与 I-19 M / A 行“间歇叫停可长期把桥压在低吞吐而不触发退出”同类，只是来源换成了停链 / 不收录以太坊终局记录；每个循环里对手必须把满 7 天的强制请求全部消费掉。v3 下同一对手可以永久不服务（`Q0_v3_D1`、`Q0_v3_D1_censor`）。
- **建议**：只改文字。I-18(e)、§11.2“部署之后”一段、D3 v6 §6.3 第 15 项说明 6 写成“任一入队请求在入队后至多约 62 天内进入已成熟状态，否则桥（或该片）进入退出；对手可反复把服务压到每约 55 天一次”，并列入持续公示项。若要压低这一上界，可动的是 ALIVE-2 的 14 天与 `N_EXIT`，不在本轮范围。

#### G-5（订正）第 14 项“至多混入一段”只对一次性倒填成立

- D3 v6 §6.3 第 14 项说明 4：首见锚定使倒填“至多混入一段，上限 100 × G ≈ 16.7 h，不足以凑够 C”。这对“停 30 天后一次补出一串倒填块”成立；但对手可以**每段都这样做**：每隔 ≤ 16.7 h 突发出 100 块，块头时间在段内以 600 s 间隔回填，段末检查点块及时可见。每一段都被锚定、段内间隔都 ≤ G，覆盖按满额计。
- `CoreV4L.tla`（12 h 一步，一次突发连同其前 16.7 h ≤ 一步记入）：

| 运行 | 常量 | 性质 | 结果 | 记录到的最大值 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|
| L1_item14_anchor | `Rule = "anchor" Sneak = TRUE RealMin = 4` | InvL,InvResume | 无违例 | - | 32769 / 16384 | 15 | 1s |
| L1_item14_anchor_min5 | `Rule = "anchor" Sneak = TRUE RealMin = 5` | InvL | **InvL 违例** | - | 979 / 978 | 15 | 1s |
| L1_item14_anchor_nosneak | `Rule = "anchor" Sneak = FALSE RealMin = 7` | InvL,InvResume | 无违例 | - | 32769 / 16384 | 16 | 2s |
| L1_item14_header | `Rule = "header" Sneak = TRUE RealMin = 4` | InvL | **InvL 违例** | - | 405 / 404 | 13 | 2s |
| L1_item14_none | `Rule = "none" Sneak = TRUE RealMin = 4` | InvL | **InvL 违例** | - | 365 / 364 | 13 | 1s |

  - 无第 14 项、或只看块头时间（无首见锚定）：窗口内只有 1 步真实出块也签（`L1_item14_none`、`L1_item14_header`，`InvL` 违例）。
  - 有首见锚定：签出 ⇒ 7 天窗口内至少 4 步真实出块（`L1_item14_anchor`；下界是紧的，`…_min5` 违例）；若段内完全不能回填则为 7 步（`…_nosneak`）。
- **含义**：判据 L 实际保证的是“7 天内有 ≥ 6 个按时可见的检查点段（约 504 个块、彼此相隔 ≤ 16.7 h）”，不是“墙钟 3.5 天在运行”。它把“每 30 天放行几块”抬高到“每次刷新前 3.5 天里每 ≤ 16.7 h 突发一次”，文稿自己的表格（“每 G 出 1 块并长期保持：算在场”）已含这一档；真正把审查变成“放行或全停”的是判据 Q。建议把说明 4 的“至多混入一段”改为“每个及时的段至多回填本段 16.7 h”，并在 §20 残余里写明 L 单独不防“低频突发 + 空块”。不涉及参数改动。

#### G-6（量化 / 披露）灌队使“长停后不误入退出”的余量变小；证明者断供的退出边界

`CoreV4LQ.tla` 的诚实链配置（R2-4.6 的 `Q5_*`、`Q6_*`），一步 12 h，出证与成熟期未计（实际再减去数小时）：

| 情形 | 不误入退出的最长时长（模型） | 文稿口径 |
|---|---|---|
| NiuMeta 停链 D，无第 14 / 15 项（v3 / D3 v5） | 34.5 天（`Q5_hon_out69_v3` 无违例，`out70` 退出） | D < 35 d |
| 停链 D，有第 14 项（队列为空或只有零星请求） | 31.5 天（`out63` 无违例，`out64` 退出） | D ≲ 30 d（D3 v6 §6.3 第 14 项说明 7） |
| 停链 D，且停链期间 `ForceQueue` 被以合约上限持续灌队 | **28 天**（`Q5_hon_out56_LQ_flood1` 无违例，`out57` 退出） | 未写 |
| 以太坊终局证明者全体断供（链照常出块），队列只有零星请求 | 56 天（`Q6_hon_ethout112_flood0` 无违例，`113` 退出） | “断供 > 7 天即出金停”（已披露），退出边界未写 |
| 同上，且被持续灌队 | 44 天（`Q6_hon_ethout88_flood1` 无违例，`89` 退出） | 未写 |

- **机理**：恢复后的第一个检查点须同时过第 14 项（在场累计 3.5 天）与第 15 项 (b) / D4-9(b)（入队满 7 天的请求全部已消费）。停链 D 天期间灌入的积压要按“消费 16 / 6 s − 入队 8 / 12 s”的净速率清，清到 7 天线以内约需 (D − 7) / 3 天；D ≥ 17.5 天时它比 3.5 天长。于是不误入退出的条件由 `D + 3.5 d < 35 d` 变为 `D + (D − 7 d) / 3 < 35 d`。
- **代价估计**（推算）：以上限灌 28 天约 160 万条入队；每条按 7 万 gas、5 gwei、ETH 3 000 美元计约 170 万美元。它只在 NiuMeta 已经停了四周时才把“还能恢复”变成“不可逆退出”，窗口约 3.5 天宽。
- **建议**：不改参数。把 D3 v6 §6.3 第 14 项说明 7“灾难性长停：D ≲ 30 d”补一句“停链期间 `ForceQueue` 被持续灌队时为 D ≲ 28 d”；CORE §4.9 说明 6 的证明者断供一条补上退出边界。若要消掉这一项，可让 D4-9(b) 的期限对“链停顿时段”顺延（即 `requiredBy` 按 NiuMeta 块头时间的在场时长计），属合约 / 锚登记改动，本轮未建模。

#### G-7（低，数值与节点规则）两处小订正

- **“至多 54 天”应为“至多 55 天”**：静态组成下最大停滞 54 天（`G4_A03`、`G2_M05`、`G2_M05s4`、`G2_M05c`），适应性收买一届 M 时 55 天（`G2_B05_ad3_M_b2`；第一轮 `B05_ad3_M_b2_recap14` 同）；半天粒度的 `CoreV4LQ.tla` 给出已证状态可停 110 步（55 天）而不退出、111 步退出。I-18(c)、I-19、§11.2、D3 v6 第 14 项应对表里的“至多 54 天”按 55 天写，或注明前提。
- **`confirmLive` 到点提交成为承重规则**：v4“不覆盖未决暂定”之后，一条无人确认的暂定会把其后 5 天内的新暂定都挡掉。接力供给 ≥ 每天一次且全体提交者缺席时，退出重新可达（`G1_R05_relay_lazy`，约第 52 天）；两域少数派而无接力时无影响（`G1_N07m`）。v3 的覆盖语义没有这条依赖（但有 F-2）。M-3(c) 的门禁负例（预判“将被作废”而不提交 ⇒ 判失败）须保留，并建议在 §9.6 写明“任何人可调、无须等待轮值”。

#### G-8（中）自撤抹掉“已站满 24 h”的叫停，使 M 届绕过 `LIVE_STREAK`

- **现象**：R2-4.4 的 `G4_W5`（v4）对 `G4_W5w`（不允许自撤）。v4 的 `resume` 自撤分支与同届作废一样“抹去、不入历史”，不区分该叫停是否已经连续生效满 `STOP_GRACE`。M 届（过半数、作废不了）于是可以把一次叫停站到退出线当天再撤：`stoodEndedMax` 不记、`LIVE_STREAK` 不起算、72 h 补给等待也没有，`observe` 当场刷新 `lastLiveAt`。
- **与设计意图的冲突**：`LIVE_STREAK`（B7-4）就是为了让“站住的叫停刚结束”不算恢复正常服务；v3 下 M 届的叫停作废不了，这条规则对它恒生效。说明 12 评估 M / A 届时只算了“< 24 h 即撤”。影响限于活性：`InvStall` 的 54 天上界不变，退出仍可达，对手换来的是“不退出的反复冻结”里更高的冻结占比（机检到的差别：两次 ≥ 30 天冻结之间的付款日，v4 可压到 ≤ 4 天，不自撤时做不到）。
- **改法（候选，机检结果见下表；须主会话裁定）**：自撤时若该叫停已满宽限（`now ≥ stopSince + STOP_GRACE`），不抹去，而是按“此刻结束”处理——`stopUntil := now` 并入 `endedMax / stoodEndedMax`，72 h 与 7 天照常起算，签名人照常封禁；未满宽限的自撤仍抹去。诚实叫停的正当用途（条件只持续几分钟到几小时）不受影响；条件持续超过一天后才撤的，仍比站满 7 天早结束。同届作废分支不动（R-15）。

| 运行 | 参数（其余为 v4 默认） | 性质 | 结果 | 最大停滞（天） | 最大 liveAge | 最长“停后恢复” | 按片最大停滞 | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|---|---|
| G0_A02_v3_recheck | `v3 adv=s1:1,s1:2 d1=h,m d2=h,m` | InvStall,InvConfirm,InvNoExit | 无违例 | 4 | 5 | 4 | 4 | 136759 / 35701 | 105 | 6s |
| G4_A03f_maj_d1_wdtail | `adv=s1:1 d1=h,m,M mut=WD_TAIL stallmax=54` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 53 | 54 | 5115540 / 1337761 | 105 | 127s |
| G4_W5f_M_nocoop_duty_wdtail | `adv=s1:1 d1=h,M mut=WD_TAIL reclen=30 svcmax=3` | InvDuty | 无违例 | - | - | - | - | 14303197 / 3747155 | 154 | 358s |

- 机检：改法下“两次 ≥ 30 天冻结之间付款日 ≤ 4 天”不可达（`G4_W5f`），最长停后恢复回到 53 天、停滞上界仍 54 天（`G4_A03f`），与不允许自撤时一致；v3 开关下的回归状态数不变（`G0_A02_v3_recheck`：136 759 / 35 701），即加这个开关没有改动其它行为。未验证的：改法与 `cooprot`、多片的组合。
- 与 G-3 的关系：两处都改在 `resume` 的自撤分支，互不冲突（G-3 管“谁能撤”，G-8 管“撤了之后留不留尾巴”）。

### R2-6 局限与未闭合

- 第一轮 §8 的局限全部继承：结论是对抽象模型而言；一天（`CoreV4LQ / L` 为 12 h）之内的竞态统一判给对手；届组成取“对手在允许集合内任选”的最坏情形、不带抽样概率；作废时延取 RESUME-3 的 24 h 硬上限。
- **CPU 上限的影响**：16:25 协调方下达“全部 TLC 运行合计 ≤ 16 个工作线程”。当时在跑的三个 JVM 立即用 `taskset` 压到共 16 个核；离完成尚远的 `P_A10` 手动停止；`P_M02` 已到 BFS 第 97 层，保留原 28 线程但钉在 10–13 个核上跑完（17:15）；此后新起的运行工作线程合计 ≤ 16、`ParallelGCThreads = 2`。18:15 上限再降到 ≤ 8 个工作线程：当时在跑的 `L02`（10 线程）与 `G2_K1n`（6 线程）钉到共 8 个核上跑完，其后单路串行、每次 ≤ 8 线程。吞吐先后降到约三分之一、六分之一，下列配置因此只有有界结论或未运行。
- **一次操作失误**：18:15 改 `run4.sh` 时就地重写了正在被 bash 读取的脚本，`G2_K1n` 首次运行（`stallmax=119`，已到 BFS 第 125 层）结束时日志被截断，结果丢失；已按 `stallmax=60` 重跑并得到违例（表中即重跑结果）。`L02` 的日志在同一问题发作前已隔离，未受影响；其它运行均在脚本改动之后启动或用 `sed -i`（换 inode）改动，不受影响。
- **只有有界结论的**（表中“未跑完”各行，结论只对“BFS 深度 − 2”天以内的行为成立）：`P_A10`（58 天）、`P_A11`（24 天）、`G2_M05a`（三片、D1 为 A 类：30 天）、`G1_S06c`（SI 窗口 + 少数派 + 配合轮换：37 天）、`G5_A02c`（两域少数派 + 配合轮换：35 天，已见最大停滞 8 天）、`G5_M01c`（两片 D1 少数派 + 配合轮换：29 天）、`G4_W6`（M 届 + 配合轮换：27 天）；否决模型 `V4_2_live_b0_coop`（两条链每届 m 届 + 配合轮换：提案入队后约 50 天，全程 52 天）；`Q2_Q_D1_serve`（多给对手一个被支配的模式 `serve`：61 步内）。
- **未运行**：`P_A05`、三片预算 4 的 `P_B05`、活性模式 `L03`（理由见 R2-4.8）；`lists/G2_deferred.txt` 的 8 项（`M05b`、`M09`、`M04`、`B05s4`、`K2`、`M05s4n`、`E3b`、`E6b`，均为已闭合结论的对称或加宽变体）；`G4_W1 / W1w / W4 / W4w`、`Q7_LQ_D2`；A 类 + 扣住推进 + 按片退出的 `G2_E1 / E1x / E1n / E4`（由 `G2_E1b*` 代替）。清单都在 `lists/`，可原样重跑。按 8 线程估计：能闭合的部分（`G2_deferred` 8 项与 `L03`）合计约 1.5–2 小时；其余（`P_A05 / A10 / A11 / B05`、各 `cooprot` 配置）单次 2 小时内只能再得有界结论。
- **`cooprot / coopalive`（攻击者成员配合轮换 / 存活）只在小配置上穷尽**：单链少数派（`G5_A01c / A01r`）、三片 M 届配合签存活（`G2_M05c`）、单片 M 届配合签存活（`G2_K1`）、单链否决（`V4_1_live_b0_coop`）。`P_M02`、`G1_S07`、`G4_A03` 等大配置的“无违例”是在这两个选项关闭时得到的；打开后的两链 / 两片配置（`G5_A02c`、`G1_S06c`、`V4_2_live_b0_coop`）都未跑完。G-2 的结论（供给率）不依赖它们，但“配合轮换下 SI 窗口 + 少数派不退出”（F-2 的修复在更强对手下是否仍成立）目前只有 `G1_S06c` 的有界结果（自创世起 37 天以内无违例），**不能算闭合**。
- 主模型的付款前置仍是“已证时间新鲜 ⇒ 当日可付”（M-2 所指）；带 `halt` 的主模型运行（`P_A10 / A11`、`G2_E*`）因此不区分“放行”与“照收出金”，后者由 `CoreV4LQ.tla` 单独处理，两个模型没有合成一个。
- `CoreV4LQ.tla` 的 `Q7_*`（L 与 Q 同开、对手在场历史用计数抽象）是保守的过近似；`CoreV4Wd.tla` 只数人数、不建具体签名集合；`CoreV4VetoCap.tla` 取“每 7 天整一届”的最密间隔，边界情形用 `ReanchorAt = 47 / 48` 两种取整包夹。
- 约简的可靠性：第一轮的 R-1（每天至多一次叫停、一次收买）沿用；R-3（`HardHeadOnly`）在自撤规则下不可靠，本轮未用；片对称性只用于地位相同的片。
- Apalache：本轮未再运行（第一轮已确认它在这类长时程规约上取不到有意义的界）。

<!-- V4-END -->

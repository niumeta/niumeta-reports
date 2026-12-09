# ES-D11-CORE v3：TLA+（TLC / Apalache）形式化检查

> **第二轮（v4，2026-11-27）在文末“第二轮（v4）”一节**：对 CORE v4 / D3 v6 的复验、新发现 G-1…G-8 与未闭合项；本页以下 §0–§8 是第一轮（v3）的记录。

> 任务 A2 · T4 形式化验证 · 2026-11-27 · 只写 `〈模型目录〉/**`，未改仓库、未改 v3 稿、未派子代理。
> 对象：`〈内部文稿 es-d11-core-v3〉`（差量，基线 v2）；对照：显式枚举模型 `〈模型目录〉/../v3/d11core_v3_mc.py`（下称 Python 模型）。
> 全部数字来自本目录 `results.log` 与 `runs/<名称>/tlc.log`；反例在 `traces/`。

## 0. 结论

1. **L22 已闭合**。v2 式变异体（调用方自选叫停期限 `FREE_UNTIL`，两域少数派）作为负控**被查出**：出金停滞到第 101 天仍未退出（`N02_L22_free`，6,003,816 个不同状态、413 s），并在该变异体的全状态空间上确认退出不可达（`N02b`），即冻结是永久的。v3 规则下同一场景**穷尽无违例**，且不带时间上界：停滞 ≤ 4 天、退出不可达（`A02_min_d1d2`，35 701 状态）。Python 模型在此处是 H = 30 截断于 600 万状态。
2. **v3 在其声明前提内成立的性质**（均为全状态空间穷尽、无时间上界，见 §5）：届内少数派在 1–3 片、≤ 3 条对手链、或 ≤ 4 次适应性收买下迫使不了退出，停滞有界（不含 SI 事件；含 SI 事件时见 F-2）；单届过半数（M）在单片 / 两片下约 49 天、至多 54 天迫使退出（与 I-18(c) 的“至多 56 天”相容）；SI 永不终定时经退出解冻；退出闩、D2 下限闩、按片退出闩不可逆；否决的 72 h 撤销宽限、27 / 30 天龄限、作废后 72 h 延迟、共用封禁表各自的变异体都被查出。
3. **发现 4 项 v3 稿的问题**（§7，均附反例轨迹与改法验证）：
   - **F-1（高，多片）**：≥ 3 片时，某条链的在任届为 M（过半数、不到动作门限）即可**永久冻结而不退出**。原因是 ALIVE-3 的“存在待生效的超龄重锚”没有上界，其它片的诚实席在每个 21 天重锚时间锁里照签存活联署。I-18(c) / I-19 的“M 约 49 天迫使退出”只在单片、两片成立。
   - **F-2（中）**：SI 正常窗口（72 h + 30 d）结束后的 2 天整定期挡不住“两次相邻的新鲜少数派叫停 + `observe` 覆盖暂定刷新”：作废时延接近 24 h 硬上限时，届内少数派在 SI 正常窗口刚结束时**迫使退出**（违反 A-M1 的目的与 I-30）。
   - **F-3（中）**：§9.6 ALIVE-3 的 SI 原因与合约闸同界（30 d + 35 d），使“SI 永不终定”时的实际退出时点从约第 73 天推迟到约第 108 天；Python 模型实现的是 30 d，文稿与模型不一致。
   - **F-4（低，稳健性）**：`confirmLive` 的窗口上界（`liveProvAt + 6 d`）与可回签 1 天的 `issuedAt` 不相容；若前 5 天没有诚实方调用，站住的不可作废叫停下的暂定刷新会被确认。
4. **一项量化披露（F-5）**：I-30“少数派阻不住补给、迫使不了退出”成立的前提是“少数派叫停的供给率 × 作废时延 < 1”。模型给出供给率：无收买时每链每个重锚周期（48 天）至多 2 次，每次收买 +1 次。作废时延取 RESUME-3 硬上限（< 24 h）时，约 24 条链（12 片）即可持续停付而不退出；v3 文本下对手还可改为让 `lastLiveAt` 停住，约第 55 天迫使退出。这是 v2 起就有的前提，建议写入披露。
5. **未闭合的**：`M02`（两片四条链全为少数派）只穷尽到自创世起 86 天（有界）；`A05`、`A10`、`A11`（M / A 型并可阻断推进，即 L26 / L29 的冻结场景）与三片下预算 4 的收买运行未跑完（§5.1、§5.5、§8），本检查对它们不下结论。 Apalache：能运行、类型检查通过，但只走到 1–2 步，没有取得有意义的界（§5.10）。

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
- 运行：`./mk.py <名称> k=v ... && ./run.sh <名称> <workers> <Xmx>`；批量 `./batch.sh lists/F_A.txt 18 10g`。`run.sh` 固定 `nice -n 10`、`timeout 7200`（单次 ≤ 2 h）；单次 `-Xmx` ≤ 20 g，另可用 `FPG=` 给指纹集堆外内存，单次合计 ≤ 32 GiB。若干批次并发运行（机器 96 核）。13:39 起按协调方要求把全部 JVM 合计压到 ≤ 24 GiB，当时未完成的大配置被中止（§8）。实际最长的一次完成运行是 `B04_ad1_mM_b3`（743 s，16,807,474 个不同状态）。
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

| 运行 | 参数（其余默认） | 检查的性质 | 结果 | 最大停滞（天） | 最大 liveAge（天） | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|
| A00_none | `-` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 0 | 1 | 9 / 8 | 8 | 2s |
| A01_min_d1 | `adv=s1:1 d1=h,m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 2 | 3 | 1005 / 425 | 105 | 1s |
| A02_min_d1d2 | `adv=s1:1,s1:2 d1=h,m d2=h,m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 4 | 5 | 136759 / 35701 | 105 | 5s |
| A02f_min_d1d2_noovw | `adv=s1:1,s1:2 d1=h,m d2=h,m obsoverwrite=FALSE` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 4 | 2 | 68517 / 29741 | 105 | 4s |
| A03_maj_d1 | `adv=s1:1 d1=h,m,M` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 3207939 / 1065474 | 105 | 37s |
| A04_maj_d2 | `adv=s1:2 d2=h,m,M` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 3207939 / 1065474 | 105 | 39s |
| A06_ops2_min_d1 | `adv=s1:1 d1=h,m opsfail=s1:2` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 2 | 3 | 7025 / 2998 | 140 | 3s |
| A07_nmdeath | `nmdeath=TRUE` | InvStall,InvConfirm ; ExitLatch | 无违例 | 40 | 35 | 320 / 303 | 42 | 1s |
| A07b_nmdeath_min_d1d2 | `adv=s1:1,s1:2 d1=h,m d2=h,m nmdeath=TRUE` | InvStall,InvConfirm ; ExitLatch | 无违例 | 40 | 35 | 2806212 / 977802 | 115 | 34s |
| A08_min_d1_vlat2 | `adv=s1:1 d1=h,m vlat=2` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 4 | 5 | 3156 / 987 | 105 | 2s |
| A08b_min_d1d2_vlat2 | `adv=s1:1,s1:2 d1=h,m d2=h,m vlat=2` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 8 | 9 | 627226 / 142576 | 105 | 11s |
| A09_maj_d1_noreanchor | `adv=s1:1 d1=h,m,M reanchor=FALSE` | InvStall,InvConfirm ; ExitLatch | 无违例 | 34 | 35 | 496774 / 178961 | 66 | 9s |
| A09b_M_d1_noreanchor_ms3 | `shards=3 adv=s1:1 d1=h,M reanchor=FALSE` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 528943 / 208222 | 66 | 19s |
| A12_min_d1d2_weekoff3 | `adv=s1:1,s1:2 d1=h,m d2=h,m weekoff=3` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 4 | 5 | 138499 / 36181 | 105 | 6s |
| A13_maj_d1_weekoff3 | `adv=s1:1 d1=h,m,M weekoff=3` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 3357104 / 1119470 | 105 | 42s |

- `A00–A02`、`A06`、`A12`：少数派（D1、两域、D2 运维失误）迫使不了退出，停滞 ≤ 2 / 4 天。对应 Python 的 L0–L2、L17。
- `A03 / A04 / A13`：某届过半数（M）可迫使退出，最大停滞 54 天（I-18(c)：约 49 天，至多 56 天）。对应 L10 / L27，这里不需要“最劣叫停项”抽象，也没有 H。
- `A07 / A07b`：NiuMeta 停摆 ⇒ 经退出解冻，停滞 ≤ 40 天（L16）。
- `A08 / A08b`：作废时延 2 天（超过宽限）。**天精确刻度下单片仍迫使不了退出**（停滞 4 / 8 天）。Python 的 L3 / L4 / L28 在缩比刻度下得到退出，是因为那里届长只有 2 刻；按 v2 §4.5.3 说明 3 的条件“作废延迟 × 每周可叫停的届数 ≥ 1 周”，单片两条链远不满足。链多时才可达，见 §7 F-5。
- `A09`：超龄重锚不可进行时（L-2），M 届的叫停止于届龄 51 天；单片在约第 35 天已退出。
- `A05`（两域各届 ∈ {h, m, M}）、`A10`（M 届并可阻断已证时间推进，即 L26 的近似）、`A11`（A 型）三个大配置在内存上限（全部 JVM 合计 24 GiB）与时限内**未跑完**：`A05` 停在 BFS 第 53 层（1 050 万不同状态）、`A10` 停在第 58 层（1 750 万不同状态），已生成的状态上 `InvConfirm`、`ExitLatch` 无违例，`InvStall` 在这一深度内本就不可判；`A11` 未启动。它们不计入已闭合的结论。

### 5.2 SI 退出闸

| 运行 | 参数（其余默认） | 检查的性质 | 结果 | 最大停滞（天） | 最大 liveAge（天） | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|
| S01_si_forever_gate | `simode=forever alive3si=gate` | InvStall,InvConfirm ; ExitLatch | 无违例 | 108 | 35 | 794 / 778 | 112 | 2s |
| S01w_si_forever_gate_witness107 | `simode=forever alive3si=gate stallmax=107` | InvStall | **InvStall 违例** | - | - | 792 / 778（在首个违例处停止） | 112 | 1s |
| S02_si_forever_window | `simode=forever alive3si=window` | InvStall,InvConfirm ; ExitLatch | 无违例 | 73 | 35 | 551 / 534 | 77 | 2s |
| S02w_si_forever_window_witness72 | `simode=forever alive3si=window stallmax=72` | InvStall | **InvStall 违例** | - | - | 549 / 534（在首个违例处停止） | 77 | 2s |
| S03_si_forever_gate_min_d1 | `simode=forever alive3si=gate adv=s1:1 d1=h,m` | InvStall,InvConfirm ; ExitLatch | 无违例 | 109 | 35 | 120124 / 56926 | 133 | 7s |
| S04_si_forever_window_min_d1 | `simode=forever alive3si=window adv=s1:1 d1=h,m` | InvStall,InvConfirm ; ExitLatch | 无违例 | 74 | 35 | 124842 / 53574 | 126 | 7s |
| S05_si_window_none | `simode=window` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 33 | 34 | 560 / 287 | 41 | 2s |
| S06_si_window_min_d1 | `simode=window adv=s1:1 d1=h,m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | **InvNoExit 违例** | ≥35 | ≥35 | 36301 / 11385（在首个违例处停止） | 64 | 3s |
| S06f_si_window_min_d1_noovw | `simode=window adv=s1:1 d1=h,m obsoverwrite=FALSE` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 35 | 35 | 84306 / 28905 | 105 | 6s |
| S06r_si_window_min_d1_recoverresets | `simode=window adv=s1:1 d1=h,m recoverresets=TRUE` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 35 | 35 | 131278 / 43026 | 105 | 9s |
| S07_si_window_min_d1d2 | `simode=window adv=s1:1,s1:2 d1=h,m d2=h,m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | **InvNoExit 违例** | ≥35 | ≥35 | 513638 / 126605（在首个违例处停止） | 45 | 12s |
| S07f_si_window_min_d1d2_noovw | `simode=window adv=s1:1,s1:2 d1=h,m d2=h,m obsoverwrite=FALSE` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 37 | 35 | 10124208 / 2739392 | 105 | 131s |
| S07r_si_window_min_d1d2_recoverresets | `simode=window adv=s1:1,s1:2 d1=h,m d2=h,m recoverresets=TRUE` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 37 | 35 | 18680049 / 4245317 | 105 | 567s |
| S08_si_forever_window_recoverresets | `simode=forever alive3si=window recoverresets=TRUE` | InvStall,InvConfirm ; ExitLatch | 无违例 | 73 | 35 | 551 / 534 | 78 | 3s |
| S09_si_window_b2_noovw | `simode=window budget=2 bribeto=m obsoverwrite=FALSE` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 35 | 35 | 3443582 / 840633 | 98 | 30s |
| S09t_si_window_b2_text | `simode=window budget=2 bribeto=m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | **InvNoExit 违例** | ≥35 | ≥35 | 3036715 / 605819（在首个违例处停止） | 40 | 26s |

- `S01–S04`：SI 永不终定 ⇒ 经退出解冻（H-2）。最大停滞 108–109 天（ALIVE-3 按 v3 文本）对 73–74 天（按 Python 模型的写法），见 F-3。
- `S05`：正常窗口内、无对手：不退出，停滞 33 天（= 72 h + 30 d）。
- `S06 / S07`：正常窗口 + 届内少数派：**v3 文本下退出可达**，见 F-2。`S06r / S07r`（退出时钟 (a) 自 `recoveredAt` 重新起算）与 `S06f / S07f`（暂定刷新不被覆盖）下不可达；`S09t / S09` 是没有静态对手、只有两次少数派级收买时的同一对比（文本下退出可达，不覆盖时不可达）。

### 5.3 负控（变异体须被查出）

| 运行 | 参数（其余默认） | 检查的性质 | 结果 | 最大停滞（天） | 最大 liveAge（天） | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|
| N01_L21_free | `adv=s1:1 d1=h,m mut=FREE_UNTIL stallcap=101 stallmax=100` | InvStall | **InvStall 违例** | ≥100 | ≥3 | 208429 / 67808（在首个违例处停止） | 114 | 5s |
| N01b_L21_free_noexit | `adv=s1:1 d1=h,m mut=FREE_UNTIL stallcap=12 stallmax=12` | InvNoExit | 无违例 | 12 | 3 | 35277 / 11352 | 105 | 3s |
| N02_L22_free | `adv=s1:1,s1:2 d1=h,m d2=h,m mut=FREE_UNTIL stallcap=101 stallmax=100` | InvStall | **InvStall 违例** | ≥100 | ≥5 | 31219707 / 6003816（在首个违例处停止） | 111 | 413s |
| N02b_L22_free_noexit | `adv=s1:1,s1:2 d1=h,m d2=h,m mut=FREE_UNTIL stallcap=12 stallmax=12` | InvNoExit | 无违例 | 12 | 5 | 3858269 / 730150 | 105 | 63s |
| N03s_M_GRACE_IMMEDIATE | `adv=s1:1 d1=h,M mut=GRACE_IMMEDIATE` | InvConfirm | **InvConfirm 违例** | ≥0 | ≥1 | 18 / 17（在首个违例处停止） | 13 | 1s |
| N04_si_unbounded | `simode=forever mut=SI_UNBOUNDED` | InvStall | **InvStall 违例** | ≥119 | ≥35 | 884 / 882（在首个违例处停止） | 128 | 2s |
| N05_si_norecw_min_d1 | `simode=window adv=s1:1 d1=h,m mut=NO_RECOVER_W` | InvNoExit | **InvNoExit 违例** | ≥34 | ≥35 | 22110 / 6941（在首个违例处停止） | 53 | 4s |
| N05f_si_norecw_min_d1_noovw | `simode=window adv=s1:1 d1=h,m obsoverwrite=FALSE mut=NO_RECOVER_W` | InvNoExit | **InvNoExit 违例** | ≥34 | ≥35 | 18936 / 6858（在首个违例处停止） | 51 | 4s |
| N06_si_nogate_min_d1 | `simode=window adv=s1:1 d1=h,m mut=NO_SI_GATE` | InvNoExit | **InvNoExit 违例** | ≥35 | ≥35 | 38322 / 11996（在首个违例处停止） | 68 | 4s |
| N06b_si_nogate_min_d1d2 | `simode=window adv=s1:1,s1:2 d1=h,m d2=h,m mut=NO_SI_GATE` | InvNoExit | **InvNoExit 违例** | ≥35 | ≥35 | 485938 / 119984（在首个违例处停止） | 44 | 11s |
| N06bf_si_nogate_min_d1d2_noovw | `simode=window adv=s1:1,s1:2 d1=h,m d2=h,m obsoverwrite=FALSE mut=NO_SI_GATE` | InvNoExit | 无违例 | 37 | 35 | 10124208 / 2739392 | 105 | 309s |
| N06c_si_nogate_min_d1_vlat2 | `simode=window adv=s1:1 d1=h,m vlat=2 mut=NO_SI_GATE` | InvNoExit | **InvNoExit 违例** | ≥35 | ≥35 | 80325 / 21227（在首个违例处停止） | 48 | 5s |
| N06cf_si_nogate_min_d1_vlat2_noovw | `simode=window adv=s1:1 d1=h,m vlat=2 obsoverwrite=FALSE mut=NO_SI_GATE` | InvNoExit | **InvNoExit 违例** | ≥35 | ≥35 | 69012 / 19973（在首个违例处停止） | 47 | 6s |
| N06d_si_v3_min_d1_vlat2 | `simode=window adv=s1:1 d1=h,m vlat=2` | InvNoExit | **InvNoExit 违例** | ≥35 | ≥35 | 77109 / 20394（在首个违例处停止） | 51 | 4s |
| N06df_si_v3_min_d1_vlat2_noovw | `simode=window adv=s1:1 d1=h,m vlat=2 obsoverwrite=FALSE` | InvNoExit | **InvNoExit 违例** | ≥35 | ≥35 | 68621 / 19850（在首个违例处停止） | 47 | 5s |
| N06f_si_nogate_min_d1_noovw | `simode=window adv=s1:1 d1=h,m obsoverwrite=FALSE mut=NO_SI_GATE` | InvNoExit | 无违例 | 35 | 35 | 84306 / 28905 | 105 | 5s |
| N06r_si_nogate_min_d1_recoverresets | `simode=window adv=s1:1 d1=h,m recoverresets=TRUE mut=NO_SI_GATE` | InvNoExit | 无违例 | 35 | 35 | 131278 / 43026 | 105 | 9s |
| N07_lazy_M_confhi6 | `adv=s1:1 d1=h,M mut=LAZY_CONFIRM confhi=6` | InvConfirm | **InvConfirm 违例** | ≥11 | ≥12 | 2831 / 651（在首个违例处停止） | 21 | 3s |
| N07b_lazy_M_confhi6_nobackdate | `adv=s1:1 d1=h,M mut=LAZY_CONFIRM confhi=6 backdate=FALSE` | InvConfirm | 无违例 | 54 | 35 | 3439476 / 1403494 | 105 | 48s |
| N07c_lazy_M_confhi5 | `adv=s1:1 d1=h,M mut=LAZY_CONFIRM confhi=5` | InvConfirm | 无违例 | 54 | 35 | 6839701 / 2101040 | 105 | 89s |
| N08_M_ms2_free | `shards=2 adv=s1:1,s2:1 d1=h,m sym=s1,s2 mut=FREE_UNTIL stallcap=101 stallmax=100` | InvStall | **InvStall 违例** | ≥100 | ≥5 | 16134227 / 3104052（在首个违例处停止） | 113 | 359s |

- `N01 / N02`（**L21 / L22**）：`FREE_UNTIL` 被查出：停滞到 101 天仍未退出；`N01b / N02b` 在同一变异体的全状态空间上（停滞计数器在 12 饱和以缩小空间）确认退出不可达，即冻结是永久的。`N08` 是同一变异体在两片、对手跨片时的结果。
- `N03s`（L29，`GRACE_IMMEDIATE`，即 v2 的 `observe`）：被查出，13 步：M 届叫停当天 `observe` 直接刷新了 `lastLiveAt`（`InvConfirm` 违例）。v3 规则下 `InvConfirm` 在全部带 M 的运行中无违例。（Python 的 L29 用“M / A + 阻断推进”场景展示由此导致的冻结；对应的大配置 `A10` 未跑完，所以这里只确认变异体破坏 I-18(b′)，冻结后果未在 TLC 中重现。）
- `N04`（L24，`SI_UNBOUNDED`）：被查出，永久冻结。
- `N05 / N05f`（L33，`NO_RECOVER_W`）：被查出（反例与 v3 §8 的叙述一致：SI 刚恢复、暂定刷新未确认时退出抢先）。
- `N06*`（L32，`NO_SI_GATE`）：v3 文本下基线本身就有退出（F-2），所以要在“暂定刷新不被覆盖”的基线上比较（`*f` 各行）：`N06f / N06bf` **天精确刻度下未被查出**，`N06cf`（作废时延 2 天）被查出，`N06df`（v3 规则、作废时延 2 天）同样有退出，所以作废时延 2 天的两行不能区分变异体。原因：正常窗口 33 天内 `lastLiveAt` 的陈旧至多 34 天，到不了 35 天，SI 合约闸只在窗口起点已陈旧 ≥ 2 天时才起作用；Python 的 L15 / L32 用的是 6 刻 > `N_EXIT` 5 刻的缩比。v3 §4.3.3 的“72 h + 30 d 加 2 d 仍小于 `N_EXIT`”在数值上**等于** 35 天，没有余量。
- `N07 / N07b / N07c`（`LAZY_CONFIRM`）：见 F-4。

### 5.4 多片（对手跨片）

| 运行 | 参数（其余默认） | 检查的性质 | 结果 | 最大停滞（天） | 最大 liveAge（天） | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|
| M01_ms2_min_d1 | `shards=2 adv=s1:1,s2:1 d1=h,m sym=s1,s2` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 4 | 5 | 68682 / 17992 | 105 | 4s |
| M01f_ms2_min_d1_noovw | `shards=2 adv=s1:1,s2:1 d1=h,m sym=s1,s2 obsoverwrite=FALSE` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 4 | 2 | 34561 / 15012 | 105 | 3s |
| M03_ms3_min_d1 | `shards=3 adv=s1:1,s2:1,s3:1 d1=h,m sym=s1,s2,s3` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 6 | 7 | 2612706 / 510317 | 105 | 91s |
| M04_ms2_M_d1 | `shards=2 adv=s1:1 d1=h,M` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 2952080 / 971432 | 105 | 51s |
| M05_ms3_M_d1_text | `shards=3 adv=s1:1 d1=h,M` | InvStall,InvConfirm ; ExitLatch | **InvStall 违例** | ≥119 | ≥35 | 3597159 / 1274969（在首个违例处停止） | 129 | 84s |
| M05b_ms3_M_d2_text | `shards=3 adv=s1:2 d2=h,M` | InvStall,InvConfirm ; ExitLatch | **InvStall 违例** | ≥119 | ≥35 | 3621737 / 1283752（在首个违例处停止） | 131 | 92s |
| M06_ms3_M_d1_recap14 | `shards=3 adv=s1:1 d1=h,M alive3recap=14` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 3560374 / 1225604 | 106 | 94s |
| M06b_ms3_M_d1_recap28 | `shards=3 adv=s1:1 d1=h,M alive3recap=28` | InvStall,InvConfirm ; ExitLatch | 无违例 | 68 | 35 | 3988463 / 1379176 | 113 | 110s |
| M06c_ms3_M_d1_recap54 | `shards=3 adv=s1:1 d1=h,M alive3recap=54` | InvStall,InvConfirm ; ExitLatch | 无违例 | 94 | 55 | 12093465 / 4245209 | 133 | 322s |
| M09_ms3_hmM_d1_recap14 | `shards=3 adv=s1:1 d1=h,m,M alive3recap=14` | InvStall,InvConfirm ; ExitLatch | 无违例 | 54 | 35 | 3900511 / 1358692 | 106 | 119s |

- `M01 / M03`：D1 少数派分布在 2 / 3 片：不退出，停滞 4 / 6 天（每条对手链每个重锚周期 2 次叫停）。`M02`：两片四条链全为少数派（对称性约简，堆 12 g）：**未跑完，只有有界结论**。TLC 的 BFS 已到第 88 层（38,794,322 个不同状态，约 34 分钟），即自创世起至少 86 天以内的全部行为上 `InvNoExit`、`InvStall`、`InvConfirm` 无违例，已见的最大停滞 8 天、最大 `liveAge` 9 天（与“每链 2 次”的 8 / 9 一致）；完整状态空间（BFS 深度约 105–115）按增长速度估计还需 30–60 分钟，清单 `lists/F_M2.txt`。
- `M04`：两片、一条链为 M：迫使退出，最大停滞 54 天（两片时过半数联署须两片都签，同单片）。
- `M05 / M05b`：**三片、一条链为 M：停滞 ≥ 120 天且不退出**，见 F-1。`M06 / M06b / M06c / M09`：给 ALIVE-3 的重锚原因加上界后退出恢复。

### 5.5 适应性收买（运行中改变俘获集合，总预算约束）

| 运行 | 参数（其余默认） | 检查的性质 | 结果 | 最大停滞（天） | 最大 liveAge（天） | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|
| B01_ad1_m_b1 | `budget=1 bribeto=m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 1 | 2 | 1572 / 637 | 57 | 2s |
| B01_ad1_m_b2 | `budget=2 bribeto=m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 2 | 3 | 65990 / 16043 | 98 | 3s |
| B01_ad1_m_b3 | `budget=3 bribeto=m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 3 | 4 | 919385 / 164170 | 98 | 15s |
| B01_ad1_m_b4 | `budget=4 bribeto=m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 4 | 5 | 5977119 / 849380 | 98 | 84s |
| B02_ad1_min_d1_m_b2 | `adv=s1:1 d1=h,m budget=2 bribeto=m` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 4 | 5 | 1099810 / 214204 | 105 | 19s |
| B03_ad2_m_b2 | `shards=2 budget=2 bribeto=m sym=s1,s2` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 2 | 3 | 163541 / 38110 | 98 | 9s |
| B03_ad2_m_b3 | `shards=2 budget=3 bribeto=m sym=s1,s2` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 3 | 4 | 7396090 / 1185051 | 98 | 163s |
| B04_ad1_mM_b2 | `budget=2 bribeto=m,M` | InvStall,InvConfirm ; ExitLatch | 无违例 | 40 | 35 | 1447938 / 516853 | 98 | 19s |
| B04_ad1_mM_b3 | `budget=3 bribeto=m,M` | InvStall,InvConfirm ; ExitLatch | 无违例 | 41 | 35 | 63388827 / 16807474 | 98 | 743s |
| B05_ad3_M_b2_recap14 | `shards=3 budget=2 bribeto=M alive3recap=14 sym=s1,s2,s3` | InvStall,InvConfirm ; ExitLatch | 无违例 | 55 | 35 | 927596 / 372880 | 64 | 21s |
| B05_ad3_M_b2_text | `shards=3 budget=2 bribeto=M sym=s1,s2,s3` | InvStall,InvConfirm ; ExitLatch | 无违例 | 58 | 35 | 882917 / 348824 | 64 | 29s |
| B05m_ad3_M_b2_recap14_noexit | `shards=3 budget=2 bribeto=M alive3recap=14 sym=s1,s2,s3` | InvNoExit | **InvNoExit 违例** | ≥55 | ≥35 | 927594 / 372880（在首个违例处停止） | 64 | 20s |
| B05n_ad3_M_b2_text_noexit | `shards=3 budget=2 bribeto=M sym=s1,s2,s3` | InvNoExit | 无违例 | 58 | 35 | 882917 / 348824 | 64 | 19s |
| B06_ad3_m_b3 | `shards=3 budget=3 bribeto=m sym=s1,s2,s3` | InvStall,InvConfirm,InvNoExit ; ExitLatch | 无违例 | 3 | 4 | 7032890 / 1079761 | 98 | 111s |

- 少数派级收买（`bribeto=m`，每次耗 1）：预算 k 给出至多 k 天连续停付，退出不可达（`B01`、`B03`、`B06`；与静态少数叠加见 `B02`）。
- 含过半数级收买（`bribeto=m,M`，`h → M` 耗 2）：单片下一次 M 级收买即迫使退出，最大停滞 40 天（`B04`）；这与静态 M 相同，属 I-19 已声明的能力。
- 三片下（`B05`）：一次 M 级收买（预算 2）：v3 文本下最大停滞 58 天且**退出不可达**（`B05_ad3_M_b2_text`、`B05n`，348,824 个不同状态、29 s）；给 ALIVE-3 的重锚原因加 14 天上界后退出可达、最大停滞 55 天（`B05_ad3_M_b2_recap14`、`B05m`，372,880 个不同状态、21 s）。预算 4（两次 M 级收买）的三片运行在内存上限下未跑完（停在 BFS 第 28 层、330 万不同状态），其行为由静态的 `M05`（每次入环都是 M）覆盖。见 F-1。

### 5.6 少数派接力的极限（`RelaySupply` 抽象）

| 运行 | 参数（其余默认） | 检查的性质 | 结果 | 最大停滞（天） | 最大 liveAge（天） | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|
| R01_relay_text_noexit | `relay=TRUE` | InvNoExit | **InvNoExit 违例** | ≥61 | ≥35 | 44452 / 11424（在首个违例处停止） | 66 | 3s |
| R02_relay_fix_noexit | `relay=TRUE obsoverwrite=FALSE` | InvNoExit | 无违例 | 120 | 2 | 1699 / 849 | 127 | 2s |
| R03_relay_fix_stall | `relay=TRUE obsoverwrite=FALSE` | InvStall | **InvStall 违例** | ≥119 | ≥2 | 1685 / 849（在首个违例处停止） | 127 | 2s |
| R04_relay_text_stall | `relay=TRUE` | InvStall,InvConfirm ; ExitLatch | **InvStall 违例** | ≥119 | ≥35 | 111496 / 28118（在首个违例处停止） | 123 | 5s |

见 F-5。

### 5.7 时序活性（`FairSpec`，TLC 活性检查，不用对称性）

| 运行 | 参数（其余默认） | 检查的性质 | 结果 | 最大停滞（天） | 最大 liveAge（天） | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|
| L01_live_min_d1 | `adv=s1:1 d1=h,m spec=FairSpec` | TypeOK ; LiveService | 无违例 | - | - | 1005 / 425 | 105 | 20s |

TLC 的活性模式在本规约上每分钟只有约 1–5 千状态，只用于小配置；其余配置的活性以 `InvStall`（有界响应，强于 `[]<>`）表达。`L01`：v3 在 D1 少数派下 `LiveService` 成立。两域少数派（`L02`）与 `FREE_UNTIL` 的套索反例（`L03`）在活性模式下各需 40 分钟以上，因内存上限调整被中止，未计入结论；建模过程中较早版本的规约上这两项都跑完过（两域少数派成立；`FREE_UNTIL` 给出停滞恒为正且永不退出的套索），终版规约未重跑完。

### 5.8 否决模型

| 运行 | 参数（其余默认） | 检查的性质 | 结果 | 最大停滞（天） | 最大 liveAge（天） | 状态：生成 / 不同 | BFS 深度 | 耗时 |
|---|---|---|---|---|---|---|---|---|
| V1_live_b0 | `nc=1 scen=live withstop=TRUE` | InvV1,InvV3,InvV4,InvNoExpiry | 无违例 | - | - | 885 / 695 | 27 | 2s |
| V1_live_b0_CANCEL_ANY | `nc=1 scen=live mut=CANCEL_ANY` | InvV1 | **InvV1 违例** | - | - | 32 / 32（在首个违例处停止） | 20 | 2s |
| V1_live_b12_bribeonly | `nc=1 scen=live budget=12 staticm=FALSE` | InvV1,InvV3,InvV4,InvNoExpiry | 无违例 | - | - | 6252 / 3585 | 42 | 3s |
| V1_live_b1_SEPARATE_BAN | `nc=1 scen=live budget=1 mut=SEPARATE_BAN withstop=TRUE` | InvV4 | **InvV4 违例** | - | - | 187 / 152（在首个违例处停止） | 13 | 2s |
| V1_live_b2_withstop | `nc=1 scen=live budget=2 withstop=TRUE` | InvV1,InvV3,InvV4,InvNoExpiry | 无违例 | - | - | 592787 / 380604 | 35 | 13s |
| V1_live_b9 | `nc=1 scen=live budget=9` | InvV1,InvV3,InvV4,InvNoExpiry | 无违例 | - | - | 39825 / 17358 | 46 | 3s |
| V1_live_b9_H1b | `nc=1 scen=live budget=9 mut=NO_ISSUE_LIMIT,NO_LAPSE,VOID_BONDED` | InvV1 | **InvV1 违例** | - | - | 29965 / 12445（在首个违例处停止） | 28 | 4s |
| V1_live_b9_NO_VOID_DELAY | `nc=1 scen=live budget=9 mut=NO_VOID_DELAY` | InvV3 | **InvV3 违例** | - | - | 12404 / 5832（在首个违例处停止） | 23 | 2s |
| V1_safe14 | `nc=1 scen=safe honage=14` | InvV2,InvV3 | 无违例 | - | - | 6 / 5 | 5 | 1s |
| V1_safe27 | `nc=1 scen=safe honage=27` | InvV2,InvV3 | 无违例 | - | - | 6 / 5 | 5 | 2s |
| V1_safe27_v2text | `nc=1 scen=safe honage=27 mut=NO_AGE,NO_LAPSE` | InvV2 | 无违例 | - | - | 6 / 5 | 5 | 1s |
| V1_safe28 | `nc=1 scen=safe honage=28` | InvV2 | **InvV2 违例** | - | - | 23 / 23（在首个违例处停止） | 23 | 2s |
| V1_safe28_v2text | `nc=1 scen=safe honage=28 mut=NO_ISSUE_LIMIT,NO_AGE,NO_LAPSE` | InvV2 | **InvV2 违例** | - | - | 25 / 24（在首个违例处停止） | 23 | 1s |
| V2_live_b0 | `nc=2 scen=live withstop=TRUE` | InvV1,InvV3,InvV4,InvNoExpiry | 无违例 | - | - | 46353 / 27213 | 31 | 4s |
| V2_live_b0_CANCEL_ANY | `nc=2 scen=live mut=CANCEL_ANY` | InvV1 | **InvV1 违例** | - | - | 32 / 32（在首个违例处停止） | 20 | 2s |
| V2_live_b12_bribeonly | `nc=2 scen=live budget=12 staticm=FALSE` | InvV1,InvV3,InvV4 | 无违例 | - | - | 3093207 / 1470766 | 53 | 154s |
| V2_live_b12_bribeonly_expiry | `nc=2 scen=live budget=12 staticm=FALSE` | InvNoExpiry | **InvNoExpiry 违例** | - | - | 2635825 / 1287684（在首个违例处停止） | 53 | 115s |
| V2_live_b1_SEPARATE_BAN | `nc=2 scen=live budget=1 mut=SEPARATE_BAN withstop=TRUE` | InvV4 | **InvV4 违例** | - | - | 185 / 157（在首个违例处停止） | 10 | 2s |
| V2_live_b4 | `nc=2 scen=live budget=4` | InvV1,InvV3,InvV4 | 无违例 | - | - | 5621179 / 1797023 | 47 | 158s |
| V2_live_b4_H1b | `nc=2 scen=live budget=4 mut=NO_ISSUE_LIMIT,NO_LAPSE,VOID_BONDED` | InvV1 | **InvV1 违例** | - | - | 3443767 / 932521（在首个违例处停止） | 28 | 100s |
| V2_live_b4_NO_VOID_DELAY | `nc=2 scen=live budget=4 mut=NO_VOID_DELAY` | InvV3 | **InvV3 违例** | - | - | 1078122 / 309341（在首个违例处停止） | 23 | 32s |
| V2_live_b4_expiry | `nc=2 scen=live budget=4` | InvNoExpiry | 无违例 | - | - | 5621179 / 1797023 | 47 | 170s |
| V2_live_b7_bribeonly_expiry | `nc=2 scen=live budget=7 staticm=FALSE` | InvNoExpiry | 无违例 | - | - | 508745 / 246184 | 51 | 22s |
| V2_live_b8_bribeonly_expiry | `nc=2 scen=live budget=8 staticm=FALSE` | InvNoExpiry | **InvNoExpiry 违例** | - | - | 811231 / 404900（在首个违例处停止） | 53 | 39s |
| V2_safe27 | `nc=2 scen=safe honage=27` | InvV2,InvV3 | 无违例 | - | - | 6 / 5 | 5 | 2s |
| V2_safe28 | `nc=2 scen=safe honage=28` | InvV2 | **InvV2 违例** | - | - | 23 / 23（在首个违例处停止） | 23 | 2s |

- v3 规则在 1、2 条链下 V1、V3、V4 无违例；`CANCEL_ANY`（v2：见否决即可撤销）、`NO_ISSUE_LIMIT + NO_LAPSE + VOID_BONDED`（只给作废加龄限）、`NO_VOID_DELAY`、`SEPARATE_BAN`（叫停与否决不共用封禁）各自被查出。
- `safe27` 无违例、`safe28` 违例：诚实旧届过了 27 天发出龄限即发不出否决，这是 v3 §8 已披露的预期残余。
- **拖过过期**：单链、静态少数 + 9 次收买：拖不过过期；单链、12 次收买：拖不过过期；两条链、静态少数 + 4 次收买：拖不过过期；两条链、7 次收买：拖不过过期；两条链、8 次收买：**可拖过过期**；两条链、12 次收买：**可拖过过期**。每次否决耽搁 4 天（否决当天、次日作废、作废后 72 h），每条链每周只多出一届可收买的旧届，单链盖不满 30 天的执行窗口；两条链（Phase 0 即 D1 + D2）在 ≥ 8 次收买时可以。V1、V3、V4 在这些运行中都无违例。

### 5.9 不可逆闩

`runs/latch/`，3 片，TLC 穷尽（日志 `MC_latch_*.log`）：

| 变异 | 结果 | 生成 / 不同状态 |
|---|---|---|
| 无（v3） | `InvFloor`、`InvHeadRange`、`InvRetired`、`LatchWindow`、`LatchExit`、`LatchShardExit`、`LatchRetired` 全部成立 | 14 676 / 1 750 |
| `GUEST_NONMONO`（NiuMeta 侧 `genesisOnly` 不单调，即 D3-8 被违反） | 全部成立：合约里的闩独立挡住回退 | 103 425 / 7 168 |
| `NO_LATCH`（`windowClosed` 不锁存） | 全部成立：`genesisOnly` 单调时闩是冗余的 | 14 676 / 1 750 |
| `NO_LATCH + GUEST_NONMONO` | **`LatchWindow` 违例**（窗口重新打开；首个被报告的违例） | 在首个违例处停止 |
| `READD`（`ADD(s)` 不查 `shardExited`） | **`LatchShardExit` 违例** | 在首个违例处停止 |

闩与 D3-8 互为冗余，两者同时去掉才失守；这支持 v3 §4.5.4“不可清除”的写法。

### 5.10 Apalache 有界符号检查

Apalache 0.47.2 对 `CoreV3.tla` 类型检查通过（Snowcat；全部常量、变量与带记录参数的算子有注解），可用 `mka.py / runa.sh` 运行（`--cinit=CInit --inv=ApaInv --length=K`）。为让有界检查能覆盖重锚前后的接力，`APA_*.tla` 另给了过近似的起始谓词 `InitAny`（每条链的 `act[0]` 取任意允许的类型与 0..47 的届龄）。

实际结果：**没有取得有意义的界**。四次运行都在被中止前只完成了 0–2 步：

| 实例（不变量均为 `TypeOK ∧ InvStall ∧ InvNoExit ∧ InvConfirm`） | 起始 | 运行时间 | 进度 |
|---|---|---|---|
| `apa_ms3_min_all`：3 片 6 条链全为少数派，目标 16 步，堆 24 g | `InitAny` | 16 分钟 | 未走出第 1 步的转移检查；无结果 |
| `apa_min_d1d2`：1 片两域少数派，目标 14 步，堆 12 g | `InitAny` | 10 分钟 | 第 1 步及其不变量通过，第 2 步进行中（因内存上限中止） |
| `apa_min_d1`：1 片 D1 少数派，目标 10 步，堆 6 g | `InitAny` | 17 分钟 | 前 2 步通过，正在检查第 2 个状态的不变量 |
| `apa_min_d1_init`：同上，目标 9 步，堆 6 g | `Init`（创世） | 12 分钟 | 前 2 步通过 |

日志在 `runs/apa_*/apalache_len*.log`。原因：一天的复合转移（每条链 3 个届项的记录更新、集合构造、全部对手选择）编码成 SMT 后，单链实例每步也要 3–8 分钟，而本规约有意义的行为在 35–120 步之外。对这类“长时程、小分支”的规约，显式状态的 TLC 明显更合适；Apalache 在这里的实际用处是独立的类型检查。把性质改写成归纳不变量后做一步归纳检查是可行的后续方向，本次未做。所以 TLC 未跑完的配置（§8）**没有**由 Apalache 补上有界结论。

## 6. 与 Python 模型 L 各行的对照

| Python | 本目录 | 说明 |
|---|---|---|
| L0、L1、L2、L17 | `A00`、`A01`、`A02`、`A06` | 结论相同；本处无 H |
| L3、L4、L28（作废慢于宽限） | `A08`、`A08b` | 天精确刻度下单片不退出（§5.1）；多链时见 F-5 |
| L10、L27（M） | `A03`、`A04`、`A05`、`A13` | 最大停滞 54 天；不需“最劣叫停项”抽象 |
| L11、L26（A 型、可阻断推进） | — | **未闭合**：`A10`（M + 阻断推进）、`A11`（A 型）未跑完（§8）。Python 的 L26 结论未被本检查复核 |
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
- **与文稿的冲突**：I-18(c)、I-19 M 行、§11.2 M 行“约 49 天，至多 56 天迫使退出”；v2 §4.5.3 说明 6 明确把“持续叫停 + 照签存活而永不退出”列为要排除的情形。静态抽样下同一条链连续抽到 M 的概率很小，但适应性收买使它成为确定性的：每约 48 天收买一届的过半数（D2 n = 59 时 30 席）。单独一届 M 的后果也与文稿不同：多片下是约 55–58 天的冻结而**不**退出。`B05`：一次 M 级收买（预算 2）即给出 58 天的冻结而退出不可达（`B05n`）。
- **改法（已验证）**：给 ALIVE-3 的换库 / 重锚原因加上界，与 ③ 给 SI 原因加上界同理：仅在 `now − lastLiveAt ≤ X` 时成立。模型结果：X = 14 天（即陈旧超过 ALIVE-2 门限后不再以重锚为由续签）⇒ 最大停滞 54 天、退出恢复（`M06`、`M09`）；X = 28 天 ⇒ 最大停滞 68 天（`M06b`）；X = 54 天（容一个完整重锚周期）⇒ 最大停滞 94 天（`M06c`）。建议取 X = 14 天，使多片与 I-18(c) 一致；若要保留“一次重锚即可修复则不退出”，取 X = 54 天并把 I-18(c) 改为相应的上界。落点：§9.6 ALIVE-3、I-18(c)、§11.2 M 行；并在 §8“模型没覆盖的”里去掉“多于两片的接力”一条的相应部分。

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

- v3 §8 模型 V 第 3 行“持续收买每一届时可把提案拖过 30 天过期”：天精确刻度下单链拖不过过期（`V1_live_b9`、`V1_live_b12_bribeonly`），两条链 ≥ 8 次收买时可以（`V2_live_b8_bribeonly_expiry`）。披露成立，但前提应写成“在 ≥ 2 条链上持续收买”；Python 的单链结果来自 1 刻 = 1.75 天的取整（`VETO_GRACE`、`VOID_DELAY` 各成了 3.5 天）。
- v3 §4.3.3“正常窗口 72 h + 30 d 加 2 d 仍小于 `N_EXIT`”：数值上等于 35 天（§5.3 `N06` 的说明）。

## 8. 局限

- 结论是对 §3 的抽象模型而言。天粒度把一天内的竞态统一判给对手（抢跑），作废时延取硬上限；所以“无违例”偏保守，而 F-2、F-5 的可利用性还取决于真实的作废时延与少数派叫停的供给。
- 届组成是“对手在允许集合内任选”的最坏情形，不带抽样概率；R-19 的频率表、M-3 的退化不在本检查范围。
- §3.1 末列出的未建模部分（按片退出、换库与上限、背离重锚、退出权益）仍以 Python 模型 B / M / X 的结果为准。
- 只可作废区的容量引理、`HardHeadOnly` 与“每天一次叫停”的约简是论证而非机检。
- 运行条件的限制：13:39 收到内存上限（全部 JVM 合计 ≤ 24 GiB，其它工作流需要内存），当时未完成的 `A10`（连同排在其后的 `N03` 大配置、`LAZY_CONFIRM` 后果验证）、三片预算 4 的 `B05`、活性模式的 `L02 / L03` 与 Apalache 的两次运行被中止，`A11` 未启动；`A05` 此前已为给多片运行让出 CPU 而中止。这些都列为未闭合，清单在 `lists/F_pending.txt`，可在内存宽裕时原样重跑（按已见的增长速度，单次估计 30–90 分钟、堆 16–20 g；`A10 / A11` 的状态数可能过亿）。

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

---

<!-- V5-BEGIN -->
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

<!-- V5-END -->

## 第四轮（v6）：ES-D11-CORE v6 的 TLA+ 复验

> 任务：T4 形式化验证第四轮 · 2026-11-27 / 28 · 只写 `〈模型目录〉/**`（本轮新增全部在 `v6/`），未改设计稿、未改仓库、未派子代理。
> 对象：`〈内部文稿 es-d11-core-v6〉`（附录 C、§4.5.3 说明 12 / 14、§4.6–§4.6.5、§4.10）、`〈源机器数据盘〉/niumeta-solvency-gate-v6.md`（第一、五部分）；D3 v8 与信标 v2.4 只读了与桥相接的口径。
> 优先级（协调方）：① C.1 J-1 修复 → ② C.2 `veto / voidVeto` 同构 → ③ C.4 的 G-2 闭合 → ④ C.3 特性 248（小模型 / 有界） → ⑤ C.5 数值与 C.4 其余项。
> 全部数字取自 `v6/results.log` 与 `v6/runs/<名称>/tlc.log`；反例在 `v6/traces/`。前三轮各节原样保留，凡与本节冲突处以本节为准。运行条件与操作记录（**含一次操作失误**）见 R4-6。

### R4-0 结论

**闭合的（各配置内全状态空间穷尽；括号内为运行名）**

1. **C.1 第 1 项（J-1 进主模型）**：`CoreV6.tla` 加“诚实叫停 + 同届攻击者并入 + 单方续签”。**`REMAIN`（v5 开关）下 J-1 原反例重现**：`J1n_m_hon1_REMAIN` 第 45 层 `InvNoExit` 违例、第 42 天进入退出；配合轮换（`J1n_m_coopr_hon1_REMAIN`）与三片（`J1n_ms3_m_hon1_REMAIN`）下同样重现。**`PARTIAL`（v6）下无违例**：单链 1–3 次诚实叫停（`J1_m_hon1` / `hon2` / `hon3`）、配合轮换（`J1_m_coop_hon1`、`J1_m_coopr_hon1`）、三片（`J1_ms3_m_hon1`）、三片 + 配合轮换（`J1_ms3_m_coopr_hon1`），不退出、`InvHold` / `InvConfirm` / `InvConfirmP` 成立。`HonBudget = 0` 时与第三轮状态图逐位相同（`R0_*`）。含 M 届的组合只有有界结果（见下）。
2. **C.1 第 2、5 项（签名集合级；D1 与 D2 各规模）**：类计数模型 `CoreV6Wd`（席位对称下与位图等价）。`PARTIAL`：n = 129 的 A ∈ {0, 1, 30, 43, 44, 64}、n = 21 / 59 / 257 / 385 的 A ∈ {0, 1, `T_stop` − 1, `T_stop`, 过半数 − 1}，`InvBrake` / `InvRelease` / `InvOnce` 全部成立；负控 `REMAIN`（A ≥ `T_stop`）与“撤回不封禁”（离开再并入的循环）在每个规模上被查出。
3. **C.1 第 3 项（撤回消息绑定 `(k, stopSince)`）**：具体位图 + 签名消息的小模型 `CoreV6WdSet`（N = 5，至 5 刻）：`InvNoReplay`、`InvNoRejoin` 成立（`WS_v6_n5_s`、`_t4`、`_t4_nolag`、`_t5`、`WS_v6_n5_h_s`、`_h_t4`）；负控（撤回不封禁）下重入、重放、“重放把条件仍成立的诚实签名人移出”三条各被查出。
4. **C.2（`veto / voidVeto` 同构）**：见下表 K-4。现行合约下违例当且仅当 `HV + A > ⌊n/2⌋`；候选改法下 `InvVetoRelease` / `InvVetoBrake` / `InvVoidDelay` 成立，负控各被查出；容量引理不变。
5. **C.4 第 23 项（G-2 / RESUME-3）闭合**：攻击者配合轮换与存活联署、`42 h / S`——两片各一条 D1 链 m 届：`G2_M01c_rr` 1 147 268 个不同状态、第 105 层；单片两域 m 届：`G2_A02c_rr` 2 292 201 个、第 105 层；两项都是最大停滞 8 天、`liveAge` ≤ 2、不退出，`InvConfirm` / `InvConfirmP` 成立（与第三轮 37 / 35 天内的有界值相同）。用了本轮新增的约简 `noalive`（R4-2 (2)）与第三轮的 `d1=m`，都是纸面论证加单链对拍；不用 `d1=m` 的 `G2_M01c_hm_rr` 在 18 分钟上限内未跑完（有界）。**两片负控被查出**（两条链都受攻击）：`144 h / S` = 72 h（`G2n_M01c_rr_vlat3`，第 20 层）与 `96 h / S` = 48 h（`G2n_M01c_rr_vlat2`，第 19 层）。
6. **C.5 数值复核**：见本节末表。

**违例、发现与须裁定点（R4-5；无盗取、多付、改去向类问题）**

| # | 级别 | 内容 | 建议 | 须裁定 |
|---|---|---|---|---|
| K-1 | 中低（J-1 修复的残余） | **`InvNoNewLever` 不成立**：m 届并入一次诚实叫停后，诚实签名人及时离开（本不留痕），攻击者等叫停自 `stopSince` 起满 24 h 再撤回自己 ⇒ 按“满宽限结束”留 72 h + 7 d 尾巴。`observe` 被挡的连续天数 1 → 7（`W6_PARTIAL_n129_a44_hs44_lever_qTRUE_awFALSE / awTRUE`）；主模型里 `liveAge` 最大值 2 → 11（一次）→ 19–20（两次）→ 27–29（三次）。前提是“离开 → 作废”的时延跨过宽限；作废时延为 0 或 A < `T_stop` 时不出现 | 采纳 K-2，使“撤回 + 作废”可同批提交；并入情形下 RESUME-3 的硬上限改为自 `stopSince` 起算 < `STOP_GRACE`；否则写入 §11.2 披露与 I-30 前提 | **是** |
| K-2 | 中（CRV `resume` 的消息格式） | 作废签名：(a) 绑定 `stopSetHash` **不防同集合再次叫停的重放**（自然到期不封禁），可伤到诚实叫停（`WS_v6_n5_voidreplay`、`WS_v6_n5_s_voidharm`）；(b) J-1 后对手逐人并入 + 逐人离开可使已收集的作废签名失效 `2(A − T_stop)` 次，不是文稿的 `A − T_stop + 1`（D1：40 对 21；n = 385：126 对 64）；(c) **没有签发时刻**（`stop` 有 `issuedAt` + 1 天窗）：原因为假时签出的作废签名在原因恢复后仍可用，可用来作废一条条件成立的诚实叫停并封禁其签名人（`WX_v6_stalevoid`，小模型）；按 D1 门限的算术，m 届 A = 64 时只需 1 份这样的旧签名 | 届项加叫停序号 `stopSeq`（首槽余 32 位），撤回与作废都绑 `(k, stopSeq)`（小模型穷尽无违例）；作废消息加 `issuedAt` 与签发窗 | **是**（不可变合约） |
| K-3 | 中（D4-10(d) 的口径） | 成熟时栅栏按 PV-2 读法在 v6 常量下**不会触发**（接受栅栏 28 d 与集有效期 30 d 先到），也**不约束“锚”（上一条已成熟状态）的龄**；锚龄 ≤ 31 d 由集有效期保证（去掉集有效期即破，去掉 (d) 不破）。“越界跳过”在模型里不可达，严格按序的负控未复现 | (d) 改判（或加判）`latestMatured().t`；或保持 PV-2 读法而把 `InvUnbond` 与 D3 §10.2 的关系式改为引用集有效期 | **是**（口径） |
| K-4 | C.2 结论 | `veto / voidVeto` 同构**成立且比初判更宽**：`HV ≥ 65` 时不需要任何届内攻击者（A = 0），撤销人不必是届成员。候选改法（`voidVeto` 加同形撤回分支）三条性质成立，**推荐采纳**；`voidVeto` 的作废签名宜改绑 `(h, c, k, 格.since)` 并加时效（同 K-2） | 改合约（CRV 定稿前） | **是** |
| K-5 | 低（订正） | 表 BA-T“+2%”一列的口径（集内全部席位的 ⌈2%⌉，不是诚实成员的 2%）；`A − T_stop + 1` 应为 `2(A − T_stop)`；3.2 / 4.2 / 5.2 d 的整天部分成立；“部署时抄入即断链”在 v6 集有效期下只在执行晚于时间锁届满若干天后才出现（模型区分了“恰在届满”与“至多晚 30 天”；按算术约 9 天） | 改文字 | 否 |

**仅有界 / 小模型 / 未做的（有界结果不得当闭合结论引用）**

- **C.3（特性 248）全部**是子模型上的结果（单片、一步一天、每次一到两个对手维度）：22 条中 12 条在小模型里成立且负控被查出（第 1、3、4、5、6、11、12、13、14、18、19、22 项）；第 21 项成立但“严格按序”负控未复现（K-3）；3 条只有算术（第 7、9、17 项，成立、负控重现）；**6 条未建模**（第 2、8、10、15、16、20 项）；探针只做了 P-1。**见证闸未进合成模型**（C.4 第 28 项未做）。
- C.1 第 1 项含 M 届的组合：`J1_hmM_hon1`（`InvStall ≤ 55`）只到第 61 层（3.1 M 个不同状态，15 分钟上限）；退出可达已见（`J1x_hmM_hon1_exit`）。
- C.1 第 3 项的消息层只在 N = 5（至 5 刻）穷尽；N = 7 的两项有界。
- K-1 的“连续几次到退出线”：三次的 `HonQuick` 运行有界（第 44 层，`liveAge` 29），四次有界（第 35 层，27，未见退出）；“四到五次”是外推。
- C.2 的 `_fine`（对手逐席并入 / 离开）一项有界、一项未运行。
- **C.4 第 24–27 项基本未做**：`lists/C4rest.txt`（17 项）与 `lists/G4m.txt`（`maxalive` 约简下的 M 届 + 配合轮换闭合尝试）因时间未运行；**第 28 项（模型合成）未做**；C.6 未做。

**作者估算复核（附录 C.5；`CoreV6LQ`，一步 12 h，出证时延未计）**

| # | 数值 | 文稿 | 机检 | 结论 |
|---|---|---|---|---|
| 29 | 长停可恢复上限（三道栅栏；无灌队 / 灌队） | 只计 N：24.5 / 22.5 d；SG-v6 推算约 22–23 / 20–21 d | 见证及时：**24.5 / 22.5 d**（`L29_out49_fl0_d2` 可恢复、`out50` 不可；`L29_out45_fl1_d2`、`out46`）；见证晚一窗：**24 / 22 d**（`L29_out48_fl0_d4`、`out49`；`L29_out44_fl1_d4`、`out45`）。一天一步的登记侧模型（不含第 14 项在场 3.5 d）：27 d（`B13_fences_wl0 / 1 / 2`） | 主口径成立：三道合成与只计 N 相同，见证晚一窗时集有效期使它再少 0.5 d。SG-v6 的 22–23 / 20–21 d 另扣了停前滞后与出证时延，两项模型都未含，未能验证，也未见矛盾 |
| 29′ | 负控：去掉接受栅栏 | v5 写 28 / 26 d | 25 / 23 d（`L29n_out50_fl0_noacc` 可恢复、`out51` 不可；`L29n_out46_fl1_noacc`、`out47`）；一天一步模型 28 d（`B13n_noaccfence`） | 负控被查出（窗口变大）；但 v6 下有集有效期兜底，只多 0.5 d，不再是 28 / 26 |
| 30 | 强制请求最坏（v6 谓词） | 36 / 37 d | **38 d**（76 步；`L30_D1_d2`，D1 被俘获 + 灌队，全空间 20.9 M 个不同状态；“只成熟检查点条目”与集有效期计入）；见证晚一窗、D2 被俘获两项未运行 | 文稿偏小约 2 天 |
| 31 | 证明者断供：不可恢复点；退出 | 34.5 / 约 28 d；55 / 43 d | 不可恢复点 **34.5 / 28 d**（`L31_eth69_fl0` 可恢复、`eth70` 不可；`L31_eth56_fl1`、`eth57`）。越过即必然退出，退出发生在断供开始后约 62.5 d（`L31y_*`、`L31x_*` 第 126 层） | 不可恢复点成立。文稿的 55 / 43 d 是第三轮“不计栅栏时断供多久才会退出”的边界，计入栅栏后这个边界就是不可恢复点本身，宜改写 |
| 32 | 越过栅栏到退出 | 约三周 | 全停链（停链即无存活联署）：24.5 → 约 41.5 d，**约 17 d**（`L32_out140_fl0` 第 84 层）；灌队 22.5 → 约 39.5 d，约 17 d；见证晚一窗 24 → 约 38 d，约 14 d。证明者断供（链在、存活联署到 `lastLiveAt` 旧 14 d 为止）：34.5 → 约 62.5 d，**约 28 d**；灌队 28 → 约 62.5 d，约 34.5 d | “约三周”偏小也偏大：全停链约两周到两周半，断供约四到五周；宜分列。按片情形未建模 |
| 33 | `latestMatured` 峰值龄（一 / 两 / 三窗未见证） | 约 3.2 / 4.2 / 5.2 d | 3 / 4 / 5 天（整天；`B18_t1`、`B18_t2`、`B18_t3`） | 整天部分成立；三窗即按龄关入金成立；`N1 = 3 d` 负控被查出 |
| — | 表 BA-T、`F*`、`F*35`、26、232（192 / 212 / 250）、408 | §4.6.1 | 逐值相符（`ba_stats6.out`） | 成立；“+2%”列口径见 K-5 |


### R4-1 文件清单（`v6/`）

| 文件 | 内容 |
|---|---|
| `CoreV6.tla`（由 `gen_corev6.py` 自 `../v5/CoreV5.tla` 逐处替换生成） | 主规约 + J-1：诚实叫停事件（`HonBudget` 次）、同届攻击者并入（对在期诚实叫停再调一次 `stop`）、攻击者单方续签、`resume` 撤回规则开关 `WdRule ∈ {PARTIAL（v6）, REMAIN（v5）}`、`HonQuick`（诚实撤回落在宽限内）；`HonBudget = 0` 时与 `CoreV5` 状态图逐位相同（`R0_*`） |
| `CoreV6Wd.tla` | `resume` 撤回分支，单届、真实规模（D1 129；D2 21 / 59 / 257 / 385）。签名集合按“角色 × 状态”的类计数精确表示（席位对称下与位图等价）：`hin / ain`（在 `stopSet` 内的诚实 / 攻击者席）、`hbn / abn`（已封禁）；规则 `REMAIN` / `PARTIAL` / `NOBAN`（撤回不封禁的负控） |
| `CoreV6WdSet.tla` | 同一对象的**具体位图 + 签名消息**小模型（N = 5 / 7，席位为模型值、按角色对称）：`stop` / 撤回 / 作废三类签名各带绑定值，任何人可聚合提交；绑定方式 `since`（`(k, stopSince)`）/ `hash`（`stopSetHash`）/ `seq`（候选：届项内的叫停序号） |
| `CoreV6WdSet2.tla` | 上一模块 + 作废签名的签出时刻与签发窗 `VoidW`（K-2 (c)） |
| `CoreV6VetoWd.tla` | `veto / voidVeto` 的 J-1 同构：单届、一条诚实提案（时间锁 21 d、过期 30 d）、类计数；规则 `CUR`（现行合约）/ `WD`（候选撤回分支）/ `WD_NOLV`（撤回不写 `lastVoidAt` 的负控） |
| `CoreV6VetoWd2.tla` | 上一模块 + “原因成立的天数”，用于比较原因只成立一天时的最晚执行时刻 |
| `CoreV6VetoCap.tla` | `../v4/CoreV4VetoCap.tla` + “任一有效格可在任意时刻消失”（撤回 / 作废的上近似），查容量引理 |
| `CoreV6BA.tla` | 平衡见证闸 v6 形态的登记侧**小模型**（单片、一步一天；新写，不沿用 `CoreV5BA`）：只成熟被直接见证的检查点条目、越界跳过、集有效期、三道栅栏、τ_base 三种读法、伪造推进、换登记（`inheritBA` 现读 / 部署时抄入） |
| `CoreV6Open.tla` | 开放闩 D4-17（`open` / 降级 / 入金）小模型 |
| `CoreV6LQ.tla`（自 `../v5/CoreV5LQ.tla` 替换生成） | 12 h 一步的 CENSOR / DRIP / 长停 / 断供模型，加“只成熟检查点条目”、集有效期、成熟时栅栏；三项关掉时与 `CoreV5LQ` 逐位相同（`L0_reg_*`） |
| `ba_stats6.py` / `ba_stats6.out` | 表 BA-T、`BA_OPEN_N_MIN`、法定数交集、解绑关系式、探针 P-1 的整数精确核对（无 JVM） |
| `mk6.py` / `run6.sh` / `batch6.sh` / `gen6.sh` | 主规约的模型生成、运行、批量；小模块运行（已有结果行的运行不重复） |
| `wd6.sh`、`ws6.sh` … `ws9.sh`、`ba6.sh`、`lq6.sh`；`lists/*.sh`、`lists/*.txt`；`master_*.sh`、`after_v6b.sh`、`lanewatch.sh` | 各模块的参数封装、各批清单、队列脚本（清单多次重排，每次另起新文件，旧文件原样保留；`results.log` 的 `NOTE` 行说明哪一份生效） |
| `summ6.py`、`tr.py`、`traces/`、`parts/`、`build_readme6.py` | 结果转表、反例压缩、本节的生成 |
| `results.log` | 每次运行一行；`NOTE` 行记手动停止、作废重跑与原因 |

### R4-2 规约相对第三轮的改动

**(1) 主规约 `CoreV6.tla`：J-1 进主模型（C.1 第 1 项）。** 届项加一位 `hk`：`-`（无叫停或纯攻击者叫停）、`H`（诚实叫停，集合内攻击者 < `T_stop`）、`J`（诚实叫停被 ≥ `T_stop` 名攻击者并入）。

| 事件 | 规约中的写法 |
|---|---|
| 诚实叫停 | 环境每天可在任一 `act[j]`（届类型 ∈ `HonTypes`，默认 h / m；龄限同 `stop`）发起，至多 `HonBudget` 次；条件持续 `HonDur` 天（默认 1） |
| 并入 | 对手对一条在期的 `H` 再调 `stop`（`CanStop`：m / M / A 届、未封禁、龄限内）⇒ `J`，并按新 `issuedAt` 续期；诚实叫停并入对手在期叫停同样得到 `J` |
| 单方续签 | 对 `J` 的普通 `stop`（原有动作） |
| 诚实撤回 | `H`：`sa ≥ HonDur` 当天结束（两规则相同）；`HonQuick = FALSE` 时一律按“已满宽限”留 G-8 尾巴（一天一步的保守取整），`TRUE` 时按宽限内抹去 |
| `PARTIAL` 下的 `J` | 诚实签名人在 `sa ≥ HonDur` 离开；h / m 届的同届作废在 `VLAT` 天后落地（抹去、整届封禁）；M / A 届作废不了（与其自己的叫停相同） |
| `REMAIN` 下的 `J` | 诚实签名人撤不掉、同届作废不了；对手续签到届龄限 |
| 对手结束 `J` | 两规则下都只能与诚实撤回签名合用（`sa ≥ HonDur`；`HonQuick` 时再晚一天），按 G-8 留尾巴 |

`InvHold`：诚实来源的叫停（`H` / `J`）在其条件消失 `VLAT + 1` 天后不再在期。`InvBrake` 在主模型里是结构性的（对手的撤回动作不能作用于 `H`），在 `CoreV6Wd` / `CoreV6WdSet` 里机检。

**(2) 约简 `noalive`（本轮新增，用于闭合 G-2）。** 存活联署一侧的变量（`aliveAge`、`wq`、`shAl`、`wqS`）只被 `exitNow`（及 `early` 的取值范围、按片退出）读；其余变量的转移不读它们。所以在 `coopalive = FALSE`（m / M 届头从不签存活，存活钟是时间的确定函数）的模型上若 `InvLive10`（`liveAge ≤ 10`）成立，则在 `coopalive = TRUE` 的模型里：未退出之前非存活变量的可达集相同，`exitNow` 的两支都要求 `liveAge ≥ 35`，永不成立——即 `InvNoExit` 与同样的 `InvStall` / `InvConfirm` / `InvConfirmP` 成立。这是纸面论证加对拍（`R0_A01c_m`：25 459 个状态、最大停滞 4、`liveAge` 2；`RA_A01c_m_noalive`：6 654 个状态，度量相同），不是机检过的精化关系；只用于“不退出”的配置（按片退出关闭、对手至多 m 类），用到它的运行名带 `_rr`。它不适用于 M 届配置（那里退出可达，存活联署的选择决定退出时刻）。

**(3) `CoreV6Wd.tla`** 相对 `CoreV5Wd`：人数改为四个类计数；对手可借仍在集合内、未封禁的诚实席位的新鲜叫停签名（`issuedAt` 在 1 天内）凑 `|S| ≥ T_stop` 逐人并入；对手自己的部分撤回；同届作废按合约条件、可带时延 `VL`；`Quick` / `CondOnce` 用来分离“诚实撤回落在宽限内”的情形。性质见 R4-3。

**(4) `CoreV6WdSet.tla`**：时间以“刻”计，一刻内可落多笔交易（同一块）；诚实席位的三类签名各带幽灵量“签给第几次叫停”；`SignLag = TRUE` 时诚实席位只对**更早的块**里建立的叫停签撤回 / 作废（按已确认状态行动），`FALSE` 另含“同一时间戳的块被重组”的情形。为跑完而加的四处约简：席位为模型值、按角色对称；原因只随刻变化；诚实席位同类同签（签名只会增加提交者的选择，逐席签名能到达的违例同类同签也能到达）；已不可能再被接受的签名被回收（被封禁席位的撤回签名；绑定到含被封禁席位的集合的作废签名——`stopSet` 永不含被封禁席位，`InvBanned`）。后三处是纸面论证，不是机检过的等价。

**(5) `CoreV6BA.tla`** 见 R4-4.5 表头的说明；**(6) `CoreV6LQ.tla`** 见 R4-4.6。

**(7) 没有建模的**：`BalanceAttestVerifier` 与 PV 字段级读路径（C.3 第 2 项）、EV-1 / EV-2 罚没与出罪（第 10 项）、`reportBalanceConflict`（第 8 项）、引导钉复算（第 15 项）、池成员资格的 NiuMeta 侧规则（第 16 项只做了算术）、多片 B-2 耦合（第 20 项）；主模型与 `CoreV6LQ` / `CoreV6BA` 仍未合成（C.4 第 28 项）。

### R4-3 性质（前三轮之外新增的）

| 名称 | 定义 | 模块 |
|---|---|---|
| `InvHold` | 诚实来源的叫停在条件消失 `VLAT + 1` 天后不再在期 | `CoreV6` |
| `InvLive10` / `InvLive20` | `liveAge ≤ 10 / 20`（约简 `noalive` 用） | `CoreV6` |
| `InvBrake` | 对手的撤回不能结束一条仍带诚实法定数、条件仍成立的叫停 | `CoreV6Wd` |
| `InvRelease` | 条件为假的日子里，同一次叫停连续在期不超过 `1 + VL` 天 | `CoreV6Wd` |
| `InvOnce` | 条件持续为假期间，攻击者的法定数至多进入一次叫停（撤回 / 作废即封禁） | `CoreV6Wd` |
| `InvNoNewLever`（对拍） | 同配置下允许 / 不允许对手撤回自己，比较 `NEWHOLD`（条件为假而叫停在期的最长连续天数）与 `NEWBLK`（条件为假而 `observe` 被挡的最长连续天数） | `CoreV6Wd`、`CoreV6` |
| `InvNoReplay` / `InvNoReplayV` | 一份撤回 / 作废签名不在它所签的那次叫停之外生效，撤回签名不生效两次 | `CoreV6WdSet` |
| `InvNoRejoin` | 以撤回离开的席位在本届不再进入 `stopSet` | `CoreV6WdSet` |
| `InvNoHarm` | 不存在“重放一份旧签名把条件仍成立的诚实签名人移出 / 把带诚实签名的叫停作废” | `CoreV6WdSet` |
| `InvVetoRelease` | 诚实否决的原因消失满 3 天后，该诚实提案不被撤销 | `CoreV6VetoWd` |
| `InvVetoBrake` | 诚实否决人不撤时，对手撤不掉、作废不了 | `CoreV6VetoWd` |
| `InvVoidDelay` | 任何执行都在最后一次作废或撤回致废之后 ≥ 72 h | `CoreV6VetoWd` |
| `InvConsumeWitnessed`、`InvBASetsFromWitnessed`、`InvBAStall`、`InvUnbond` / `InvUnbondT` / `InvUnbondM`、`InvLatch`、`InvRecover`、`InvInheritLive`、`InvN1` | 见 R4-4.5 | `CoreV6BA` |
| `InvNoOneWay`、`OpenMonotone`、`OpenDeterministic`、`InvDegradedDeposit`、`InvDegradedPay` | 见 R4-4.5 | `CoreV6Open` |


### R4-4 逐项结果

表中“生成 / 不同状态”取自 TLC 末行；“未跑完（有界）”的行只对已到达的深度有内容，不得当闭合结论引用。

#### R4-4.0 回归

| 运行 | 结果 | 度量 | 生成 / 不同状态 | 深度 | 用时 |
|---|---|---|---|---|---|
| R0_A01c_m | 无违例 | maxstall=4 maxlive=2 maxrec=4 maxshard=4 | 124530 / 25459 | 105 | 23s |
| R0_m_only | 无违例 | maxstall=2 maxlive=2 maxrec=2 maxshard=2 | 719 / 424 | 105 | 2s |
| R0_C12_M | 无违例 | maxstall=54 maxlive=35 maxrec=53 maxshard=54 | 4568857 / 1193114 | 105 | 438s |
| L0_reg_out49 | 无违例 | NEWLIVE=57 NEWSERVED=58 NEWWAIT=57 | 7133 / 6443 | 71 | 2s |
| L0_reg_out50 | **违例** `InvNoDoom` | NEWLIVE=56 NEWSERVED=57 NEWWAIT=56 | 6703 / 6110（队列余 94） | 59 | 2s |

- `CoreV6.tla`（`hon=0`）三项与第三轮逐位相同：`R0_A01c_m` = `R1_A01c_m`（124 530 / 25 459）、`R0_m_only` = `P16_m_only_noexit`（719 / 424）、`R0_C12_M` = `C12_M`（4 568 857 / 1 193 114）。
- `CoreV6LQ.tla` 关掉三项新开关后与第三轮 `Q5_out49 / out50_fl0_d2_fence` 的结论相同（49 步可恢复、50 步 `InvNoDoom` 违例）；状态数因多一个度量寄存器的打印顺序不参与比较。

#### R4-4.1 C.1 第 1 项：J-1 进主模型

| 运行 | 结果 | 度量 | 生成 / 不同状态 | 深度 | 用时 | 参数 |
|---|---|---|---|---|---|---|
| J1n_m_hon1_REMAIN | **违例** `InvNoExit` | maxstall=34 maxlive=35 maxrec=33 maxshard=34 | 25956 / 13706（队列余 838） | 45 | 6s | `adv=s1:1 d1=h,m hon=1 wdrule=REMAIN inv=TypeOK,InvNoExit prop= stallmax=119` |
| J1n_m_hon1_REMAIN_hold | **违例** `InvHold` | maxstall=5 maxlive=10 maxrec=5 maxshard=5 | 356 / 229（队列余 70） | 12 | 2s | `adv=s1:1 d1=h,m hon=1 wdrule=REMAIN inv=TypeOK,InvHold prop= stallmax=119` |
| J1_m_hon1 | 无违例 | maxstall=6 maxlive=11 maxrec=6 maxshard=6 | 16410 / 8132 | 105 | 5s | `adv=s1:1 d1=h,m hon=1 inv=TypeOK,InvStall,InvNoExit,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=20` |
| J1_m_hon2 | 无违例 | maxstall=10 maxlive=19 maxrec=10 maxshard=10 | 178554 / 74780 | 105 | 23s | `adv=s1:1 d1=h,m hon=2 inv=TypeOK,InvStall,InvNoExit,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=30` |
| J1_m_hon0 | 无违例 | maxstall=2 maxlive=2 maxrec=2 maxshard=2 | 719 / 424 | 105 | 2s | `adv=s1:1 d1=h,m hon=0 inv=TypeOK,InvStall,InvNoExit,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=20` |
| J1_h_hon1 | 无违例 | maxstall=4 maxlive=9 maxrec=4 maxshard=4 | 168 / 119 | 16 | 2s | `hon=1 inv=TypeOK,InvStall,InvNoExit,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=20` |
| J1q_m_coop_hon1 | 无违例 | maxstall=9 maxlive=11 maxrec=9 maxshard=9 | 2806925 / 411601 | 105 | 263s | `adv=s1:1 d1=m cooprot=TRUE coopalive=TRUE hon=1 honquick=TRUE inv=TypeOK,InvStall,InvNoExit,InvHold prop= stallmax=119` |
| J1qr_m_hon2 | 无违例 | maxstall=13 maxlive=20 maxrec=13 maxshard=13 | 3800465 / 774856 | 105 | 350s | `adv=s1:1 d1=m cooprot=TRUE coopalive=FALSE hon=2 honquick=TRUE inv=TypeOK,InvNoExit,InvHold prop= stallmax=119` |
| J1_m_hon1_nowd | 无违例 | maxstall=6 maxlive=10 maxrec=6 maxshard=6 | 14698 / 7039 | 105 | 4s | `adv=s1:1 d1=h,m hon=1 selfwd=FALSE inv=TypeOK,InvStall,InvNoExit,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=20` |
| J1q_m_hon1 | 无违例 | maxstall=6 maxlive=11 maxrec=6 maxshard=6 | 10742 / 4720 | 105 | 4s | `adv=s1:1 d1=h,m hon=1 honquick=TRUE inv=TypeOK,InvStall,InvNoExit,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=20` |
| J1q_h_hon1 | 无违例 | maxstall=1 maxlive=2 maxrec=1 maxshard=1 | 112 / 63 | 9 | 2s | `hon=1 honquick=TRUE inv=TypeOK,InvStall,InvNoExit,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=20` |
| J1qr_m_hon3 | 未跑完（有界） | maxstall=17 maxlive=29 maxrec=17 maxshard=17 | 10857182 / 1765088（队列余 186,076） | 44(progress) | 902s | `adv=s1:1 d1=m cooprot=TRUE coopalive=FALSE hon=3 honquick=TRUE inv=TypeOK,InvNoExit,InvHold prop= stallmax=119` |
| J1q_m_hon1_nowd | 无违例 | maxstall=3 maxlive=4 maxrec=3 maxshard=3 | 9173 / 3627 | 105 | 3s | `adv=s1:1 d1=h,m hon=1 honquick=TRUE selfwd=FALSE inv=TypeOK,InvStall,InvNoExit,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=20` |
| J1q_m_hon2 | 无违例 | maxstall=10 maxlive=19 maxrec=10 maxshard=10 | 60360 / 19790 | 105 | 8s | `adv=s1:1 d1=h,m hon=2 honquick=TRUE inv=TypeOK,InvStall,InvNoExit,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=30` |
| J1_m_hon1_dur3 | 无违例 | maxstall=8 maxlive=13 maxrec=8 maxshard=8 | 26117 / 13726 | 105 | 4s | `adv=s1:1 d1=h,m hon=1 hondur=3 inv=TypeOK,InvStall,InvNoExit,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=20` |
| J1_m_coop_hon1 | 无违例 | maxstall=9 maxlive=11 maxrec=9 maxshard=9 | 3913013 / 634375 | 105 | 291s | `adv=s1:1 d1=m hon=1 cooprot=TRUE coopalive=TRUE inv=TypeOK,InvStall,InvNoExit,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=20` |
| J1n_m_coopr_hon1_REMAIN | **违例** `InvNoExit` | maxstall=34 maxlive=35 maxrec=33 maxshard=34 | 4166228 / 1261291（队列余 177127） | 44 | 279s | `adv=s1:1 d1=m hon=1 cooprot=TRUE coopalive=FALSE wdrule=REMAIN inv=TypeOK,InvNoExit prop= stallmax=119` |
| J1_m_coopr_hon1 | 无违例 | maxstall=9 maxlive=11 maxrec=9 maxshard=9 | 550216 / 168698 | 105 | 53s | `adv=s1:1 d1=m hon=1 cooprot=TRUE coopalive=FALSE inv=TypeOK,InvStall,InvHold,InvConfirm,InvConfirmP,InvLive20 prop=ExitLatch stallmax=20` |
| J1_ms3_m_hon1 | 无违例 | maxstall=6 maxlive=11 maxrec=6 maxshard=6 | 30186 / 11486 | 105 | 7s | `shards=3 adv=s1:1 d1=h,m hon=1 sym=s2,s3 inv=TypeOK,InvStall,InvNoExit,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=20` |
| J1n_ms3_m_hon1_REMAIN | **违例** `InvNoExit` | maxstall=54 maxlive=35 maxrec=53 maxshard=54 | 96357 / 46610（队列余 2350） | 64 | 15s | `shards=3 adv=s1:1 d1=h,m hon=1 sym=s2,s3 wdrule=REMAIN inv=TypeOK,InvNoExit prop= stallmax=119` |
| J1_ms3_m_coopr_hon1 | 无违例 | maxstall=9 maxlive=11 maxrec=9 maxshard=9 | 524173 / 140035 | 105 | 75s | `shards=3 adv=s1:1 d1=m hon=1 sym=s2,s3 cooprot=TRUE coopalive=FALSE inv=TypeOK,InvStall,InvHold,InvConfirm,InvConfirmP,InvLive20 prop=ExitLatch stallmax=20` |
| J1_m_hon3 | 无违例 | maxstall=14 maxlive=27 maxrec=14 maxshard=14 | 1178318 / 395808 | 105 | 83s | `adv=s1:1 d1=h,m hon=3 inv=TypeOK,InvStall,InvNoExit,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=40` |
| J1_hmM_hon1 | 未跑完（有界） | maxstall=37 maxlive=35 maxrec=36 maxshard=37 | 16406937 / 3109822（队列余 564,166） | 61(progress) | 901s | `adv=s1:1 d1=h,m,M hon=1 inv=TypeOK,InvStall,InvHold,InvConfirm,InvConfirmP prop=ExitLatch stallmax=55` |
| J1x_hmM_hon1_exit | **违例** `InvNoExit` | maxstall=37 maxlive=35 maxrec=36 maxshard=37 | 2503103 / 598742（队列余 63563） | 43 | 164s | `adv=s1:1 d1=h,m,M hon=1 inv=TypeOK,InvNoExit prop= stallmax=119` |
| J1qx_m_hon4 | NOT FINISHED (stopped by hand): bounded result only | maxstall=19 maxlive=27 maxrec=0 maxshard=0 | 7438662 / 965467（队列余 187,148） | 35(progress) | 600s | `adv=s1:1 d1=m cooprot=TRUE coopalive=FALSE backdate=FALSE hon=4 honquick=TRUE inv=TypeOK,InvNoExit prop= stallmax=119` |

- **J-1 原反例在 `REMAIN`（v5 开关）下重现**：`J1n_m_hon1_REMAIN` 第 45 层 `InvNoExit` 违例——m 届第 7 天入环，第 8 天诚实叫停，第 9 天攻击者并入，此后每周单方续签，第 42 天进入退出（轨迹 `traces/J1n_m_hon1_REMAIN.txt`；第三轮代理运行 `P16_m_honstop_proxy` 为第 46 层）。`J1n_m_hon1_REMAIN_hold`：`InvHold` 第 12 层违例。配合轮换、三片下同样重现（`J1n_m_coopr_hon1_REMAIN` 第 44 层；`J1n_ms3_m_hon1_REMAIN` 第 64 层）。带 `coopr` 的运行取 `coopalive=FALSE`（m 届头不签存活：对退出最有利的取法，状态也少；带存活联署选择的 `J1n_m_coop_hon1_REMAIN` 13 分钟只到第 38 层，已停）。
- **`PARTIAL`（v6）下无违例**：单链（`J1_m_hon1` / `hon2` / `hon3`：1–3 次诚实叫停）、配合轮换（`J1_m_coop_hon1`，含存活联署选择；`J1_m_coopr_hon1`）、三片（`J1_ms3_m_hon1`）、三片 + 配合轮换（`J1_ms3_m_coopr_hon1`），`InvNoExit`（`coopr` 运行为 `InvLive20`，按 R4-2 (2) 推出不退出）/ `InvHold` / `InvConfirm` / `InvConfirmP` 成立；最大停滞与 `liveAge` 见表。含 M 届的配置见 `J1_hmM_hon1`（`InvStall ≤ 55`）与 `J1x_hmM_hon1_exit`（退出可达）两行。
- 诚实叫停本身会留下 G-8 尾巴（`HonQuick = FALSE` 的保守取整下每次都留）：没有对手时 `J1_h_hon1` 的 `liveAge` 最大 9；这是设计内的代价（§11.2），不是对手的手段。**对手的增量见 K-1（R4-5）**：`HonQuick = TRUE`（诚实撤回落在宽限内、本不留痕）时，没有对手 `liveAge` 最大 2（`J1q_h_hon1`，与无叫停相同）；m 届并入而不自撤 4（`J1q_m_hon1_nowd`）；并入后再自撤 11（`J1q_m_hon1`、`J1q_m_coop_hon1`）；两次 19–20（`J1q_m_hon2`、`J1qr_m_hon2`）；三次的有界结果已到 29（`J1qr_m_hon3`，第 44 层）；四次见 `J1qx_m_hon4`（受限对手：不回签，m 届头不签存活；只作可达性见证）。

#### R4-4.2 C.1 第 2、5 项：签名集合级，真实规模（`CoreV6Wd`）

| 运行 | 结果 | 度量 | 生成 / 不同状态 | 深度 | 用时 |
|---|---|---|---|---|---|
| W6_PARTIAL_n129_a0_hs44 | 无违例 | NEWBLK=7 | 1073 / 67 | 15 | 2s |
| W6_PARTIAL_n129_a0_hs65 | 无违例 | NEWBLK=7 | 689 / 43 | 13 | 1s |
| W6_PARTIAL_n129_a1_hs44 | 无违例 | NEWBLK=7 | 4449 / 139 | 16 | 1s |
| W6_PARTIAL_n129_a1_hs65 | 无违例 | NEWBLK=7 | 2721 / 85 | 13 | 2s |
| W6_PARTIAL_n129_a30_hs44 | 无违例 | NEWBLK=7 | 4561 / 139 | 15 | 2s |
| W6_PARTIAL_n129_a30_hs65 | 无违例 | NEWBLK=7 | 2737 / 85 | 13 | 2s |
| W6_PARTIAL_n129_a43_hs44 | 无违例 | NEWBLK=7 | 2737 / 85 | 13 | 1s |
| W6_PARTIAL_n129_a43_hs65 | 无违例 | NEWBLK=7 | 2737 / 85 | 13 | 2s |
| W6_PARTIAL_n129_a44_hs44 | 无违例 | NEWBLK=7 | 5409 / 169 | 16 | 2s |
| W6_PARTIAL_n129_a44_hs65 | 无违例 | NEWBLK=7 | 5409 / 169 | 16 | 2s |
| W6_PARTIAL_n129_a64_hs44 | 无违例 | NEWBLK=7 | 12801 / 290 | 16 | 2s |
| W6_PARTIAL_n129_a64_hs65 | 无违例 | NEWBLK=7 | 12801 / 290 | 16 | 3s |
| W6_REMAIN_n129_a44_hs44 | **违例** `InvRelease` | NEWBLK=7 NEWHOLD=1 | 1347 / 66（队列余 20） | 10 | 2s |
| W6_REMAIN_n129_a44_hs44_hold60 | **违例** `InvHold` | NEWBLK=40 NEWHOLD=59 | 106181 / 3379（队列余 53） | 64 | 12s |
| W6_REMAIN_n129_a64_hs44 | **违例** `InvRelease` | NEWBLK=6 NEWHOLD=1 | 1779 / 72（队列余 30） | 9 | 2s |
| W6_REMAIN_n129_a64_hs44_hold60 | **违例** `InvHold` | NEWBLK=40 NEWHOLD=59 | 250341 / 5849（队列余 95） | 64 | 26s |
| W6_REMAIN_n129_a0_hs44 | 无违例 | NEWBLK=7 | 1073 / 67 | 16 | 1s |
| W6_REMAIN_n129_a43_hs44 | 无违例 | NEWBLK=7 | 2705 / 84 | 13 | 2s |
| W6_PARTIAL_n129_a44_hs44_vl1_fine | 无违例 | NEWBLK=8 NEWHOLD=1 | 243577 / 3040 | 55 | 32s |
| W6_PARTIAL_n129_a64_hs44_vl1_fine | 无违例 | NEWBLK=8 NEWHOLD=1 | 1231993 / 14980 | 65 | 162s |
| W6_PARTIAL_n129_a44_hs44_batch_weak | **违例** `InvBrakeW` | NEWBLK=7 NEWHOLD=3 | 4642 / 115（队列余 41） | 11 | 2s |
| W6_NOBAN_n129_a44_hs44 | **违例** `InvOnce` | NEWBLK=1 | 106 / 10（队列余 5） | 4 | 2s |
| W6_NOBAN_n129_a64_hs44 | **违例** `InvOnce` | NEWBLK=2 | 202 / 16（队列余 10） | 5 | 1s |
| W6_NOBAN_n129_a30_hs44 | 无违例 | NEWBLK=7 | 1825 / 54 | 13 | 2s |
| W6_PARTIAL_n129_a64_hs44_chg | 无违例 | NEWBLK=8 NEWHOLD=1 NEWCHG=40 | 2529841 / 44913 | 31 | 302s |
| W6_PARTIAL_n129_a1_hs44_lever_qFALSE_awTRUE | 无违例 | NEWBLK=7 | 465 / 28 | 15 | 2s |
| W6_PARTIAL_n21_a10_hs8_chg | 无违例 | NEWBLK=8 NEWHOLD=1 NEWCHG=4 | 132145 / 1631 | 16 | 13s |
| W6_PARTIAL_n129_a1_hs44_lever_qFALSE_awFALSE | 无违例 | NEWBLK=7 | 233 / 28 | 15 | 1s |
| W6_PARTIAL_n59_a29_hs20_chg | 无违例 | NEWBLK=8 NEWHOLD=1 NEWCHG=18 | 1039129 / 13729 | 30 | 123s |
| W6_PARTIAL_n129_a44_hs44_lever_qFALSE_awTRUE | 无违例 | NEWBLK=8 NEWHOLD=1 | 1233 / 74 | 16 | 1s |
| W6_PARTIAL_n21_a0_hs8 | 无违例 | NEWBLK=7 | 1073 / 67 | 15 | 2s |
| W6_PARTIAL_n129_a44_hs44_lever_qFALSE_awFALSE | 无违例 | NEWBLK=8 NEWHOLD=1 | 593 / 71 | 17 | 2s |
| W6_PARTIAL_n21_a1_hs8 | 无违例 | NEWBLK=7 | 4449 / 139 | 16 | 2s |
| W6_PARTIAL_n129_a64_hs44_lever_qFALSE_awTRUE | 无违例 | NEWBLK=8 NEWHOLD=1 | 3009 / 133 | 16 | 2s |
| W6_PARTIAL_n21_a7_hs8 | 无违例 | NEWBLK=7 | 2737 / 85 | 13 | 2s |
| W6_PARTIAL_n129_a64_hs44_lever_qFALSE_awFALSE | 无违例 | NEWBLK=8 NEWHOLD=1 | 1433 / 127 | 17 | 1s |
| W6_PARTIAL_n21_a8_hs8 | 无违例 | NEWBLK=7 | 5409 / 169 | 16 | 2s |
| W6_PARTIAL_n129_a1_hs44_lever_qTRUE_awTRUE | 无违例 |  | 465 / 28 | 15 | 2s |
| W6_PARTIAL_n21_a10_hs8 | 无违例 | NEWBLK=7 | 12801 / 290 | 16 | 2s |
| W6_PARTIAL_n129_a1_hs44_lever_qTRUE_awFALSE | 无违例 |  | 233 / 28 | 15 | 2s |
| W6_REMAIN_n21_a8_hs8 | **违例** `InvRelease` | NEWBLK=7 NEWHOLD=1 | 1348 / 68（队列余 20） | 10 | 1s |
| W6_PARTIAL_n129_a44_hs44_lever_qTRUE_awTRUE | 无违例 | NEWBLK=7 NEWHOLD=1 | 1153 / 69 | 16 | 1s |
| W6_REMAIN_n21_a10_hs8 | **违例** `InvRelease` | NEWBLK=6 NEWHOLD=1 | 1844 / 73（队列余 28） | 9 | 2s |
| W6_PARTIAL_n129_a44_hs44_lever_qTRUE_awFALSE | 无违例 | NEWBLK=1 NEWHOLD=1 | 505 / 60 | 17 | 2s |
| W6_NOBAN_n21_a8_hs8 | **违例** `InvOnce` | NEWBLK=1 | 106 / 10（队列余 5） | 4 | 1s |
| W6_PARTIAL_n129_a64_hs44_lever_qTRUE_awTRUE | 无违例 | NEWBLK=7 NEWHOLD=1 | 2769 / 123 | 16 | 1s |
| W6_PARTIAL_n21_a8_hs8_vl1 | 无违例 | NEWBLK=8 NEWHOLD=1 | 7841 / 245 | 16 | 2s |
| W6_PARTIAL_n129_a64_hs44_lever_qTRUE_awFALSE | 无违例 | NEWBLK=1 NEWHOLD=1 | 1169 / 105 | 17 | 1s |
| W6_PARTIAL_n21_a10_hs8_vl1_fine | 无违例 | NEWBLK=8 NEWHOLD=1 | 107281 / 1267 | 19 | 10s |
| W6_PARTIAL_n129_a44_hs44_lever_vl0_qTRUE_awTRUE | 无违例 |  | 753 / 45 | 16 | 1s |
| W6_PARTIAL_n59_a0_hs20 | 无违例 | NEWBLK=7 | 1073 / 67 | 15 | 2s |
| W6_PARTIAL_n129_a44_hs44_lever_vl0_qTRUE_awFALSE | 无违例 |  | 369 / 44 | 16 | 2s |
| W6_PARTIAL_n59_a1_hs20 | 无违例 | NEWBLK=7 | 4449 / 139 | 15 | 2s |
| W6_REMAIN_n129_a64_hs44_lever_qTRUE_awTRUE | 无违例 | NEWBLK=40 NEWHOLD=13 | 128185 / 4284 | 43 | 17s |
| W6_PARTIAL_n59_a19_hs20 | 无违例 | NEWBLK=7 | 4561 / 139 | 16 | 2s |
| W6_REMAIN_n129_a64_hs44_lever_qTRUE_awFALSE | 无违例 | NEWBLK=40 NEWHOLD=13 | 47941 / 3072 | 43 | 5s |
| W6_PARTIAL_n59_a20_hs20 | 无违例 | NEWBLK=7 | 5409 / 169 | 16 | 2s |
| W6_PARTIAL_n21_a10_hs8_lever_qTRUE_awTRUE | 无违例 | NEWBLK=7 NEWHOLD=1 | 2769 / 123 | 16 | 1s |
| W6_PARTIAL_n59_a29_hs20 | 无违例 | NEWBLK=7 | 12801 / 290 | 16 | 2s |
| W6_PARTIAL_n21_a10_hs8_lever_qTRUE_awFALSE | 无违例 | NEWBLK=1 NEWHOLD=1 | 1169 / 105 | 17 | 2s |
| W6_REMAIN_n59_a20_hs20 | **违例** `InvRelease` | NEWBLK=7 NEWHOLD=1 | 1764 / 84（队列余 23） | 11 | 2s |
| W6_PARTIAL_n59_a29_hs20_lever_qTRUE_awTRUE | 无违例 | NEWBLK=7 NEWHOLD=1 | 2769 / 123 | 16 | 2s |
| W6_REMAIN_n59_a29_hs20 | **违例** `InvRelease` | NEWBLK=6 NEWHOLD=1 | 1317 / 60（队列余 24） | 9 | 2s |
| W6_PARTIAL_n59_a29_hs20_lever_qTRUE_awFALSE | 无违例 | NEWBLK=1 NEWHOLD=1 | 1169 / 105 | 17 | 2s |
| W6_NOBAN_n59_a20_hs20 | **违例** `InvOnce` | NEWBLK=2 | 170 / 18（队列余 11） | 5 | 2s |
| W6_PARTIAL_n385_a192_hs129_lever_qTRUE_awTRUE | 无违例 | NEWBLK=7 NEWHOLD=1 | 2769 / 123 | 16 | 2s |
| W6_PARTIAL_n59_a20_hs20_vl1 | 无违例 | NEWBLK=8 NEWHOLD=1 | 7841 / 245 | 16 | 3s |
| W6_PARTIAL_n385_a192_hs129_lever_qTRUE_awFALSE | 无违例 | NEWBLK=1 NEWHOLD=1 | 1169 / 105 | 17 | 2s |
| W6_PARTIAL_n59_a29_hs20_vl1_fine | 无违例 | NEWBLK=8 NEWHOLD=1 | 441769 / 5379 | 31 | 48s |
| W6_PARTIAL_n257_a0_hs86 | 无违例 | NEWBLK=7 | 1073 / 67 | 16 | 2s |
| W6_PARTIAL_n257_a1_hs86 | 无违例 | NEWBLK=7 | 4449 / 139 | 16 | 2s |
| W6_PARTIAL_n257_a85_hs86 | 无违例 | NEWBLK=7 | 4561 / 139 | 16 | 2s |
| W6_PARTIAL_n257_a86_hs86 | 无违例 | NEWBLK=7 | 5409 / 169 | 16 | 2s |
| W6_PARTIAL_n257_a128_hs86 | 无违例 | NEWBLK=7 | 12801 / 290 | 16 | 2s |
| W6_REMAIN_n257_a86_hs86 | **违例** `InvRelease` | NEWBLK=7 NEWHOLD=1 | 1636 / 76（队列余 19） | 11 | 2s |
| W6_REMAIN_n257_a128_hs86 | **违例** `InvRelease` | NEWBLK=6 NEWHOLD=1 | 1843 / 76（队列余 32） | 9 | 2s |
| W6_NOBAN_n257_a86_hs86 | **违例** `InvOnce` | NEWBLK=2 | 138 / 12（队列余 6） | 5 | 2s |
| W6_PARTIAL_n257_a86_hs86_vl1 | 无违例 | NEWBLK=8 NEWHOLD=1 | 7841 / 245 | 16 | 3s |
| W6_PARTIAL_n385_a192_hs129_vl1_fine | NOT RUN (skipped by hand: one-seat-at-a-time joins / leaves at A = 192 would take over 20 min on the small lane; n = 21 / 59 / 129 done) |  |  | - |  |
| W6_PARTIAL_n257_a128_hs86_vl1_fine | 未跑完（有界） | NEWBLK=8 NEWHOLD=1 |  | 0(trace) | 270s |
| W6_PARTIAL_n385_a0_hs129 | 无违例 | NEWBLK=7 | 1073 / 67 | 16 | 2s |
| W6_PARTIAL_n385_a1_hs129 | 无违例 | NEWBLK=7 | 4449 / 139 | 16 | 2s |
| W6_PARTIAL_n385_a128_hs129 | 无违例 | NEWBLK=7 | 2737 / 85 | 13 | 1s |
| W6_PARTIAL_n385_a129_hs129 | 无违例 | NEWBLK=7 | 5409 / 169 | 16 | 2s |
| W6_PARTIAL_n385_a192_hs129 | 无违例 | NEWBLK=7 | 12801 / 290 | 16 | 3s |
| W6_REMAIN_n385_a129_hs129 | **违例** `InvRelease` | NEWBLK=7 NEWHOLD=1 | 1156 / 57（队列余 15） | 10 | 1s |
| W6_REMAIN_n385_a192_hs129 | **违例** `InvRelease` | NEWBLK=6 NEWHOLD=1 | 1876 / 77（队列余 30） | 9 | 2s |
| W6_NOBAN_n385_a129_hs129 | **违例** `InvOnce` | NEWBLK=2 | 170 / 18（队列余 11） | 5 | 1s |
| W6_PARTIAL_n385_a129_hs129_vl1 | 无违例 | NEWBLK=8 NEWHOLD=1 | 7841 / 245 | 16 | 2s |

- **`PARTIAL`**：D1（n = 129）A ∈ {0, 1, 30, 43, 44, 64} × HS ∈ {44, 65}，D2 n = 21 / 59 / 257 / 385 各取 A ∈ {0, 1, `T_stop` − 1, `T_stop`, 过半数 − 1}，`InvBrake` / `InvRelease` / `InvOnce` 全部成立；作废时延 1 天（`_vl1`）与逐人并入 / 逐人离开（`_vl1_fine`：n = 21 / 59 / 129 穷尽，n = 257 有界，n = 385 未运行）下同样成立。
- **负控 `REMAIN`**：A ≥ `T_stop` 时 `InvRelease` 违例、`InvHold`（60 天）违例（各规模都重现）；A < `T_stop` 无违例（与第三轮一致）。
- **负控 `NOBAN`（撤回不封禁）**：A ≥ `T_stop` 时 `InvOnce` 违例——攻击者在作废落地前撤回自己、不被封禁，次日再起一次叫停，循环（“离开再并入”）。A < `T_stop` 时不出现。
- **`InvNoNewLever`**（`_lever_*`，条件只成立一天、作废时延 1 天）：见 K-1。A < `T_stop`（`a1`）时允许与不允许对手撤回的两个度量相同；A ≥ `T_stop` 且诚实撤回落在宽限内（`qTRUE`）时，对手撤回使“条件为假而 `observe` 被挡”的最长连续天数由 1（`awFALSE`）升到 7（`awTRUE`），D1 与 D2 的 n = 21 / 59 / 385 相同；作废时延为 0（`_vl0_`）时两者相同（都不被挡）；`qFALSE`（诚实撤回本来就留尾巴的保守取整）下两者相同（8）。`REMAIN` 下为 40（计数上限）。
- **观察（C.1 第 4 项）**：`_chg` 三项的 `NEWCHG` 是诚实签名人离开之后对手还能改变 `stopSet`（从而使已收集的作废签名失效）的调用次数上界，实测为 `2 × (A − T_stop)`（逐人并入到 A、再逐人离开到 `T_stop`），大于文稿的 `A − T_stop + 1`：D1 为 40（文稿 21），n = 385 的 D2 为 126（文稿 64）。见 K-2。
- **观察（`_batch_weak`）**：条件反复时，诚实签名人已有人离开、条件又成立，对手撤回自己可使剩余不足 `T_stop` 而结束叫停。不并入时第一名诚实离开者已使叫停结束（HS = `T_stop`），所以对手只改变了结束的时刻；不计违例。

#### R4-4.3 C.1 第 2–4 项：具体位图与签名消息（`CoreV6WdSet` / `CoreV6WdSet2`，小模型）

| 运行 | 结果 | 度量 | 生成 / 不同状态 | 深度 | 用时 |
|---|---|---|---|---|---|
| WS_v6_n5_t4_nolag | 无违例 |  | 41353637 / 2132166 | 25 | 175s |
| WS_v6_n5_voidreplay | **违例** `InvNoReplayV` |  | 25680 / 3630（队列余 2255） | 8 | 3s |
| WS_noban_since_n5 | **违例** `InvNoRejoin` |  | 926 / 185（队列余 132） | 6 | 2s |
| WS_noban_since_n5_replay | **违例** `InvNoReplay` |  | 117780 / 15203（队列余 9976） | 9 | 4s |
| WS_noban_since_n5_harm | **违例** `InvNoHarm` |  | 290858 / 40437（队列余 26595） | 10 | 4s |
| WS_since_since_n5_nolag | **违例** `InvNoReplayV` |  | 48321 / 7362（队列余 4614） | 9 | 3s |
| WX_v6_stalevoid | **违例** `InvNoStaleVoid` |  | 15900 / 2287（队列余 1450） | 8 | 3s |
| WS_since_since_n5_nolag_harm | **违例** `InvNoHarm` |  | 124901 / 20326（队列余 12058） | 10 | 3s |
| WX_seq_stalevoid | **违例** `InvNoStaleVoid` |  | 15720 / 2206（队列余 1384） | 8 | 2s |
| WX_seq_voidw0_s | 无违例 |  | 691820 / 93191 | 18 | 10s |
| WX_seq_voidw0_s_nolag | 无违例 |  | 1341220 / 205437 | 19 | 13s |
| WX_seq_voidw1 | **违例** `InvNoStaleVoid` |  | 15894 / 2231（队列余 1399） | 8 | 2s |
| WS_v6_n5_s | 无违例 |  | 3683178 / 205155 | 23 | 20s |
| WS_v6_n5_s_nolag | 无违例 |  | 11171201 / 620707 | 23 | 52s |
| WS_v6_n5_s_voidharm | **违例** `InvNoHarm` |  | 64124 / 7356（队列余 3381） | 10 | 3s |
| WS_v6_n5_h_s | 无违例 |  | 2239858 / 131236 | 22 | 18s |
| WS_seq_seq_n5_s | 无违例 |  | 559742 / 59918 | 18 | 7s |
| WS_seq_seq_n5_s_nolag | 无违例 |  | 955836 / 109401 | 18 | 8s |
| WS_since_since_n5_s | 无违例 |  | 570996 / 62069 | 18 | 6s |
| WS_hash_hash_n5_s | **违例** `InvNoReplay` | NEWINVAL=2 NEWSELFINVAL=2 | 68579 / 10554（队列余 6102） | 10 | 3s |
| WS_v6_n5_t4 | 无违例 |  | 5782200 / 323358 | 24 | 26s |
| WS_seq_seq_n5_t4_nolag | 无违例 |  | 2859737 / 296359 | 21 | 15s |
| WS_v6_n5_h_t4 | 无违例 |  | 3710676 / 209980 | 23 | 25s |
| WS_seq_seq_n5_t4 | 无违例 |  | 1314448 / 140664 | 20 | 10s |
| WS_since_since_n5_t4 | 无违例 |  | 1519466 / 168181 | 20 | 10s |
| WS_v6_n5_t5 | 无违例 |  | 31086245 / 1649824 | 26 | 123s |
| WS_seq_seq_n5_t5_nolag | 无违例 |  | 7409738 / 761153 | 23 | 33s |
| WS_v6_n7_t4 | 未跑完（有界） |  |  | 0(trace) | 300s |
| WS_seq_seq_n7_t4_nolag | 未跑完（有界） |  |  | 0(trace) | 301s |
| WS_hash_hash_n5_s_count | 未跑完（有界） | NEWINVAL=6 NEWSELFINVAL=3 |  | 0(trace) | 301s |

N = 5（`T_stop` 2、过半数 3）：3 诚实 + 2 攻击者（m 届）或 4 + 1（h 届，名带 `_h`）；N = 7（3、4）：4 + 3。`_s`：`TMAX` 3 刻、`STOP_TTL` 2、`STOP_GRACE` 1；`_t4` / `_t5`：`TMAX` 4 / 5、`STOP_TTL` 3、`STOP_GRACE` 2；同届至多两次叫停；`_nolag`：诚实席位可在叫停建立的同一刻签撤回 / 作废（含“同一时间戳的块被重组”）。“无违例”的行是该配置内全状态空间穷尽；“未跑完”是有界结果。

- **v6 文本（撤回绑定 `(k, stopSince)`、作废绑定 `stopSetHash`、撤回即封禁）**：`InvNoReplay`（撤回签名不重放、不二次生效）、`InvNoRejoin`、`InvBanned`、`InvQuorum` 成立（`WS_v6_n5_s`、`WS_v6_n5_t4`、`WS_v6_n5_t4_nolag`、`WS_v6_n5_h_s`、`WS_v6_n5_h_t4`；更大的见表）。
- **负控（撤回不封禁）**：`InvNoRejoin`（`WS_noban_since_n5`）、`InvNoReplay`（`_replay`）、`InvNoHarm`（`_harm`）各被查出——离开者的叫停签名仍在 1 天签发窗内，对手把它再并入；其旧撤回签名随后可被任何人再次提交；条件复发、该席位重新签了叫停时，旧撤回签名把它再次移出。
- **作废签名（本轮新增的三个观察，见 K-2）**：(a) v6 文本下 `InvNoReplayV` 被查出（`WS_v6_n5_voidreplay`：自然到期后同集合再次叫停，`stopSetHash` 相同），并可伤到诚实叫停（`WS_v6_n5_s_voidharm`）；(c) `InvNoStaleVoid` 被查出，与绑定方式无关（`WX_v6_stalevoid`、`WX_seq_stalevoid`）；签发窗取“同一刻”时成立（`WX_seq_voidw0_s`、`_nolag`），取一刻仍被查出（`WX_seq_voidw1`）。
- **替代绑定**：两类消息都绑届项内的叫停序号——`WS_seq_seq_n5_s`、`_s_nolag`、`_t4_nolag` 穷尽无违例（含 `InvNoReplayV`、`InvNoHarm`）。作废绑 `(k, stopSince)`：诚实席位按已确认状态签名时穷尽无违例（`WS_since_since_n5_s`），`_nolag` 下 `InvNoReplayV`、`InvNoHarm` 被查出。
- **观察（撤回绑定 `stopSetHash`，v5）**：`WS_hash_hash_n5_s` 的 `InvNoReplay` 违例（同 (a) 的机制作用于撤回签名）；`NEWSELFINVAL` > 0 为分批撤回互相使对方已收集的签名失效，`NEWINVAL` 为对手并入 / 部分离开造成的失效（小模型里的值，真实规模见 R4-4.2）。

#### R4-4.4 C.2：`veto / voidVeto` 的 J-1 同构（`CoreV6VetoWd`、`CoreV6VetoCap`）

| 运行 | 结果 | 度量 | 生成 / 不同状态 | 深度 | 用时 |
|---|---|---|---|---|---|
| V6_CUR_n129_a0_hv44_vl1 | 无违例 | NEWDELAY=30 | 731199 / 190097 | 53 | 11s |
| V6_CUR_n129_a1_hv44_vl1 | 无违例 | NEWDELAY=30 | 2903655 / 379979 | 53 | 30s |
| V6_CUR_n129_a20_hv44_vl1 | 无违例 | NEWDELAY=30 | 2903655 / 379979 | 53 | 29s |
| V6_CUR_n129_a21_hv44_vl1 | **违例** `InvVetoRelease` |  | 351 / 105（队列余 58） | 7 | 2s |
| V6_CUR_n129_a43_hv44_vl1 | **违例** `InvVetoRelease` |  | 436 / 109（队列余 60） | 7 | 2s |
| V6_CUR_n129_a44_hv44_vl1 | **违例** `InvVetoRelease` |  | 647 / 165（队列余 81） | 7 | 2s |
| V6_CUR_n129_a64_hv44_vl1 | **违例** `InvVetoRelease` |  | 1312 / 268（队列余 131） | 7 | 1s |
| V6_CUR_n129_a0_hv64_vl1 | 无违例 | NEWDELAY=30 | 731199 / 190097 | 53 | 11s |
| V6_CUR_n129_a1_hv64_vl1 | **违例** `InvVetoRelease` |  | 319 / 98（队列余 55） | 7 | 1s |
| V6_CUR_n129_a20_hv64_vl1 | **违例** `InvVetoRelease` |  | 319 / 93（队列余 50） | 7 | 2s |
| V6_CUR_n129_a21_hv64_vl1 | **违例** `InvVetoRelease` |  | 319 / 93（队列余 50） | 7 | 2s |
| V6_CUR_n129_a43_hv64_vl1 | **违例** `InvVetoRelease` |  | 336 / 87（队列余 48） | 7 | 1s |
| V6_CUR_n129_a44_hv64_vl1 | **违例** `InvVetoRelease` |  | 623 / 159（队列余 78） | 7 | 2s |
| V6_CUR_n129_a64_hv64_vl1 | **违例** `InvVetoRelease` |  | 1344 / 272（队列余 131） | 7 | 2s |
| V6_CUR_n129_a0_hv65_vl1 | **违例** `InvVetoRelease` |  | 177 / 91（队列余 44） | 8 | 1s |
| V6_CUR_n129_a1_hv65_vl1 | **违例** `InvVetoRelease` |  | 367 / 109（队列余 60） | 7 | 2s |
| V6_CUR_n129_a20_hv65_vl1 | **违例** `InvVetoRelease` |  | 287 / 87（队列余 48） | 7 | 2s |
| V6_CUR_n129_a21_hv65_vl1 | **违例** `InvVetoRelease` |  | 319 / 93（队列余 50） | 7 | 2s |
| V6_CUR_n129_a43_hv65_vl1 | **违例** `InvVetoRelease` |  | 416 / 105（队列余 58） | 7 | 2s |
| V6_CUR_n129_a44_hv65_vl1 | **违例** `InvVetoRelease` |  | 655 / 165（队列余 80） | 7 | 1s |
| V6_CUR_n129_a64_hv65_vl1 | **违例** `InvVetoRelease` |  | 1352 / 272（队列余 130） | 7 | 2s |
| V6_CUR_n129_a0_hv86_vl1 | **违例** `InvVetoRelease` |  | 135 / 66（队列余 31） | 7 | 1s |
| V6_CUR_n129_a1_hv86_vl1 | **违例** `InvVetoRelease` |  | 279 / 83（队列余 45） | 7 | 2s |
| V6_CUR_n129_a20_hv86_vl1 | **违例** `InvVetoRelease` |  | 391 / 106（队列余 54） | 7 | 1s |
| V6_CUR_n129_a21_hv86_vl1 | **违例** `InvVetoRelease` |  | 303 / 91（队列余 50） | 7 | 2s |
| V6_CUR_n129_a43_hv86_vl1 | **违例** `InvVetoRelease` |  | 376 / 93（队列余 50） | 7 | 1s |
| V6_WD_n129_a0_hv44_vl1 | 无违例 | NEWDELAY=30 | 1478275 / 193375 | 53 | 32s |
| V6_WD_n129_a1_hv44_vl1 | 无违例 | NEWDELAY=30 | 5917259 / 388273 | 53 | 138s |
| V6_WD_n129_a20_hv44_vl1 | 无违例 | NEWDELAY=30 | 5917259 / 388273 | 53 | 137s |
| V6_WD_n129_a21_hv44_vl1 | 无违例 | NEWDELAY=30 | 5917259 / 388273 | 53 | 140s |
| V6_WD_n129_a43_hv44_vl1 | 无违例 | NEWDELAY=30 | 5930811 / 388273 | 53 | 139s |
| V6_WD_n129_a44_hv44_vl1 | 无违例 | NEWDELAY=30 | 6778761 / 445340 | 53 | 91s |
| V6_WD_n129_a64_hv44_vl1 | 无违例 | NEWDELAY=30 | 15840875 / 699021 | 53 | 231s |
| V6_WD_n129_a0_hv65_vl1 | 无违例 | NEWDELAY=30 | 383753 / 193375 | 53 | 10s |
| V6_WD_n129_a64_hv65_vl1 | 无违例 | NEWDELAY=30 | 6732705 / 699021 | 53 | 114s |
| V6_WD_n129_a1_hv64_vl1 | 无违例 | NEWDELAY=30 | 2261805 / 388273 | 53 | 35s |
| V6_WD_n129_a0_hv86_vl1 | 无违例 | NEWDELAY=30 | 383753 / 193375 | 53 | 10s |
| V6_WD_n129_a43_hv86_vl1 | 无违例 | NEWDELAY=30 | 2271969 / 388273 | 53 | 37s |
| V6_WD_NOLV_n129_a44_hv44_vl1 | **违例** `InvVoidDelay` |  | 191178 / 35928（队列余 5697） | 23 | 7s |
| V6_WD_n129_a44_hv44_vl1_reach | **违例** `InvNoExec` |  | 141571 / 25990（队列余 4021） | 23 | 5s |
| V6_CUR_n129_a44_hv44_vl1_delay | 无违例 | NEWDELAY=4 | 259460 / 57361 | 53 | 7s |
| V6_CUR_n129_a64_hv44_vl1_delay | 无违例 | NEWDELAY=4 | 574527 / 99569 | 53 | 10s |
| V6_CUR_n21_a3_hv8_vl1 | **违例** `InvVetoRelease` |  | 422 / 173（队列余 93） | 9 | 3s |
| V6_CUR_n21_a2_hv8_vl1 | 无违例 | NEWDELAY=30 | 1475107 / 379979 | 53 | 13s |
| V6_WD_n21_a3_hv8_vl1 | 无违例 | NEWDELAY=30 | 2261805 / 388273 | 53 | 34s |
| V6_WD_n21_a10_hv8_vl1 | 无违例 | NEWDELAY=30 | 6732705 / 699021 | 53 | 117s |
| V6_CUR_n385_a64_hv129_vl1 | **违例** `InvVetoRelease` |  | 317 / 138（队列余 73） | 9 | 3s |
| V6_CUR_n385_a63_hv129_vl1 | 无违例 | NEWDELAY=30 | 1475107 / 379979 | 53 | 13s |
| V6_WD_n385_a64_hv129_vl1 | 无违例 | NEWDELAY=30 | 2261805 / 388273 | 53 | 34s |
| V6_WD_n385_a192_hv129_vl1 | 无违例 | NEWDELAY=30 | 6732705 / 699021 | 53 | 115s |
| C8_veto6_lag26_re47_wd | 无违例 |  | 66484682 / 12223579 | 135 | 104s |
| C8n_veto5_lag26_re47_wd | **违例** `InvCap` |  | 12151436 / 2371133（队列余 174521） | 62 | 24s |
| C8r_veto6_lag26_re47 | 无违例 |  | 23850907 / 12223579 | 135 | 89s |
| V6_WD_n129_a43_hv86_vl1_reach | **违例** `InvNoCancel` |  | 511 / 152（队列余 77） | 9 | 3s |
| V6_WD_n129_a44_hv44_vl1_reld2 | 无违例 | NEWDELAY=30 | 2241159 / 381023 | 53 | 39s |
| V6_WD_n129_a44_hv44_vl1_reld1 | **违例** `InvVetoRelease` |  | 947 / 286（队列余 147） | 8 | 2s |
| V6_WD_n129_a44_hv44_vl1_fine | NOT FINISHED (stopped by hand): bounded result only |  | 35603 / 3005（队列余 1,247） | 11 | 110s |

- **第 6 项（现行合约）：初判成立，且条件比文稿写的更宽。** `InvVetoRelease`（原因消失满 3 天后诚实提案不被撤销）在 D1 届违例当且仅当 `HV + A > 64`（集合外诚实席 < 65）：HV = 44 时 A ≥ 21；HV = 64 时 A ≥ 1；**HV ≥ 65 时 A = 0 即违例**——过半数诚实席因同一暂时性原因（例如数据未到）否决时，届内没有任何攻击者也作废不了，72 h 后任何人（不必是届成员）可撤销该提案。攻击者并入与否不改变结论（不并入已经违例）。D2 的 n = 21、n = 385 同（边界 `HV + A` = 过半数 − 1 无违例、= 过半数即违例）。
- **第 7 项（候选改法 `WD`）**：(a) `InvVetoRelease` 在所跑的全部 (HV, A) 上成立（负控 = 现行合约，上条）；(b) `InvVetoBrake` 成立；(c) `InvVoidDelay` 成立，负控 `WD_NOLV`（撤回致废不写 `lastVoidAt`）被查出；择时见下一张表与 K-4。可达性：`WD` 下提案仍可执行、原因持续满 72 h 时仍可被撤销（`_reach` 两行各自违例即可达）。`_fine`（对手逐席并入 / 离开）两项见表。
- **第 8 项（容量引理）**：`C8_veto6_lag26_re47_wd`——在第二轮的容量模型上加“任一有效格可在任意时刻消失（且同届可再否决）”，每链有效格 ≤ 6 仍成立，不同状态数与不加该动作的回归 `C8r_*` 相同（12 223 579，亦即第三轮 `C1_veto6_lag26_re47`）；5 格负控仍被查出（`C8n_*`）。撤回只会把有效格变为作废格，不增加有效格。

`CoreV6VetoWd2`（加“原因成立的天数”；`NEWDELAYONE` = 原因至多成立一天的运行里最晚的执行时刻）：

| 运行 | 结果 | 度量 | 生成 / 不同状态 | 深度 | 用时 |
|---|---|---|---|---|---|
| V7_CUR_n129_a0_hv44_delayone | 无违例 | NEWDELAYONE=5 NEWDELAY=30 | 375666 / 191018 | 53 | 8s |
| V7_CUR_n129_a20_hv44_delayone | 无违例 | NEWDELAYONE=5 NEWDELAY=30 | 1481586 / 381637 | 53 | 13s |
| V7_CUR_n129_a44_hv44_delayone | 无违例 | NEWDELAYONE=4 NEWDELAY=4 | 321724 / 71735 | 53 | 9s |
| V7_CUR_n129_a64_hv44_delayone | 无违例 | NEWDELAYONE=4 NEWDELAY=4 | 727092 / 125790 | 53 | 11s |
| V7_WD_n129_a0_hv44_delayone | 无违例 | NEWDELAYONE=4 NEWDELAY=30 | 385610 / 194318 | 53 | 10s |
| V7_WD_n129_a20_hv44_delayone | 无违例 | NEWDELAYONE=4 NEWDELAY=30 | 2271762 / 389975 | 53 | 37s |
| V7_WD_n129_a44_hv44_delayone | 无违例 | NEWDELAYONE=6 NEWDELAY=30 | 2744380 / 468472 | 53 | 46s |
| V7_WD_n129_a64_hv44_delayone | 无违例 | NEWDELAYONE=6 NEWDELAY=30 | 7168990 / 744342 | 53 | 124s |

#### R4-4.5 C.3：平衡见证闸（特性 248，v6）——**小模型 / 有界**

`CoreV6BA.tla`：**单片、一步一天（= 一个窗口 = `T_PEND`）**；对手在每个真实的集里 < `T(n)`（不能独自作证），可按预算得到“≥ n − T(n) + 1”的集（`Lucky`）、暂时不可见证的检查点（`TBud`）、一次停链（`HaltMax`）、见证迟到（`WLag`）、伪造推进（`Forge`，两套证明同破：伪造的状态、自称的块头时间）。每次运行只开一到两个维度（合开即状态爆炸，见 R4-6）。表中各行在其配置内是全状态空间穷尽的，但配置本身是小界：**结论只在这个子模型上成立，未进合成模型（C.4 第 28 项）**。

| 运行 | 结果 | 度量 | 生成 / 不同状态 | 深度 | 用时 | 参数 |
|---|---|---|---|---|---|---|
| B0_smoke | 无违例 | NEWPV=2 NEWSTALL=1 | 4 / 3 | 3 | 1s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B1_forge2 | 无违例 | NEWPV=6 NEWSTALL=5 | 220 / 127 | 7 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 2 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B1_forge1_lucky1 | 无违例 | NEWPV=49 NEWSTALL=47 | 474 / 249 | 51 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 1 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B1_forge1_halt6_tb1 | 无违例 | NEWPV=11 NEWREC=6 NEWSTALL=10 | 9130 / 5395 | 17 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 1 TRun = 1 HaltMax = 6 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B1_forge1_halt40 | 无违例 | NEWPV=49 NEWREC=28 NEWSTALL=48 | 38560 / 31788 | 51 | 3s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 40 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B1n_cover | **违例** `InvConsumeWitnessed` | NEWPV=3 NEWSTALL=2 | 11 / 11（队列余 1） | 4 | 1s | `Mat = "cover" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B4n_nowit | **违例** `InvConsumeWitnessed` | NEWPV=2 NEWSTALL=1 | 23 / 15（队列余 1） | 4 | 1s | `Mat = "none" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B3n_coversets | **违例** `InvBASetsFromWitnessed` | NEWPV=3 NEWSTALL=2 | 16 / 15（队列余 5） | 4 | 1s | `Mat = "cover" SetUpd = "cover" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B3_direct_coversets | 无违例 | NEWPV=6 NEWSTALL=5 | 220 / 127 | 7 | 2s | `Mat = "direct" SetUpd = "cover" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 2 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B5_block | 无违例 | NEWPV=49 NEWSTALL=48 | 256 / 128 | 51 | 1s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 99 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B5x_block_exit | **违例** `InvNoExit` | NEWPV=49 NEWSTALL=48 | 254 / 128 | 50 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 99 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B5_block_halt | 无违例 | NEWPV=49 NEWREC=10 NEWSTALL=48 | 52214 / 25008 | 61 | 6s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 99 TBud = 0 TRun = 0 HaltMax = 10 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B5n_alive3 | **违例** `InvBAStall` | NEWPV=54 NEWSTALL=52 | 271 / 138 | 56 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 99 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = TRUE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B5_rec_halt20 | 无违例 | NEWPV=22 NEWREC=20 NEWSTALL=21 | 285 / 243 | 30 | 1s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 20 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B5n_wincap3 | **违例** `InvRecover` | NEWPV=12 NEWREC=3 NEWSTALL=11 | 92 / 85（队列余 9） | 13 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 0 WinCap = 3 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 20 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B6_ttl | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 5910 / 3584 | 51 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 2 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B6_ttl_forge | 无违例 | NEWPV=49 NEWREC=28 NEWSTALL=48 | 43340 / 35638 | 51 | 3s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B6n_nottl | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 5910 / 3584 | 52 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 0 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 2 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B6n_nottl_forge | **违例** `InvUnbondM` | NEWPV=37 NEWREC=29 NEWSTALL=36 | 12691 / 9424（队列余 507） | 37 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 0 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B6_ttl_nomatfence | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 5910 / 3584 | 50 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 0 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 2 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B6_ttl_nomatfence_forge | 无违例 | NEWPV=49 NEWREC=28 NEWSTALL=48 | 43340 / 35638 | 51 | 3s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 0 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B6_matured_nottl | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 8455 / 5226 | 52 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 0 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "matured" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 2 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B6_matured_nottl_forge | 无违例 | NEWPV=49 NEWREC=28 NEWSTALL=48 | 58488 / 47601 | 52 | 3s | `Mat = "direct" SetUpd = "direct" TTL = 0 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "matured" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B13_fences_wl0 | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 800 / 718 | 51 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 40 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B13_fences_wl1 | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 2666 / 1705 | 50 | 1s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 40 WLag = 1 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B13_fences_wl2 | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 5525 / 3374 | 52 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 40 WLag = 2 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B13n_noaccfence | 无违例 | NEWPV=49 NEWREC=28 NEWSTALL=48 | 770 / 688 | 51 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 0 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 40 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B13n_noaccfence_wl2 | 无违例 | NEWPV=49 NEWREC=28 NEWSTALL=48 | 5551 / 3412 | 51 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 0 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 40 WLag = 2 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B13_onlyacc | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 800 / 718 | 51 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 0 WinCap = 0 AccFence = 28 MatFence = 0 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 40 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B13_onlyacc_wl2 | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 5525 / 3374 | 52 | 1s | `Mat = "direct" SetUpd = "direct" TTL = 0 WinCap = 0 AccFence = 28 MatFence = 0 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 40 WLag = 2 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B13_fences_matured | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 1090 / 968 | 51 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "matured" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 40 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B13_fences_matured_wl2 | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 7825 / 4866 | 52 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "matured" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 40 WLag = 2 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B14_live | 无违例 | NEWPV=3 NEWSTALL=1 | 174 / 110 | 54 | 1s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "live" ExecLag = 30 N1 = 5 RecMax = 20 StallMax = 52` |
| B14_live_lucky | 无违例 | NEWPV=49 NEWSTALL=47 | 1391 / 664 | 71 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 1 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "live" ExecLag = 30 N1 = 5 RecMax = 20 StallMax = 52` |
| B14n_deploy | **违例** `InvInheritLive` | NEWPV=36 NEWSTALL=3 | 121 / 104（队列余 5） | 37 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "deploy" ExecLag = 30 N1 = 5 RecMax = 20 StallMax = 52` |
| B14n_deploy_lag0 | 无违例 | NEWPV=25 NEWSTALL=1 | 56 / 52 | 26 | 1s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "deploy" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B18_t1 | 无违例 | NEWPV=3 NEWSTALL=2 | 13 / 9 | 5 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 1 TRun = 1 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B18_t2 | 无违例 | NEWPV=4 NEWSTALL=3 | 30 / 20 | 7 | 1s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 2 TRun = 2 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B18_t3 | **违例** `InvN1` | NEWPV=4 NEWSTALL=3 | 53 / 37（队列余 3） | 8 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 3 TRun = 3 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B18n_n1_3 | **违例** `InvN1` | NEWPV=2 NEWSTALL=1 | 9 / 7 | 4 | 1s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 1 TRun = 1 HaltMax = 0 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 3 RecMax = 20 StallMax = 52` |
| B21_skip | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 5525 / 3374 | 50 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 40 WLag = 2 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 22 StallMax = 52` |
| B21_skip_tb | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 11043 / 7506 | 52 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 2 TRun = 2 HaltMax = 40 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 22 StallMax = 52` |
| B21n_strict | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 5525 / 3374 | 50 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = TRUE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 40 WLag = 2 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 22 StallMax = 52` |
| B21n_call | **违例** `InvLatch` | NEWPV=31 NEWREC=27 NEWSTALL=30 | 380 / 329（队列余 6） | 34 | 1s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "call" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 40 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B22_pv2 | 无违例 | NEWPV=49 NEWREC=28 NEWSTALL=48 | 43340 / 35638 | 51 | 3s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B22_pv2_wl2 | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 5910 / 3584 | 52 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 2 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B22_matured | 无违例 | NEWPV=49 NEWREC=28 NEWSTALL=48 | 58488 / 47601 | 52 | 3s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "matured" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B22_matured_wl2 | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 8455 / 5226 | 52 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "matured" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 2 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B22n_claimed | **违例** `InvUnbondT` | NEWPV=36 NEWREC=30 NEWSTALL=35 | 10326 / 7163（队列余 395） | 38 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 0 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "claimed" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B22n_claimed_ttl | 无违例 | NEWPV=49 NEWREC=29 NEWSTALL=48 | 38289 / 30768 | 51 | 3s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "claimed" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B22_pv2_nottl_T | 无违例 | NEWPV=49 NEWREC=45 NEWSTALL=48 | 30199 / 22497 | 55 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 0 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 1 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 45 WLag = 0 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B6n_nottl_wl4 | **违例** `InvUnbondM` | NEWPV=48 NEWREC=27 NEWSTALL=47 | 11268 / 6387（队列余 48） | 48 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 0 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 30 WLag = 4 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B6_ttl_wl4 | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 11674 / 6597 | 50 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 30 WLag = 4 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B6_matured_nottl_wl4 | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 18591 / 10698 | 54 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 0 WinCap = 0 AccFence = 28 MatFence = 30 TauBase = "matured" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 30 WLag = 4 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |
| B6_ttl_nomatfence_wl4 | 无违例 | NEWPV=49 NEWREC=27 NEWSTALL=48 | 11674 / 6597 | 51 | 2s | `Mat = "direct" SetUpd = "direct" TTL = 30 WinCap = 0 AccFence = 28 MatFence = 0 TauBase = "pv2" Strict = FALSE FenceAt = "latch" Forge = 0 Lucky = 0 TBud = 0 TRun = 0 HaltMax = 30 WLag = 4 Alive3BA = FALSE Swap = "off" ExecLag = 0 N1 = 5 RecMax = 20 StallMax = 52` |

`CoreV6Open.tla`（开放闩）：

| 运行 | 结果 | 度量 | 生成 / 不同状态 | 深度 | 用时 |
|---|---|---|---|---|---|
| O11x_reach | **违例** `InvNeverOpen` |  | 1245 / 23（队列余 1） | 8 | 2s |
| O11_v6 | 无违例 |  | 2625 / 41 | 15 | 2s |
| O11n_twobits | **违例** `InvNoOneWay` |  | 234 / 13（队列余 6） | 3 | 3s |
| O12n_govset | **违例** `OpenDeterministic` |  | 5 / 3 | 2 | 2s |
| O19n_degpay | **违例** `InvDegradedPay` |  | 2502 / 41 | 15 | 2s |
| O19n_degclose | **违例** `OpenMonotone` |  | 1347 / 23 | 9 | 3s |

`ba_stats6.py`（整数精确，无 JVM）：

```
F*   = P[Bin(129,3/10) >= 80] = 5.84e-14    (text: 5.836e-14)
F*35 = P[Bin(129,7/20) >= 80] = 3.84e-10    (text: 3.839e-10)
smallest n with T(n) <= n: 26   (text: 26)

 n    T(n) text  binding   maxUnsigned  block30   block30+2%  block35   forge30   forge35   2T-n
  96    65 ok    T30           31       2.71e-01  3.78e-01   6.70e-01  2.97e-14  7.15e-11  34
 129    80 ok    T30/T35       49       2.07e-02  4.58e-02   2.10e-01  5.84e-14  3.84e-10  31
 160    95 ok    T35           65       1.62e-03  5.39e-03   5.89e-02  1.41e-14  2.90e-10  30
 196   112 ok    T35           84       5.12e-05  2.84e-04   9.33e-03  3.02e-15  2.13e-10  28
 220   123 ok    T35           97       3.69e-06  2.95e-05   2.15e-03  1.34e-15  1.98e-10  26
 232   128 ok    T35          104       6.86e-07  6.79e-06   7.99e-04  1.46e-15  2.80e-10  24
 250   136 ok    T35          114       7.32e-08  9.69e-07   2.17e-04  9.12e-16  2.88e-10  22
 300   158 ok    T35          142       1.02e-10  3.09e-09   4.30e-06  2.42e-16  2.91e-10  16
 325   169 ok    T35          156       3.51e-12  1.60e-10   5.60e-07  1.13e-16  2.64e-10  13
 400   201 ok    T35/maj      199       4.96e-17  8.40e-15   5.46e-10  2.10e-17  2.89e-10  2
 512   257 ok    maj          255       2.53e-21  1.78e-18   2.46e-12  1.07e-21  1.31e-12  2
rows of table BA-T that differ from the text: none

#9 InvQuorumIntersect: min over n in 26..512 of 2T(n) - n = 1 (>= 1 required)
   negative control (majority term dropped): first n with 2T - n < 1: 408 ; count 102 (text: n >= 408)
   first n where the majority term binds: 408
min n with block30(m) <= 1.00e-04 for all m in n..512: 192
min n with block30(m) <= 1.00e-05 for all m in n..512: 212
min n with block30(m) <= 1.00e-06 for all m in n..512: 232
min n with block30(m) <= 1.00e-07 for all m in n..512: 250
   (text: 192 / 212 / 232 / 250)

P-1: probability that one formation is blocked by the adversary alone (+ honest members permanently offline)
 n    adv   off0      off2%     off5%
 232  30%  6.86e-07  6.79e-06  1.32e-04 
 232  35%  7.99e-04  3.11e-03  1.73e-02 
 250  30%  7.32e-08  9.69e-07  2.79e-05 
 250  35%  2.17e-04  1.03e-03  7.44e-03 
 325  30%  3.51e-12  1.60e-10  2.47e-08 
 325  35%  5.60e-07  6.22e-06  1.41e-04 
 512  30%  2.53e-21  1.78e-18  1.07e-14 
 512  35%  2.46e-12  1.69e-10  4.36e-08 
   (text, 232: 6.9e-7 / 1.6e-5 (30%, 0 / 2%), 8.0e-4 (35%); 325: 3.5e-12 / 6.6e-10, 5.6e-7)

#17 negative control (rest-area eligibility E1-E5): shard of 325 experts, 30%% adversary = 98 seats staying in the rest area;
   rest pool = 325 - 129 = 196, adversary share 50%, blocking number n - T(n) + 1 = 85; adversary seats 98 >= 85: True
   v6 pool (all 325): expected adversary seats 97.5, blocking number 157, forging number T = 169

#7 InvUnbondE (days): BA_SET_TTL = N + T_PEND + DAY = 30; a signature is accepted <= tau_origin + 30, takes effect (maturity)
   <= tau_origin + 31; evidence admissible <= tau_origin + BA_EV_HORIZON = 33; stake locked >= t_exit + U_E >= tau_origin + 35
   effect before unlock: True; evidence window inside lock: True
   negative control U_E = 32: effect before unlock: True; evidence window inside lock: False
   negative control BA_EV_HORIZON unset (evidence admissible for ever): inside lock: False
   475200 blocks * 6 s = 33.0 d; 504000 blocks * 6 s = 35.0 d

C.1 #4 (arithmetic, see CoreV6Wd nchg runs): A - T_stop + 1 vs 2(A - T_stop) for the largest minority A = maj - 1
   n =  21: T_stop   8, A =  10: text bound   3; joins + partial leaves   4
   n =  59: T_stop  20, A =  29: text bound  10; joins + partial leaves  18
   n = 129: T_stop  44, A =  64: text bound  21; joins + partial leaves  40
   n = 257: T_stop  86, A = 128: text bound  43; joins + partial leaves  84
   n = 385: T_stop 129, A = 192: text bound  64; joins + partial leaves 126

"+2%" column convention: n, block(30% + 2% of honest), block(30% + 2% of all seats), text
    96  3.78e-01  4.27e-01  0.43
   129  4.58e-02  6.21e-02  6.9e-2
   160  5.39e-03  8.60e-03  1.1e-2
   196  2.84e-04  5.55e-04  4.9e-4
   220  2.95e-05  6.67e-05  7.6e-5
   232  6.79e-06  1.68e-05  1.6e-5
   250  9.69e-07  2.69e-06  2.0e-6
   300  3.09e-09  1.20e-08  8.0e-9
   325  1.60e-10  7.35e-10  6.6e-10
   400  8.40e-15  6.54e-14  3.4e-14
   512  1.78e-18  2.44e-17  1.9e-17
  35% + 2% of all seats at 232: 6.02e-03; 325: 2.04e-05
  deterministic offline count k (adversary alone needs n - T + 1 - k): n, k=floor(.02n), k=ceil(.02n), k=round(.02*.7n), text
    96  3.48e-01  4.32e-01  3.48e-01  0.43
   129  4.74e-02  6.88e-02  4.74e-02  6.9e-2
   160  7.12e-03  1.11e-02  4.45e-03  1.1e-2
   196  2.88e-04  4.92e-04  2.88e-04  4.9e-4
   220  4.28e-05  7.57e-05  2.38e-05  7.6e-5
   232  8.93e-06  1.63e-05  4.82e-06  1.6e-5
   250  2.02e-06  2.02e-06  1.07e-06  2.0e-6
   300  7.96e-09  7.96e-09  1.96e-09  8.0e-9
   325  3.22e-10  6.57e-10  1.56e-10  6.6e-10
   400  3.37e-14  3.37e-14  7.00e-15  3.4e-14
   512  8.70e-18  1.88e-17  8.20e-19  1.9e-17
```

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

| 运行 | 结果 | 度量 | 生成 / 不同状态 | 深度 | 用时 | 参数 |
|---|---|---|---|---|---|---|
| L0_reg_out49 | 无违例 | NEWLIVE=57 NEWSERVED=58 NEWWAIT=57 | 7133 / 6443 | 71 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 49 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 1 TTLs = 0 FenceM = 0` |
| L0_reg_out50 | **违例** `InvNoDoom` | NEWLIVE=56 NEWSERVED=57 NEWWAIT=56 | 6703 / 6110（队列余 94） | 59 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 50 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 1 TTLs = 0 FenceM = 0` |
| L29_out43_fl0_d2 | 无违例 | NEWLIVE=53 NEWSERVED=54 NEWWAIT=53 | 6342 / 5693 | 67 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 43 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out44_fl0_d2 | 无违例 | NEWLIVE=53 NEWSERVED=54 NEWWAIT=53 | 6479 / 5815 | 67 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 44 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out45_fl0_d2 | 无违例 | NEWLIVE=55 NEWSERVED=56 NEWWAIT=55 | 6624 / 5945 | 69 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 45 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out46_fl0_d2 | 无违例 | NEWLIVE=55 NEWSERVED=56 NEWWAIT=55 | 6761 / 6067 | 69 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 46 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out47_fl0_d2 | 无违例 | NEWLIVE=57 NEWSERVED=58 NEWWAIT=57 | 6906 / 6197 | 71 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 47 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out48_fl0_d2 | 无违例 | NEWLIVE=57 NEWSERVED=58 NEWWAIT=57 | 7043 / 6319 | 71 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 48 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out49_fl0_d2 | 无违例 | NEWLIVE=59 NEWSERVED=60 NEWWAIT=59 | 7188 / 6449 | 73 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 49 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out50_fl0_d2 | **违例** `InvNoDoom` | NEWLIVE=58 NEWSERVED=58 NEWWAIT=58 | 6899 / 6236（队列余 77） | 62 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 50 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out43_fl1_d2 | 无违例 | NEWLIVE=55 NEWSERVED=56 NEWWAIT=55 | 7288 / 6639 | 71 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 43 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out44_fl1_d2 | 无违例 | NEWLIVE=57 NEWSERVED=58 NEWWAIT=57 | 7526 / 6862 | 72 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 44 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out45_fl1_d2 | 无违例 | NEWLIVE=59 NEWSERVED=60 NEWWAIT=59 | 7765 / 7086 | 73 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 45 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out46_fl1_d2 | **违例** `InvNoDoom` | NEWLIVE=57 NEWSERVED=56 NEWWAIT=57 | 7264 / 6687（队列余 112） | 60 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 46 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out47_fl1_d2 | **违例** `InvNoDoom` | NEWLIVE=56 NEWSERVED=56 NEWWAIT=56 | 7226 / 6658（队列余 130） | 59 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 47 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out48_fl1_d2 | **违例** `InvNoDoom` | NEWLIVE=57 NEWSERVED=56 NEWWAIT=57 | 7221 / 6656（队列余 141） | 59 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 48 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out49_fl1_d2 | **违例** `InvNoDoom` | NEWLIVE=56 NEWSERVED=56 NEWWAIT=56 | 7311 / 6747（队列余 154） | 60 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 49 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out50_fl1_d2 | **违例** `InvNoDoom` | NEWLIVE=56 NEWSERVED=55 NEWWAIT=56 | 7211 / 6653（队列余 164） | 58 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 50 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out43_fl0_d4 | 无违例 | NEWLIVE=55 NEWSERVED=56 NEWWAIT=55 | 6966 / 6310 | 69 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 43 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out44_fl0_d4 | 无违例 | NEWLIVE=55 NEWSERVED=56 NEWWAIT=55 | 7119 / 6448 | 69 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 44 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out45_fl0_d4 | 无违例 | NEWLIVE=57 NEWSERVED=58 NEWWAIT=57 | 7280 / 6594 | 71 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 45 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out46_fl0_d4 | 无违例 | NEWLIVE=57 NEWSERVED=58 NEWWAIT=57 | 7433 / 6732 | 71 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 46 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out47_fl0_d4 | 无违例 | NEWLIVE=59 NEWSERVED=60 NEWWAIT=59 | 7635 / 6919 | 77 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 47 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out48_fl0_d4 | 无违例 | NEWLIVE=59 NEWSERVED=60 NEWWAIT=59 | 7808 / 7077 | 77 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 48 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out49_fl0_d4 | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=61 NEWWAIT=61 | 7882 / 7163（队列余 23） | 69 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 49 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out50_fl0_d4 | **违例** `InvNoDoom` | NEWLIVE=57 NEWSERVED=56 NEWWAIT=57 | 7480 / 6831（队列余 98） | 61 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 50 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out43_fl1_d4 | 无违例 | NEWLIVE=57 NEWSERVED=58 NEWWAIT=57 | 7774 / 7118 | 71 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 43 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out44_fl1_d4 | 无违例 | NEWLIVE=59 NEWSERVED=60 NEWWAIT=59 | 8056 / 7385 | 77 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 44 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out45_fl1_d4 | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=61 NEWWAIT=61 | 8244 / 7583（队列余 21） | 70 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 45 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out46_fl1_d4 | **违例** `InvNoDoom` | NEWLIVE=57 NEWSERVED=56 NEWWAIT=57 | 7771 / 7187（队列余 112） | 61 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 46 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out47_fl1_d4 | **违例** `InvNoDoom` | NEWLIVE=56 NEWSERVED=55 NEWWAIT=56 | 7649 / 7083（队列余 140） | 59 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 47 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out48_fl1_d4 | **违例** `InvNoDoom` | NEWLIVE=56 NEWSERVED=56 NEWWAIT=56 | 7792 / 7218（队列余 145） | 60 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 48 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out49_fl1_d4 | **违例** `InvNoDoom` | NEWLIVE=56 NEWSERVED=56 NEWWAIT=56 | 7828 / 7257（队列余 158） | 60 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 49 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29_out50_fl1_d4 | **违例** `InvNoDoom` | NEWLIVE=56 NEWSERVED=56 NEWWAIT=56 | 7647 / 7087（队列余 165） | 58 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 50 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out52_fl0_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=61 NEWWAIT=61 | 5731 / 4986（队列余 35） | 67 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 52 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out54_fl0_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=61 NEWWAIT=61 | 5683 / 4947（队列余 57） | 64 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 54 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out56_fl0_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=61 NEWWAIT=61 | 5741 / 4999（队列余 66） | 64 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 56 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out57_fl0_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=60 NEWWAIT=61 | 5756 / 5007（队列余 69） | 64 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 57 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out58_fl0_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=60 NEWWAIT=61 | 5823 / 5067（队列余 75） | 65 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 58 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out60_fl0_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=61 NEWWAIT=61 | 5671 / 4944（队列余 82） | 63 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 60 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out52_fl1_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=61 NEWWAIT=61 | 8045 / 7430（队列余 156） | 64 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 52 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out54_fl1_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=60 NEWWAIT=61 | 8233 / 7611（队列余 170） | 64 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 54 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out56_fl1_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=60 NEWWAIT=61 | 8230 / 7613（队列余 191） | 64 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 56 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out57_fl1_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=61 NEWWAIT=61 | 8196 / 7580（队列余 192） | 63 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 57 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out58_fl1_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=60 NEWWAIT=61 | 8318 / 7699（队列余 201） | 64 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 58 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out60_fl1_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=60 NEWWAIT=61 | 8153 / 7541（队列余 202） | 63 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 60 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth54_fl0 | 无违例 | NEWLIVE=43 NEWSERVED=44 NEWWAIT=43 | 1982 / 1219 | 69 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 54 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth56_fl0 | 无违例 | NEWLIVE=45 NEWSERVED=46 NEWWAIT=45 | 2060 / 1269 | 71 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 56 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth66_fl0 | 无违例 | NEWLIVE=55 NEWSERVED=56 NEWWAIT=55 | 2450 / 1519 | 81 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 66 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth68_fl0 | 无违例 | NEWLIVE=57 NEWSERVED=58 NEWWAIT=57 | 2528 / 1569 | 83 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 68 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth69_fl0 | 无违例 | NEWLIVE=59 NEWSERVED=60 NEWWAIT=59 | 2578 / 1605 | 85 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 69 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth70_fl0 | **违例** `InvNoDoom` | NEWLIVE=57 NEWSERVED=56 NEWWAIT=57 | 2441 / 1527（队列余 21） | 78 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 70 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth54_fl1 | 无违例 | NEWLIVE=57 NEWSERVED=58 NEWWAIT=57 | 6641 / 5878 | 84 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 54 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth56_fl1 | 无违例 | NEWLIVE=59 NEWSERVED=60 NEWWAIT=59 | 7139 / 6348 | 86 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 56 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth66_fl1 | **违例** `InvNoDoom` | NEWLIVE=57 NEWSERVED=56 NEWWAIT=57 | 7334 / 6630（队列余 194） | 75 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 66 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth68_fl1 | **违例** `InvNoDoom` | NEWLIVE=57 NEWSERVED=56 NEWWAIT=57 | 7444 / 6735（队列余 205） | 74 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 68 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth69_fl1 | **违例** `InvNoDoom` | NEWLIVE=56 NEWSERVED=56 NEWWAIT=56 | 7363 / 6659（队列余 207） | 74 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 69 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth70_fl1 | **违例** `InvNoDoom` | NEWLIVE=56 NEWSERVED=56 NEWWAIT=56 | 7284 / 6583（队列余 205） | 74 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 70 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31x_eth120_fl0 | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=60 NEWWAIT=110 | 4261 / 2611 | 126 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 120 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31x_eth120_fl1 | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=60 NEWWAIT=109 | 23269 / 21921（队列余 269） | 126 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 120 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L30_D1_d2 | 无违例 | NEWLIVE=70 NEWSERVED=76 NEWWAIT=124 | 125358014 / 20893003 | 182 | 349s | `GateL = FALSE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "D1" Flood = 1 OutMax = 0 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L32_out140_fl0 | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=60 NEWWAIT=82 | 9984 / 8985（队列余 112） | 84 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 140 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L32_out140_fl1 | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=60 NEWWAIT=78 | 12583 / 11778（队列余 263） | 80 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 140 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L32_out140_fl0_d4 | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=62 NEWWAIT=74 | 9894 / 8985（队列余 111） | 77 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 140 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 4 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out50_fl0_noacc | 无违例 | NEWLIVE=59 NEWSERVED=60 NEWWAIT=59 | 5666 / 4912 | 73 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 50 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out51_fl0_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=61 NEWWAIT=61 | 5726 / 4974（队列余 13） | 70 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 51 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out46_fl1_noacc | 无违例 | NEWLIVE=59 NEWSERVED=60 NEWWAIT=59 | 7877 / 7183 | 74 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 46 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out47_fl1_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=61 NEWWAIT=61 | 8033 / 7354（队列余 26） | 70 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 47 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L29n_out48_fl1_noacc | **违例** `InvNoDoom` | NEWLIVE=61 NEWSERVED=61 NEWWAIT=61 | 7956 / 7316（队列余 80） | 66 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 48 EthOutMax = 0 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 0 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth57_fl1 | **违例** `InvNoDoom` | NEWLIVE=58 NEWSERVED=58 NEWWAIT=58 | 6983 / 6260（队列余 78） | 77 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 57 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31_eth58_fl1 | **违例** `InvNoDoom` | NEWLIVE=57 NEWSERVED=56 NEWWAIT=57 | 7010 / 6301（队列余 106） | 75 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 58 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31y_eth108_fl0 | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=60 NEWWAIT=110 | 4006 / 2488 | 126 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 108 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31y_eth110_fl0 | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=60 NEWWAIT=110 | 4062 / 2516 | 126 | 2s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 110 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31y_eth111_fl0 | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=60 NEWWAIT=110 | 4090 / 2530 | 126 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 111 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31y_eth112_fl0 | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=60 NEWWAIT=110 | 4117 / 2543 | 126 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 0 OutMax = 0 EthOutMax = 112 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31y_eth84_fl1 | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=60 NEWWAIT=110 | 17170 / 15988 | 126 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 84 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31y_eth86_fl1 | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=60 NEWWAIT=110 | 18001 / 16791 | 126 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 86 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31y_eth87_fl1 | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=60 NEWWAIT=110 | 18411 / 17187 | 126 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 87 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |
| L31y_eth88_fl1 | **违例** `InvNoExit` | NEWLIVE=70 NEWSERVED=60 NEWWAIT=110 | 18824 / 17586 | 126 | 3s | `GateL = TRUE Anchor = TRUE GateQ = TRUE D49b = TRUE Adv = "none" Flood = 1 OutMax = 0 EthOutMax = 88 AllowServe = FALSE Sparse = TRUE ModeSet = {} LAbs = FALSE WaitMax = 160 RealMin = 0 WCAP = 161 Delay = 2 FenceN = 56 Ckpt = 2 TTLs = 60 FenceM = 60` |

`Ckpt = 2`（只成熟检查点条目）、`TTLs = 60`（集有效期 30 d）、`FenceM = 60`（成熟时栅栏）为 v6 默认；`_d2` / `_d4` = 见证及时 / 晚一窗；`fl0` / `fl1` = 强制队列无灌队 / 被持续灌满；`out` / `eth` 后的数字是停链 / 证明者断供的最长步数（一步 12 h）。`InvNoDoom` 违例 = 该长度的停顿之后已不可恢复。结论与 C.5 各行的对照见 R4-0 的表。

#### R4-4.7 C.4：G-2 / RESUME-3 闭合与其余转入项

| 运行 | 结果 | 度量 | 生成 / 不同状态 | 深度 | 用时 | 参数 |
|---|---|---|---|---|---|---|
| G2_M01c_r | 未跑完（有界） | maxstall=8 maxlive=2 maxrec=8 maxshard=8 | 29387787 / 1838977（队列余 274,722） | 44(progress) | 2427s | `shards=2 adv=s1:1,s2:1 d1=m sym=s1,s2 cooprot=TRUE coopalive=TRUE inv=TypeOK,InvStall,InvConfirm,InvConfirmP,InvNoExit prop=ExitLatch stallmax=20` |
| G2_M01c_rr | 无违例 | maxstall=8 maxlive=2 maxrec=8 maxshard=8 | 4640638 / 1147268 | 105 | 489s | `shards=2 adv=s1:1,s2:1 d1=m sym=s1,s2 cooprot=TRUE coopalive=FALSE inv=TypeOK,InvStall,InvConfirm,InvConfirmP,InvLive10 prop=ExitLatch stallmax=20` |
| RA_A01c_m_noalive | 无违例 | maxstall=4 maxlive=2 maxrec=4 maxshard=4 | 17073 / 6654 | 105 | 6s | `adv=s1:1 d1=m cooprot=TRUE coopalive=FALSE inv=TypeOK,InvStall,InvConfirm,InvConfirmP,InvLive10 prop=ExitLatch stallmax=20` |
| RA_A01c_hm_noalive | 无违例 | maxstall=4 maxlive=2 maxrec=4 maxshard=4 | 21517 / 8026 | 105 | 6s | `adv=s1:1 d1=h,m cooprot=TRUE coopalive=FALSE inv=TypeOK,InvStall,InvConfirm,InvConfirmP,InvLive10 prop=ExitLatch stallmax=20` |
| G2_A02c_rr | 无违例 | maxstall=8 maxlive=2 maxrec=8 maxshard=8 | 9272179 / 2292201 | 105 | 1117s | `adv=s1:1,s1:2 d1=m d2=m cooprot=TRUE coopalive=FALSE inv=TypeOK,InvStall,InvConfirm,InvConfirmP,InvLive10 prop=ExitLatch stallmax=20` |
| G2n_M01c_rr_vlat3 | **违例** `InvLive10` | maxstall=9 maxlive=10 maxrec=9 maxshard=9 | 215140 / 34292（队列余 18165） | 20 | 22s | `shards=2 adv=s1:1,s2:1 d1=m sym=s1,s2 cooprot=TRUE coopalive=FALSE vlat=3 inv=TypeOK,InvStall,InvLive10 prop= stallmax=20` |
| G2n_M01c_rr_vlat2 | **违例** `InvLive10` | maxstall=9 maxlive=10 maxrec=8 maxshard=9 | 36069 / 8641（队列余 4751） | 19 | 6s | `shards=2 adv=s1:1,s2:1 d1=m sym=s1,s2 cooprot=TRUE coopalive=FALSE vlat=2 inv=TypeOK,InvStall,InvLive10 prop= stallmax=20` |
| G2_M01c_hm_rr | 未跑完（有界） | maxstall=8 maxlive=2 maxrec=8 maxshard=8 | 7510959 / 1524312（队列余 204,350） | 46(progress) | 1081s | `shards=2 adv=s1:1,s2:1 d1=h,m sym=s1,s2 cooprot=TRUE coopalive=FALSE inv=TypeOK,InvStall,InvConfirm,InvConfirmP,InvLive10 prop=ExitLatch stallmax=20` |

- **第 23 项 G-2 闭合**：两片各一条 D1 链 m 届、攻击者配合轮换与存活联署、作废时延 `42 h / S` = 21 h（模型 1 天）：`G2_M01c_rr` 全空间穷尽（1 147 268 个不同状态，第 105 层），最大停滞 8 天、`liveAge` ≤ 2、不退出，`InvConfirm` / `InvConfirmP` 成立。单片两域 `G2_A02c_rr`：2 292 201 个不同状态、第 105 层，度量相同。两项都用约简 `noalive`（R4-2 (2)）与 `d1=m`（R3-2 (4)）。不用 `d1=m` 的 `G2_M01c_hm_rr`（对手也可装 h 届）在 18 分钟上限内未跑完（有界，见表；`G2_A02c_hm_rr` 未运行）；不用 `noalive` 的原配置 `G2_M01c_r` 本轮跑到第 44 层（1.84 M 个不同状态，度量相同）后停止。所以**闭合结论依赖两处纸面约简**，各有一次单链对拍。
- **两片负控**（两条链都受攻击，约简 `noalive`）：作废时延 144 h / S = 72 h（`G2n_M01c_rr_vlat3`）与 96 h / S = 48 h（`G2n_M01c_rr_vlat2`）各在第 20 / 19 层 `InvLive10` 违例（`liveAge` 超过 10 天；第三轮两片负控因状态增长未能跑到）。
- `RA_*`：约简 `noalive` 的对拍（单链，度量与 `R0_A01c_m` 相同）。
- **第 24–27 项**：`lists/C4rest.txt`（17 项）、`lists/G4m.txt`（M 届 + 配合轮换在“存活联署取最大”约简下的闭合尝试，含 `InvDuty`）**未运行**（时间用在前四档上）；清单与约简的论证留在 `lists/` 里可直接续跑。
- **第 28 项（模型合成）未做。**


### R4-5 发现与建议

（无盗取、多付、改去向类问题。K-1、K-2、K-3、K-4 须主会话裁定。）

#### K-1（中低；`PARTIAL` 的残余；须裁定）m 届可把一次“本不留痕”的诚实叫停变成满宽限叫停并留下 G-8 尾巴

- **性质**：附录 C.1 第 2 项的 `InvNoNewLever`（“攻击者撤回自己不产生新手段”）**不成立**，前提是三件事同时出现：(i) 该届攻击者 ≥ `T_stop`（m 届）；(ii) 诚实叫停的条件很快消失、诚实签名人在宽限内就离开（没有对手时这次叫停被抹去、不留痕）；(iii) “诚实离开 → 同届作废落地”的时延使叫停自 `stopSince` 起连续在期满 `STOP_GRACE`。
- **轨迹**（`CoreV6Wd`，`W6_PARTIAL_n129_a44_hs44_lever_qTRUE_awTRUE / awFALSE`；主模型 `J1q_*`）：诚实 44 席叫停（`stopSince = t0`）→ 攻击者 44 席并入 → 条件消失，诚实签名人撤回离开（剩余 44 ≥ `T_stop`，叫停继续，`stopSince` 不变）→ 同届作废在途 → 过 `t0 + 24 h`，攻击者撤回自己全部签名：剩余 0 < `T_stop`，按“满宽限、此刻结束”处理，72 h 补给等待与 7 d `LIVE_STREAK` 起算。不撤回时（`awFALSE`）作废落地即抹去，`observe` 只在作废落地前被挡 1 天；撤回时被挡 7 天以上（度量 `NEWBLK`：1 → 7）。A < `T_stop`（`a1`）与作废时延为 0（`_vl0_`）时两者相同。变体：攻击者先起自己的叫停，诚实条件在其被作废前成立、诚实签名并入（`stopSince` 取攻击者那次的），其余相同（`traces/W6_lever_prestart.txt`）。
- **量级**（主模型，`HonQuick = TRUE`，单链）：没有诚实叫停或没有对手时 `liveAge` ≤ 2（`J1_m_hon0`、`J1q_h_hon1`）；一次诚实叫停、m 届并入而不撤回 ⇒ 4（`J1q_m_hon1_nowd`）；并入后撤回 ⇒ **11**（`J1q_m_hon1`；配合轮换 `J1q_m_coop_hon1` 同，最大停滞 9 天）；两次 ⇒ 19–20（`J1q_m_hon2`、`J1qr_m_hon2`，均穷尽）；三次 ⇒ 有界结果已到 29（`J1qr_m_hon3`，第 44 层；不带 `HonQuick` 的 `J1_m_hon3` 穷尽为 27）；四次的运行只到第 35 层（`liveAge` 27，未见退出，有界）。即每诱发一次约多停 9 天；**按此外推**要靠它走到 35 天的退出线需连续四到五周、每周一次、每次都落在一届尚未封禁的 m 届里，且每次作废都慢过宽限——这一句是外推，不是机检结论。`REMAIN`（v5）下一次即可（J-1）。所以 **J-1 的修复成立，K-1 是它留下的、弱得多的残余**。
- **与既有披露的关系**：诚实签名人自己晚于 24 h 才撤完时同样留尾巴（§11.2 已披露，G-8 的设计代价）；K-1 的不同在于“晚不晚”由对手而不是诚实方决定。
- **建议（按三不原则排序）**：
  1. 采纳 K-2 的 `stopSeq` 绑定，使“撤回 + 作废”可由任何人在同一笔交易序列里提交且不被并入打断，并把节点规则 RESUME-3 / RESUME-4 写成：**并入发生后，诚实签名人的撤回与同届作废同批提交；作废硬上限自 `stopSince` 起算 < `STOP_GRACE`**（而不是自可作废时起算 < 24 h）。这样条件持续时间 + 持有 1 h + 聚合时延 < 24 h 的诚实叫停不留痕；残余只剩“条件本身持续近 24 h”的诚实叫停，那种情形诚实方自己撤回也留尾巴。不改合约语义，只改消息绑定与节点规则。
  2. 不建议的改法（已想过、未机检）：情形 (ii) 的撤回把 `stopSince` 重置为此刻。它能关掉 K-1，但 M 届可每隔不到 24 h 让一名成员离开来反复重置，使一条叫停长期“在期而未满宽限”——停付款却不碰退出时钟（冻结而不退出），比 K-1 更坏。
  3. 若不改：写入 §11.2 披露（“m 届并入后，诚实叫停可能留下 72 h 与 7 d 尾巴，即使诚实方及时撤回”），并在 I-30 的前提里加“诚实叫停的诱发率 × 9 天 < 1”一类的量化条件。

#### K-2（中；CRV `resume` 的消息格式；须裁定）作废签名：绑定 `stopSetHash` 不防同集合重放、可被反复失效，且没有时效

三件事，都在消息层（`CoreV6WdSet` / `CoreV6WdSet2`，N = 5 的小模型；轨迹在 `traces/`）：

- **(a) 同集合再次叫停的重放**（`WS_v6_n5_voidreplay`）：一次叫停自然到期（到期不封禁）后，同一批签名人再起一次叫停，`stopSetHash` 相同，针对前一次收集而未用的作废签名对后一次有效。文稿 §4.5.3“消息 body 含 `E.stopSetHash`（防止重放到同届后来的另一次叫停）”只对“签名人集合不同”的后一次成立。**可伤到诚实叫停**（`WS_v6_n5_s_voidharm`，`InvNoHarm` 违例）：诚实叫停期间原因一度为假，集合外诚实席签了作废（未凑齐或未提交）；叫停自然到期，原因恢复，同一批诚实席再次叫停；攻击者以自己的席位加那几份旧签名凑满过半数，把这次条件成立的诚实叫停作废并封禁其签名人。v5 的撤回绑定 `stopSetHash` 有同样的问题（`WS_hash_hash_n5_s`，`InvNoReplay` 违例）；v6 把撤回改绑 `(k, stopSince)` 后撤回一侧不再出现（`WS_v6_n5_s`、`WS_v6_n5_t4`、`WS_v6_n5_h_s` 穷尽无违例）。
- **(b) 失效次数**（R4-4.2 `_chg`）：文稿残余条款与附录 C.1 第 4 项写“至多 `A − T_stop + 1` 次”（D1 ≤ 21、n = 385 的 D2 ≤ 64）。J-1 之后对手除逐人并入外还可**逐人离开**（每次留 ≥ `T_stop`），每次都改变 `stopSetHash`：诚实签名人离开之后的上界是 `2 × (A − T_stop)`——D1 为 **40**（`W6_PARTIAL_n129_a64_hs44_chg` 实测）、n = 385 为 **126**。另外在诚实叫停签名的 1 天签发窗内，对手可借仍在集合内的诚实签名凑 `|S| ≥ T_stop`，从第一名起就逐人并入。
- **(c) 没有时效**（`WX_v6_stalevoid`、`WX_seq_stalevoid`，`InvNoStaleVoid` 违例，与绑定方式无关）：`stop` 的消息带 `issuedAt` 且只在 1 天内有效，`resume` 的两类消息都不带时刻。原因为假时集合外诚实席签出的作废签名永久有效；原因恢复后（同一次叫停之内，不需要任何重放）攻击者用它们补足过半数，作废一条条件成立的诚实叫停并封禁其签名人。所需的旧签名数为 `⌊n/2⌋ + 1 − A`：D1 的 m 届 A = 64 时 **1 份**即可，A = 44 时 21 份。前提是原因在一次叫停期间反复、且诚实签名人没有在其间撤回（原因为假短于 RESUME-4 的持有时长）。这使 I-14b / `InvBrake` 在消息层有条件地不成立。
- **撤回消息绑定 `(k, stopSince)`（v6 代定）**：`InvNoReplay`、`InvNoRejoin` 机检成立（R4-4.3）；负控（撤回不封禁）三条性质各被查出。结论与文稿一致：撤回的防重放靠“撤回即封禁”。
- **建议（合约，须在 CRV 定稿前定）**：
  1. 届项内加一个只增的叫停序号 `stopSeq`（`u32`；首槽 `k u64 · snapshotTime u64 · n u16 · stopCount u16 · stopSince u64` 占 224 位，余 32 位），每次“无在期叫停 ⇒ 新叫停”时加一；**撤回与作废两类消息都绑定 `(k, stopSeq)`**。小模型穷尽无违例（`WS_seq_seq_n5_s`、`_s_nolag`、`_t4_nolag`，含同一时间戳的块被重组）：同集合再次叫停不可重放；并入 / 离开不再使任何已收集的签名失效（(b) 归零）；同一块内“结束 → 新叫停”也不可重放。作废只绑 `(k, stopSince)` 而诚实席位按已确认状态签名时同样穷尽无违例（`WS_since_since_n5_s`），但在“同一时间戳的块被重组”下可重放、可伤到诚实叫停（`WS_since_since_n5_nolag`、`_nolag_harm`）——文稿对改绑的担心在这一情形下属实，所以取序号而不取 `stopSince`。作废的合约条件（`R ∩ stopSet = ∅ ∧ |R| > stopCount ∧ |R| ≥ 过半数`）仍在调用时对当前集合求值，“签的时候集合较小、提交时已被并入”不放宽任何门限。
  2. **作废消息加 `issuedAt` 与签发窗**（与 `stop` 对称）。小模型里窗口取“同一刻”时 `InvNoStaleVoid` 与其余性质穷尽成立（`WX_seq_voidw0_s`、`_nolag`），取一刻时仍可被查出（`WX_seq_voidw1`）：窗口须短于“原因由假复真”的最短间隔才有意义，建议与 RESUME-3 的目标时延同量级（1 h）并在节点规则里要求“原因恢复即停止签发、不再提交”；窗口长度交 ES-D6 定。撤回消息可同样处理（诚实签名人签出即提交，残余小）。
- 不改的后果：(a)(c) 写入 §11.2 / I-14b 的前提（“少数派作废不了诚实叫停”须加“原因在一次叫停期间不反复，或集合外诚实席从未签过作废”）；K-1 的窗口更难压到宽限以内；RESUME-3 的硬上限按 40 / 126 次重收留余量。

#### K-3（中；D4-10(d) 的口径；须裁定）成熟时栅栏按 PV-2 读法在 v6 常量下不会触发，也不约束“锚”的龄；起作用的是接受栅栏与集有效期

`CoreV6BA`（一步一天；R4-4.5 的 `B6_*`、`B13_*`、`B21_*`、`B22_*`）：

- **(d) 不会先触发**。v6 的 (d) 判条目自己的 `τ_base`（PV-2：前驱段终点的块头时间），界为 N + `T_PEND` + DAY = 30 d。条目被接受时基底龄 ≤ N = 28 d；见证须在 `τ_origin + 30 d` 内被接受，而 `τ_origin`（上一条已成熟被见证检查点的块头时间）不晚于 `τ_base`；成熟时刻 = max(接受 + `T_PEND`, 见证时刻)。两种情形下 `τ_base` 的龄都 ≤ 30 d。模型里去掉 (d)，可达结果不变（`B6_ttl_nomatfence*`、`B13_onlyacc*` 与带 (d) 的对应项度量相同）；**“越界跳过”与“严格按序”因此不可区分，严格按序的负控没有复现**（`B21n_strict` 无违例——附录 C.3 第 21 项要求复现的 `B10_strict_doom` 是 v5 常量 / 队列口径下的现象）。按调用时刻判的负控被查出（`B21n_call`：已被消费的队首在长停中“变回未成熟”）。
- **(d) 不约束锚的龄**。“任何成熟发生时，上一条已成熟状态（D2 名册、`crv` 根、见证集的来源）不老于解绑期”（`InvUnbondM`）靠的是：没有伪造时，接受栅栏 + `T_PEND` + 见证时延（锚龄 ≤ 28 + 1 + 时延，见证迟 4 天即到 32：`B6n_nottl_wl4` 违例）；两套证明可伪造时，对手用自称新鲜块头时间的伪造推进让接受栅栏一直通过（`B6n_nottl_forge` 违例）。两种情形在 v6 全套规则下都被**集有效期**兜住：见证须在 `τ_origin + 30 d` 内，成熟至多再晚 `T_PEND`，锚龄 ≤ 31 d < 32 d（`B6_ttl`、`B6_ttl_forge`、`B6_ttl_wl4`）。
- **另一读法**（`τ_base` = 接受时已成熟状态的块头时间）下，(d) 本身约束锚龄，去掉集有效期也成立（`B6_matured_nottl`、`_forge`、`_wl4`）；可恢复窗与 PV-2 读法相同（`B13_fences_matured*` 与 `B13_fences_*` 的 `NEWREC` 都是 27 天）。取未经见证的前驱公开值作 `τ_base`（负控）在去掉集有效期时被查出（`B22n_claimed`），保留集有效期时不被查出（`B22n_claimed_ttl`）。
- **含义**：(1) 附录 C.3 第 22 项“两读法下 `InvUnbond` 都成立、PV-2 读法的可恢复窗不短”机检成立，但两读法**不等价**：PV-2 读法下 (d) 是空条件，“锚不老于解绑期”的全部担子在集有效期上；(2) D3 §10.2 的关系式（N + `T_PEND` + DAY < 32 d）应以 `BA_SET_TTL + T_PEND` 表述；(3) 引导钉（D4-16(b)）装入的集把 `τ_origin` 重置为 `τ*`：换锚恢复后首条成熟时，名册等仍取自旧的已成熟状态，其龄可达 21 d + 停滞时长——这一步靠的是全域联署对 `BA_PIN` 的复算，不靠任何栅栏（未建模，列为待核）。
- **建议**：二选一并写明——(a) (d) 改判（或加判）`tm(q) − latestMatured().t ≤ N + T_PEND + DAY`（合约侧现成可读，不依赖见证；可恢复窗不变）；或 (b) 保持 PV-2 读法，删去“越界跳过”的叙述或注明其在现行常量下不可达，把 `InvUnbond` 与 D3 §10.2 改为引用集有效期，并把“去掉集有效期即破”写进门禁负例。按三不原则 ① 倾向 (a)：与集有效期成为两道独立的闸。

#### K-4（C.2 的结论；须裁定是否改合约）`veto / voidVeto` 的 J-1 同构成立，候选改法三条性质成立

- 初判（诚实暂时性否决作废不了 ⇒ 72 h 后可撤销诚实提案）**成立**，且条件是 `HV + A > ⌊n/2⌋`（D1：> 64），**含 A = 0**：过半数诚实席同时否决（HV ≥ 65）时不需要任何届内攻击者，撤销人也不必是届成员（R4-4.4）。文稿说明 14 写的“a ≥ 21 且 HV = 44”是其中一例。
- 候选改法（`voidVeto` 加同形撤回分支：`R ⊆ setOf(格)` 离开并封禁；剩余 < `T_stop` ⇒ 格作废并写 `lastVoidAt[h]`；否则继续有效、离开者可签同届 `voidVeto`）下，`InvVetoRelease`、`InvVetoBrake`、`InvVoidDelay` 在 D1 的 12 组 (HV, A)（HV = 44 的 A ∈ {0, 1, 20, 21, 43, 44, 64}；HV = 64 的 A = 1；HV = 65 的 A ∈ {0, 64}；HV = 86 的 A ∈ {0, 43}）与 D2 n = 21 / 385 上成立，负控（现行合约；撤回不写 `lastVoidAt`）被查出；容量引理不变（`C8_*`：状态数与不加撤回的回归相同）。**(c) 择时**：原因只成立一天时的最晚执行时刻（`NEWDELAYONE`，时间锁届满后的天数）——现行合约 A < `T_stop` 为 5、A ≥ `T_stop` 为 4（此时诚实否决根本作废不了，提案只能被撤销）；候选改法 A < `T_stop` 为 4、A ≥ `T_stop` 为 6。6 天的来源（按模型规则推演，未取轨迹）：攻击者先行否决 → 诚实暂时性否决并入同一格 → 次日诚实离开 → 再次日同届作废，各步加 72 h。对手自己的撤回只能早于或等于同届作废落地，不能更晚；所以撤回写 `lastVoidAt` 没有给出新的择时手段，多出的 1–2 天是“诚实否决可以结束”本身的代价（现行合约下同一情形是提案被撤销）。**推荐采纳**（文稿说明 14 所列“三者都成立才改合约”的条件满足）。
- 两点附带建议：(1) `voidVeto` 的作废签名同样绑定格的 `setHash`，J-1 同形的撤回分支会让对手多一倍的失效次数（同 K-2）；格是一次性的（同一 `(c, k)` 作废后回退），绑定 `(h, c, k, 格.since)` 即可，无重放面。(2) `veto` 的签名消息不含 `issuedAt`，诚实否决签名在签名人被封禁之前可被任何人无限期并入别的调用；撤回分支采纳后，“撤回即封禁”同时把这条关掉。
- 边界（`V6_WD_*_reld2 / _reld1`，见 R4-4.4）：`InvVetoRelease` 的“原因消失满 3 天”可收紧到的天数见表；攻击者先行否决 + 诚实否决并入时，72 h 自攻击者那次起算，所以原因刚消失一天也可能已满 72 h（与 K-1 的“先起”变体同构）。
- 残余（观察，不判违例；叫停模型的 `_batch_weak` 同理）：原因反复时，部分诚实否决人已离开、原因又成立，对手撤回自己可使剩余不足 `T_stop` 而致废；只改变结束时刻。

#### K-5（低；订正）数值与文字

- 表 BA-T 的“阻断 30% + 2%”一列按“对手 ≥ n − T(n) + 1 − ⌈0.02 n⌉”（集内**全部席位**的 2% 向上取整、确定性离线）算才逐值相符（`ba_stats6.out` 末段）；按文稿的文字“2% 诚实成员永久离线”（独立、按诚实成员计）算出的值约小 2–4 倍（232：6.8e-6 对 1.6e-5）。数值偏保守，文字宜改。其余各列、`F*`、`F*35`、26、232（及 192 / 212 / 250）、408 逐值相符。
- 附录 C.1 第 4 项与 §4.5.3 说明 12 残余条款的“`A − T_stop + 1`”应为 `2 × (A − T_stop)`（见 K-2）。
- §4.6.5“一窗 / 两窗 / 三窗未见证约 3.2 / 4.2 / 5.2 d”：整天模型给出 3 / 4 / 5（`B18_*`），小数部分（出证与见证时延）未建模；“连续三窗即按龄关入金”成立。
- 长停可恢复窗、强制请求最坏值、断供不可恢复点在 v6 三道栅栏下的值见 R4-0 的表。


### R4-6 局限、未闭合与操作记录

- 前三轮的局限全部继承（抽象模型；一天或 12 h 之内的竞态判给对手；届组成取最坏情形、不带概率；作废时延取硬上限）。
- **C.3（特性 248）整体是小模型 / 有界**：`CoreV6BA` 单片、一步一天、每次运行只开一到两个对手维度；`CoreV6Open` 只有闩本身；`CoreV6LQ` 的见证以“接受时刻 + 时延”代入、没有集的身份与阻断。22 条里 6 条未建模（第 2、8、10、15、16、20 项），3 条只有算术（第 7、9、17 项）。**见证闸没有进合成模型**（C.4 第 28 项未做），所以第 1–5、11、13、21 项的结论只在子模型上成立——这一条按附录 C 的原话如实保留。
- **`CoreV6WdSet`（签名消息层）只在小界内穷尽**：N = 5、`TMAX` 至 5 刻、同届至多两次叫停；N = 7 的两项是有界结果（R4-4.3）。席位按角色对称、诚实席位同类同签、原因只随刻变化、已不可能再被接受的签名被回收（R4-2 (4)；后三项是本轮中途为跑完而加的，论证在模块注释里，不是机检过的等价）。真实规模的结论来自类计数模型 `CoreV6Wd`，它没有消息层。K-2 (c) 的“1 份旧签名即可”是把小模型的机制套到 D1 的门限上的算术，不是在 n = 129 上跑出来的。
- **主模型里的诚实叫停是环境事件**：次数由 `HonBudget` 给定（1–3），条件固定持续 `HonDur` 天；诚实签名人固定为“足够凑成法定数的一组”，不建其人数（人数相关的结论在 `CoreV6Wd`）。`HonQuick` 两种取值分别是“每次诚实撤回都留尾巴”与“都不留”的两端。K-1 的“四到五次即到退出线”中，三次以内是穷尽或有界结果，四次是受限对手下的可达性见证（R4-4.1）。
- **约简**：`noalive`（R4-2 (2)）是纸面论证加一次对拍，不是机检过的精化关系；`d1=m` 沿第三轮。**G-2 的两项闭合同时依赖这两处约简**（不依赖 `d1=m` 的 `G2_M01c_hm_rr` 未跑完）。另一处约简 `maxalive`（`CoreV6.tla` 的开关 `AliveMax`：对手可选的存活联署一律签，即“最晚退出”的策略；非存活变量不读存活钟，所以它下的 `InvStall` / `InvDuty` 蕴含任意策略下的同名性质）只写进了规约与 `lists/G4m.txt`，**没有运行**。
- **仅有界 / 未运行**（详见各表“未跑完”行与 R4-0）：`J1_hmM_hon1`（含 M 届 + 诚实叫停的 `InvStall ≤ 55`，第 61 层）；`J1qr_m_hon3`、`J1qx_m_hon4`；`CoreV6WdSet` 的 N = 7 两项与带计数器的 `WS_hash_hash_n5_s_count`；`W6_PARTIAL_n257_a128_hs86_vl1_fine`（n = 385 同类未运行）；`V6_WD_n129_a44_hv44_vl1_fine`（A = 64 同类未运行）；`G2_M01c_hm_rr`；`L30` 的见证晚一窗与 D2 被俘获两项未运行；**C.4 第 24–27 项整体未运行**（`lists/C4rest.txt` 17 项、`lists/G4m.txt` 4 项、两片 + 诚实叫停的 `J1_M01c_rr_hon1`，以及未列入清单的 `L03` 活性模式、`G4_W1w`、`G2_E1x / E1n`、`V4_2_live_b0_coop`、`Q7_LQ_D2`、`Q2_Q_D1_serve`）；第 28 项未做；C.6 三个观察项未做；探针 P-2、P-3、P-4 未做。
- **运行条件**：TLC 2.19（同前）。两条队列各一把 `flock`，任一时刻至多两个 JVM：先是 6 + 2 个工作线程，01:03 起 4 + 4（合计始终 ≤ 8）；每个 JVM `ParallelGCThreads = 1`（合计 2）、`CICompilerCount = 2`；堆 5 GiB + 2–3 GiB、堆外指纹集 5 GiB + 1–2 GiB（合计 ≤ 15 GiB）；`taskset` 钉在 8 个核上（8–15），`nice 15`；单次 ≤ 2 h（实际最长 41 min）。`ba_stats6.py` 为单线程 Python，不在此限内。没有做到“全程串行”：为了在一个晚上跑完前四档，用了两条并行队列。
- **操作记录**（逐条见 `results.log` 的 `NOTE` 行）：
  - **一次操作失误**：00:59 前后在有实例运行 / 等锁时修改了 `run6.sh`（把两条队列的线程数改为可调），bash 按旧偏移继续读新文件。后果：`G2_A02c_rr` 首次运行（已跑完）的日志被覆盖、结果丢失，已重跑；11 个正在等锁的运行在启动 JVM 之前被按 PID 停掉并重排。期间没有超出线程 / 内存上限的 JVM 启动（切换到 4 + 4 是在 6 线程的 JVM 结束之后）。此后不再修改任何正在执行的脚本；清单改动一律另起新文件。
  - 另有两次较小的连带：`CoreV6.tla` 加开关 `AliveMax` 时一个已写好配置、正在等锁的运行（`J1q_h_hon1`）因缺常量失败，已重跑；`WS_v6_n5_t4` 一次重跑与被停运行的清理撞在同一目录（解析失败），该批已整体重排。
  - 作废重跑：`CoreV6Wd` 的清单重跑三次、杠杆项另两次（`w = N` 的守卫错误；性质口径把攻击者自己的新叫停与条件为真的叫停算了进去；`InvOnce` 的计数；`CondOnce` 让条件隔天反复；对手联署撤回未受 `AdvWd` 约束）；`CoreV6WdSet` 的清单重排四次（重放幽灵量拆为撤回 / 作废两个；观察计数器撑大状态空间；加状态空间约简与死签名回收后才跑得完）；`CoreV6BA` 首个配置四个对手维度合开、15 分钟未收敛，改为逐维度，`Lucky = 99` 改为确定性；`CoreV6VetoWd` 带 `Fine` 时调度器可让诚实否决人每天只离开一名（非诚实行为），出过一次假违例，已改为诚实否决人同时离开；`CoreV6VetoCap` / `CoreV6Open` 首次因缺 `EXTENDS TLC` 解析失败。被作废的结果行都已从 `results.log` 删去，只留 `NOTE`。
  - 手动停止（均按 PID）：`G2_M01c_r`、`B1_forge2`（首版）、`WS_v6_n5`、`WS_v6_n5_nolag`、`WS_v6_n5_h_t4`、`WS_v6_n5_t4`、`WS_v6_n5_t4_nolag`、`J1q_m_coop_hon2`、`J1n_m_coop_hon1_REMAIN`、`J1qx_m_hon4`、`W6_PARTIAL_n257_a128_hs86_vl1_fine`、`V6_WD_n129_a44_hv44_vl1_fine`、一份重复的 `J1_hmM_hon1`，以及若干清单脚本本身；其中两项的结果行是按同一格式从 `tlc.log` 手工补记的（行内注明）。一次 `pkill -f` 被权限拒绝后未再使用；一次 `pgrep -f` 等待循环匹配到发命令的 shell 自身，经任务停止接口结束；一次按进程名取 PID 的停止命令匹配到并杀掉了发命令的 shell 自身（清单已被停掉，后半句命令未执行，随即补做）；三次都未影响其它运行。
  - `results.log` 中 `G2_M01c_r` 的 `NOTE` 写“第 45 层”，应为第 44 层（以结果行为准）。
- 约简的可靠性沿第一轮 R-1；片对称性只用于地位相同的片。Apalache 本轮未运行。

<!-- V6-END -->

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

<!-- V7-END -->

---

## 第六轮（v8）：ES-D11-CORE v8 的 TLA+ 复验

> 任务：T4 形式化验证第六轮 · 2026-11-28 · 只写 `〈模型目录〉/**`（本轮新增全部在 `v8/`），未改设计稿、未改仓库、未派子代理。
> 对象：`〈内部文稿 es-d11-core-v8〉`（附录 C.1–C.4、§4.5.1–§4.5.4、§4.6 第 13 条、§4.6.6 §7、§4.10、§9.6）；`〈内部文稿 es-d3-v10〉` 与 `〈源机器数据盘〉/niumeta-seed-beacon-spec-v2.6.md` 只读了与桥相接的口径。
> 优先级（协调方）：① **CRV 冻结前须闭合**：附录 C.2 第 17、18、22、23、29 项 → ② C.2 其余（第 19–21、24–28、30、31 项）→ ③ C.1（`lists/C4b.txt` 16 项 + 6 项 + `noalive`）→ ④ C.3 第五轮仅有界项。
> 全部数字取自 `v8/results.log` 与 `v8/runs/<名称>/tlc.log`；反例在 `v8/traces/`；全部运行的一览表在 R6-7。前五轮各节原样保留，凡与本节冲突处以本节为准。运行条件（**全程串行、单队列、任一时刻一个 JVM、8 线程、堆 6 GiB + 堆外 6 GiB**）与操作记录见 R6-6。

### R6-0 结论

**冻结前必须项（C.2 第 17、18、22、23、29 项）**

| 项 | 状态 | 说明 |
|---|---|---|
| 17 D1 小 n 五类划分 | **闭合，带一处订正（N-3）** | n = 7…128 与 21…385 的每个 `(n, a)`：门限、互斥、各类性质成立；机制模型在 n ∈ {7, 9, 10, 12, 13, 20, 40, 128} 的 h / b / m 类界成立（n = 40 / 128 的若干项与全部 M 类项有界）。**偶数 n 的 `a = n/2` 按 §1.3 属 m 类，但其叫停作废不了**——类界须改为 `2a < n`，合约不改 |
| 18 D1 窗关窗与硬日落 | **闭合** | `InvD1Window` 等六条在三种日落先后下穷尽成立，四个负控被查出；“日落时 Working < 129 ⇒ 治理不可达、无冻结而不退出”成立。两条措辞 / 披露项（N-5、N-6） |
| 22 混合法定数（M2） | **闭合（I-49 按原前提成立），残余区量出** | `InvNoAdvEnd` 在消息层 N = 5 / 7 与真实规模（D1 `hs = 43 / 30`、D2 n = 21 / 59、小届）成立；v7 规则与“去掉剩余者封禁”两个负控被查出；`InvRelease / InvBrake / InvOnce / InvNoNewLever` 在诚实法定数下回归成立。残余区 = `hs < T_stop ∧ A > hs`（对手可事后并入，不必抢签）；情形 (i′) 使 M 届多一组不留痕实例（N-10）。M 类真实规模运行有界 |
| 23 容忍式求值（M1） | **按文稿不闭合（N-1），按候选改法闭合** | 文稿“有效撤回人须非空”下 `InvTolerant` 违例（对手自己的叫停 + 遗留的诚实叫停签名）；改为“同给作废支时空撤回支跳过”后在 N = 5 / 7 穷尽成立。**须裁定后才能冻结** |
| 29 消息绑 `pkRoot` | **闭合** | `InvNoCrossReplay / InvNoCrossHarm / InvVetoReach` 穷尽成立，三个负控被查出；消息层 `InvNoReplay / InvNoReplayV / InvNoInval` 加 v8 开关后回归成立 |

**即：五项中四项闭合（其中第 17 项带类界订正、第 22 项带残余区的措辞订正），第 23 项须先裁定 N-1。另有一条虽在第二优先级、但若取合约改法即触及 CRV 消息格式的发现（N-2，第 24 项）。**

**其余闭合的（各配置内穷尽）**

- 第 19 项 `InvSunsetCurrent`（缩小常量；多片与快链两项有界）；第 20 项 `liftBoot` 片数自核；第 21 项 `InvNoDepositPendingHot`；第 26 项重钉龄判定（`InvUnbondM` 界 41 d）；第 28 项 `D_w`；第 30 项 `advanceSets` 升序；第 31 项累计损失回归；第 25 项 11 h / 12 h 的界（口径订正见 R6-4.5）。负控全部被查出（清单见 R6-7；两个没有起到负控作用的运行已在 R6-6 注明并另跑）。
- 回归：消息层、类计数、`Tier`、`BA`、`Quota` 的 v7 开关运行与第五轮状态数逐值相同（45 911 / 22 363 / 153 877；1 188 / 13 206 等；718 142；87 / 130 089；26 532）。

**违例、发现与须裁定点（R6-5；无盗取、多付、改去向类问题）**

| # | 级别 | 内容 | 建议 | 须裁定 |
|---|---|---|---|---|
| N-1 | 中（CRV，冻结前） | `resume` / `voidVeto`“有效撤回人须非空”：聚合者照 RESUME-4 (a) 放入遗留签名人的撤回而对手不并入时整笔回退；不放则对手并入一人即差票。每名遗留签名人可打回一次（`WS8t_text_tol_n5`） | 同给作废支时，空的有效撤回集跳过撤回支 | **是** |
| N-2 | 中（L-1 / 第 24 项；若取合约改法则触及 CRV） | 持有时长不关闭“对手先开饵实例 → 诚实席签作废 → 原因转真、诚实叫停并入**同一实例** → 对手自撤 + 1 h 内的诚实作废签名作废之”：原因为真的诚实叫停被作废、签名人封禁；任何 m 届可做、每届一次（`WS8h_*`） | (1) 持有对每个实例都加 + 节点规则 / (2) 另把 `stop` 的并入消息绑 `stopSeq` / (3) 披露；三者都留残余 | **是** |
| N-3 | 中低（订正） | 偶数 n 的 `a = n/2` 不是 m 类（`K8t_text_7_128`、`S8t_*_tie`）；Phase 0 的 D1 n = 10、D2 n = 24 都是偶数 | §1.3、I-30、§11.2 改为 `2a < n` | 否 |
| N-9 | 中（重钉 4 格） | 4 格下挡掉重钉需 5–6 次被作废的否决；每届 m 类的少数派单链在门槛上、两链足够（`P8_*`、`P8w_*`） | 披露，或改 `VOID_DELAY` 对重钉的计法 / 执行上限 | **是**（披露或改） |
| N-8 | 低 | 重钉提案上限 18 d 与执行上限 39 d 之间零余量（`B8_repin_at16…19`） | 提案上限 ≤ 16 d 或执行上限 41 d | 可选 |
| N-10 | 低 | I-49 残余区的准确形式；(i′) 使 M 届多一组不留痕实例（`M8o_*`、`M8_v8_n129_hs42_a87`） | 改说明 12 的措辞 | 否 |
| N-4 / N-5 / N-7 | 低（措辞） | I-49 前提须含“尚无诚实撤回生效”；“先到者生效”对 D1 动作能力只指以太坊一支；日落后 `Cold` 片按现值入金仍在冷启动额度制度下 | 订正 | 否 |
| N-6 | 观察（待-I） | `d1Boot` 在 NiuMeta 侧首个 129 席届永久翻转，其后 Working 回落即卡死 D1 链 | 由特性 197 口径回答，写入披露 | 知悉 |

**仅有界 / 未做的（有界结果不得当闭合结论引用）**

- **冻结前必须项里的有界部分**：(i) 消息层只在 N = 5 / 7 穷尽（N = 9 有界，`WS8_n9_t4_nolag` 第 9 层）；真实规模的 M2 结论来自类计数模型，两层之间不是机检过的精化。(ii) 类计数模型里**对手 ≥ 过半数（M / 持平）的届**在 1 h 与 6 h 步长下都跑不完（D1 的 A = 65 / 67，小届 n = 7…128 的 M 类与持平类，连 n = 7 也在 200 s 内只到第 32 层）：`InvBrake / InvNoAdvEnd` 在这些届上**有界、无违例**；它们在 m 届上穷尽，且由算术直接得出（诚实签名人 ≥ `T_stop` 且不撤 ⇒ `stopCount ≥ T_stop` ⇒ 情形 (i) 不可达）。(iii) 混合法定数里 `hs = 43`、对手 43 / 44 / 64 席的逐席或 1 h 步长运行有界（`M8_v8_n129_hs43_a43_fine`、`M8b_v8_n129_hs43_a44`、`M8_v8_n129_hs43_a64`；6 h 步长的 `M8b_*_spd4*` 穷尽）；D2 n = 21 / 59 的 `A > hs` 两项、小届 n = 10 的同类一项有界（`M8b_v8_n21_hs7_a10`、`M8b_v8_n59_hs19_a29`、`M8b_v8_n10_hs3_a4`）。(iv) n = 40 / 128 的小届机制运行按 240 s 截断，部分有界（R6-7 的 `S8_n40_* / S8_n128_*`）。(v) `pkRoot` 的 14 席配置有界（`R8_v8_n7` 第 7 层）。(vi) `voidVeto` 的 v8 同形只在消息层的否决格口径上检过。
- **C.2 其余**：`T8_multi`、`T8_fastchain`（900 s）有界；真实窗数的 `T8_k7m10_n2`、`T8_k5m7_n3`（240 s，第 12 / 10 层）有界，`InvSunsetCurrent` 在其上无违例；`Repin` / `Vault` / `Dw` / `Adv` 都是专用小模型，没有与 `BA`、`Quota` 合成。
- **C.1**：`lists/C4b.txt` 16 项中 13 项有界（每项 150 s）；未列入清单的 6 项里主模型 4 项全部有界（`L03_live_L21_free` 活性模式 150 s 只到第 30 层），另 3 项与 `noalive` 的机检精化未做。
- **C.3**：第 32 项——N = 7 至 5 刻、N = 5 三次叫停在 v8 口径下**跑完**（`WS8_n7_t5_nolag` 463 105 个状态、`WS8_n5_inst3_t5` 150 733），N = 9 有界；第 33 项三项有界（1 h 步长、逐席，240 s）；第 34 项 `J7_M01c_rr_hon1`（第 31 层，`liveAge` 10）、`J7q_M01c_rr_hon1`（第 31 层，`liveAge` 2）、`J7_hmM_hon1`（第 48 层，停滞 37）有界，`MixEnd = TRUE` 的 `M8x_J7_hmM_hon1` 同深度同上界；第 35 项 `RM_C12_M_coop1w_alivemax` **跑完**（1 521 012 个状态，最大停滞 54 ≤ 55），其对拍项 `RM_C12_M_coop1w`（第 58 层，停滞 50）与 `G2_M01c_hm_rr`、`G4_M_coop_*_am`、`P_A11_cap_A_halt` 有界；第 36 项 `L30_D2_d2` 有界（420 s，第 76 层，3 078 万个状态，被服务最坏值仍为 74 步 = 37 d）；第 37 项四项有界（`Q8n_flooralways_dep` 这个负控在 240 s 内**未查出**，与第五轮同；两集配置的同名负控第五轮已查出）；第 38 项 `S8_lucky3_tb2` 有界（300 s，第 32 层）；第 39 项两项有界（A = 64 一项本轮首次运行）；第 40、41 项未做。
- **只有分析、没有机检的**：L-2（`issuedAt` 取整）；附录 C.5 的观察项；N-2 在真实规模下的量级（由门限算术给出，未在类计数模型里建“窗内陈旧作废”）。

### R6-1 文件清单（`v8/`）

| 文件 | 内容 |
|---|---|
| `CoreV8WdSet.tla`（`mkset8.py` 由 `../v7/CoreV7WdSet.tla` 逐处替换生成） | **消息层小模型**（C.2 第 22、23、24 项；C.3 第 32 项）：v8 开关 `WdMaj`（`wdCount`：撤回致剩余 < `T_stop` 时须 `wdCount > stopCount` 才结束，否则“低于门限继续在期”）、`Tol`（容忍式求值）、`EmptyWd`（`"revert"` = 文稿“有效撤回人须非空”；`"skip"` = 候选改法“同给作废支时空撤回支跳过”）、`Leftover`（RESUME-4 (a)：持有未过期叫停签名而未被聚合的诚实席也签撤回）、`Hold` / `CondFalseMax`（RESUME-1 持有时长；假读数最长持续刻数）、`TrackAdv`（`InvNoAdvEnd` 的幽灵量）。全部开关关闭时状态图 = 第五轮模块（回归逐值相同） |
| `CoreV8Wd.tla`（`mkwd8.py` 由 `../v7/CoreV7Wd.tla` 生成） | **真实规模类计数模型**（C.2 第 17、22、25 项；C.3 第 33 项）：`WdRule` = `v7` / `v8` / `v7nb` / `v8nb`（后两者 = 去掉“剩余者封禁”的负控）；`HS < T_STOP` 即**混合法定数**（诚实叫停须对手席补足门限才落地，对手可选择配合）；对手撤回量增加“恰过半”一档；幽灵量 `advEnd / advEndAny / tl / advInst`。`WdRule = v7 ∧ HS ≥ T_STOP` 时状态图 = `CoreV7Wd` |
| `CoreV8Class.tla` / `CoreV8Class2.tla` | **五类划分的整数算术**（C.2 第 17 项；C.4 第 46 项）：每个 `(n, a)` 一个初始状态，n = 7…128（BFT 式）、21…385（D2）、129（D1 固定值）；`Class2` 加开关 `MDef`（m 类按文稿 `a < maj` 或按 `2a < n`） |
| `CoreV8D1Win.tla` | **D1 创世信任窗**（C.2 第 18 项；I-48）：一条 D1 链，天步长；NiuMeta 侧 Working 人数、guest 位 `d1Boot`、高度日落 `SunH`；CRV 侧 `act[0]` / `windowClosed` / 超龄（26 d 或小届 + `BOOT_SUNSET_ETH`）/ `rotate` / `approve` / `signAlive` / 超龄重锚 21 d；`WithExit` 带 ALIVE-2 与两只退出时钟。负控 `extend / postact / genesis / fix99` |
| `CoreV8Root.tla` | **`pkRoot` 绑定与 `vetoTab` 键**（C.2 第 29 项）：背离重锚后同 `(c, k, gen)` 的旧届项（`vo[0]`）与新届项（`act[0]`），两份名单有共同成员；开关 `BindRoot` / `KeyRoot` |
| `CoreV8Tier.tla`（`mktier8.py` 由 `../v7/CoreV7Tier.tla` 生成） | **日落后入金按现值**（C.2 第 19 项）：`RunoffMode` = `v7`（存储位、G1 清除）/ `v8`（视图 `sunsetHit ∧ ¬(n̂ ≥ 262 ∧ F̂ = 0)`）/ `v8noF`（负控）；新增 `fR`（最近 NH 个已装入集的 `F_CAN_SIGN`） |
| `CoreV8Vault.tla` | **`liftBoot` 片数自核与 `Intake` G2b**（C.2 第 20、21 项）：`shardCount` 只经 `ADD`（须 D1 联署 + 21 d）增加；锚登记可谎报 `bridgeFinalAll`（伪造 PV 场景）；换库在途、恶意热库、公开期内新入金 |
| `CoreV8Repin.tla` | **重钉 4 格与否决时效**（C.2 第 27 项；C.4 第 42 项）：提案日 `PD`、格数、执行窗 `[p + 21, min(p + 30, 39)]`、少数派否决组（初始 `VB` 组、每 `VRP` 天补 `VADD` 组、库存上限 `VCAP`）、作废时延 `VLAT`、作废后 72 h |
| `CoreV8BA.tla`（`mkba8.py` 由 `../v7/CoreV7BA.tla` 生成） | **重钉龄判定**（C.2 第 26 项；I-51）：`RpPropMax`（18）/ `RpExecMax`（39）/ `UNBM`（`InvUnbondM` 的界）；三者取 99 / 99 / 32 即第五轮模块 |
| `CoreV8Adv.tla`、`CoreV8Dw.tla` | C.2 第 30 项（`advanceSets` 升序逐条 vs 只取最大）与第 28 项（`D_w`：封存与成熟之间隔一窗，(g) 与热库单笔的取值时点）的专用小模型 |
| `CoreV8.tla`、`mk8.py`（`mkcore8.py` 由 `../v7/CoreV7.tla` / `mk7.py` 生成）、`batch8.sh` | **主模型**：开关 `MixEnd`（R7-M2 在类型层的形态：对手链上的诚实叫停 `H` 可被对手撤回结束；`FALSE` 时状态图 = `CoreV7`） |
| `CoreV8WdSet2.tla`（`mkset8b.py`）、`CoreV8Wd2.tla`、`CoreV8Repin2.tla`、`CoreV8TierR.tla` | 运行期间另起的第二版（排队中的清单不改模块）：`WdSet2` 加 `orig / staleVH`、`HoldAll`、`MergeRule`（N-2 的三种候选口径）；`Wd2` 加 `late2 / InvNoNewLever2`；`Repin2` = `Repin` 修一处运算符优先级（`Repin` 本身不可运行，留作记录）；`TierR` = `Tier` 在 v7 开关下冻结两个新幽灵位（逐值回归用） |
| `waitq.sh` / `waitl.sh` / `capcur.sh` / `capre.sh` / `capw.sh` / `cw.sh` | 等待与限时：一律 `tail --pid` 阻塞；`cap*` 在某个运行超过给定秒数时按 PID 停止并在 `results.log` 记 `NOTE` |
| `stats8.py` / `stats8.out` | 附录 C.4 第 42–46 项的整数精确核对（单线程 Python，无 JVM） |
| `run8.sh` / `gen8.sh` / `runlist.sh`；`ws8.sh`、`wd8.sh`、`tier8.sh`、`ba8.sh`；`lists/*.sh`、`lists/*.txt` | 运行脚本（**一把运行锁 + 一把队列锁，任一时刻一个 JVM**；`gen8.sh` 把模块**复制**进运行目录，排队中的运行不受其后规约改动影响）与各批清单 |
| `summ8.py`、`tr8.py`、`traces/`、`parts/`、`results.log` | 结果转表、反例压缩、本节各部分、每次运行一行的日志（`NOTE` 行记清单替换与原因） |

### R6-2 规约与抽象（相对第五轮）

**(1) 容忍式求值不改变转移关系。** 模型里任何人可提交任意集合；容忍式下 `resume(W, V)` 的效果等于把 `R_w` 换成 `R_w ∩ stopSet`、把 `R_v` 换成 `R_v \ stopSet` 后的严格求值，而后者第五轮已在枚举之内。所以 `Tol` 只进性质 `InvTolerant`：**“诚实聚合者按 RESUME-4 (a) 的固定取法提交的那一笔，在当前状态下是否被接受”**，而“当前状态”由对手决定（抢跑 = 对手先走一步）。`InvTolerant` 的精确形式：若存在由同一批在窗签名组成、会被接受的某一笔诚实调用，则规范调用 `resume(W = 全部持有本实例在窗撤回签名的诚实席, V = 全部持有在窗作废签名的诚实席)` 也被接受。

**(2) 混合法定数。** 类计数模型里 `HS < T_STOP` 时诚实叫停只有在对手席补足 `T_STOP − HS −（集内对手席）` 时才落地（对手可不配合）；此后对手照常可并入、撤回。幽灵量 `advEnd`：一次只含对手席的撤回结束了叫停，且此前本实例没有用过任何诚实撤回签名、集内诚实签名人数 ≥ 本实例累计对手签名人数（I-49 的前提）；`advEndAny` 去掉人数前提，用来量边界。消息层另有 `advEndL`（I-49 字面：不要求“此前没有诚实撤回”）。

**(3) D1 窗。** 只问“合约允许什么”：全体签名人随时可用，Working 人数由环境在每个届界任取 `NVals`。guest 位按文稿式子逐届推；`SunH` 与 `SunE` 可取不同先后。接受一条记录时对照 I-48 的原式（用**原始** `SunE`），所以“可延长日落”的负控会被查出。`InvNoHonestReject`：两支日落之前、窗未关、Working ∈ [7, 128] 的诚实届记录，CRV 不得拒收。

**(4) 重钉否决。** 一个少数派否决组在被作废前可用同一签名集合否决**全部**待生效提案（封禁发生在作废时），所以格数不改变“每组挡 72 h + 作废时延”，只改变需要被挡住的总跨度；模型按此建。

**(5) 主模型的 v8 开关。** 主模型按届的类型（h / m / M / A）记叫停，不带签名计数。v8 的三处改动在这一层的差别只有一种：R7-M2 的“对手撤回结束诚实叫停”（v7：1 席即可；v8：仅当对手签名人数多于诚实签名人数）。`MixEnd = TRUE` 即这条杠杆存在（v7，或 v8 的残余）；`FALSE` 即 I-49 前提成立时的 v8（= 第五轮主模型）。附录 C.1 的 16 项全部 `hon = 0`（没有诚实叫停），`MixEnd` 在其上不可达；对手自己的叫停在 v8 下的新行为（部分撤回后“低于门限继续在期”）在类计数模型里检（`Fine` 运行），主模型的“整组自撤”在两版下条件相同（`wdCount = |S| > 0 = stopCount`）。

**(6) 沿用的约简与缩放**：消息层席位按角色对称、原因只随刻变、诚实席同类同签；类计数模型诚实签名人同进同出；`Tier` 用缩小窗数；`Vault` / `Repin` / `D1Win` 天步长；`Dw` 金额以 100 万为单位取整（“n̂ 下降一人”取 232 → 231）。这些仍是纸面论证。

### R6-3 性质（前五轮之外新增或改写的）

| 性质 | 模块 | 含义 |
|---|---|---|
| `InvThresholds / InvPartition / InvHM / InvH / InvB / InvVoidable / InvOnceArith / InvM / InvStopVsAct / InvBrakeReach` | `Class / Class2` | 门限有序且可达；五类恰分一类；h 与 m 互斥；h：诚实可独签动作、叫停、作废，对手叫停不了；m：对手能叫停、诚实多数能作废（`n − a > a ∧ n − a ≥ maj`）、对手凑不出第二组（`2·T_stop > a`）；M：对手叫停作废不了、对手签不了动作；h / b / m 里诚实刹车（≥ `T_stop` 席）存在 |
| `InvD1Window`、`WindowLatch` | `D1Win` | I-48：被接受的窗内记录 `7 ≤ n ≤ 128 ∧ d1Boot = 1 ∧ now < BOOT_SUNSET_ETH`（原始常量）；`d1Boot = 0` 的记录同笔关窗；关窗后只收 129；窗位只 0 → 1；日落不动 |
| `InvNoPostSunsetAct`、`InvGovDead` | `D1Win` | `BOOT_SUNSET_ETH` 起窗内 `act[0]` 不能 `approve / signAlive / rotate`；锚入 129 席记录之前治理不可达 |
| `InvNoHonestReject`、`InvCanSign` | `D1Win` | 两支日落前、窗未关时诚实的窗内届记录不被 CRV 拒收；小届的动作门限可达 |
| `InvNoFreeze` | `D1Win` | 已证状态停滞满 `ALIVE2 + 35 d` 时两只退出时钟都已陈旧（无“冻结而不退出”） |
| `InvNoCrossReplay / InvNoCrossHarm / InvVetoReach` | `Root` | 诚实撤回 / 作废签名不被另一份名单的同号届项接受；不因此伤到原因成立的诚实叫停；新届项的诚实法定数否决同一动作不被旧届项已作废格挡住 |
| `InvNoAdvEnd`（I-49）、`InvNoAdvEndLit`、`InvNoAdvEndAny` | `WdSet`、`Wd` | 只含对手席的撤回不结束“集内诚实签名人数 ≥ 本实例累计对手签名人数”的叫停（前提另含“本实例尚无诚实撤回生效”）；`Lit` = I-49 字面（无后一前提）；`Any` 去掉人数前提（量边界） |
| `InvTolerant`（I-49） | `WdSet` | 见 R6-2 (1) |
| `InvBelow / InvQuorumV8` | `Wd`、`WdSet` | 低于 `T_stop` 而在期的叫停只以情形 (i′) 出现：`0 < wdCount ≤ stopCount` |
| `InvNoTraceless` | `Wd` | 每届项“只含对手的实例在宽限内经撤回结束（抹去、不留痕）”的次数 ≤ `TLMAX` |
| `InvAdvNoStop` | `Wd` | h / b 届里对手单独开不出叫停实例 |
| `InvNoStaleVoidH` | `WdSet2` | `InvNoStaleVoid` 限于“起始时原因为真”的实例（L-1 描述的形态） |
| `InvSunsetCurrent`、`InvSunsetFixed`、`TierMonotone8` | `Tier` | I-42 / I-46：日落后入金被接受 ⇒ 当时 `n̂ ≥ 262 ∧ F̂ = 0`；日落不动；档位只进不退（去掉 run-off 部分） |
| `InvLiftNeedsShards`、`InvNoLiftForged`、`InvNoDepositPendingHot`（I-50）、`InvNoPublicPeriodLoss` | `Vault` | `liftBoot` 生效 ⇒ 当时 `shardCount ≥ 2` 且距 `ADD` 提案 ≥ 21 d；单片且 D1 未失守时天花板不解除；换库在途无入金；公开期内的新入金不被恶意热库取走 |
| `InvRepinLands`、`InvLaterPin`、`InvSlotFree` | `Repin` | 39 d 线内至少一份钉生效；只装更晚的钉；每周一份的诚实提案总有空格 |
| `InvUnbondM`（界 42，即旧状态龄 ≤ 41 d）、`InvNoExit` | `BA` | I-51；重钉成功 ⇒ 不退出 |
| `InvNoLostWindow` | `Adv` | 有被见证成熟条目的窗不被记成 0 |
| `InvNoCapExceeded`、`InvLeafPayable` | `Dw` | 诚实的满额封存不触发 `capExceeded`；L3 允许的诚实出金叶可被热库支付 |
| 探针（预期违例，只报告）：`ProbeFirstBranch`、`ProbeNoDropStuck`、`ProbeNoColdDepAfterSunset`、`InvBrakeReachM`、`InvNoB` 等 | 各模块 | 见 R6-4 / R6-5 |

### R6-4 逐项结果

运行名、状态数与用时见 R6-7 的全表（由 `results.log` 生成）；本节只写每项的结论、负控与边界。负控一律“须被查出”，未查出者单列。

#### R6-4.1 C.2 第 17 项：D1 创世信任窗的小 n 五类划分

**算术（`CoreV8Class / Class2`，每个 `(n, a)` 一个初始状态）。** BFT 式 `T_act = n − ⌊(n−1)/3⌋`、`T_stop = ⌊n/3⌋ + 1`、`maj = ⌊n/2⌋ + 1` 在 n = 7…128（8 357 个 `(n, a)`）与 D2 的 21…385（74 460 个）上：门限有序且可达、五类恰分一类、h 与 m 互斥、`InvH / InvB / InvM / InvOnceArith / InvStopVsAct / InvBrakeReach` 全部成立（`K8_strict_7_128`、`K8_strict_21_385`；D1 固定值 `K8_strict_d1_129`）。C.4 第 46 项的三元组 5 / 3 / 4、7 / 4 / 6、86 / 43 / 65 由模块 `ASSUME` 核对。负控：门限固定 99（`K8n_fix99_n10`：`T_act > n`，`approve` 不可达；`D8n_fix99` 在窗模型里同）、`T_stop = ⌊n/2⌋`（`K8n_half_n10`：5 席叫停后另 5 席作废不了；`K8n_half_n13`：M 届诚实少数失去刹车）均被查出。

**违例（N-3，§1.3 的类界）。** 按文稿 m 类 = `T_stop ≤ a < maj`，`InvVoidable`（m 届里诚实多数能作废对手的叫停）在**偶数 n 的 `a = n/2`** 违例（`K8t_text_7_128` 首例 n = 8、a = 4；`K8_bft_7_128`、`K8_bft_21_385` 同）：此时诚实席也是 n/2，作废须 `≥ ⌊n/2⌋ + 1` 且 `> stopCount`，凑不齐；对手也作废不了诚实方的叫停。机制模型同样给出（`S8t_n10_a5_tie`、`S8t_n12_a6_tie`、`S8t_n20_a10_tie`、`S8t_n40_a20_tie`、`S8t_n128_a64_tie`：`InvRelease` 违例，对手的叫停站满 7 天）。m 类改按 `2a < n`、M 类自 `2a ≥ n` 起之后全部成立（`K8_strict_*`）；奇数 n 下两种定义相同（`K8_text_odd_*`）。Phase 0 的 D1 小届 n = 10 即偶数：**对手恰占 5 / 10 时其叫停作废不了**，I-30 的前提“每届至多 m 类”须读成 `2a < n`。D2 的偶数届（Phase 0 为 n = 24）同样适用，前五轮只检过奇数 n（21 / 59 / 257 / 385），所以没有暴露。

**观察。** (i) b 类（谁都签不了动作、对手也叫停不了）只在 n ≡ 0 (mod 3) 时非空且恰为 `a = n/3`（`K8o_classb`：7、10、13、20、40、128 上为空；n = 9 为 {3}、n = 12 为 {4}）；D1 的 129 席固定值下是 31…43。(ii) 诚实刹车（≥ `T_stop` 名诚实席）在 h / b / m 全域存在；在 M 类里当且仅当 `a ≤ n − T_stop`：n 不是 3 的倍数时覆盖整个 M 类，n 是 3 的倍数时 M 类最上一档（`a = T_act − 1`）没有（`K8o_brakeM`），D1 的 129 席下只到 a ≤ 85（M 类为 65…98，`K8o_brakeM_129`）。两条都不是 v8 引入的。

**机制（`CoreV8Wd`，v8 规则，逐席并入 / 离开，1 h 步长）。** n ∈ {7, 9, 10, 12, 13, 20, 40, 128} 的每个类界：h / b 届（`a = n − T_act` 与 `T_stop − 1`）`InvNoNewLever / InvBrake / InvRelease / InvOnce / InvBelow / InvNoAdvEnd / InvAdvNoStop` 穷尽成立；m 届（`a = T_stop` 与最大的 `2a < n`）前六条穷尽成立（n = 40 的 a = 19、n = 128 的 a = 63 两项 240 s 有界）；小届里的混合法定数（`hs = T_stop − 1` + 对手 1 席）v8 在全部 8 个 n 上穷尽成立、v7 规则全部违例（`S8_n*_mix_a1` / `S8n_n*_mix_a1_v7`）。共 28 项穷尽。**M 届（`a = n − T_stop`）与持平届的 `InvBrake / InvBelow / InvNoAdvEnd` 全部有界、无违例**（对手的叫停作废不了，状态空间深；6 h 步长、n = 7 也跑不完，见 R6-0“仅有界”）。逐项见 R6-7 的 `S8*` 行。

#### R6-4.2 C.2 第 18 项：D1 窗关窗与硬日落（`CoreV8D1Win`）

- **成立**：`InvD1Window`（含 `WindowLatch`）、`InvNoPostSunsetAct`、`InvGovDead`、`InvNoHonestReject`、`InvCanSign` 在高度日落早于 / 等于 / 晚于以太坊日落三种先后下穷尽成立（`D8_v8_h28_e35` 318 万、`_h35_e35` 261 万、`_h42_e35` 307 万个状态；Working 取 {6, 7, 10, 128, 129}，84 天）。带两只退出时钟与 ALIVE-2 时 `InvNoFreeze` 成立（`D8_v8_exit_h35_e35` 7 384 万个状态；`D8_v8_exit_small`：Working 恒为 10，140 天）——日落时 Working < 129：`approve / signAlive / rotate` 自 `BOOT_SUNSET_ETH` 起不可达，付款不依赖联署，已证状态停滞满 14 + 35 天时两钟都陈旧，**没有“冻结而不退出”**；可达性探针：日落前小届可签（`D8p_smallapprove`）、日落后经超龄重锚写入 129 席记录后恢复（`D8p_129aftersunset`）。
- **负控全部被查出**：可延长日落（`D8n_extend`）、日落后窗内 `act[0]` 仍可签（`D8n_postact`）、`d1Boot` 按“名单 ⊆ 创世”判（`D8n_genesis`：市场专家入 Working 的那一届即被 CRV 拒收）、固定 99（`D8n_fix99`）。
- **N-5（低，措辞）**：“高度一支与以太坊一支先到者生效”对 D1 的**动作能力**不成立：高度先到只使其后的小届记录带 `d1Boot = 0`（写不进去），**已在环内的窗内 `act[0]` 仍可签动作，直到 `BOOT_SUNSET_ETH` 或届龄 26 天**（`D8p_first_h14_e56`、`D8p_first_h28_e35` 违例，`traces/D8p_height_sunset_overhang.txt`；超出量的上界 min(`BOOT_SUNSET_ETH`, 快照 + 26 d) 由 `InvNoPostSunsetAct` 与龄限给出，`D8p_overhang_*` 三项探针写法有误、作废）。只在 NiuMeta 出块快于 6 s 时出现，上界是不可变的以太坊一支，不是安全问题；文字应改为“D1 小届的动作能力止于以太坊一支，高度一支只停新小届成形”。
- **N-6（观察，待-I 的披露）**：`d1Boot` 在**第一个 129 席届**即永久为 0——不论 CRV 是否写入过那条记录。此后 Working 回落到 < 129（特性 197 的伸缩若允许下调），NiuMeta 侧不再有合规届，D1 链 26 天后超龄且无记录可重锚（`D8p_dropstuck`：日落之前即卡死）。文稿“窗关之后 D1 名册须恒为 129 是运维前提”已含此意，但“窗关”应明确为“NiuMeta 侧首个 129 席届”，而不是“CRV 写入首条 129 席记录”。

#### R6-4.3 C.2 第 29 项：消息绑 `pkRoot`、`vetoTab` 格键（`CoreV8Root`）

v8 规则下 `InvNoCrossReplay / InvNoCrossHarm / InvVetoReach` 穷尽成立（`R8_v8`：6 席、两份名单共 4 席，338 万个状态；`R8_v8_n7`：两份名单各 7 席，有界，见 R6-7）。负控：只绑 `(k, stopSeq)` 时，共同成员为旧届项签的作废被新届项接受（`R8n_v7bind_replay`），并作废掉新届项上原因成立的诚实叫停（`R8n_v7bind_harm`）；格按 `(c, k)` 键控时旧届项的已作废格挡住新届项的诚实否决（`R8n_v7key_veto`）。`CoreV7WdSet` 加 v8 开关后的 `InvNoReplay / InvNoReplayV / InvNoInval` 回归见 R6-4.4。

#### R6-4.4 C.2 第 22、23 项：混合法定数（M2）与容忍式求值（M1）

**消息层（`CoreV8WdSet`）。** 回归：v8 开关全关时与第五轮逐值相同（`SMOKE8_v7_n5_t4` 45 911、`WS8r_v7_n5_s_count` 22 363、`WS8r_v7_n7_t4_nolag` 153 877）。候选口径 `v8s`（`WdMaj` + `Tol` + RESUME-4 (a) + 空撤回支跳过）下 `InvNoReplay / InvNoReplayV / InvNoRejoin / InvNoHarm / InvNoStaleVoid`（窗 0）`/ InvNoHoard / InvBanned / InvQuorumV8 / InvTolerant / InvNoAdvEnd` 在 N = 5（m 届与 h 届，至 5 刻）与 N = 7（至 4 刻）穷尽成立，`InvNoInval` 计数为 0（`WS8_n5_s_nolag`、`WS8_n5_t4`、`WS8_n5_t4_nolag`、`WS8_n5_h_t4`、`WS8_n5_t5_nolag`、`WS8_n7_t4_nolag`）；否决格同形（`VS8_n5_t4`）。负控被查出：v7 的结束规则（`WS8n_v7rule_advend_n5 / _n7`、`VS8n_v7rule_advend`：对手 1 席撤回即结束并封禁诚实签名人）、严格求值（`WS8n_strict_left_tol`、`WS8n_strict_noleft_tol`）。

**违例（N-1，`resume` / `voidVeto` 的“有效撤回人须非空”）。** 按 v8 文稿（`EmptyWd = "revert"`）`InvTolerant` 违例（`WS8t_text_tol_n5`，6 步，`traces/WS8t_text_emptyW_revert.txt`）：叫停集合里**没有诚实签名人**（对手自己的叫停），而诚实席手里有未过期的叫停签名（曾为真、未凑够或未被聚合）；按 RESUME-4 (a) 这些席签撤回、聚合者把它们放进 `R_w`——对手**不并入**，`R_w ∩ stopSet = ∅`，整笔回退；若聚合者不放 `R_w`，对手**并入**其中一名，它不计票，作废差一票（D1 的 m 届 A = 64 时诚实恰 65 席，一名被并入即不足过半数），仍回退。每名遗留签名人可这样用一次，与 R7-M1 同一形态。改为“同给作废支时，空的有效撤回集跳过撤回支而不回退”后成立（上段 `v8s` 各项）；它不放宽任何门限。另：不照 RESUME-4 (a)（遗留签名人不签撤回）时，容忍式本身挡不住回退（`WS8t_text_noleft_tol_n5`、`traces/WS8n_strict_leftover_revert.txt` 同形）——(a) 是成立的必要条件。

**I-49 的前提（N-4，低，措辞）。** `InvNoAdvEnd` 成立；字面的 I-49（不含“本实例尚无诚实撤回生效”）违例（`WS8o_n5_advendlit`，`traces/WS8o_advend_literal.txt`）：原因已为假、部分诚实撤回已提交后，对手自撤使 `wdCount > stopCount`，结束并封禁尚未撤回的诚实签名人。那些人的撤回签名此时本也可被任何人提交，后果相同，不是新能力；I-49 应加这一前提。

**真实规模（`CoreV8Wd`，1 h 步长）。**

- **回归（诚实法定数 `hs ≥ T_stop`）**：v7 规则的 8 项与第五轮逐值相同（`W8r_v7_n129_a{1,43,44,64}_vl{1,6}`：486 / 486 / 1 188 / 9 623 / 2 274 / 19 239 …）；v8 规则下同配置及时延 23 h、逐席并入 / 离开、D2 的 n = 21 / 59 / 257 / 385 全部 `InvNoNewLever / InvBrake / InvRelease / InvOnce / InvBelow / InvNoAdvEnd / InvNoAdvEndAny` 成立（`W8_v8_*`）。v8 的状态数更大（A = 44：2 101 对 1 188），多出的是情形 (i′)“低于门限继续在期”的状态；`InvRelease` 的界不变（原因为假后至多 max(持有, 作废时延) + 1 步）。
- **混合法定数，v8 成立的范围**：`hs = 43`、对手 1 / 43 席；`hs = 30`、对手 14 / 30 席；D2 n = 21（`hs = 7`，对手 1 / 7）、n = 59（`hs = 19`，对手 1 / 19）；小届 n ∈ {7, 9, 10, 12, 13, 20, 40, 128} 的 `hs = T_stop − 1` + 对手 1 席——七条性质全部成立（`M8_v8_*`、`S8_n*_mix_a1`；`M8_v8_n129_hs43_a43_fine` 900 s 未跑完，有界）。
- **负控**：v7 规则下对手 1 席（或 14 席）撤回即结束并封禁诚实签名人（`M8n_v7_n129_hs43_a1`、`M8n_v7_n129_hs30_a14`、`M8n_v7_n21_hs7_a1`、`S8n_n*_mix_a1_v7`，8 步）。“去掉剩余者封禁”：v8 规则下 A = 67 的 M 届得到第二组不留痕实例（`T8n_v8nb_n129_a67`）；v7 规则下见 `T8n_v7nb_n129_a65_fine`。
- **边界（I-49 的残余区，如实量出）**：对手只含自己席位的撤回能结束诚实叫停 ⇔ **`hs < T_stop` 且该届对手席数 `A > hs`**（`InvNoAdvEndAny`：`hs = 43` 时 A = 43 成立、A = 44 违例；`hs = 30` 时 A = 30 成立、A = 31 违例——31 席是 b 类，自己叫停不了）。对手**不必在聚合时抢签过半**：叫停落地后它可用同一条叫停消息在 1 天窗内随时并入其余席位，再全体撤回（`wdCount = A > hs = stopCount`）。文稿“残余：对手抢签过半”应改为“该届对手席数多于集内诚实签名人数”；RESUME-4 (c) 的“提交后继续并入迟到签名”把 `hs` 推到 ≥ `T_stop` 后即免疫（诚实签名人不撤时 `stopCount ≥ T_stop`，情形 (i) 不可达）。这一区内 `M8_v8_*` 报的 `InvNoNewLever` 违例是幽灵量前提的缘故（`late` 只在原因消失时集内有诚实签名人才置位）；换成不带该限制的前提（`InvNoNewLever2`）后，`hs = 30`、对手 31 / 43 席（1 h 步长）与 `hs = 43`、对手 44（逐席）/ 64 席（6 h 步长）下六条性质穷尽成立（`M8b_v8_n129_hs30_a31 / _a43`、`M8b_v8_n129_hs43_a44_spd4_fine`、`M8b_v8_n129_hs43_a64_spd4`），其余 `M8b_*` 有界。即残余区里对手得到的只是“提前结束诚实叫停并封禁其签名人”，没有新的停付 / 退出时钟杠杆。
- **情形 (i′) 的一个新现象（N-10，低）**：诚实签名人全部撤回后，实例可以只剩不足 `T_stop` 名对手签名人而继续在期（只要撤回人累计不多于剩余）。h / b / m 届里它由同届作废在作废时延内结束（`InvRelease` 成立，但**须走作废支**，不能只靠撤回）；M 届里作废不了，对手由此“承接”一次诚实叫停：A = 87（M 类）、`hs = 42` 时得到第二组“宽限内撤回、不留痕”的实例（`M8_v8_n129_hs42_a87`：`InvNoTraceless` 违例，5 步，`traces/M8_inherit_second_traceless.txt`），v7 下同配置只有一组。每组仍须烧掉不少于该实例诚实撤回人数的对手席，量级不变（约 `⌊A / (T_stop − 1)⌋` 对 `⌊A / T_stop⌋`）；I-49“每届至多一组”应限定为 `A < 2·T_stop − 1` 或改写为按席数计。

#### R6-4.5 C.2 第 24、25 项：RESUME-1 持有时长与 RESUME-3 的 11 h

- **第 25 项**：v8 规则下“先起”变体在作废时延 11 h、原因 1 h 时不留痕（`W8r_v8_n129_a44_vl11_cm1`、`W8r_v8_n129_a64_vl11_cm1`），12 h 违例（`W8rn_v8_n129_a44_vl12_cm1`，与第五轮同）。**口径订正**：附录 C.2 写“时延 ≤ 11 h 时任何时长的诚实原因不留痕”不成立——原因长到 3 h 即留痕（`W8r_v8_n129_a44_vl11_cm3` 违例）；成立的是 L-3 的原式：不留痕 ⇔ 原因时长 + 2 × 作废时延 < 24 h（先起），11 h 只是“再大则连最短的原因也留痕”的界。`min(11 h, 42 h / S)` 与 I-30 的供给率条件的数值关系见 `stats8.out`（S ≤ 3 时乘积 ≤ 0.39，S ≥ 4 时 0.5）。
- **第 24 项**：见 N-2。

#### R6-4.6 C.2 第 19 项：日落后入金按现值（`CoreV8Tier`）

`InvSunsetCurrent`、`InvSunsetFixed`、`TierMonotone8`、`InvTierDeterministic`、`InvOpenKofM`、`InvRunoffExitReachable`、`InvNoOneWay`、`InvNoG2Single` 在缩小常量（4 窗取 3、`n̂` 与 `F̂` 各取 2 集、日落第 6 天）下穷尽成立（`T8_base` 328 万个状态、`T8_skip1` 184 万、`T8_live`、`T8_live262`）；多片与出块快于 6 s 的两项在 900 s 内未跑完、无违例（`T8_multi`、`T8_fastchain`，**有界**）。负控被查出：v7 写法（`T8n_v7_g1latch`，7 步，`traces/T8n_v7_g1latch_deposit_after_sunset.txt`：日落当窗达成 G1，其时 `n̂` 已回落到 20，入金闸仍开）、不查 `F̂`（`T8n_noF`）、可写日落（`T8n_govextend`）、档位回退（`T8n_degradeback`）。v7 开关下各项不变量与第五轮同样成立（`T8r_v7_base`；状态数多出的 2 万个来自两个新幽灵位，幽灵冻结后的逐值回归为 `T8r_v7_base_exact`）。

**措辞（N-7，低）。** §4.6.6 §7.3 写“日落后不再有任何按冷启动额度入金的路径”。按 v8 的视图，日落后尚未到 G1 的 `Cold` 片只要现值 `n̂ ≥ 262 ∧ F̂ = 0` 即恢复入金（`T8p_colddep` 可达），适用的仍是 `tier < G2` 的 `Q / D / I / S`（此时 `Q = Q_CEIL`）。这与 §7.1 表一致，与上句字面不一致；建议改为“日落后不再有按‘基金会可单方见证 / n̂ < 262’的条件入金的路径”。

#### R6-4.7 C.2 第 20、21 项：`liftBoot` 片数自核与换库在途拒入金（`CoreV8Vault`）

- 第 20 项：`InvLiftNeedsShards`（解除天花板 ⇒ 当时 `shardCount ≥ 2` 且距 `ADD` 提案 ≥ 21 天）、`InvNoLiftForged`（单片、D1 未失守、锚登记任意谎报 `bridgeFinalAll`：`liftBoot` 不可达、`tvlCap` 不动、入金 ≤ 初始上限）、`InvBootDepositCap`、`BootLatched` 穷尽成立（`U8_forged_single`、`U8_fullcapture`、`U8_honest_multi`）；全域俘获时可达且最早在第 21 天（`U8p_fullcapture_lift`；C.4 第 44 项的“约 28 天翻倍”= 21 + 7 成立）。负控：`liftBoot` 不核片数时伪造 PV 在单片下当天解除天花板（`U8n_liftnocheck_forged / _ceiling`）。
- 第 21 项：`InvNoDepositPendingHot`、`InvNoPublicPeriodLoss` 成立（同上三项）；去掉 G2b 时公开换库期内的新入金进入恶意热库（`U8n_noG2b_dep / _loss`，`traces/U8n_noG2b_public_period_loss.txt`）。模型不含 `R(d)` 速率（恶意热库“取走”= 全额），与 `Quota` 的合成只在“入金同时受 `tvlCap` 与 G2b 约束”一层（`InvBootDepositCap ∧ InvNoDepositPendingHot`）。

#### R6-4.8 C.2 第 26、27 项：重钉龄判定与 4 格

**第 26 项（`CoreV8BA`）。** 带重钉的合成运行在 v8 判定（提案时旧状态龄 ≤ 18 d、执行时 ≤ 39 d）下 `InvUnbondM`（界 42，即首条成熟所依据的旧状态龄 ≤ 41 d；取 41 亦成立，`S8o_repin_unb41`）与其余 10 条合成不变量、`InvNoAutoRecover` 穷尽成立（`S8_repin` 17 294 个状态；只保留执行判定亦成立，`S8_repin_execonly`）；`InvAnchorAge` 不变。负控：去掉龄判定即违例（`S8n_repin_noage`：旧状态龄 ≥ 42 d；`S8n_repin_v7bound` 复现第五轮 `S7_repin`；`B8n_repin_at20_noage`）。第五轮“≤ 26 天提案可恢复”在关掉判定时逐值复现（`B8r_v7_repin_at26`，87 个状态）；重钉关闭时合成回归与第五轮相同（`S8r_halt45_wl2` 130 089）。
**边界（N-8，低）。** 模型一天步长下，提案步看到的旧状态龄 = 停滞天数 + 1，时间锁在提案后第 22 步才可执行：停滞第 16 天提案（龄 17）恰在龄 39 执行成功，第 17、18 天提案（龄 18、19）执行时龄 40、41 被拒、随后退出（`B8_repin_at10 / at15 / at16` 成立，`at17 / at18 / at19` 退出；执行每拖一天界前移一天：`B8_repin_at15_lag1` 成立、`_lag2` 退出，第 9 天提案拖 8 天即退出 `B8_repin_at9_lag8`）。**提案上限 18 d + 时间锁 21 d = 执行上限 39 d，第 18 天的提案没有任何执行余量**（连续时间下须在时间锁满的同一刻落块）；C.4 第 42 项“第 16 天提案余 2 天”在连续时间成立、按天取整后余 0–1 天。建议把提案上限写成 ≤ 16 d（或执行上限 41 d、仍 < 43 d），并在 REPIN-1 写明“不晚于旧状态龄 9 天提出第二份”。

**第 27 项（`CoreV8Repin2`）。** 结果见 R6-7 的 `P8*` 行与 R6-5 的 N-9。

#### R6-4.9 C.2 第 28、30、31 项

- **第 28 项（`CoreV8Dw`）**：v8（(g) 与热库单笔都读 L3 写进 PV-3 的 `D_w`）下 `InvNoCapExceeded`、`InvLeafPayable` 穷尽成立（`X8_v8`，`n̂` ∈ {20, 116, 231, 232}）。负控：v7 取值下“满额封存 + 成熟前 `n̂` 由 232 降到 231”即 `capExceeded`（`X8n_v7_cap`，3 步：封存 10 = 2 × 5，成熟时 `2 × max(49, 49) / 10 = 9.8`）；出金叶在付款时超过当时的 `S`（`X8n_v7_leaf`）；连续两条诚实条目被判越界（`X8o_v7_cascade`）。单独的“`C > Q` 付款下降沿”在本模型的整数单位下不触发（`X8n_v7_edge` 成立：封存量按 `⌊2D⌋` 取整后留有余量），它与 `n̂` 下降叠加时才出现——金额取整是本模型的抽象，实数下降沿未检。
- **第 30 项（`CoreV8Adv`）**：升序逐条下 `InvNoLostWindow` 成立（`A8_asc_adv2`：每次至多 2 条、8 窗；`A8_asc_adv8`：12 窗）；只取最大时两条条目先后成熟而其间无人调用，前一窗记 0（`A8n_max`，6 步）。
- **第 31 项**：`Q7_breach_dep` 的配置在本轮重跑（`Q8_breach_dep`，26 532 个状态，与第五轮相同）：`InvBootDepositCap / InvBootOutflowRate / InvBootPerCkpt / InvDrainCapacity / InvNHatSmoothing` 成立；`Q8o_breach_dep_loss / _lossq` 仍违例——按 v8 的披露口径这是**正面陈述**（累计损失不以攻破时余额或 `Q(n̂)` 为界），不是违例。v8 的 G2b 与 `D_w` 不在 `Quota` 模块的抽象之内（该模块封存与判定同步、无换库），两者分别在 `Vault`、`Dw` 上检；三者没有合成进一个模型。

#### R6-4.10 C.1：主模型（`CoreV8`，开关 `MixEnd`）与 `lists/C4b.txt`

- **回归（`MixEnd = FALSE` = I-49 前提成立时的 v8 = 第五轮主模型）**：含诚实叫停的五项与第五轮逐值相同（`R8_J7q_m_hon1` 3 350 个状态 / `liveAge` ≤ 2、`R8_J7q_m_hon2` 8 458 / 2、`R8_J7q_m_coop_hon1` 233 510 / 2、`R8_J7_m_hon1` 6 762 / 10、`R8_J7_m_coopr_hon1` 120 294 / 10）。
- **v7 的 R7-M2 杠杆在主模型里的量级（`MixEnd = TRUE`）**：对手链上的诚实叫停可被对手撤回结束时，`liveAge` 的上界由 2 升到 10（`M8x_J7q_m_hon1`、`M8x_J7q_m_coop_hon1`：穷尽，`InvStall / InvNoExit / InvConfirm*` 仍成立），两次诚实叫停时超过 10（`M8x_J7q_m_hon2`：`InvLive10` 违例，14 步）；不带“当日落地”取整的两项不变（`M8x_J7_m_hon1`、`M8x_J7_m_coopr_hon1`：`liveAge` ≤ 10，状态数同回归）。即：v8 的多数条件在 I-49 前提成立时把这一项收回到 2；在残余区（`hs < T_stop ∧ A > hs`）它与 v7 相同。含 M 届的 `M8x_J7_hM_hon1 / R8_J7_hM_hon1` 300 s 未跑完（有界，最大停滞 37、`liveAge` 35，无违例）。
- **`lists/C4b.txt` 16 项**（配置照抄；每项 150 s；v7 基线 = `MixEnd = FALSE`）：这 16 项全部 `hon = 0`，没有诚实叫停，`MixEnd` 不可达，v8 开关不改变状态图（R6-2 (5)）——**跑完的 3 项以两种开关各跑一遍，状态数与上界逐值相同**：

  | 运行 | 结果 | 不同状态数（基线 / `_mix`） | 最大停滞 / `liveAge` |
  |---|---|---|---|
  | `G2_E3b_ms4_halt_advalive` | 成立（穷尽） | 407 / 407 | 0 / 1 |
  | `G2_B05s4_ad4_M_b2` | 成立（穷尽） | 424 578 / 424 578 | 55 / 35 |
  | `G2_M05s4n_ms4_M_d1_recap0` | `InvStall` 违例（**预期**：这是第二轮 F-1 的负控在 4 片下的版本，`alive3recap = 0` 即去掉 ALIVE-3 上界；三片版 `G2_M05n_*_recap0` 第二轮已违例） | 465 186 / 444 247（均为违例时的计数） | 55 / 35 |

  其余 13 项 150 s 内未跑完、无违例，**仍是有界**（深度与已见上界见 R6-7：`G2_M04_ms2_M_d1` 第 83 层 / 停滞 45；`G2_M05b_ms3_M_d2` 66 / 54；`G2_M09_ms3_hmM_d1` 64 / 54；`P_A10_MH_halt` 34 / 29；`G2_K2_ms3_M_shardexit_stop` 67 / 54；`G2_E4_ms2_A_halt_shardexit` 20 / 11；`G2_E6b_ms3_M_halt_advalive` 27 / 17；`P_B05_ad3_M_b4` 15 / 13；`G4_W1_M_coop` 27 / 16；`G4_W4w_M_coop_duty` 27；`G2_M05a_ms3_A_d1` 28 / 18；`G2_E1_ms3_A_halt_shardexit` 20 / 10；`P_A05_maj_d1d2` 36 / 24）。它们在第二轮以来从未穷尽（当时 8–29 分钟未完），本轮的短上限只给出深度。**“C.1 中触及 `resume` 的回归”因此是：含诚实叫停的小配置闭合（上两条），M / A 届的大配置有界。**
- **未列入清单的 6 项**：主模型的 4 项结果见 R6-7（`G4_W1w_M_coop_nowd`、`G2_E1x_ms3_A_halt_shardexit_reach`、`G2_E1n_ms3_A_halt_alive2global`、`L03_live_L21_free`）；依赖第二轮脚本的 3 项（`V4_2_live_b0_coop`、`Q7_LQ_D2`、`Q2_Q_D1_serve`）与 `noalive` 约简的机检精化未做（R6-6）。

#### R6-4.11 C.3：第五轮仅有界项

逐项结果见 R6-7（`WS8_n7_t5_nolag`、`WS8_n9_t4_nolag`、`WS8_n5_inst3_t5`；`W8n_V6hash_n129_a64_h1_vl1_fine`、`W8_v8_n129_a64_h1_vl1_fine / _vl6_fine`；`J7_*`、`G2_M01c_hm_rr`、`RM_C12_*`、`G4_M_coop_*_am`、`P_A11_cap_A_halt`；`L30_D2_d2`；`T8_k7m10_n2`、`T8_k5m7_n3`、`Q8_base`、`Q8n_flooralways_dep`；`S8_lucky3_tb2`；`V8_WD_*_fine`），摘要见 R6-0 的“仅有界”一段。第 40、41 项未做。

### R6-5 发现与建议

没有盗取、多付、改去向类问题。下列各条按“是否影响不可变 CRV 的冻结”排序。

#### N-1（中；CRV `resume` / `voidVeto` 的条件；**冻结前须裁定**）“有效撤回人须非空”使容忍式求值在一类情形下仍可被抢跑打回

- **违例**：`WS8t_text_tol_n5`（`InvTolerant`，6 步；`traces/WS8t_text_emptyW_revert.txt`）。轨迹：原因曾为真，三名诚实席签了叫停消息但未落地 → 原因转假 → 对手用自己的法定数开出叫停（集合里没有诚实席）→ 诚实席按 RESUME-1 签作废，按 RESUME-4 (a)“签过叫停者也签撤回”签撤回 → 聚合者照 (a) 提交 `resume(W = 三名遗留签名人, V = 三名)`：`R_w ∩ stopSet = ∅`，按 §4.5.3“须 `R′_w ≠ ∅`”整笔回退，而只给作废支的那一笔此刻本可成功。
- **为什么是 R7-M1 的同一问题**：聚合者不放 `W` 时，对手抢先把一名遗留签名人并入（`stop` 在期并入只要 `|S| ≥ T_stop`，可重用集内签名），该席不计票、`stopCount` 加一，D1 的 m 届 A = 64 时诚实恰 65 席，差一票回退；聚合者放 `W` 时对手不并入，空集回退。对手还可在两笔之间替遗留签名人提交其撤回（撤回签名是公开的），使后一笔的 `R′_w` 变空。每名遗留签名人可用一次（D1 至多约 41 次、每次一个 10 分钟签名格）。
- **改法（一处条件，不放宽任何门限）**：`resume` / `voidVeto` 在**同给作废支**时，`R_w ∩ stopSet = ∅` 不回退而是跳过撤回支，按作废支求值；只给撤回支且有效集为空时仍回退。模型口径 `v8s` 下 `InvTolerant` 与其余消息层性质在 N = 5（至 5 刻）、N = 7（至 4 刻）穷尽成立（`WS8_n5_*`、`WS8_n7_t4_nolag`、`VS8_n5_t4`）。
- **须裁定**：是否改 §4.5.3 / §4.10 的这一处（建议改；属“补可达性”，与 v8 其它 CRV 改动同类）。

#### N-2（中；TLA-5 L-1 的 v8 处置不完整；`InvNoStaleVoid`；**须裁定**，若取合约改法则影响冻结）RESUME-1 的持有时长不关闭“对手先起 + 诚实并入同一实例”形态

- **违例**：附录 C.2 第 24 项要求“残余只在‘假读数 ≥ 持有且随后 1 h 内复真’时出现”。带持有时长的六个配置（持有 1 / 2 刻 × 假读数最长 1 / 2 / 3 刻）**全部**违例（`WS8h_hold*_blip*`；`traces/WS8h_hold2_advstart_stalevoid.txt`，7 步，m 届 3 诚实 + 2 对手）：
  1. 原因为假；对手用自己的法定数开出叫停（实例 `stopSeq = 1`，“从未为真”，按 v8 不加持有）；
  2. 诚实席按 RESUME-1 签作废（每 10 分钟一格、1 h 窗）；
  3. 原因转真；诚实席签叫停——`stop` 在期并入，**并入的是同一个实例**（`stopSeq` 不变）；
  4. 对手撤回自己的签名人（离开后可计入作废），连同第 2 步里**尚在窗内**的诚实作废签名提交 `resume(W, V)`：有效作废人 = 对手席 + 持有旧作废签名的诚实席，`> stopCount ∧ ≥ 过半数`，实例作废——**原因为真，诚实签名人全部封禁**。
- **真实规模**：D1 的 m 届 A ∈ [44, 64]：对手自撤后集内只剩诚实签名人（≥ 44），作废需 `≥ 65 ∧ > stopCount`，对手 A 席 + `65 − A` 份（1…21 份）不超过 1 h 的诚实作废签名即够——对手自己的假叫停在期时，全体诚实席都在签作废，这些签名总是有的。所以**任何 m 届都可以**：代价是该届对手的叫停组被封禁（每届一次）；条件是“原因在对手的饵实例在期内由假转真”，对可被诱发的原因是对手可择时的。后果：一次原因成立的诚实叫停被作废、其签名人在该届封禁（该届诚实方多半凑不出第二组），刹车须由另一届 / 另一域接手。它不改变资金去向；破的是 `InvNoStaleVoid`（C.1 第 1 项）与“m 届作废不了诚实叫停”这一读法。
- **与 L-1 的关系**：L-1 记录的残余是“诚实叫停期间一次短暂的假读数”；本条是它的“先起”形态，不需要任何假读数，v8 对“从未为真”的实例不加持有，持有时长对它无效；即使对每个实例都加持有，原因久为假（常态）时签名照样签出、并在原因转真后的 1 h 内有效（`WS8g_holdall2_free_all`）。只限于“起始时原因为真”的实例时，持有时长确实起作用（`InvNoStaleVoidH`：见下表）。
- **三种形态与候选改法（N = 5 小模型，作废窗 1 刻；逐项见 R6-7 的 `WS8h_* / WS8g_*` 行）**：

  | 口径 | 假读数 ≤ 持有时长 | 假读数 > 持有时长 / 不限 |
  |---|---|---|
  | 只看“起始时原因为真”的实例（L-1 描述的形态；`InvNoStaleVoidH`） | 成立（`WS8g_hold2_blip1_H`、`_blip2_H`、`WS8g_hold1_blip1_H`）；无持有时违例（`WS8g_nohold_blip1_H`） | 违例（`WS8g_hold2_blip3_H`、`WS8g_hold1_blip2_H`）= 文稿所述残余 |
  | 全部实例，v8 文稿（从未为真的实例不加持有） | **违例**（`WS8h_hold2_blip1`、`WS8g_hold2_blip1_all`）：(α) 对手先起 + 诚实新签叫停并入 | 违例（`WS8g_hold2_free_all`） |
  | 全部实例，持有对每个实例都加（`HoldAll`） | 成立（`WS8g_holdall2_blip1_all`、`WS8g_none_holdall2_blip2_i2`） | 违例（`WS8g_holdall2_free_all`）：原因久为假（常态）时持有形同虚设 |
  | (A) 节点规则“有诚实作废签名在窗内时不签叫停” | 成立（`WS8g_sign_hold2_blip1_i1 / _i2`、`WS8g_sign_holdall2_blip2_i2`） | 未单列（见下行，同形违例） |
  | (B) 合约：`stop` 分“新实例”型与绑 `stopSeq` 的“并入”型 + 节点规则“无诚实作废签名在窗内才签并入型” | 成立（`WS8g_bind_hold2_blip1_i1 / _i2`、`WS8g_bind_holdall2_blip2_i2`） | 违例（`WS8g_bind_hold2_blip2_i2`、`_blip3_i2`、`_free_i1`、`WS8g_bind_holdall2_blip3_i2`）：(β) 见下 |

  - **(β) 迟落地**（`traces/WS8g_late_landed_honest_stop_stalevoid.txt`）：诚实席在原因为真时签出的叫停签名 1 天内有效；对手等原因转假后才把它们提交上链，开出一个“实例期间从未为真”的诚实实例——按 v8 的 RESUME-1 不加持有，诚实席立刻签撤回 / 作废；原因在 1 h 内再转真即成陈旧作废。它绕开了持有时长，也不被 (B) 挡住（“新实例”型签名正是用来开实例的）。
  - 结论：**没有一个被检的口径能在“原因任意变化”下给出 `InvNoStaleVoid`**；能做到的是把残余统一成一种形态——“某实例上的诚实作废签名签出后 1 h 内原因由假转真，且那时实例里有、或还能被并入 / 开出诚实签名人”。持有时长只对“假读数短于持有”有效，而且必须对**每个**实例都加才有效（v8 对“从未为真”的实例豁免，恰好留下 (α)）；加了之后纯攻击者叫停的作废时延多一个持有时长（1 h），40 片下 RESUME-3 的 1.05 h 硬上限不再可达，须一并权衡。
- **候选处置**：(1) 最小改动（只动节点规则）：RESUME-1 的持有对每个实例都加 + (A)；残余 = 原因连续为假 ≥ 持有时长后、在作废签名窗内转真（含常态下对手设饵等真原因的情形）。(2) 另加 (B)（不可变 CRV 的 `stop` 消息多一个字段，**冻结前须定**）：再去掉“转真后新签的叫停被并入饵实例”一支，残余只剩 (β) 与假读数 ≥ 持有。(3) 不改，披露：m 届对手每届一次，可在自己的假叫停在期且原因恰转真时作废掉一次诚实叫停并封禁其签名人；I-14b / `InvNoStaleVoid` 的前提改写为“任一实例上的诚实作废签名签出后 `VOID_ISSUE_WINDOW` 内原因不由假转真”。
- **须裁定**：(1) / (2) / (3)。无论取哪一个，附录 C.2 第 24 项按原表述**不成立**（“纯攻击者叫停不加持有时 RESUME-3 余量不变”与“残余只在假读数 ≥ 持有时出现”不能同时成立），应改写。

#### N-3（中低；§1.3 的类界、I-30 的前提；订正）偶数 n 时 `a = n/2` 不是 m 类

见 R6-4.1。`T_stop ≤ a < ⌊n/2⌋ + 1` 在偶数 n 时含 `a = n/2`，而此时双方都作废不了对方的叫停（`K8t_text_7_128`；机制 `S8t_n*_tie`）。建议 §1.3 把 m 类写成 `T_stop ≤ a ∧ 2a < n`、M 类写成 `2a ≥ n ∧ a < T_act`，I-30 / §11.2 的“届内少数”一律读成严格少于半数；Phase 0 的 D1 小届（n = 10）与 D2 创世届（n = 24）都是偶数，披露里“对手占一届一半即可使叫停作废不了”应明写。合约条件本身不需要改。

#### N-4（低；I-49 的措辞）前提应含“本实例尚无诚实撤回生效”

见 R6-4.4（`WS8o_n5_advendlit`）。

#### N-5（低；§4.5.3 说明 15 / §4.6.6 §7.3 的措辞）“先到者生效”对 D1 小届的动作能力只指以太坊一支

见 R6-4.2（`D8p_first_*`、`D8p_overhang_*`）。

#### N-6（观察；并入待-I）`d1Boot` 在 NiuMeta 侧首个 129 席届永久翻转，其后 Working 回落即卡死 D1 链

见 R6-4.2（`D8p_dropstuck`，`traces/D8p_129_then_drop_stuck.txt`）。须由特性 197 的口径回答“Working 达 129 后能否回落”；若能，日落之前就可能出现“治理、存活联署、名册双判入金全停”，恢复条件是重回 129 并经超龄重锚（21 天）。

#### N-7（低；§4.6.6 §7.3 的措辞）日落后 `Cold` 片按现值恢复入金，仍在冷启动额度制度下

见 R6-4.6（`T8p_colddep`）。

#### N-8（低；§4.6 第 13 条 (b) 的两个常量）重钉提案上限 18 d 与执行上限 39 d 之间没有余量

见 R6-4.8（`B8_repin_at16 … at19`、`B8_repin_at15_lag1 / lag2`）。

#### N-9（中；§4.6 第 13 条 (b) 的 4 格；I-30 口径内的对手；须裁定披露或改法）4 格只把“挡掉重钉所需的被作废否决次数”从 3–4 次提到 5–6 次

- **机检（`CoreV8Repin2`，天步长，提案在旧状态龄第 2 / 9 / 16 天）**：否决组在被作废前可同时否决全部待生效提案，所以格数不改变“每组挡 72 h + 作废时延”，只把须被挡住的跨度从一份的执行窗（9–10 天）拉长到三份的并集（第 23–39 天，17 天）。单格：3 组（作废晚 1 天）或 4 组（作废当天）即过期（`P8n_slot1_vb3_vl1`、`P8n_slot1_vb4_vl0`；单格下每周一份的提案还会无格可用，`P8_slot1_vb3_vl0`）。4 格：作废当天时 5 组成立、6 组落空（`P8_slot4_vb5_vl0` / `_vb6_vl0`）；作废晚 1 天时 4 组成立、5 组落空（`P8_slot4_vb4_vl1` / `_vb5_vl1`）。“只装更晚的钉”“每周一份总有空格”成立（`InvLaterPin`、`PinMonotone`、`InvSlotFree`；负控 `P8n_anyinstall`）。
- **供给**：I-30 的基准对手是“每届至多 m 类”，m 届按周入环、每届一次否决、发出龄限 26 天——一条链每周供给 1 组、同时可用约 4 组。模型里：自停滞起从零累积（库存上限 4、每周 1 组）且作废当天完成时恰不足（`P8w_chain1_vl0` 成立）；作废晚 1 天（`P8w_chain1_vl1`）、或停滞开始时库存已满（`P8w_chain1_vb4_vl0`）、或两条链（单片的 D1 + D2，`P8w_chain2_vl0 / _vl1`）时重钉落空，随后只能等退出线。即：**一个在某条链每届都占到叫停门限的少数派，就在门槛上；两条链则足够**。
- **建议**：(1) 披露——§4.6 第 13 条 (b)“可容忍的否决次数”按并集写（5–6 次），并写明“每届 m 类的少数派可使定向重钉落空”；(2) 或改法二选一交 ES-D4：重钉提案的 `VOID_DELAY` 只在该提案首次被否决时计一次；或把执行上限从“旧状态龄 39 d”改为按“提案时刻 + 30 d”与“旧状态龄 41 d”取小（多 2 天、并与 N-8 一并解决），使 4 格并集再长一组。两者都只动可换的锚登记。

#### N-10（低；情形 (i′) 的后果与 I-49 的残余区）

见 R6-4.4：(a) I-49 的残余区是“`hs < T_stop` 且该届对手席数 `A > hs`”，对手可在落地后并入、不必抢签；(b) 诚实签名人全撤后实例可只剩不足 `T_stop` 名对手签名人而在期，M 届由此多得一组不留痕实例（`M8_v8_n129_hs42_a87`）。建议改 §4.5.3 说明 12 的“残余”与“不放松承重性质”两段的措辞；RESUME-4 (b) 已覆盖“撤回后不会结束时同签作废”，不需要改合约。

### R6-6 局限、未闭合与操作记录

**局限（除 R6-0 所列有界项外）**

- 消息层仍只在 N = 5 / 7 的小界内穷尽；类计数模型把“诚实签名人同进同出”“`seq` 绑定下收集不被清零”作为前提，两层之间不是机检过的精化。混合法定数在类计数模型里是“`HS` 名诚实席 + 对手自选的补足席”，诚实方在落地后继续并入迟到签名（RESUME-4 (c)）没有建模——它只会使 `hs` 增大、离开 `A > hs` 的残余区。
- `voidVeto` 的 v8 同形（`wd > count`、容忍式）只在消息层的否决格口径（`VS8_*`）上检过；类计数的 `CoreV7VetoWd` 没有加 v8 开关，`V8_WD_*` 两项是第五轮规则的延长运行。
- D1 窗模型只有一条链、不含 D2 与叫停 / 否决；“日落时 Working < 129 ⇒ 治理不可达”是合约可达性结论，不含“热库同时损坏”的组合（§6.6 的永久锁死是文稿已披露的组合）。
- `Tier` 用缩小窗数；`Vault` 不含 `R(d)`；`Dw` 金额取整；`Repin` 假设诚实方当天执行、否决组可同时否决全部待生效提案（对对手最有利的读法）、组的供给按“每链每周一届”线性给出；`BA` 一天步长使时间锁多计一步（N-8 的界因此偏保守一天）。
- 主模型的 `MixEnd` 是类型层的近似：不带签名计数，`TRUE` 时任何对手链上的诚实叫停都可被对手结束（v7 的 1 席杠杆 / v8 的残余区 `A > hs`），`FALSE` 即 I-49 前提成立。附录 C.1 的“v8 开关回归”在 `hon = 0` 的 16 项上按构造不改变状态图（R6-2 (5)）。
- 未做：附录 C.3 第 40 项（`CoreV7LQ` 与 `CoreV7BA` 的合成）、第 41 项（按片情形的“越过栅栏到退出”）、`noalive` 约简的机检精化、未列入清单 6 项中依赖第二轮脚本的 3 项（`V4_2_live_b0_coop`、`Q7_LQ_D2`、`Q2_Q_D1_serve`：第二轮的运行脚本线程数与本轮上限不同，未移植）、附录 C.5 的观察项与 Apalache。L-2（`issuedAt` 取整与端到端时延）仍只有分析。

**操作记录**

- 运行条件：全程一把运行锁（`run8.sh` 的 `flock`）+ 一把队列锁（`runlist.sh`），任一时刻一个 JVM；8 个工作线程钉在核 8–15、`nice 15`、`-Xmx6g` + 堆外 6 GiB、`ParallelGCThreads = 2`；单次上限 7 200 s（`run8.sh` 内截断），各清单另设更短的上限。等待一律 `tail --pid`（`waitq.sh` / `waitl.sh`），没有轮询循环。清单一经启动不再修改，改动另起新文件；`gen8.sh` 把模块复制进运行目录。
- `lists/01_p1.sh`：29 项全部在解析期失败（生成的 MC 模块缺 `EXTENDS TLC`、区间常量须用 `<-`），无结果；`gen8.sh` 在无任何实例运行时修正，改由 `lists/01b_p1.sh` 重跑。
- `lists/02_p1.sh`：`K8_text_odd_7_128` 解析失败（约束变量与模块变量同名），由 `lists/07_fix.sh` 重跑。
- `lists/04_p2.sh`：`P8*` 12 项因 `CoreV8Repin.tla` 一处运算符优先级错误在第一步抛异常，无结果；改 `CoreV8Repin2.tla`，由 `lists/09_repin.sh` 重跑。`T8r_v7_base` 的状态数比第五轮多 19 964 个（两个新幽灵位），幽灵冻结后的逐值回归见 `T8r_v7_base_exact`。
- `lists/03_p1.sh`：`T8n_v7nb_n129_a65` 不带逐席离开，查不出它要查的负控（900 s 有界、无违例，**不算负控**），由 `lists/11_fix2.sh` 的 `_fine` 版代替；`M8_v8_n129_hs44_a65`、`M8_v8_n129_hs43_a65` 各运行 300 s 后按 PID 停止（1 h 步长的 M 届运行，同配置的 6 h 步长运行在 `lists/11_fix2.sh`），结果行是有界结果、不是超时。混合法定数里 `A > hs` 的三项报 `InvNoNewLever` 违例，原因是幽灵量 `late` 只在“原因消失时集内有诚实签名人”时置位；`lists/12_mix2.sh` 用不带该限制的前提（`CoreV8Wd2` 的 `InvNoNewLever2`）重跑。小届系列里 n = 40 / 128 的运行 240 s 后、M 届与持平届的运行 40 s 后按 PID 停止（后者换 6 h 步长的 `lists/13_smallM.sh`，该清单跑了两项仍不收敛，随即整份停掉）；`lists/11_fix2.sh`、`12_mix2.sh` 的运行 200 s 后按 PID 停止。凡按 PID 停止的运行在 `results.log` 各有一条 `NOTE`（`M8b_v8_n59_hs19_a29` 的那条重复写了两次），其结果行写作“NOT FINISHED”，都是有界结果。
- `lists/07_fix.sh`：`D8p_overhang_25`、`D8_overhang_26`、`D8_overhang_sunE` 三项探针读的是晚一步的见证位，结果作废。`lists/09_repin.sh`：`P8_slot4_one_order` 作废（执行者可空转的模型假象）；`P8w_chain1_early` 的第 0 天提案在模型里不发生，实为“第 7、14 天提案”。
- `lists/14_hold3.sh` 不经队列锁、只经运行锁启动（与持队列锁的长清单逐项交错，仍是任一时刻一个 JVM）。
- `lists/05_c1.sh`、`lists/06_c3.sh`：在两者都**尚未开始**时按 PID 停掉等待中的链，换成上限更短的 `05b_c1.sh` / `06b_c3.sh`（排队时间）；无任何运行被中断。
- 本轮只写 `〈模型目录〉/v8/**` 与本 README；未改设计稿、未改仓库、未派子代理。

### R6-7 全部运行一览（由 `results.log` 生成；同名运行取最后一次）

| 运行 | 模块 | 结果 | 不同状态数 | 深度 | 用时 | 追踪量 |
|---|---|---|---|---|---|---|
| `SMOKE8_v7_n5_t4` | CoreV8WdSet | 成立（穷尽） | 45911 | 18 | 9 s |  |
| `SMOKE8_v8s_n5_t4` | CoreV8WdSet | 成立（穷尽） | 56099 | 19 | 10 s |  |
| `SMOKE8_W_v7` | CoreV8Wd | 成立（穷尽） | 1188 | 194 | 3 s | blk=169 hold=1 |
| `SMOKE8_W_v7_fine` | CoreV8Wd | 成立（穷尽） | 13206 | 197 | 44 s | blk=169 hold=1 |
| `SMOKE8_W_v8` | CoreV8Wd | 成立（穷尽） | 2101 | 195 | 5 s | blk=169 hold=1 |
| `SMOKE8_W_v8_fine` | CoreV8Wd | 成立（穷尽） | 15061 | 197 | 121 s | blk=169 hold=1 |
| `SMOKE8_W_mix_v7` | CoreV8Wd | 违例 InvNoAdvEnd | 22 | 7 | 3 s | hold=1 |
| `SMOKE8_W_mix_v8` | CoreV8Wd | 成立（穷尽） | 974 | 194 | 9 s | blk=169 hold=1 |
| `K8n_fix99_n10` | CoreV8Class | 违例 InvThresholds | - | (progress) | 1 s |  |
| `K8n_half_n10` | CoreV8Class | 违例 InvVoidable | - | (progress) | 2 s |  |
| `K8n_half_n13` | CoreV8Class | 违例 InvBrakeReachM3 | - | (progress) | 2 s |  |
| `K8_bft_7_128` | CoreV8Class | 违例 InvVoidable | - | (progress) | 2 s |  |
| `K8_bft_21_385` | CoreV8Class | 违例 InvVoidable | - | (progress) | 2 s |  |
| `K8_d1_129` | CoreV8Class | 成立（穷尽） | 130 | 1 | 2 s |  |
| `K8o_brakeM` | CoreV8Class | 违例 InvBrakeReachM | - | (progress) | 2 s |  |
| `K8o_brakeM_129` | CoreV8Class | 违例 InvBrakeReachM | - | (progress) | 2 s |  |
| `K8o_classb` | CoreV8Class | 成立（穷尽） | 224 | 1 | 2 s |  |
| `D8n_extend` | CoreV8D1Win | 违例 InvD1Window | 22 | 4 | 2 s |  |
| `D8n_postact` | CoreV8D1Win | 违例 InvNoPostSunsetAct | 6639 | 38 | 2 s |  |
| `D8n_genesis` | CoreV8D1Win | 违例 InvNoHonestReject | 97 | 13 | 2 s |  |
| `D8n_fix99` | CoreV8D1Win | 违例 InvCanSign | - | (progress) | 2 s |  |
| `D8_v8_h28_e35` | CoreV8D1Win | 成立（穷尽） | 3179990 | 91 | 9 s |  |
| `D8_v8_h35_e35` | CoreV8D1Win | 成立（穷尽） | 2611200 | 89 | 9 s |  |
| `D8_v8_h42_e35` | CoreV8D1Win | 成立（穷尽） | 3071334 | 89 | 9 s |  |
| `D8_v8_exit_h35_e35` | CoreV8D1Win | 成立（穷尽） | 73839846 | 105 | 97 s |  |
| `D8_v8_exit_small` | CoreV8D1Win | 成立（穷尽） | 6530572 | 145 | 13 s |  |
| `D8p_first_h28_e35` | CoreV8D1Win | 违例 ProbeFirstBranch | 550 | 32 | 2 s |  |
| `D8p_first_h14_e56` | CoreV8D1Win | 违例 ProbeFirstBranch | 100 | 18 | 2 s |  |
| `D8p_first_h42_e35` | CoreV8D1Win | 成立（穷尽） | 186222 | 89 | 6 s |  |
| `D8p_smallapprove` | CoreV8D1Win | 违例 ProbeNoSmallApprove | 19 | 9 | 2 s |  |
| `D8p_129aftersunset` | CoreV8D1Win | 违例 ProbeNo129AfterSunset | 1404 | 39 | 2 s |  |
| `D8p_dropstuck` | CoreV8D1Win | 违例 ProbeNoDropStuck | 3569 | 38 | 3 s |  |
| `R8n_v7bind_replay` | CoreV8Root | 违例 InvNoCrossReplay | 14025 | 4 | 2 s |  |
| `R8n_v7bind_harm` | CoreV8Root | 违例 InvNoCrossHarm | 14065 | 4 | 4 s |  |
| `R8n_v7key_veto` | CoreV8Root | 违例 InvVetoReach | 296 | 2 | 2 s |  |
| `R8_v8` | CoreV8Root | 成立（穷尽） | 3381654 | 16 | 92 s |  |
| `R8_v8_n7` | CoreV8Root | **有界**（未跑完，无违例） | - | 7(progress) | 601 s |  |
| `K8t_text_7_128` | CoreV8Class2 | 违例 InvVoidable | - | (progress) | 2 s |  |
| `K8_text_odd_7_128` | CoreV8Class2 | 成立（穷尽） | 4148 | 1 | 3 s |  |
| `K8_strict_7_128` | CoreV8Class2 | 成立（穷尽） | 8357 | 1 | 2 s |  |
| `K8_strict_21_385` | CoreV8Class2 | 成立（穷尽） | 74460 | 1 | 5 s |  |
| `K8_strict_d1_129` | CoreV8Class2 | 成立（穷尽） | 130 | 1 | 2 s |  |
| `WS8r_v7_n5_s_count` | CoreV8WdSet | 成立（穷尽） | 22363 | 17 | 7 s |  |
| `WS8r_v7_n7_t4_nolag` | CoreV8WdSet | 成立（穷尽） | 153877 | 18 | 121 s |  |
| `WS8n_v7rule_advend_n5` | CoreV8WdSet | 违例 InvNoAdvEnd | 195 | 6 | 2 s |  |
| `WS8n_v7rule_advend_n7` | CoreV8WdSet | 违例 InvNoAdvEnd | 268 | 6 | 3 s |  |
| `WS8n_strict_left_tol` | CoreV8WdSet | 违例 InvTolerant | 207 | 6 | 2 s |  |
| `WS8n_strict_noleft_tol` | CoreV8WdSet | 违例 InvTolerant | 1587 | 8 | 3 s |  |
| `WS8t_text_tol_n5` | CoreV8WdSet | 违例 InvTolerant | 993 | 7 | 3 s |  |
| `WS8t_text_noleft_tol_n5` | CoreV8WdSet | 违例 InvTolerant | 1739 | 8 | 3 s |  |
| `WS8_n5_s_nolag` | CoreV8WdSet | 成立（穷尽） | 26387 | 18 | 7 s |  |
| `WS8_n5_t4` | CoreV8WdSet | 成立（穷尽） | 56099 | 19 | 10 s |  |
| `WS8_n5_t4_nolag` | CoreV8WdSet | 成立（穷尽） | 85476 | 20 | 12 s |  |
| `WS8_n5_h_t4` | CoreV8WdSet | 成立（穷尽） | 45157 | 20 | 11 s |  |
| `WS8_n5_t4_text` | CoreV8WdSet | 成立（穷尽） | 85476 | 20 | 11 s |  |
| `WS8o_n5_advendlit` | CoreV8WdSet | 违例 InvNoAdvEndLit | 3077 | 8 | 3 s |  |
| `WS8_n5_t5_nolag` | CoreV8WdSet | 成立（穷尽） | 160566 | 21 | 20 s |  |
| `WS8_n7_t4_nolag` | CoreV8WdSet | 成立（穷尽） | 239903 | 20 | 133 s |  |
| `VS8_n5_t4` | CoreV8WdSet | 成立（穷尽） | 82292 | 16 | 15 s |  |
| `VS8n_v7rule_advend` | CoreV8WdSet | 违例 InvNoAdvEnd | 234 | 6 | 2 s |  |
| `WS8h_nohold_blip1` | CoreV8WdSet | 违例 InvNoStaleVoid | 2810 | 9 | 3 s |  |
| `WS8h_hold2_blip1` | CoreV8WdSet | 违例 InvNoStaleVoid | 4132 | 10 | 4 s |  |
| `WS8h_hold2_blip2` | CoreV8WdSet | 违例 InvNoStaleVoid | 3032 | 9 | 3 s |  |
| `WS8h_hold2_blip3` | CoreV8WdSet | 违例 InvNoStaleVoid | 3909 | 9 | 3 s |  |
| `WS8h_hold1_blip1` | CoreV8WdSet | 违例 InvNoStaleVoid | 4228 | 10 | 3 s |  |
| `WS8h_hold1_blip2` | CoreV8WdSet | 违例 InvNoStaleVoid | 3388 | 9 | 3 s |  |
| `WS8h_hold2_free_w0` | CoreV8WdSet | 成立（穷尽） | 40726 | 17 | 9 s |  |
| `T8r_v7_base` | CoreV8Tier | 成立（穷尽） | 738106 | 18 | 86 s |  |
| `T8n_v7_g1latch` | CoreV8Tier | 违例 InvSunsetCurrent | 20329 | 7 | 3 s |  |
| `T8n_noF` | CoreV8Tier | 违例 InvSunsetCurrent | 57945 | 8 | 6 s |  |
| `T8n_govextend` | CoreV8Tier | 违例 InvSunsetFixed | 19 | 4 | 3 s |  |
| `T8n_degradeback` | CoreV8Tier | 违例 TierMonotone8 | 19858 | 7 | 4 s |  |
| `T8p_colddep` | CoreV8Tier | 违例 ProbeNoColdDepAfterSunset | 39263 | 7 | 5 s |  |
| `T8p_g1` | CoreV8Tier | 违例 ProbeNoG1 | 6287 | 6 | 3 s |  |
| `T8_base` | CoreV8Tier | 成立（穷尽） | 3281908 | 19 | 596 s |  |
| `T8_multi` | CoreV8Tier | **有界**（未跑完，无违例） | 3719360 | 12(progress) | 901 s |  |
| `T8_skip1` | CoreV8Tier | 成立（穷尽） | 1843669 | 19 | 261 s |  |
| `T8_live` | CoreV8Tier | 成立（穷尽） | 43 | 12 | 2 s |  |
| `T8_live262` | CoreV8Tier | 成立（穷尽） | 2041 | 17 | 3 s |  |
| `T8_fastchain` | CoreV8Tier | **有界**（未跑完，无违例） | 2774184 | 10(progress) | 901 s |  |
| `U8n_liftnocheck_forged` | CoreV8Vault | 违例 InvLiftNeedsShards | 54 | 6 | 2 s |  |
| `U8n_liftnocheck_ceiling` | CoreV8Vault | 违例 InvNoLiftForged | 55 | 6 | 2 s |  |
| `U8n_noG2b_dep` | CoreV8Vault | 违例 InvNoDepositPendingHot | 74 | 6 | 2 s |  |
| `U8n_noG2b_loss` | CoreV8Vault | 违例 InvNoPublicPeriodLoss | 35963 | 27 | 2 s |  |
| `U8_forged_single` | CoreV8Vault | 成立（穷尽） | 8442 | 56 | 3 s |  |
| `U8_fullcapture` | CoreV8Vault | 成立（穷尽） | 21597828 | 67 | 23 s |  |
| `U8_honest_multi` | CoreV8Vault | 成立（穷尽） | 21449766 | 67 | 23 s |  |
| `U8p_fullcapture_lift` | CoreV8Vault | 违例 ProbeNoLift | 31409 | 28 | 2 s |  |
| `U8p_badhot` | CoreV8Vault | 违例 ProbeNoBadHot | 27875 | 27 | 3 s |  |
| `A8n_max` | CoreV8Adv | 违例 InvNoLostWindow | 50 | 6 | 2 s |  |
| `A8_asc_adv2` | CoreV8Adv | 成立（穷尽） | 10581 | 17 | 2 s |  |
| `A8_asc_adv8` | CoreV8Adv | 成立（穷尽） | 531965 | 25 | 7 s |  |
| `X8n_v7_cap` | CoreV8Dw | 违例 InvNoCapExceeded | 27 | 6 | 2 s |  |
| `X8n_v7_leaf` | CoreV8Dw | 违例 InvLeafPayable | 100 | 7 | 2 s |  |
| `X8n_v7_edge` | CoreV8Dw | 成立（穷尽） | 21 | 17 | 2 s |  |
| `X8o_v7_cascade` | CoreV8Dw | 违例 InvNoCascade2 | 896 | 7 | 3 s |  |
| `X8_v8` | CoreV8Dw | 成立（穷尽） | 10724 | 11 | 3 s |  |
| `P8n_slot1_vb3_vl1` | CoreV8Repin2 | 违例 InvRepinLands | 2049 | 42 | 2 s |  |
| `P8_slot1_vb3_vl0` | CoreV8Repin2 | 违例 InvSlotFree | 66 | 10 | 3 s |  |
| `P8n_slot1_vb4_vl0` | CoreV8Repin2 | 违例 InvRepinLands | 2669 | 42 | 2 s |  |
| `P8n_anyinstall` | CoreV8Repin2 | 违例 InvLaterPin | 2066 | 32 | 2 s |  |
| `P8_slot4_vb3_vl0` | CoreV8Repin2 | 成立（穷尽） | 18068 | 42 | 3 s |  |
| `P8_slot4_vb5_vl0` | CoreV8Repin2 | 成立（穷尽） | 49364 | 42 | 5 s |  |
| `P8_slot4_vb6_vl0` | CoreV8Repin2 | 违例 InvRepinLands | 48252 | 41 | 3 s |  |
| `P8_slot4_vb4_vl1` | CoreV8Repin2 | 成立（穷尽） | 30718 | 42 | 5 s |  |
| `P8_slot4_vb5_vl1` | CoreV8Repin2 | 违例 InvRepinLands | 34005 | 41 | 3 s |  |
| `P8_slot4_one_order` | CoreV8Repin2 | 违例 InvRepinLands | 89374 | 41 | 4 s |  |
| `P8w_chain1_vl0` | CoreV8Repin2 | 成立（穷尽） | 28959 | 42 | 5 s |  |
| `P8w_chain1_vl1` | CoreV8Repin2 | 违例 InvRepinLands | 18535 | 41 | 3 s |  |
| `P8w_chain2_vl0` | CoreV8Repin2 | 违例 InvRepinLands | 53082 | 41 | 4 s |  |
| `P8w_chain1_early` | CoreV8Repin2 | 违例 InvRepinLands | 5793 | 41 | 3 s |  |
| `B8r_v7_repin_at26` | CoreV8BA | 成立（穷尽） | 87 | 87 | 2 s | pv=49 anch=49 stall=48 |
| `S8n_repin_noage` | CoreV8BA | 违例 InvUnbondM | 2912 | 45 | 3 s | pv=45 anch=44 |
| `S8n_repin_v7bound` | CoreV8BA | 违例 InvUnbondM | 911 | 36 | 2 s | pv=36 anch=35 |
| `S8_repin` | CoreV8BA | 成立（穷尽） | 17294 | 116 | 3 s | pv=60 anch=39 |
| `S8o_repin_unb41` | CoreV8BA | 成立（穷尽） | 17294 | 116 | 3 s | pv=60 anch=39 |
| `S8_repin_execonly` | CoreV8BA | 成立（穷尽） | 30395 | 116 | 6 s | pv=60 anch=39 |
| `B8_repin_at17` | CoreV8BA | 违例 InvNoExit | 50 | 50 | 2 s | pv=49 stall=48 |
| `B8_repin_at18` | CoreV8BA | 违例 InvNoExit | 50 | 50 | 3 s | pv=49 stall=48 |
| `B8_repin_at19` | CoreV8BA | 违例 InvNoExit | 50 | 50 | 2 s | pv=49 stall=48 |
| `B8_repin_at18_lag1` | CoreV8BA | 违例 InvNoExit | 50 | 50 | 3 s | pv=49 stall=48 |
| `B8_repin_at16_lag2` | CoreV8BA | 违例 InvNoExit | 89 | 77 | 2 s | pv=49 anch=39 stall=48 |
| `B8_repin_at16_lag3` | CoreV8BA | 违例 InvNoExit | 90 | 77 | 2 s | pv=49 anch=39 stall=48 |
| `S8r_halt45_wl2` | CoreV8BA | 成立（穷尽） | 130089 | 68 | 7 s | pv=60 anch=30 rec=27 stall=47 |
| `Q8_breach_dep` | CoreV7Quota | 成立（穷尽） | 26532 | 36 | 33 s |  |
| `Q8o_breach_dep_loss` | CoreV7Quota | 违例 InvLossBound | 43 | 4 | 2 s |  |
| `Q8o_breach_dep_lossq` | CoreV7Quota | 违例 InvLossQuota | 7158 | 14 | 9 s |  |
| `M8n_v7_n129_hs43_a1` | CoreV8Wd | 违例 InvNoAdvEnd | 24 | 8 | 2 s | hold=1 |
| `M8n_v7_n129_hs30_a14` | CoreV8Wd | 违例 InvNoAdvEnd | 24 | 8 | 3 s | hold=1 |
| `M8n_v7_n21_hs7_a1` | CoreV8Wd | 违例 InvNoAdvEnd | 24 | 8 | 2 s | hold=1 |
| `T8n_v7nb_n129_a65` | CoreV8Wd | **有界**（未跑完，无违例） | 1479623 | 196(progress) | 902 s | blk=173 hold=4 |
| `T8n_v8nb_n129_a67` | CoreV8Wd | 违例 InvNoTraceless | 160 | 6 | 3 s | hold=4 |
| `M8_v8_n129_hs43_a1` | CoreV8Wd | 成立（穷尽） | 974 | 194 | 10 s | blk=169 hold=1 |
| `M8_v8_n129_hs43_a43` | CoreV8Wd | 成立（穷尽） | 2237 | 194 | 30 s | blk=169 hold=1 |
| `M8_v8_n129_hs43_a1_fine` | CoreV8Wd | 成立（穷尽） | 974 | 195 | 12 s | blk=169 hold=1 |
| `M8_v8_n129_hs43_a43_fine` | CoreV8Wd | **有界**（未跑完，无违例） | 23609 | 25(progress) | 902 s | hold=1 |
| `M8_v8_n129_hs43_a44` | CoreV8Wd | 违例 InvNoNewLever | 30276 | 29 | 203 s | blk=1 hold=1 |
| `M8o_v8_n129_hs43_a44_any` | CoreV8Wd | 违例 InvNoAdvEndAny | 84 | 19 | 3 s | hold=1 |
| `M8_v8_n129_hs43_a64` | CoreV8Wd | **有界**（未跑完，无违例） | 72961 | 25(progress) | 902 s | hold=1 |
| `M8_v8_n129_hs30_a14` | CoreV8Wd | 成立（穷尽） | 974 | 194 | 10 s | blk=169 hold=1 |
| `M8_v8_n129_hs30_a30` | CoreV8Wd | 成立（穷尽） | 2237 | 196 | 29 s | blk=169 hold=1 |
| `M8_v8_n129_hs30_a31` | CoreV8Wd | 违例 InvNoNewLever | 2236 | 195 | 30 s | blk=169 hold=1 |
| `M8o_v8_n129_hs30_a31_any` | CoreV8Wd | 违例 InvNoAdvEndAny | 44 | 9 | 3 s | hold=1 |
| `M8_v8_n129_hs30_a43` | CoreV8Wd | 违例 InvNoNewLever | 2234 | 194 | 30 s | blk=169 hold=1 |
| `M8_v8_n129_hs44_a65` | CoreV8Wd | **有界**（未跑完，无违例） | 83269 | 27(progress) | 302 s | blk=4 hold=4 |
| `M8_v8_n129_hs43_a65` | CoreV8Wd | **有界**（未跑完，无违例） | 28463 | 18(progress) | 302 s | hold=4 |
| `M8_v8_n129_hs42_a87` | CoreV8Wd | 违例 InvNoTraceless | 257 | 9 | 4 s | hold=4 |
| `T8_v8_n129_a88_tl2` | CoreV8Wd | **有界**（未跑完，无违例） | 33195 | 21(progress) | 302 s | hold=4 |
| `T8o_v8_n129_a88_tl1` | CoreV8Wd | 违例 InvNoTraceless | 144 | 7 | 3 s | hold=4 |
| `T8_v8_n129_a65_fine` | CoreV8Wd | **有界**（未跑完，无违例） | 105224 | 17(progress) | 902 s | blk=14 hold=4 |
| `M8_v8_n21_hs7_a1` | CoreV8Wd | 成立（穷尽） | 974 | 196 | 12 s | blk=169 hold=1 |
| `M8_v8_n21_hs7_a7` | CoreV8Wd | 成立（穷尽） | 12467 | 194 | 444 s | blk=169 hold=1 |
| `M8_v8_n21_hs7_a10` | CoreV8Wd | **有界**（未跑完，无违例） | 35346 | 15(progress) | 902 s | hold=1 |
| `M8_v8_n59_hs19_a1` | CoreV8Wd | 成立（穷尽） | 974 | 194 | 10 s | blk=169 hold=1 |
| `M8_v8_n59_hs19_a19` | CoreV8Wd | 成立（穷尽） | 2237 | 195 | 31 s | blk=169 hold=1 |
| `M8_v8_n59_hs19_a29` | CoreV8Wd | **有界**（未跑完，无违例） | 32289 | 22(progress) | 422 s | hold=1 |
| `W8r_v7_n129_a1_vl1` | CoreV8Wd | 成立（穷尽） | 486 | 194 | 3 s | blk=169 hold=1 |
| `W8_v8_n129_a1_vl1` | CoreV8Wd | 成立（穷尽） | 486 | 194 | 3 s | blk=169 hold=1 |
| `W8r_v7_n129_a1_vl6` | CoreV8Wd | 成立（穷尽） | 486 | 193 | 3 s | blk=169 hold=1 |
| `W8_v8_n129_a1_vl6` | CoreV8Wd | 成立（穷尽） | 486 | 193 | 4 s | blk=169 hold=1 |
| `W8r_v7_n129_a43_vl1` | CoreV8Wd | 成立（穷尽） | 486 | 194 | 2 s | blk=169 hold=1 |
| `W8_v8_n129_a43_vl1` | CoreV8Wd | 成立（穷尽） | 486 | 194 | 4 s | blk=169 hold=1 |
| `W8r_v7_n129_a43_vl6` | CoreV8Wd | 成立（穷尽） | 486 | 193 | 3 s | blk=169 hold=1 |
| `W8_v8_n129_a43_vl6` | CoreV8Wd | 成立（穷尽） | 486 | 193 | 3 s | blk=169 hold=1 |
| `W8r_v7_n129_a44_vl1` | CoreV8Wd | 成立（穷尽） | 1188 | 194 | 3 s | blk=169 hold=1 |
| `W8_v8_n129_a44_vl1` | CoreV8Wd | 成立（穷尽） | 2101 | 195 | 6 s | blk=169 hold=1 |
| `W8r_v7_n129_a44_vl6` | CoreV8Wd | 成立（穷尽） | 9623 | 198 | 6 s | blk=174 hold=6 |
| `W8_v8_n129_a44_vl6` | CoreV8Wd | 成立（穷尽） | 12476 | 198 | 18 s | blk=174 hold=6 |
| `W8r_v7_n129_a64_vl1` | CoreV8Wd | 成立（穷尽） | 2274 | 195 | 5 s | blk=169 hold=1 |
| `W8_v8_n129_a64_vl1` | CoreV8Wd | 成立（穷尽） | 5343 | 196 | 22 s | blk=169 hold=1 |
| `W8r_v7_n129_a64_vl6` | CoreV8Wd | 成立（穷尽） | 19239 | 198 | 12 s | blk=174 hold=6 |
| `W8_v8_n129_a64_vl6` | CoreV8Wd | 成立（穷尽） | 32858 | 198 | 87 s | blk=174 hold=6 |
| `W8_v8_n129_a44_vl23` | CoreV8Wd | 成立（穷尽） | 95279 | 215 | 147 s | blk=191 hold=23 |
| `W8_v8_n129_a44_vl1_fine` | CoreV8Wd | 成立（穷尽） | 15061 | 197 | 120 s | blk=169 hold=1 |
| `W8_v8_n129_a64_spd4_fine` | CoreV8Wd | 成立（穷尽） | 4890 | 39 | 34 s | blk=29 hold=1 |
| `W8_v8_n21_a10_vl1` | CoreV8Wd | 成立（穷尽） | 4384 | 195 | 15 s | blk=169 hold=1 |
| `W8_v8_n59_a29_vl1` | CoreV8Wd | 成立（穷尽） | 4898 | 195 | 18 s | blk=169 hold=1 |
| `W8_v8_n257_a128_vl1` | CoreV8Wd | 成立（穷尽） | 5882 | 196 | 25 s | blk=169 hold=1 |
| `W8_v8_n385_a192_vl1` | CoreV8Wd | 成立（穷尽） | 5935 | 195 | 25 s | blk=169 hold=1 |
| `W8_v8_n21_a10_spd4_fine` | CoreV8Wd | 成立（穷尽） | 1966 | 37 | 16 s | blk=29 hold=1 |
| `W8r_v8_n129_a44_vl11_cm1` | CoreV8Wd | 成立（穷尽） | 2142 | 24 | 8 s | hold=11 |
| `W8rn_v8_n129_a44_vl12_cm1` | CoreV8Wd | 违例 InvNoNewLever | 2615 | 25 | 11 s | hold=12 |
| `W8r_v8_n129_a64_vl11_cm1` | CoreV8Wd | 成立（穷尽） | 10691 | 24 | 38 s | hold=11 |
| `W8r_v8_n129_a44_vl11_cm3` | CoreV8Wd | 违例 InvNoNewLever | 3030 | 25 | 12 s | hold=11 |
| `S8_n7_a2_hb` | CoreV8Wd | 成立（穷尽） | 800 | 194 | 5 s | blk=169 hold=1 |
| `S8_n7_a3_m` | CoreV8Wd | 成立（穷尽） | 3289 | 195 | 14 s | blk=169 hold=1 |
| `S8_n7_a4_M` | CoreV8Wd | **有界**（未跑完，无违例） | 30613 | 23(progress) | 281 s | hold=4 |
| `S8_n7_mix_a1` | CoreV8Wd | 成立（穷尽） | 974 | 194 | 12 s | blk=169 hold=1 |
| `S8n_n7_mix_a1_v7` | CoreV8Wd | 违例 InvNoAdvEnd | 22 | 7 | 3 s | hold=1 |
| `S8_n9_a2_hb` | CoreV8Wd | 成立（穷尽） | 800 | 194 | 5 s | blk=169 hold=1 |
| `S8_n9_a3_hb` | CoreV8Wd | 成立（穷尽） | 1154 | 194 | 8 s | blk=169 hold=1 |
| `S8_n9_a4_m` | CoreV8Wd | 成立（穷尽） | 3793 | 195 | 19 s | blk=169 hold=1 |
| `S8_n9_a5_M` | CoreV8Wd | **有界**（未跑完，无违例） | 20888 | 20(progress) | 201 s | hold=4 |
| `S8_n9_mix_a1` | CoreV8Wd | 成立（穷尽） | 974 | 194 | 12 s | blk=169 hold=1 |
| `S8n_n9_mix_a1_v7` | CoreV8Wd | 违例 InvNoAdvEnd | 22 | 7 | 3 s | hold=1 |
| `S8_n10_a3_hb` | CoreV8Wd | 成立（穷尽） | 1154 | 194 | 7 s | blk=169 hold=1 |
| `S8_n10_a4_m` | CoreV8Wd | 成立（穷尽） | 3793 | 195 | 19 s | blk=169 hold=1 |
| `S8t_n10_a5_tie` | CoreV8Wd | 违例 InvRelease | 49 | 5 | 3 s | hold=2 |
| `S8_n10_a5_tie_brake` | CoreV8Wd | **有界**（未跑完，无违例） | 20453 | 21(progress) | 202 s | hold=4 |
| `S8_n10_a6_M` | CoreV8Wd | **有界**（未跑完，无违例） | 19836 | 17(progress) | 202 s | hold=4 |
| `S8_n10_mix_a1` | CoreV8Wd | 成立（穷尽） | 974 | 194 | 12 s | blk=169 hold=1 |
| `S8n_n10_mix_a1_v7` | CoreV8Wd | 违例 InvNoAdvEnd | 22 | 7 | 3 s | hold=1 |
| `S8_n12_a3_hb` | CoreV8Wd | 成立（穷尽） | 1154 | 194 | 7 s | blk=169 hold=1 |
| `S8_n12_a4_hb` | CoreV8Wd | 成立（穷尽） | 1544 | 194 | 11 s | blk=169 hold=1 |
| `S8_n12_a5_m` | CoreV8Wd | 成立（穷尽） | 4323 | 195 | 23 s | blk=169 hold=1 |
| `S8t_n12_a6_tie` | CoreV8Wd | 违例 InvRelease | 46 | 5 | 4 s | hold=2 |
| `S8_n12_a6_tie_brake` | CoreV8Wd | **有界**（未跑完，无违例） | 20079 | 20(progress) | 202 s | hold=4 |
| `S8_n12_a7_M` | CoreV8Wd | **有界**（未跑完，无违例） | 18935 | 16(progress) | 202 s | hold=4 |
| `S8_n12_mix_a1` | CoreV8Wd | 成立（穷尽） | 974 | 194 | 13 s | blk=169 hold=1 |
| `S8n_n12_mix_a1_v7` | CoreV8Wd | 违例 InvNoAdvEnd | 22 | 7 | 2 s | hold=1 |
| `S8_n13_a4_hb` | CoreV8Wd | 成立（穷尽） | 1544 | 194 | 11 s | blk=169 hold=1 |
| `S8_n13_a5_m` | CoreV8Wd | 成立（穷尽） | 4323 | 195 | 23 s | blk=169 hold=1 |
| `S8_n13_a6_m` | CoreV8Wd | 成立（穷尽） | 7900 | 195 | 64 s | blk=169 hold=1 |
| `S8_n13_a8_M` | CoreV8Wd | **有界**（未跑完，无违例） | 488 | 6(progress) | 42 s | hold=4 |
| `S8_n13_mix_a1` | CoreV8Wd | 成立（穷尽） | 974 | 195 | 12 s | blk=169 hold=1 |
| `S8n_n13_mix_a1_v7` | CoreV8Wd | 违例 InvNoAdvEnd | 22 | 7 | 3 s | hold=1 |
| `S8_n20_a6_hb` | CoreV8Wd | 成立（穷尽） | 2416 | 194 | 17 s | blk=169 hold=1 |
| `S8_n20_a7_m` | CoreV8Wd | 成立（穷尽） | 5448 | 195 | 34 s | blk=169 hold=1 |
| `S8_n20_a9_m` | CoreV8Wd | 成立（穷尽） | 13658 | 195 | 133 s | blk=169 hold=1 |
| `S8t_n20_a10_tie` | CoreV8Wd | 违例 InvRelease | 63 | 5 | 3 s | hold=2 |
| `S8_n20_a10_tie_brake` | CoreV8Wd | **有界**（未跑完，无违例） | 11962 | 13(progress) | 128 s | hold=4 |
| `S8_n20_a13_M` | CoreV8Wd | **有界**（未跑完，无违例） | 509 | 6(progress) | 42 s | hold=4 |
| `S8_n20_mix_a1` | CoreV8Wd | 成立（穷尽） | 974 | 194 | 12 s | blk=169 hold=1 |
| `S8n_n20_mix_a1_v7` | CoreV8Wd | 违例 InvNoAdvEnd | 22 | 7 | 3 s | hold=1 |
| `S8_n40_a13_hb` | CoreV8Wd | 成立（穷尽） | 6014 | 194 | 55 s | blk=169 hold=1 |
| `S8_n40_a14_m` | CoreV8Wd | 成立（穷尽） | 9648 | 195 | 77 s | blk=169 hold=1 |
| `S8_n40_a19_m` | CoreV8Wd | **有界**（未跑完，无违例） | 11911 | 20(progress) | 242 s | hold=1 |
| `S8t_n40_a20_tie` | CoreV8Wd | 违例 InvRelease | 65 | 5 | 4 s | hold=2 |
| `S8_n40_a20_tie_brake` | CoreV8Wd | **有界**（未跑完，无违例） | 499 | 6(progress) | 64 s | hold=4 |
| `S8_n40_a26_M` | CoreV8Wd | **有界**（未跑完，无违例） | 511 | 6(progress) | 42 s | hold=4 |
| `S8_n40_mix_a1` | CoreV8Wd | 成立（穷尽） | 974 | 196 | 12 s | blk=169 hold=1 |
| `S8n_n40_mix_a1_v7` | CoreV8Wd | 违例 InvNoAdvEnd | 22 | 7 | 3 s | hold=1 |
| `S8_n128_a42_hb` | CoreV8Wd | 成立（穷尽） | 11580 | 197 | 98 s | blk=169 hold=1 |
| `S8_n128_a43_m` | CoreV8Wd | 成立（穷尽） | 15061 | 197 | 123 s | blk=169 hold=1 |
| `S8_n128_a63_m` | CoreV8Wd | **有界**（未跑完，无违例） | 13799 | 15(progress) | 242 s | hold=1 |
| `S8t_n128_a64_tie` | CoreV8Wd | 违例 InvRelease | 63 | 5 | 4 s | hold=2 |
| `S8_n128_a64_tie_brake` | CoreV8Wd | **有界**（未跑完，无违例） | 519 | 6(progress) | 42 s | hold=4 |
| `S8_n128_a85_M` | CoreV8Wd | **有界**（未跑完，无违例） | 546 | 6(progress) | 41 s | hold=4 |
| `S8_n128_mix_a1` | CoreV8Wd | 成立（穷尽） | 974 | 194 | 13 s | blk=169 hold=1 |
| `S8n_n128_mix_a1_v7` | CoreV8Wd | 违例 InvNoAdvEnd | 22 | 7 | 2 s | hold=1 |
| `K8_text_odd_21_385` | CoreV8Class2 | 成立（穷尽） | 37332 | 1 | 3 s |  |
| `D8p_overhang_25` | CoreV8D1Win | 违例 ProbeX | 3906 | 43 | 2 s |  |
| `D8_overhang_26` | CoreV8D1Win | 违例 ProbeX | 4889 | 44 | 2 s |  |
| `D8_overhang_sunE` | CoreV8D1Win | 违例 ProbeX | 959 | 33 | 3 s |  |
| `P8w_chain1_vb4_vl0` | CoreV8Repin2 | 违例 InvRepinLands | 41080 | 41 | 3 s |  |
| `P8w_chain2_vl1` | CoreV8Repin2 | 违例 InvRepinLands | 44993 | 41 | 4 s |  |
| `P8p_nopin` | CoreV8Repin2 | 违例 ProbeNoPin | 907 | 24 | 2 s |  |
| `T8r_v7_base_exact` | CoreV8TierR | 成立（穷尽） | 718142 | 18 | 70 s |  |
| `B8_repin_at10` | CoreV8BA | 成立（穷尽） | 71 | 71 | 3 s | pv=33 anch=33 stall=32 |
| `B8_repin_at15` | CoreV8BA | 成立（穷尽） | 76 | 76 | 2 s | pv=38 anch=38 stall=37 |
| `B8_repin_at16` | CoreV8BA | 成立（穷尽） | 77 | 77 | 2 s | pv=39 anch=39 stall=38 |
| `B8_repin_at15_lag1` | CoreV8BA | 成立（穷尽） | 78 | 76 | 3 s | pv=39 anch=39 stall=38 |
| `B8_repin_at15_lag2` | CoreV8BA | 违例 InvNoExit | 89 | 76 | 2 s | pv=49 anch=39 stall=48 |
| `B8_repin_at9_lag8` | CoreV8BA | 违例 InvNoExit | 95 | 70 | 3 s | pv=49 anch=39 stall=48 |
| `B8n_repin_at20_noage` | CoreV8BA | 违例 InvUnbondM | 44 | 44 | 2 s | pv=43 anch=43 stall=42 |
| `T8n_v7nb_n129_a65_fine` | CoreV8Wd | 违例 InvNoTraceless | 124 | 6 | 3 s | blk=2 hold=4 |
| `T8n_v8nb_n129_a67_spd4` | CoreV8Wd | 违例 InvNoTraceless | 171 | 7 | 3 s | blk=3 hold=4 |
| `T8_v8_n129_a67_spd4` | CoreV8Wd | **有界**（未跑完，无违例） | 74089 | 37(progress) | 201 s | blk=32 hold=4 |
| `T8_v8_n129_a87_spd4` | CoreV8Wd | 违例 InvNoTraceless | 250 | 8 | 4 s | blk=2 hold=4 |
| `T8_v8_n129_a88_spd4_tl2` | CoreV8Wd | **有界**（未跑完，无违例） | 57656 | 20(progress) | 201 s | blk=16 hold=4 |
| `T8o_v8_n129_a88_spd4_tl1` | CoreV8Wd | 违例 InvNoTraceless | 158 | 7 | 4 s | blk=3 hold=4 |
| `M8b_v8_n129_hs43_a44` | CoreV8Wd2 | **有界**（未跑完，无违例） | 26180 | 29(progress) | 202 s | blk=1 hold=1 |
| `M8b_v8_n129_hs30_a31` | CoreV8Wd2 | 成立（穷尽） | 2568 | 195 | 27 s | blk=169 hold=1 |
| `M8b_v8_n129_hs30_a43` | CoreV8Wd2 | 成立（穷尽） | 2568 | 195 | 27 s | blk=169 hold=1 |
| `M8b_v8_n129_hs43_a64_spd4` | CoreV8Wd2 | 成立（穷尽） | 3515 | 36 | 22 s | blk=29 hold=1 |
| `M8b_v8_n129_hs43_a44_spd4_fine` | CoreV8Wd2 | 成立（穷尽） | 2230 | 35 | 24 s | blk=29 hold=1 |
| `M8b_v8_n21_hs7_a10` | CoreV8Wd2 | **有界**（未跑完，无违例） | 9663 | 12(progress) | 202 s | hold=1 |
| `M8b_v8_n59_hs19_a29` | CoreV8Wd2 | **有界**（未跑完，无违例） | 16685 | 19(progress) | 201 s | hold=1 |
| `M8b_v8_n10_hs3_a4` | CoreV8Wd2 | **有界**（未跑完，无违例） | 11446 | 27(progress) | 203 s | hold=1 |
| `S8q_n7_a4_M` | CoreV8Wd | **有界**（未跑完，无违例） | 30024 | 32(progress) | 201 s | blk=29 hold=4 |
| `S8q_n9_a5_M` | CoreV8Wd | **有界**（未跑完，无违例） | 18325 | 25(progress) | 181 s | blk=26 hold=4 |
| `WS8g_nohold_blip1_H` | CoreV8WdSet2 | 违例 InvNoStaleVoidH | 3469 | 9 | 4 s |  |
| `WS8g_hold2_blip1_H` | CoreV8WdSet2 | 成立（穷尽） | 10883 | 15 | 4 s |  |
| `WS8g_hold2_blip2_H` | CoreV8WdSet2 | 成立（穷尽） | 35583 | 18 | 8 s |  |
| `WS8g_hold2_blip3_H` | CoreV8WdSet2 | 违例 InvNoStaleVoidH | 10469 | 10 | 4 s |  |
| `WS8g_hold1_blip1_H` | CoreV8WdSet2 | 成立（穷尽） | 10883 | 15 | 4 s |  |
| `WS8g_hold1_blip2_H` | CoreV8WdSet2 | 违例 InvNoStaleVoidH | 4952 | 9 | 4 s |  |
| `WS8g_hold2_blip1_all` | CoreV8WdSet2 | 违例 InvNoStaleVoid | 5803 | 10 | 3 s |  |
| `WS8g_holdall2_blip1_all` | CoreV8WdSet2 | 成立（穷尽） | 10317 | 14 | 4 s |  |
| `WS8g_hold2_free_all` | CoreV8WdSet2 | 违例 InvNoStaleVoid | 4924 | 9 | 3 s |  |
| `WS8g_sign_hold2_blip1_i1` | CoreV8WdSet2 | 成立（穷尽） | 10752 | 14 | 6 s |  |
| `WS8g_sign_hold2_blip1_i2` | CoreV8WdSet2 | 成立（穷尽） | 15280 | 14 | 6 s |  |
| `WS8g_bind_hold2_blip1_i1` | CoreV8WdSet2 | 成立（穷尽） | 13519 | 15 | 6 s |  |
| `WS8g_bind_hold2_blip1_i2` | CoreV8WdSet2 | 成立（穷尽） | 17689 | 15 | 6 s |  |
| `WS8g_bind_hold2_blip2_i2` | CoreV8WdSet2 | 违例 InvNoStaleVoid | 8124 | 9 | 4 s |  |
| `WS8g_bind_hold2_blip3_i2` | CoreV8WdSet2 | 违例 InvNoStaleVoid | 6835 | 9 | 4 s |  |
| `WS8g_bind_hold2_free_i1` | CoreV8WdSet2 | 违例 InvNoStaleVoid | 4520 | 9 | 4 s |  |
| `R8_J7q_m_hon1` | CoreV8 | 成立（穷尽） | 3350 | 105 | 4 s | stall<=3 live<=2 |
| `R8_J7q_m_hon2` | CoreV8 | 成立（穷尽） | 8458 | 105 | 5 s | stall<=4 live<=2 |
| `R8_J7q_m_coop_hon1` | CoreV8 | 成立（穷尽） | 233510 | 105 | 103 s | stall<=5 live<=2 |
| `WS8g_holdall2_free_all` | CoreV8WdSet2 | 违例 InvNoStaleVoid | 7437 | 10 | 5 s |  |
| `R8_J7_m_hon1` | CoreV8 | 成立（穷尽） | 6762 | 105 | 4 s | stall<=6 live<=10 |
| `WS8g_bind_holdall2_blip2_i2` | CoreV8WdSet2 | 成立（穷尽） | 20942 | 15 | 6 s |  |
| `R8_J7_m_coopr_hon1` | CoreV8 | 成立（穷尽） | 120294 | 105 | 22 s | stall<=9 live<=10 |
| `WS8g_bind_holdall2_blip3_i2` | CoreV8WdSet2 | 违例 InvNoStaleVoid | 11324 | 10 | 5 s |  |
| `M8x_J7q_m_hon1` | CoreV8 | 成立（穷尽） | 6558 | 105 | 4 s | stall<=6 live<=10 |
| `WS8g_sign_holdall2_blip2_i2` | CoreV8WdSet2 | 成立（穷尽） | 17831 | 14 | 5 s |  |
| `M8x_J7q_m_hon2` | CoreV8 | 违例 InvLive10 | 2562 | 14 | 3 s | stall<=9 live<=10 |
| `WS8g_none_holdall2_blip2_i2` | CoreV8WdSet2 | 成立（穷尽） | 17831 | 14 | 7 s |  |
| `M8x_J7q_m_coop_hon1` | CoreV8 | 成立（穷尽） | 458697 | 105 | 141 s | stall<=9 live<=10 |
| `M8x_J7_m_hon1` | CoreV8 | 成立（穷尽） | 6762 | 105 | 3 s | stall<=6 live<=10 |
| `M8x_J7_m_coopr_hon1` | CoreV8 | 成立（穷尽） | 120294 | 105 | 23 s | stall<=9 live<=10 |
| `M8x_J7_hM_hon1` | CoreV8 | **有界**（未跑完，无违例） | 1684793 | 57(progress) | 301 s | stall<=37 live<=35 |
| `R8_J7_hM_hon1` | CoreV8 | **有界**（未跑完，无违例） | 1708223 | 57(progress) | 302 s | stall<=37 live<=35 |
| `G2_M04_ms2_M_d1` | CoreV8 | **有界**（未跑完，无违例） | 764563 | 83(progress) | 152 s | stall<=45 live<=35 |
| `G2_M05b_ms3_M_d2` | CoreV8 | **有界**（未跑完，无违例） | 536551 | 66(progress) | 152 s | stall<=54 live<=35 |
| `G2_M09_ms3_hmM_d1` | CoreV8 | **有界**（未跑完，无违例） | 575940 | 64(progress) | 151 s | stall<=54 live<=35 |
| `P_A10_MH_halt` | CoreV8 | **有界**（未跑完，无违例） | 890285 | 34(progress) | 152 s | stall<=29 live<=31 |
| `G2_K2_ms3_M_shardexit_stop` | CoreV8 | **有界**（未跑完，无违例） | 546337 | 67(progress) | 152 s | stall<=54 live<=35 |
| `G2_E4_ms2_A_halt_shardexit` | CoreV8 | **有界**（未跑完，无违例） | 363937 | 20(progress) | 152 s | stall<=11 live<=12 |
| `G2_E3b_ms4_halt_advalive` | CoreV8 | 成立（穷尽） | 407 | 63 | 3 s | stall<=0 live<=1 |
| `G2_E3b_ms4_halt_advalive_mix` | CoreV8 | 成立（穷尽） | 407 | 63 | 3 s | stall<=0 live<=1 |
| `G2_E6b_ms3_M_halt_advalive` | CoreV8 | **有界**（未跑完，无违例） | 339077 | 27(progress) | 152 s | stall<=17 live<=18 |
| `G2_B05s4_ad4_M_b2` | CoreV8 | 成立（穷尽） | 424578 | 64 | 118 s | stall<=55 live<=35 |
| `G2_B05s4_ad4_M_b2_mix` | CoreV8 | 成立（穷尽） | 424578 | 64 | 116 s | stall<=55 live<=35 |
| `P_B05_ad3_M_b4` | CoreV8 | **有界**（未跑完，无违例） | 413820 | 15(progress) | 152 s | stall<=13 live<=13 |
| `G2_M05s4n_ms4_M_d1_recap0` | CoreV8 | 违例 InvStall | 465186 | 66 | 132 s | stall<=55 live<=35 |
| `G2_M05s4n_ms4_M_d1_recap0_mix` | CoreV8 | 违例 InvStall | 444247 | 65 | 129 s | stall<=55 live<=35 |
| `G4_W1_M_coop` | CoreV8 | **有界**（未跑完，无违例） | 400510 | 27(progress) | 151 s | stall<=16 live<=17 |
| `G4_W4w_M_coop_duty` | CoreV8 | **有界**（未跑完，无违例） | 405055 | 27(progress) | 152 s | stall<=0 live<=0 |
| `G2_M05a_ms3_A_d1` | CoreV8 | **有界**（未跑完，无违例） | 214460 | 28(progress) | 152 s | stall<=18 live<=19 |
| `G2_E1_ms3_A_halt_shardexit` | CoreV8 | **有界**（未跑完，无违例） | 308197 | 20(progress) | 151 s | stall<=10 live<=11 |
| `P_A05_maj_d1d2` | CoreV8 | **有界**（未跑完，无违例） | 827996 | 36(progress) | 151 s | stall<=24 live<=25 |
| `G4_W1w_M_coop_nowd` | CoreV8 | **有界**（未跑完，无违例） | 636816 | 29(progress) | 152 s | stall<=18 live<=19 |
| `G2_E1x_ms3_A_halt_shardexit_reach` | CoreV8 | **有界**（未跑完，无违例） | 313046 | 20(progress) | 152 s | stall<=10 live<=11 |
| `G2_E1n_ms3_A_halt_alive2global` | CoreV8 | **有界**（未跑完，无违例） | 319410 | 20(progress) | 151 s | stall<=10 live<=11 |
| `L03_live_L21_free` | CoreV8 | **有界**（未跑完，无违例） | 1676 | 30(progress) | 152 s | stall<=0 live<=0 |
| `WS8_n7_t5_nolag` | CoreV8WdSet | 成立（穷尽） | 463105 | 22 | 229 s |  |
| `WS8_n9_t4_nolag` | CoreV8WdSet | **有界**（未跑完，无违例） | 15106 | 9(progress) | 241 s |  |
| `WS8_n5_inst3_t5` | CoreV8WdSet | 成立（穷尽） | 150733 | 22 | 15 s |  |
| `W8n_V6hash_n129_a64_h1_vl1_fine` | CoreV8Wd | **有界**（未跑完，无违例） | 49349 | 16(progress) | 241 s | hold=4 |
| `W8_v8_n129_a64_h1_vl1_fine` | CoreV8Wd | **有界**（未跑完，无违例） | 13892 | 15(progress) | 242 s | hold=1 |
| `W8_v8_n129_a64_h1_vl6_fine` | CoreV8Wd | **有界**（未跑完，无违例） | 22185 | 11(progress) | 241 s | hold=6 |
| `J7_M01c_rr_hon1` | CoreV8 | **有界**（未跑完，无违例） | 410673 | 31(progress) | 182 s | stall<=11 live<=10 |
| `J7q_M01c_rr_hon1` | CoreV8 | **有界**（未跑完，无违例） | 281619 | 31(progress) | 181 s | stall<=8 live<=2 |
| `J7_hmM_hon1` | CoreV8 | **有界**（未跑完，无违例） | 901302 | 48(progress) | 182 s | stall<=37 live<=35 |
| `M8x_J7_hmM_hon1` | CoreV8 | **有界**（未跑完，无违例） | 894294 | 48(progress) | 182 s | stall<=37 live<=35 |
| `G2_M01c_hm_rr` | CoreV8 | **有界**（未跑完，无违例） | 361111 | 38(progress) | 182 s | stall<=8 live<=2 |
| `RM_C12_M_coop1w_alivemax` | CoreV8 | 成立（穷尽） | 1521012 | 112 | 178 s | stall<=54 live<=35 |
| `RM_C12_M_coop1w` | CoreV8 | **有界**（未跑完，无违例） | 754278 | 58(progress) | 182 s | stall<=50 live<=35 |
| `G4_M_coop_stall_am` | CoreV8 | **有界**（未跑完，无违例） | 481705 | 30(progress) | 181 s | stall<=20 live<=21 |
| `G4_M_coop_duty_am` | CoreV8 | **有界**（未跑完，无违例） | 480225 | 30(progress) | 181 s | stall<=0 live<=0 |
| `P_A11_cap_A_halt` | CoreV8 | **有界**（未跑完，无违例） | 425117 | 21(progress) | 182 s | stall<=16 live<=18 |
| `L30_D2_d2` | CoreV7LQ | **有界**（未跑完，无违例） | 30780710 | 76(progress) | 421 s | live=70 served=74 wait=78 |
| `T8_k7m10_n2` | CoreV8Tier | **有界**（未跑完，无违例） | 7442466 | 12(progress) | 242 s |  |
| `T8_k5m7_n3` | CoreV8Tier | **有界**（未跑完，无违例） | 4069582 | 10(progress) | 242 s |  |
| `Q8_base` | CoreV7Quota | **有界**（未跑完，无违例） | 161994 | 8(progress) | 242 s |  |
| `Q8n_flooralways_dep` | CoreV7Quota | **有界**（未跑完，无违例） | 156925 | 9(progress) | 241 s |  |
| `S8_lucky3_tb2` | CoreV8BA | **有界**（未跑完，无违例） | 2162778 | 32(progress) | 302 s | pv=29 anch=28 stall=24 |
| `V8_WD_n129_a44_hv44_vl1_fine` | CoreV7VetoWd | **有界**（未跑完，无违例） | 153549 | 27(progress) | 241 s | delay=5 |
| `V8_WD_n129_a64_hv44_vl1_fine` | CoreV7VetoWd | **有界**（未跑完，无违例） | 113487 | 20(progress) | 242 s |  |

`results.log` 的 `NOTE` 行（清单替换、手动停止、作废的结果）：

- `08:17:49 NOTE lists/01_p1.sh finished`
- `08:33:22 NOTE lists/01b_p1.sh finished`
- `08:40:10 NOTE lists/02_p1.sh finished`
- `09:28:36 NOTE lists/04_p2.sh: all P8* runs died on an operator-precedence error in CoreV8Repin.tla (no result); rerun from lists/09_repin.sh with CoreV8Repin2.tla. T8r_v7_base differs from round 5 (738 106 vs 718 142 states) only by the two new ghost bits; exact regression = T8r_v7_base_exact (CoreV8TierR, ghosts frozen)`
- `09:29:47 NOTE lists/04_p2.sh finished`
- `10:26:04 NOTE M8_v8_n129_hs44_a65 stopped by PID after 300s (duplicate of a smaller-step run in lists/11_fix2.sh; its result line is a bounded result, not a timeout)`
- `10:31:07 NOTE M8_v8_n129_hs43_a65 stopped by PID after 300s (duplicate of a smaller-step run in lists/11_fix2.sh; its result line is a bounded result, not a timeout)`
- `10:36:13 NOTE T8_v8_n129_a88_tl2 stopped by PID after 300s (duplicate of a smaller-step run in lists/11_fix2.sh; its result line is a bounded result, not a timeout)`
- `10:45:59 NOTE the waiting chain lists/05_c1.sh -> lists/06_c3.sh was stopped by PID BEFORE either list started (no run of them exists); they are replaced by lists/05b_c1.sh and lists/06b_c3.sh with shorter caps (queue time)`
- `11:21:39 NOTE M8_v8_n59_hs19_a29 stopped by PID after 420s (cap-420s-queue-time; its result line is a bounded result, not a timeout)`
- `11:37:37 NOTE S8_n7_a4_M stopped by PID after 279s (cap-200s-queue-time; its result line is a bounded result, not a timeout)`
- `11:41:46 NOTE S8_n9_a5_M stopped by PID after 200s (cap-200s-queue-time; its result line is a bounded result, not a timeout)`
- `11:46:01 NOTE S8_n10_a5_tie_brake stopped by PID after 200s (cap-200s-queue-time; its result line is a bounded result, not a timeout)`
- `11:49:22 NOTE S8_n10_a6_M stopped by PID after 200s (cap-200s-queue-time; its result line is a bounded result, not a timeout)`
- `11:53:45 NOTE S8_n12_a6_tie_brake stopped by PID after 200s (cap-200s-queue-time; its result line is a bounded result, not a timeout)`
- `11:57:07 NOTE S8_n12_a7_M stopped by PID after 200s (cap-200s-queue-time; its result line is a bounded result, not a timeout)`
- `11:59:53 NOTE S8_n13_a8_M stopped by PID after 40s (does not finish at 1 h steps; 6 h-step run in lists/13_smallM.sh; its result line is a bounded result, not a timeout)`
- `12:05:40 NOTE S8_n20_a10_tie_brake stopped by PID after 125s (does not finish at 1 h steps; 6 h-step run in lists/13_smallM.sh; its result line is a bounded result, not a timeout)`
- `12:06:22 NOTE S8_n20_a13_M stopped by PID after 40s (does not finish at 1 h steps; 6 h-step run in lists/13_smallM.sh; its result line is a bounded result, not a timeout)`
- `12:06:23 NOTE S8_n20_a13_M stopped by PID after 40s (does not finish at 1 h steps; 6 h-step run in lists/13_smallM.sh; its result line is a bounded result, not a timeout)`
- `12:13:47 NOTE S8_n40_a19_m stopped by PID after 240s (cap 240 s, queue time; its result line is a bounded result, not a timeout)`
- `12:14:54 NOTE S8_n40_a20_tie_brake stopped by PID after 62s (does not finish at 1 h steps; 6 h-step run in lists/13_smallM.sh; its result line is a bounded result, not a timeout)`
- `12:15:36 NOTE S8_n40_a26_M stopped by PID after 40s (does not finish at 1 h steps; 6 h-step run in lists/13_smallM.sh; its result line is a bounded result, not a timeout)`
- `12:25:17 NOTE S8_n128_a63_m stopped by PID after 240s (cap 240 s, queue time; its result line is a bounded result, not a timeout)`
- `12:26:02 NOTE S8_n128_a64_tie_brake stopped by PID after 40s (does not finish at 1 h steps; 6 h-step run in lists/13_smallM.sh; its result line is a bounded result, not a timeout)`
- `12:26:44 NOTE S8_n128_a85_M stopped by PID after 40s (does not finish at 1 h steps; 6 h-step run in lists/13_smallM.sh; its result line is a bounded result, not a timeout)`
- `12:27:00 NOTE lists/03_p1.sh finished`
- `12:27:13 NOTE lists/07_fix.sh finished`
- `12:29:20 NOTE lists/09_repin.sh finished`
- `12:29:37 NOTE lists/10_repinage.sh finished`
- `12:30:06 NOTE D8p_overhang_25 / D8_overhang_26 / D8_overhang_sunE (lists/07_fix.sh): the probe reads the sticky witness flag 'approved' one tick late; their results are VOID (the bound min(BOOT_SUNSET_ETH, snapshot + 26 d) follows from InvNoPostSunsetAct and the age rule; existence from D8p_first_*)`
- `12:33:03 NOTE T8_v8_n129_a67_spd4 stopped by PID after 200s (cap 200 s, queue time; its result line is a bounded result, not a timeout)`
- `12:36:29 NOTE T8_v8_n129_a88_spd4_tl2 stopped by PID after 200s (cap 200 s, queue time; its result line is a bounded result, not a timeout)`
- `12:36:34 NOTE lists/11_fix2.sh finished`
- `12:39:54 NOTE M8b_v8_n129_hs43_a44 stopped by PID after 200s (cap 200 s, queue time; its result line is a bounded result, not a timeout)`
- `12:44:56 NOTE M8b_v8_n21_hs7_a10 stopped by PID after 200s (cap 200 s, queue time; its result line is a bounded result, not a timeout)`
- `12:44:56 NOTE M8b_v8_n21_hs7_a10 stopped by PID after 200s (cap 200 s, queue time; its result line is a bounded result, not a timeout)`
- `12:48:18 NOTE M8b_v8_n59_hs19_a29 stopped by PID after 200s (cap 200 s, queue time; its result line is a bounded result, not a timeout)`
- `12:48:18 NOTE M8b_v8_n59_hs19_a29 stopped by PID after 200s (cap 200 s, queue time; its result line is a bounded result, not a timeout)`
- `12:51:41 NOTE M8b_v8_n10_hs3_a4 stopped by PID after 200s (cap 200 s, queue time; its result line is a bounded result, not a timeout)`
- `12:51:41 NOTE M8b_v8_n10_hs3_a4 stopped by PID after 201s (cap 200 s, queue time; its result line is a bounded result, not a timeout)`
- `12:51:42 NOTE lists/12_mix2.sh finished`
- `12:55:02 NOTE S8q_n7_a4_M stopped by PID after 200s (cap 200 s, queue time; its result line is a bounded result, not a timeout)`
- `12:55:02 NOTE S8q_n7_a4_M stopped by PID after 200s (cap 200 s, queue time; its result line is a bounded result, not a timeout)`
- `12:58:03 NOTE lists/13_smallM.sh stopped by PID after its first two runs (S8q_n7_a4_M: 200 s, bounded; S8q_n9_a5_M: stopped, void): M / tie epochs do not finish even at 6 h steps and n = 7 (30 024 states, depth 32 in 200 s); the M-class runs of the small-n series stay BOUNDED`
- `12:59:20 NOTE lists/08_hold.sh finished`
- `13:00:38 NOTE P8_slot4_one_order (lists/09_repin.sh) is VOID: with ExecOrder = one the executor may pick a slot that is not ready and so never execute (model artifact; ExecOrder = one is meant only for the InvLaterPin control P8n_anyinstall).  P8w_chain1_early: the proposal day 0 never occurs in the model (first step is day 1), so it is the configuration 'proposals at days 7 and 14 only'`
- `13:02:13 NOTE lists/14_hold3.sh finished`
- `14:06:25 NOTE lists/05b_c1.sh finished`
- `15:33:01 NOTE lists/06b_c3.sh finished`

附录 C.4 数值核对（`stats8.out`）：

```
== C.4 #42: REPIN_STATE_AGE_MAX, proposal limit, slack per proposal day ==
REPIN_STATE_AGE_MAX = 3369600 s = 39 d; proposal limit = 18 d
  proposal at age  0 d: execution window [21, 30] d, slack 9 d, tolerated voided vetoes (72 h + 1 h / + 1 d): 2 / 2
  proposal at age  2 d: execution window [23, 32] d, slack 9 d, tolerated voided vetoes (72 h + 1 h / + 1 d): 2 / 2
  proposal at age  7 d: execution window [28, 37] d, slack 9 d, tolerated voided vetoes (72 h + 1 h / + 1 d): 2 / 2
  proposal at age  9 d: execution window [30, 39] d, slack 9 d, tolerated voided vetoes (72 h + 1 h / + 1 d): 2 / 2
  proposal at age 14 d: execution window [35, 39] d, slack 4 d, tolerated voided vetoes (72 h + 1 h / + 1 d): 1 / 1
  proposal at age 16 d: execution window [37, 39] d, slack 2 d, tolerated voided vetoes (72 h + 1 h / + 1 d): 0 / 0
  proposal at age 17 d: execution window [38, 39] d, slack 1 d, tolerated voided vetoes (72 h + 1 h / + 1 d): 0 / 0
  proposal at age 18 d: execution window [39, 39] d, slack 0 d, tolerated voided vetoes (72 h + 1 h / + 1 d): 0 / 0
  first maturity after a re-pin ~ proposal + 23 d (round 5 P-3): old state age <= 18 + 23 = 41 d < 43 d
== C.4 #43: RESUME-3 hard limit min(11 h, 42 h / S) ==
  S=1: 11.0 h  S=2: 11.0 h  S=3: 11.0 h  S=4: 10.5 h  S=5: 8.4 h  S=6: 7.0 h  S=7: 6.0 h  S=8: 5.25 h  S=10: 4.2 h  S=12: 3.5 h  S=20: 2.1 h  S=30: 1.4 h  S=40: 1.05 h
  supply 2S / 7 per day x limit < 1  <=>  limit < 84 / S h; ratio (limit x supply): S=1: 0.131  S=3: 0.393  S=4: 0.500  S=12: 0.500  S=40: 0.500
== C.4 #44: earliest doubling of the 50 M ceiling under full capture ==
  ADD 21 d (public) || registry swap 21 d -> liftBoot at day 21 -> proposeCap x2 after 7 d = day 28
== C.4 #45: ignition period ==
  R(21) = 200000; first day with R(d) >= S (= 200000): d = 21
  sum_{d=1..15} R(d) = 2025000; sealed per window 2D = 2000000 vs paid on day 1 R(1) = 100000: backlog ratio 20 : 1
  10 M paid out in 47 days
  50 M paid out in 124 days
== C.4 #46: D1 window thresholds (T_act, T_stop, maj) and the classes ==
  n=  7: 5 / 3 / 4   h 0..2  b -  m(strict, 2a<n) 3..3  tie a=n/2: -  M 4..4  A >=5   honest brake up to a <= 4
  n=  9: 7 / 4 / 5   h 0..2  b 3..3  m(strict, 2a<n) 4..4  tie a=n/2: -  M 5..6  A >=7   honest brake up to a <= 5
  n= 10: 7 / 4 / 6   h 0..3  b -  m(strict, 2a<n) 4..4  tie a=n/2: 5  M 6..6  A >=7   honest brake up to a <= 6
  n= 12: 9 / 5 / 7   h 0..3  b 4..4  m(strict, 2a<n) 5..5  tie a=n/2: 6  M 7..8  A >=9   honest brake up to a <= 7
  n= 13: 9 / 5 / 7   h 0..4  b -  m(strict, 2a<n) 5..6  tie a=n/2: -  M 7..8  A >=9   honest brake up to a <= 8
  n= 20: 14 / 7 / 11   h 0..6  b -  m(strict, 2a<n) 7..9  tie a=n/2: 10  M 11..13  A >=14   honest brake up to a <= 13
  n= 40: 27 / 14 / 21   h 0..13  b -  m(strict, 2a<n) 14..19  tie a=n/2: 20  M 21..26  A >=27   honest brake up to a <= 26
  n=128: 86 / 43 / 65   h 0..42  b -  m(strict, 2a<n) 43..63  tie a=n/2: 64  M 65..85  A >=86   honest brake up to a <= 85
  D1 129: 99 / 44 / 65   h 0..30  b 31..43  m 44..64  M 65..98  A >=99   honest brake up to a <= 85
== I-49 boundary (attacker-only withdrawals end a mixed-quorum stop  <=>  hs < T_stop and A > hs) ==
  n=129 T_stop=44: hs = T_stop - 1 = 43 is protected against A <= 43; hs = ceil(T_stop / 2) = 22 against A <= 22
  n=128 T_stop=43: hs = T_stop - 1 = 42 is protected against A <= 42; hs = ceil(T_stop / 2) = 22 against A <= 22
  n=10 T_stop=4: hs = T_stop - 1 = 3 is protected against A <= 3; hs = ceil(T_stop / 2) = 2 against A <= 2
  n=21 T_stop=8: hs = T_stop - 1 = 7 is protected against A <= 7; hs = ceil(T_stop / 2) = 4 against A <= 4
```

---

## 第七轮（v9）：ES-D11-CORE v9 的 TLA+ 复验

> 任务：T4 形式化验证第七轮 · 2026-11-28 · 只写 `〈模型目录〉/v9/**` 与本 README 末尾的本节；未改设计稿、未改仓库、未派子代理。
> 对象：`〈内部文稿 es-d11-core-v9〉`（附录 C；§4.5.1–§4.5.4 与说明 15–19、§4.6 第 13 条 (b′)、§4.6.6 §7、§9.6、§5.7）；`〈内部文稿 es-d3-v11〉` 与 `〈源机器数据盘〉/niumeta-seed-beacon-spec-v2.7.md` 本轮没有用到其独有的口径（见 R7-6）。运行中途协调方追加：联合复审 v9（`〈源机器数据盘〉/niumeta-joint-review-v9.md`）末节提出的 5 个配置（R9-H1 / H2 / M1 / M2 / M3）在 C.1 之后优先跑，**在 v9 文本上复现并给最短轨迹，不把模型改成候选改法**。
> 优先级：① 附录 C.1 冻结前必须 10 项 → ② 复审 v9 的 5 个配置 → ③ C.2 中与资金安全相关者（第 11、12 项条件化日落；第 13 项的一部分）。
> 全部数字取自 `v9/results.log` 与 `v9/runs/<名称>/tlc.log`；反例在 `v9/traces/`；全部运行一览在 R7-7。前六轮各节原样保留。运行条件：**全程串行、任一时刻一个 JVM、8 线程、堆 6 GiB + 堆外 6 GiB**；C.1 项单次上限 ≤ 1 800 s（实际最长 602 s），其余 ≤ 420 s；等待一律 `tail --pid` 阻塞；操作记录见 R7-6。

### R7-0 结论

**C.1 冻结前必须 10 项**

| # | 项 | 状态 | 说明 |
|---|---|---|---|
| 1 | N-1 空撤回集跳过 | **闭合** | N = 5（至 5 刻）、N = 7（至 5 刻，55.7 万个状态）与否决格同形穷尽成立；`EmptyWd = revert` 与不照 RESUME-4 (a) 两个负控查出 |
| 2 | N-2 `STOP_NEW / STOP_JOIN` + 时间线持有 + RESUME-5 | **闭合（饵形态消除）；残余一种** | 真读数之后的假读数 ≤ 持有时 `InvNoStaleVoid` 成立（含迟落地）；假读数 > 持有时违例 = 文稿残余，(β) 在时间线持有下并入 (γ)；I-65、`InvRelease` 成立；四个负控查出。文稿字面读法下结论相同。并入门限的活性问题见 N7-6 |
| 3 | D1 授权模型 | **I-48 (a)–(d) 字面闭合；按其目的违例（N7-1）** | 三种日落先后 × 两组 Working 取值 × 毕业 × 小届被俘获，穷尽成立，五个负控查出；但窗内小届可纯签名轮换到伪造的 129 席 / `d1Boot = 1` 记录，授权越过 `BOOT_SUNSET_ETH` 与毕业 |
| 4 | G-REC | **I-64 按文稿违例（N7-2、N7-3）；带前提成立** | 三种成因各有最短轨迹；“无诚实提案被挡在门外”的前提下 t₀ + 25 d 可达（见证链可断、金库已退出、小届被俘获均可）；`InvRecoverTwoDomain / NoDisplace` 成立，五个负控查出；P-iii 执行时不复核 `k*`、写入值可倒退，`vo` 容量引理随之不成立（N7-4；限定写入值新于 `act[0]` 即成立） |
| 5 | R8-H1 D1 终局按名册门限 | **闭合** | 窗终止 ∧ Working = 10 / 40 / 128：不迫退、出金照付；D2-3 字面负控在窗终止后第 34 天迫退；`InvNoFreeze` 回归成立（毕业任意时刻的一项有界） |
| 6 | N-9 / N-8 `firstVoidAt` + 提案 ≤ 16 d | **闭合** | 单链与两链、库存空 / 满、作废时延 0 / 12 h / 1 d 下都至少一份钉生效；挡掉全部重钉所需组数：当天作废 ∞、晚 12 h 须 27 组、晚 1 d 须 14 组（v8：5–6 组）；v8 计法与 18 d 提案两个负控复现；余量 2 d |
| 7 | R8-M3 对手占多数的混合叫停 | **闭合** | D1 (a, hs) = (22, 22) / (30, 14) / (43, 1) 与 D2 n = 24 / 59 同形，1 h 与 6 h 步长穷尽成立；v7 结束规则负控查出 |
| 8 | N-3 类界 `2a < n` | **闭合** | n = 7…128、21…385、129 全部成立，文稿旧式负控查出 |
| 9 | N-5 悬垂界 | **对不伪造的小届闭合（合约 25 d、守 CRV-NODE-10 时 ≤ 7 d）；对被俘获小届不成立** | 并入 N7-1 (b)：合约上界只有 `BOOT_SUNSET_ETH`，伪造 129 席记录后连它也没有 |
| 10 | 第六轮已闭合项回归 | **代表配置逐值相同** | 17 / 22 / 23 / 29 项与 `vo` 容量逐值相同；`C4b` 16 项只重跑第六轮跑完的两项 |

**即：10 项中 1、2、5、6、7、8 闭合，10 按代表配置闭合；第 3、4、9 项不闭合——三者指向同一组 CRV 规则缺口（无授权 / 窗内小届的纯签名轮换、P-iii 的 `k*` 判据、`chainOp` 单格），与联合复审 v9 的 R9-H1 / R9-H2 / R9-M1 一致；另有 N7-4（P-iii 执行条件 / `vo` 容量引理）与 N7-6（= R9-M2，`STOP_JOIN` 门限）须在冻结前定。按本轮结果，不可变 CRV 尚不能冻结。**

**复审 v9 的 5 个配置（全部在 v9 文本上复现）**

| 复审项 | 运行 | 结果 | 轨迹 |
|---|---|---|---|
| R9-H1 | `D9x_H1_forged_small_witok`（43 步）、`D9x_H1_forged_small`、`D9x_H1_forged_small_mono` | `InvRecoverReachNoCell` 违例 | `traces/R9-H1_…txt` |
| R9-H2 (a) | `D9x_H2a_forged129_sunset`（38 步）、`D9x_H2a_forged129_grad` | `InvAuthHardCap` 违例；对照（小届诚实）成立 | `traces/R9-H2a_…txt`（两份） |
| R9-H2 (b) | `D9x_H2b_forgedboot` | 毕业后第 27 天伪造小届仍签出授权（测量到第 37 天） | `traces/R9-H2b_…txt` |
| R9-M1 | `D9x_M1_cell_witok`（58 步）、`D9x_M1_cell_text`、`D9x_M1_cell_mono` | `InvRecoverReach` 违例；见证链完好时也违例 | `traces/R9-M1_…txt`（三份） |
| R9-M2 | `WS9x_M2_latejoin_q`、`WS9x_M2_stranded`（3 步） | 迟到诚实席并不进去；`STOP_NEW` 签名作废；I-49 等安全性质在该口径下仍成立 | `traces/R9-M2_…txt`（两份） |
| R9-M3 | `A9x_M3_add_after_end`（3 步） | `AddKeepsGov` 违例 | `traces/R9-M3_…txt` |

**本轮新增（复审 v9 未列）**：N7-3 的变体（格被更早一份执行不了的 P-iii 提案占住，不需要对手）；N7-4（P-iii 执行时不复核 `k*`：写入值可倒退，`vo` 容量引理随之不成立）；N7-5（锚登记毕业交叉核把毕业**之后**的不合格窗也算进去，`Grad` 翻档可被无限期推后）；N7-8（复核层阻断概率与 `GR_GRAD_N` 未能复现）。

**条件化日落（C.2 第 11、12 项）**：缩小常量下，183 窗连续计数（不合格窗清零、只计实际出块的窗、以太坊时间不进判定）、单向毕业、兜底只停新入金（出金不变）、毕业后不重启 `Cold` 一支、新片无信任窗，全部成立，9 个负控查出；一处活性缺口 N7-5。

**无盗取、多付、改去向类问题。**

### R7-1 文件清单（`v9/`）

| 文件 | 内容 |
|---|---|
| `CoreV9WdSet.tla`（`mkset9.py` 由 `../v8/CoreV8WdSet2.tla` 逐处替换生成）、`CoreV9WdSet2.tla`（`mkset9b.py`，第二版） | **消息层小模型**（C.1 第 1、2 项；联合复审 v9 R9-M2）。v9 开关：`MergeRule = "v9"`（`stop` 分 `STOP_NEW` 绑 `stopSeq + 1` / `STOP_JOIN` 绑当前 `stopSeq`；诚实叫停签名带 `sTgt`：`seq` = 并入 seq 号实例、`100 + q` = 开出 q 号实例）、`R5`（`wait` = RESUME-5 文稿；`prenew` = 持有窗内作废签名时预签下一序号的 `STOP_NEW`；`none` = 负控）、`HoldMode`（`line` = 持有按**原因读数时间线**计、对每个实例都加，初始为假即“久为假”；`inst` = 负控，另按实例起点计；`v8` = 第六轮）、`KeepOld`（被重签覆盖的旧叫停签名仍留在对手手里）、`TrackJoin`（I-65 的幽灵量）。`WdSet2` 另加 `InSetJoin`（`FALSE` = 文稿字面：已在集内的席位不再签 `STOP_JOIN`）与 `Late`（迟到签名席，单独一步签）。**两版里一次 `STOP_JOIN` 调用都须自带 ≥ `T_stop` 份并入签名**（§4.5.3 `|S| ≥ T_stop`；集内席位签的是 `STOP_NEW`，不能重用）。全部 v9 开关关闭时状态图 = `CoreV8WdSet2`（回归逐值相同） |
| `CoreV9D1Auth.tla`（新写；取代 `CoreV8D1Win`） | **D1 授权模型**（C.1 第 3、4、5、9 项；R9-H1 / H2 / M1）：一条 D1 链 + 同片 D2（抽象），天步长。NiuMeta 侧：每届界 Working 任取 `NVals`，7 ≤ w ≤ 129 即成形，`d1Boot(k) = ¬boot_graduated ∧ H_k < 兜底高度`，毕业可在任一天锁存；锚登记两类读口 `mh`（成熟头记录，靠见证集链 `wit`）/ `fh`（final 头记录，靠 D2 检查点联署 + `T_PEND`）。CRV 侧：`act[0]`（带“伪造”位 `f`）、`bootEnded`、`hasAuth`、`rotate`（无授权届到 129 须成熟证明）、`approve`（小届 `deadline < BOOT_SUNSET_ETH`）/ `signAlive`、P-i 超龄重锚、P-iii 恢复重锚（提案龄 ≤ 3 d、执行龄 ≤ 25 d、21 d 时间锁、30 d 过期）、**`chainOp[c]` 每链一格**。对手：控制一切伪造记录；`SmallCap` 时另控制每个真实小届到动作门限（按 7 天节拍自签伪造记录，届号取时间约束允许的最大值）；可随时提 P-i（无许可）；`RegBug` 时 final 读口可给出伪造记录；`D2Cap` 时同片 D2 为其联署。诚实方的“到点即提交”（CRV-NODE-13、到期的重锚执行、`Coop` 时的 CRV-NODE-10 / 12）建成**紧迫步**：有紧迫步可走时时间不前进。`Mode` 为变异集合（负控）：`nolatch / nodl / noproof / v8wc / fix99 / rec_nod2 / rec_noself / rec_displace / rec_matured / rule4`。**不含任何候选改法**（按协调方指示，改法留 v10） |
| `CoreV9Repin.tla`（新写；取代 `CoreV8Repin2`） | **重钉与否决时效**（C.1 第 6 项）：`VoidCnt = "first"`（v9：作废后延迟自该提案**首个**被作废的否决起算一次）/ `"last"`（v8）；`PROPMAX`（16 / 18）；时间单位 1 / U 天（U = 2 即 12 h 步长，用来放 11 h 级的作废时延）；否决组供给同第六轮（每链每周 1 组、库存 ≤ 4） |
| `CoreV9VetoCap.tla`（由 `../v4/CoreV4VetoCap.tla` 加 `Recover` 生成） | **`vo` 容量引理在恢复入区下**（C.1 第 4 项末句）：恢复重锚不要求链超龄，写入龄 23–25 d 的记录，`act[0..2]` 入 `vo`、原 `vo[2..4]` 出区；`RecoverOn = FALSE` 即第二轮模块（状态数逐值相同） |
| `CoreV9Add.tla`（新写） | R9-M3：`ADD(s)` 与全域法定数 `2 × okCount > shardCount`；窗终止后激活的片无信任窗 |
| `CoreV9Grad.tla`（新写） | **条件化日落**（C.2 第 11、12 项；I-61 / I-62 / I-63）：缩小常量（G = 4 代 183 窗、4 取 3 代 10 取 7、兜底窗 9）；L3 逐窗计数与单向锁存、锚登记只见已装入窗（`lastBad`、k-of-m 交叉核）、`depositGate` 三支、出金；变异 `GradMode = kofm / noreset / clock`、`CrossMode = nolastbad`、`GateMut = restart / bsPay / eligAlways`、`ForgePV` |
| `CoreV9Dual.tla`（新写） | C.2 第 13 项的一部分：双层见证闸（同一摘要两层都签才消费；两条集链同笔推进；重钉恢复两层） |
| 沿用第六轮模块（经 `gen9.sh` 复制进运行目录）：`CoreV8Wd2`、`CoreV8Class2`、`CoreV8Root`、`CoreV8BA` | C.1 第 7、8、10 项与第 6 项的 `InvUnbondM` 回归 |
| `run9.sh` / `gen9.sh` / `runlist.sh` / `waitl.sh`；`ws9.sh`、`ws9b.sh`、`d1a.sh`、`rp9.sh`、`gr9.sh`、`wd9.sh`、`ba9.sh`；`lists/*.sh` | 运行脚本（一把运行锁 + 一把队列锁，任一时刻一个 JVM；模块在每次运行开始时复制进运行目录）与各批清单 |
| `trc.py` / `mktrace.sh` / `traces/`；`summ9.py`；`stats9.py` / `stats9.out`；`parts/`、`build_readme9.py`、`results.log` | 反例压缩（只列发生变化的变量，纯走时的步折叠）、结果转表、附录 C.4 的精确复算、本节各部分、每次运行一行的日志 |

### R7-2 规约与抽象（相对第六轮）

**(1) 消息层的 v9 口径。** `STOP_NEW` / `STOP_JOIN` 进签名的“目标”字段 `sTgt`；合约在无在期实例时只收目标 = `100 + (seq + 1)` 的签名、在期时只收目标 = `seq` 的签名，对手席随意签。一次并入调用里**每一份**签名都得是 `STOP_JOIN(seq)`，所以集内席位当初签的 `STOP_NEW` 不能像 v8 那样重用——“并入须自凑 `T_stop`”在模型里是合约条件本身，不是开关。诚实席何时签哪一种由 `R5` 与 `InSetJoin` 决定：`CoreV9WdSet`（清单 01）取“原因为真期间每个诚实席（含集内）每刻续签 `STOP_JOIN`”，`CoreV9WdSet2` 的 `InSetJoin = FALSE` 取文稿字面（集内席位不再签）。两种读法下安全性质都各自跑了（两者的状态图互不包含：字面读法下集内席位保留旧签名而不产生新签名）。持有时长：`fl` = 原因读数自最后一次为真起已连续为假的刻数；初始状态原因为假时取“久为假”（`fl = 9`），`CondFalseMax` 只约束**出现过真读数之后**的假读数长度——“原因久为假时对手开饵实例”因此在每个配置里都可达。

**(2) `InvNoStaleVoid` 的 v9 前提式怎么查。** 按原因时间线计持有之后，文稿残余 (β) 迟落地在模型里不再独立于 (γ)：诚实席要签作废 / 撤回，原因须已连续为假满持有时长，所以任何陈旧作废都含“假读数 > 持有”。于是查两件事：(i) 真读数之后的假读数一律 ≤ 持有（含迟落地：叫停签名有效 2 刻）时 `InvNoStaleVoid` 成立；(ii) 假读数任意时，陈旧作废不以饵形态出现——`InvNoStaleAlpha`：没有一次陈旧作废用到“原因从未为真时签出的作废签名”。

**(3) D1 授权模型问的是“合约允许什么”与“守规则的诚实方多久能恢复”。** 前者是不变量（任何签名人、任何次序）；后者把诚实方的到点动作建成紧迫步，于是 I-64 的“t₀ + 25 d 内”成为状态不变量 `InvRecoverReach`（t₀ = 链无授权时首条 129 席记录的快照日；写入真实 129 席记录即清零）。对手动作不紧迫、可插在同一天的诚实动作之前（抢跑）。带前提的 `InvRecoverReachP` 另加幽灵量 `blkA / blkR / blkK`（某天诚实提案万事俱备，只因格被 P-i 占、被更早的 P-iii 占、或 `k* > act[0].k` 不成立而提不进去），用来把三种成因分开，并给第 4 项的负控一个成立的基线——**这是性质里的前提，不是把模型改成候选改法**。伪造记录的届号取时间约束允许的最大值、快照对齐届界，即“自造的 k 永不落后于真实头记录”；真实届长恒为 7 天（模型里伪造的 k 追平而不超过真实 k；真实届更长时只会更糟）。

**(4) 模型没有的。** D1 模型只有一条 D1 链：背离重锚 P-ii、其它片的否决、叫停 / 否决本身都不在内（单片下 P-iii 无否决）；D2 只是“在线且诚实 / 被俘获”两个常量。`RegBug` 只作用于 final 读口。重钉模型沿第六轮（诚实方当天执行、一个否决组同时否决全部待生效提案）。`CoreV9Grad` 用缩小常量、不含额度算术与 `tier = G2`；`CoreV9Dual` 只有一片、不含复核集抽样与罚没。类计数模型 `CoreV8Wd2` 没有按 `STOP_JOIN` 的门限重写：它允许对手用 v8 的方式并入，对手的并入能力是 v9 合约的超集，所查不变量在其上成立即在 v9 上成立；诚实方的迟到并入它本来就没建（R6-6）。

### R7-3 性质（前六轮之外新增或改写的）

| 性质 | 模块 | 含义 |
|---|---|---|
| `InvJoinBound`（I-65） | `WdSet` | 被接受的诚实叫停签名只用于它签给的那个实例 / 那一种消息 |
| `InvRelease`（v9 形） | `WdSet` | 原因久为假时的在期实例，诚实席此刻即可签作废（持有不加时延） |
| `InvNoStaleAlpha` | `WdSet` | 陈旧作废不使用“原因从未为真时签出的作废签名”（N-2 的饵形态） |
| `InvJoinReach`、`InvNewNotStranded`（R9-M2） | `WdSet2` | 持有 `STOP_JOIN` 签名的迟到诚实席，仅凭诚实并入签名即可并入（须 ≥ `T_stop` 份）；没有诚实席握着已无处可用的 `STOP_NEW` 签名 |
| `InvAuthBound`、`BootLatch`、`InvNoReEnable`、`InvChainAlive`、`InvNoTransientEnd`、`InvNoPostEndSmallTo129` | `D1Auth` | I-48 (a)–(d) 字面：被接受的 `approve / signAlive` ⇒ `n = 129` ∨（`d1Boot = 1` ∧ 从未写入过 `d1Boot = 0` 的记录 ∧ `now < BOOT_SUNSET_ETH`），小届批准的 `deadline < BOOT_SUNSET_ETH`；`bootEnded` 只 0 → 1；其后小届不再有授权；7…129 的名册都成形且 CRV 收；真实记录只在毕业 / 兜底高度之后才带 `d1Boot = 0`；无授权届不能纯签名轮换到 129 席记录 |
| `InvAuthHardCap`（本轮加） | `D1Auth` | `BOOT_SUNSET_ETH` 起，**伪造记录**（不是 NiuMeta 已提交的名册）不再签出被接受的 `approve / signAlive` |
| `InvRecoverReach / InvRecoverFast`（I-64）、`InvRecoverReachP`（带前提）、`…NoA / …NoK / …NoCell`（分成因） | `D1Auth` | 见 R7-2 (3)；`Fast` = 见证链完好且小届配合时 t₀ + 3 d |
| `InvRecoverTwoDomain`、`InvRecoverNoDisplace` | `D1Auth` | 恢复生效 ⇒ 有自证、有 D2 联署，且伪造记录只在“final 读口出错 ∧ D2 被俘获”时写得进；有授权且未超龄的 `act[0]` 不被恢复重锚顶替 |
| `InvNoForcedExitByEnd`、`InvNoFreeze` | `D1Auth` | 无其它停滞源时，窗终止 ∧ Working < 129 不使已证状态停滞、不进入退出；停滞满 `14 + 35 d` 时两只退出时钟都已陈旧 |
| `OvhC` / `ovh` / `ovhF`（量出） | `D1Auth` | 窗真实终止后，真实小届在合约上仍有授权的天数 / 实际签出授权的最晚天数 / 伪造记录签出授权的最晚天数 |
| `InvRepinLands`、`InvLandsBy` | `Repin` | 39 d 线内至少一份钉生效；给定日之前生效（余量） |
| `InvVo` + `voMax` | `VetoCap` | 被挤出 `vo` 的届项不带在期叫停；挤出时剩余在期天数的最大值 |
| `AddKeepsGov`（R9-M3） | `Add` | 一次 `ADD` 不使批准它的全域法定数消失 |
| `InvGradMonotone / InvGradNeedsRun / InvNoClockGrad / InvGradCross`（I-61）、`InvDepositPostGrad / InvNoRestart / InvBackstopDepositOnly / InvNoColdForNewShard`（I-62 / I-63）、`InvFlipNotBlockedByLaterBad`（本轮加） | `Grad` | 毕业位与档位只进不退；置位 ⇒ 以该窗结尾的连续 G 个合格窗（且都是实际出块形成的窗）；锚登记翻 `Grad` ⇒ L3 位为真 ∧ 亲见不合格窗不在最近 G 窗内；毕业后入金 ⇒ 现值 `n̂ ≥ 262 ∧ F̂ = 0`；`bootEnd` 后无 `Cold` 一支入金；兜底未毕业 ⇒ 入金恒假、出金不变；新片不进 `Cold`；L3 已毕业的片不因**毕业之后**装入的不合格窗而翻不了 `Grad` |
| `InvDualGate / InvSetTtlPair / InvNoFrozenDual`（I-52 的一部分） | `Dual` | 至多一层被俘获时被消费的摘要是真的；两条集链同有效期；重钉后下一窗即可成熟 |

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

### R7-5 发现与建议

本轮没有发现盗取、多付、改去向类问题。下列各条按“是否影响不可变 CRV 的冻结”排序；N7-1…N7-3、N7-6、N7-7 与联合复审 v9 的 R9-H2 / R9-H1 / R9-M1 / R9-M2 / R9-M3 是同一问题（N7-1…N7-3 是本轮在复审到达之前由模型独立得到的，其后按协调方追加指示逐条在 v9 文本上复现并取最短轨迹；**模型里没有放任何候选改法**，下面的“候选改法”只是文字）。

#### N7-1（高；= R9-H2；CRV `rotate` / `hasAuth`；冻结前）窗内小届可纯签名轮换到伪造记录，`BOOT_SUNSET_ETH` 与毕业对 D1 授权都不硬

- **(a) 伪造 129 席记录**：`D9x_H2a_forged129_sunset`（`InvAuthHardCap`，38 步；`traces/R9-H2a_forged_129_record_keeps_authority_after_BOOT_SUNSET_ETH.txt`）。窗内小届有授权，`rotate` 的证明条件带 `¬hasAuth(c)`，所以它凭 `T_act(n)` 把钥（n = 10 时 7 把、n = 7 时 5 把）即可把链轮换到一条自造的 n = 129 记录；`hasAuth` 的 `act[0].n == 129` 一支不看时间，这条记录每 7 天自签续期，在 `BOOT_SUNSET_ETH` 当天及之后照常被接受 `approve`。越过毕业的同一形态：`D9x_H2a_forged129_grad`（毕业 26 天后伪造的 129 席届仍有授权且未超龄）。对照：小届诚实时不可达（`D9x_H2a_control_honest` 穷尽成立）。
- **(b) 伪造 `d1Boot = 1` 小届记录**：`D9x_H2b_forgedboot`（毕业后第 27 天伪造小届仍签出被接受的 `approve`；`traces/R9-H2b_forged_d1Boot_records_after_graduation.txt`）。被俘获小届不轮换到真实记录（其 `d1Boot = 0`），而是每周自签一条 `d1Boot = 1` 的小届记录，`bootEnded` 永不置位；有界测量（`D9x_H2b_forgedboot_max`，按 PID 截断）里伪造届在窗终止后第 37 天仍签出授权，模型里的上界只有 `BOOT_SUNSET_ETH`。
- **与 I-48 的关系**：I-48 (a)–(d) 的**字面**在同样的对手下成立（C.1 第 3 项全部正控穷尽，见 R7-4.3）——(b) 款只说“签名届 n == 129”，伪造的 129 席届满足它；(c)(d) 只管“写入过 `d1Boot = 0` 之后”与“无授权届到 129”。破的是 I-42 / I-62 的本意与说明 15“悬垂至多到 min(其轮换, 届龄 26 天, `BOOT_SUNSET_ETH`)”：该界只对**不伪造**的小届成立（R7-4.9：真实小届合约上 25 天、按 CRV-NODE-10 为 7 天）。
- **严重度**：高。这几把钥在窗终止前任何一天失守或被滥用，D1 一侧的后果由“有界”变“永久”；用出授权仍须同片 D2 配合（D2 创世窗不随日落关闭），赶走它只有背离重锚（也要 D2 联署）。不改资金去向。
- **候选改法（文字，交 v10）**：(a) 凡 `act[0].n < 129 ∧ new.n == 129` 的轮换一律带成熟证明（去掉证明条件里的 `¬hasAuth`）；(b) 小届授权另以锚登记 `bootEnd(s)` 作“且”并允许据此置 `bootEnded`，或如实披露“毕业对合约上的小届授权不硬，硬上限只有 36 个月”——须用户裁定（复审 v9 §5 第 3 项）。

#### N7-2（高；= R9-H1；CRV `rotate` / P-iii；冻结前）无授权小届按 7 天节拍自签伪造记录，恢复重锚永远提不进去

- **复现**：`D9x_H1_forged_small_witok`（`InvRecoverReachNoCell`，43 步；`traces/R9-H1_forged_small_records_block_recovery.txt`；见证链从未断、格从未被占）。窗终止（第 14 天）后 Working 达 129、记录 k = 2 于第 16 天 final；同一天被俘获的小届把链轮换到自造的 k = 2 小届记录（届号取时间约束允许的最大值）；此后 P-iii 的前置 `k* > act[0].k` 恒假（`blkK`），链不超龄所以 P-i 不可用，路径 (i) 要 `act[0]` 签名。t₀ + 25 天过去，D1 授权未恢复。带见证链可断 / 金库可退出的配置同样复现（`D9x_H1_forged_small`）；Working 一直不回落的形态见 `D9x_H1_forged_small_mono`。
- I-64 的前提（该 129 席记录 ≥ 99 名成员与同片 D2 诚实在线、final 读口可用）在轨迹里全部成立；被排除的只是“前一个小届诚实”，而说明 18 明写路径 (ii)“不依赖小届配合”。
- **候选改法（文字）**：无授权届的 `rotate` 一律须 `crvRecordFinal(c, new.k) == new`；P-iii（及 P-i / P-ii）的次序判据不以可伪造的 `act[0].k` 为下界（`rec ≠ act[0]` + 龄窗）。只改后一条时，真实届长每超出 7 天的部分仍会让伪造的 k 领先（模型里真实届长恒 7 天，伪造的 k 只追平）。

#### N7-3（中；= R9-M1，另加一个变体；CRV `chainOp[c]`；冻结前）每链一格的待生效重锚被占，P-iii 提不进去

- **P-i 先占（R9-M1）**：`D9x_M1_cell_witok`（`InvRecoverReach`，58 步；`traces/R9-M1_chainop_cell_taken_by_aged_reanchor.txt`）与 `D9x_M1_cell_mono`（Working 达 129 后不再回落、见证链已断；`traces/R9-M1_chainop_cell_taken_working_stays_129.txt`）。链超龄后任何人（无须任何钥）提 P-i，占格 21 + 30 = 51 天；见证链已断时它没有新鲜的成熟记录可写、执行不了也清不掉，诚实方每届 1 天宽的 P-iii 提案窗（记录龄第 2–3 天）逐个错过。**见证链完好时同样可违例**：P-i 到期写入的是当时最新的成熟头记录，Working 在其间回落一届即写入小届，t₀ 那条 129 席记录的 25 天界照样错过（第一条轨迹）。
- **变体（本轮新增）：占格的是更早一份已经执行不了的 P-iii 提案**——`D9x_M1b_cell_ownrec`（`InvRecoverReachNoA`，前提“从未被 P-i 占格”；`traces/N7-3_cell_blocked_by_dead_recovery_proposal.txt`）。诚实方按 CRV-NODE-13 为记录 R₁ 提了 P-iii，同日路径 (i) 先成功（授权恢复，提案因“仍 `¬hasAuth ∨ 超龄`”执行不了）；提案留在格里直到 `readyAt + 30 d`，其间 R₁ 龄超过 25 天，永远执行不了，也不满足“已过期”而清不掉。此后 Working 回落再回升时，新记录的 P-iii 被这份死提案挡在门外。不需要任何对手。
- **候选改法（文字）**：P-iii（与 P-ii）可顶替待生效的 P-i 或按类分格（复审 v9）；**另须**允许清除“已不可能执行”的 P-iii 提案（记录龄 > `RECOVER_EXEC_AGE_MAX`，或链已恢复授权且未超龄），否则分格之后变体仍在。
- 带前提的 `InvRecoverReachP`（没有诚实提案被占格或被 `k* > act[0].k` 挡住）在 v9 文本上成立（R7-4.4），即 G-REC 的其余环节（final 读口、3 d / 21 d / 25 d 龄窗、退出后可达、不依赖见证链）无其它缺口。

#### N7-4（中低；CRV §4.5.4 P-iii 的执行条件与 §4.5.3 说明 4 的容量引理；冻结前）恢复重锚执行时不复核 `k*`：写入值可倒退，`vo` 容量引理随之不成立

- **违例**：`C9_vo5_recover2`（`InvVo`，8 步；`traces/N7-4_vo_capacity_recovery_entry.txt`）；有界测量 `C9o_vo5_recover_left`（600 s、1.66 亿个状态）里被挤出的届项最多还带着 **7 天**在期叫停。
- **轨迹**：Working 曾达 129（记录 R），其后回落；无授权小届照常在小届之间纯签名轮换，`act[0..2]` 已是比 R 新的三届。某届在 `act[2]`（届龄 15 天）发出叫停 → 次日为 R 提的恢复重锚到期执行（P-iii 只在**提案**时查 `k* > act[0].k`，执行时只查龄 ≤ 25 d 与 `¬hasAuth`）：`act[0..2]` 入 `vo[0..2]`，写入的 R 比被它顶替的三届都旧 → 新 `act[0]` 随即连签三次追赶回那三届 → 带在期叫停的届项被挤出 `vo`，叫停还剩 6 天。
- **限定“执行时写入值须比 `act[0]` 新”即成立**：`C9_vo5_recover2_newer`（2 320 万个状态，穷尽无违例；同一链上任何两次重锚相隔 ≥ 21 天，即单格 + 时间锁）。所以根因是执行时缺 `k*` 复核，而不是恢复入区本身；说明 4 的论证（只写了超龄重锚）补上“P-iii 写入值新于 `act[0]`”这一前提即可覆盖 P-iii。`RecoverOn = FALSE` 的回归与第二轮逐值相同（`C9r_vo5_lag26_re47`、`C9r2_vo5_lag26_re47`：6 679 958）。
- **后果**：(i) 与 §4.5.4“写入值都是执行时刻已证的最新一届、不倒退”（B7-2）不符——一条已不是当前 Working 的 129 席旧名册被写成 `act[0]` 并立刻有全域授权（它自己的 99 席与 D2 在 21 天前签过，条件是真的，只是过时）；(ii) 未作废的在期叫停离开届项后并入 `endedMax / stoodEndedMax`，照常停补给、停付款，但再也作废不了、撤回不了（最多 7 天）。不改资金去向。
- **候选改法（文字）**：P-iii 执行时复核写入值新于 `act[0]`（与 P-i / P-ii 的 `k* ≥ act[0].k ∧ rec ≠ act[0]` 同式）。注意它与 N7-2 的改法相关：若仍以可伪造的 `act[0].k` 作下界，被俘获小届照样能挡住执行，须与“无授权届只能沿已提交记录轮换”一并做。**作废的运行**：`C9_vo5_recover_newer`（清单 07）的反例里超龄重锚与恢复重锚只隔 4 天，单格 + 21 天时间锁下不可实现，不作数；`C9_vo5_recover`（清单 03b）与 `C9_vo5_recover2` 是同一条轨迹。

#### N7-5（中低；可换的锚登记，不阻 CRV 冻结；§4.6.6 §7.2 交叉核 (i)）毕业之后装入的不合格窗把 `Grad` 翻档再推迟 183 窗

- **违例**：`Gr9x_flip_laterbad`（`InvFlipNotBlockedByLaterBad`，6 步；`traces/N7-5_grad_flip_blocked_by_bad_window_after_graduation.txt`）。L3 在第 4 窗块末锁存毕业（该窗条目未被装入）；第 5 窗的集不合格（n 跌到 9）且被装入 ⇒ `lastBadW = 5`；其后任何条目上 `lastBadW + G ≤ window(q.c)` 都要再等 G 窗，尽管这个不合格窗在毕业高度**之后**、不在“所称连续段”内，近 M 窗的 k-of-m 也已满足。
- **成因**：交叉核 (i) 拿当前条目的窗号而不是 `grad_height(s)` 作段尾。毕业是永久的，但毕业后任何一窗人数回落（或基金会席位重新到 `F_CAN_SIGN`）且被装入，就把锚登记的翻档推后 183 窗；每 183 窗内出现一次即可无限期推后。
- **后果**：已是 `Cold` 的片不受入金影响（闸按 L3 毕业位 + 现值判），但 `tier` 停在 `Cold` ⇒ `G2` 与 `liftBoot`（须全部已激活片 `tier ≥ Grad`）被拖住；**新片**（无信任窗，只能 `Closed → Grad`）在翻档前既不收入金也不放出金，被拖住的是整片的开放（`Gr9x_flip_laterbad_newshard`）。握有“让一窗不合格”能力的一方（差额专家、基金会席位）即可做到；不动已有资金。
- **候选改法（文字，交 ES-D4）**：交叉核 (i) 改为 `lastBadW[s] < grad_height 所在窗 − 183 + 1 ∨ lastBadW[s] > grad_height 所在窗`（只排除段内的亲见不合格窗），`grad_height` 已随 L3 锁存进 PV。

#### N7-6（中；= R9-M2；CRV `stop` 的并入门限与 RESUME-4 (c)；冻结前定）`STOP_JOIN` 须自带 `T_stop` 份并入签名

- **复现**（文稿字面：集内席位签的是 `STOP_NEW`，不再签 `STOP_JOIN`）：(1) 迟到的诚实席握着 `STOP_JOIN(seq)` 签名而并不进去——`WS9x_M2_latejoin_q`（`traces/R9-M2_late_honest_seat_cannot_join.txt`；前提“此刻该签的诚实席都已签”，排除了清单 03b 里 `WS9x_M2_latejoin` 的瞬态）：3 诚实 + 2 对手、`T_stop` = 2，两名诚实席开出实例，第三名迟到，一次并入调用须 2 份并入签名，对手不帮即凑不齐。RESUME-4 (c)“提交后继续并入迟到签名、压低对手占比”因此在迟到人数 < `T_stop` 时失效。(2) 实例被别人先开出后，其余诚实席为同一序号签的 `STOP_NEW` 全部作废——`WS9x_M2_stranded`（3 步，`traces/R9-M2_STOP_NEW_signatures_stranded.txt`）。
- **I-49 与其余消息层性质在该读法下重查**：`InvNoAdvEnd`、`InvTolerant`、`InvNoReplay(V)`、`InvNoHarm`、`InvQuorumV8`、`InvJoinBound` 等在 N = 5（含一名迟到签名席，`WS9x_M2_i49_lit_n5` 678 828 个状态；`_n5b`）成立，N = 7 见 R7-7 `WS9_lit_n7_t4_nolag`；C.1 第 2 项的各配置在该读法下结论不变（`WS9h_lit_h1_b1`、`WS9h_lit_h2_b2`、带迟到席的 `WS9h_lit_late_h2_b2` 967 700 成立；残余 `WS9g_lit_h2_b3` 违例；`WS9a_lit_h2_free`、`WS9a_lit_late_h2_free` 138 万成立；无 RESUME-5 的负控 `WS9n_lit_noR5_h2_b2` 违例）。即：R9-M2 伤的是**活性 / I-49 的前提能否维持**，不是 I-49 本身。
- 对照：集内席位在原因为真期间每刻续签并入（复审的节点规则改法）时迟到席可并入（`WS9o_M2_latejoin_q_inset`，96 万个状态，成立）——仅作成因对照，不是对改法的验证。复审 (3)“`STOP_NEW(seq + 1)` 与 `STOP_JOIN(seq + 1)` 同日互斥”未建模。

#### N7-7（中；= R9-M3；多片，Phase 0 不触发）

- **`ADD(s)` 加入无信任窗的片**：`A9x_M3_add_after_end`（`AddKeepsGov`，3 步；`traces/R9-M3_ADD_shard_without_trust_window.txt`）：首个毕业 / 兜底之后，登记一个 D1 头记录为小届的新片 ⇒ `shardCount = 2`、可批准的片 1 个，`2 × okCount > shardCount` 立即为假；三片配置同（`A9x_M3_add_after_end_3`）。窗内加入不违例（`A9o_M3_add_in_window`）。
- **恢复重锚的执行余量**（算术，`stats9.out`）：提案须在记录龄第 2–3 天（final 须满 `T_PEND` 2 天，提案上限 3 天），时间锁 21 天，执行上限 25 天 ⇒ 执行余量 1–2 天、恢复后的届离超龄 1–3 天；多片下其它片 D1 链一次被作废的否决即带来 72 h 作废后延迟，超过余量。附录 C.5 第一条（3 天提案窗的余量）同此：**提案窗实际只有 1 天宽**，ES-D6 的“final 证明 + 99 席自证 + D2 联署”须在 24 h 内收齐。

#### N7-8（低；数值，附录 C.4 第 45 项）复核层阻断概率与 `GR_GRAD_N = 523` 未能复现

`stats9.out`：伪造概率三项复现（n = 1 024：3.16e-41 / 1.59e-28 / 4.06e-11）；阻断概率（文稿 6.1e-24 / 8.3e-12 / 5.6e-6）按“缺席率 = 对手 + 不响应”的独立二项式得 5.7e-23 / 6.2e-11 / 1.0e-5，按“对手全缺 + 诚实者按 d 缺”得 1.2e-27 / 1.6e-17 / 6.2e-11，都对不上；同口径下“30% + 10% 时阻断 ≤ 1e-6 的最小 n”是 553 而不是 523。GR 设计稿不在本轮输入里，其抽样口径（有限总体不放回？）须由作者给出后再核。其余：第 42、43、44、47 项成立；第 46 项成立（`T(n) = ⌊n/2⌋ + 1` 自 n = 400 起即成立，文稿写 408，更保守；513…1 024 抽查的二项项都不超过过半数）。复审 v9 R9-M5 的算术复现：24 席之外 12 个弃签身份即挡住复核集。

### R7-6 局限、未做与操作记录

**仅有界（不得当闭合结论引用）**：`D9e_nofreeze_grad`（600 s，1.4 亿个状态，无违例）；`Gr9_forgedbit`（420 s）；`D9_auth_h28_e35`（五值合一配置，被截断；其内容由拆开的两组三值配置穷尽覆盖）；`D9x_H2b_forgedboot_max`、`C9o_vo5_recover_left`（测量运行，量出的最大值是下界）；N = 7 的长运行以 R7-7 的行为准。

**局限**

- 消息层仍只在 N = 5 / 7 穷尽；N = 9 本轮没有跑。类计数模型没有“窗内陈旧作废”，也没有按 `STOP_JOIN` 的自带门限重写（R7-2 (4)）；两层之间仍不是机检过的精化。
- `CoreV9D1Auth` 是新写的单链模型：真实届长恒 7 天（R9-H1 里“停链使伪造的 k 领先”没有建，模型里伪造的 k 只追平）；不含 P-ii、其它片的否决、叫停 / 否决；诚实方的紧迫步是“当天完成”，没有建 ES-D6 的收集时延（附录 C.5 第一条只给了算术：提案窗 1 天宽）。带前提的 `InvRecoverReachP` 的前提幽灵量在运行途中订正过一次（见下），结论以重跑为准。`InvRecoverTwoDomain` 里“伪造记录写不进”在 D2 诚实时由动作的使能条件直接给出，不是独立的机检发现。
- `CoreV9Repin` 沿第六轮的读法（诚实方当天执行、一个否决组同时否决全部待生效提案、按“每链每周一届”线性供给）；12 h 步长把 11 h 取整为 12 h（对对手有利的一侧）。
- `CoreV9Grad` 用缩小常量（G = 4 / 5），没有跑真实的 183 窗与 10 取 7；不含额度算术、`G2`、多片、`inheritBA`。`CoreV9Dual` 只有一片、不含复核集抽样、罚没与出罪。`CoreV9VetoCap` 沿第二轮的最坏口径（每届随时可叫停、从不作废、NiuMeta 每 7 天一届）。
- D3 v11 与信标 v2.7：本轮所跑各项只用到 CORE v9 自身写明的接口口径（D2 联署、检查点 final、`T_PEND`、解绑期数值）；两稿独有的规则（复核宇宙、持钥成员退出）属 C.2 第 16、18 项，未做。

**未做**

- C.2：第 13 项其余 8 条性质；第 14 项（方案 C + D4-25）；第 15 项的“退出后换库可达”；第 16 项（信标持钥成员退出）；第 17 项（侧树）；第 18 项（复核宇宙）。
- C.3：消息层 N = 9；类计数模型的 M / 持平届与 `hs = 43` 的逐席运行；D2 n = 21 / 59 的 `A > hs`；小届 n = 40 / 128；`pkRoot` 14 席；`T8_*` 四项的 v9 口径重跑；`C4b` 其余 14 项与未列入的 6 项；第五轮结转的第 33–41 项；消息层与类计数之间的精化。
- C.4 第 45 项的 Gas 表与 GR 设计 §3.4 / §4.4 / §6.2 全表（设计稿不在输入内；概率部分见 N7-8）。C.5 的第二、三条观察项。
- 复审 v9 R9-M2 (3)（两种消息同日互斥的读法）、R9-M3 第二条（只给了算术）、R9-M4 / M5 / L 各条（非本轮追加范围；R9-M5 的“12 个身份”算术顺带复现）。

**操作记录**

- 运行条件：一把运行锁（`run9.sh` 的 `flock`）+ 一把队列锁（`runlist.sh`），任一时刻一个 JVM；8 个工作线程钉在核 8–15、`nice 15`、`-Xmx6g` + 堆外 6 GiB、`ParallelGCThreads = 2`；`run9.sh` 内单次上限 1 800 s，各清单另设 240–900 s。等待用 `tail --pid`（`waitl.sh` / `rv.sh`），没有 `pgrep` 轮询。`run9.sh` 里沿自 `run8.sh` 的两处 `rm -rf states jtmp` 在无 JVM 运行时改成只删本运行目录下这两个子目录的 `find -delete`。
- 清单沿革：`lists/02_c1_d1.sh` 在第一项（五值合一配置）运行约 3 分钟后按 PID 停止（第一次只停掉了当前运行，清单续跑了 6 秒下一项后才被停住）；`lists/02b_c1_d1.sh` 跑完复审 v9 的 D1 侧配置后，在 `D9r_text_prem`（第 112 天、见证可断且可退出，5 分钟 7 100 万个状态）处按 PID 停止，同时把尚未开始的 `03 / 04 / 05` 三个等待进程停掉；其后改为一个脚本 `lists/10_master.sh` 串行执行 `02c → 03b → 04 → 05 → 06`，`lists/07_follow.sh` 在它之后（多个 `runlist.sh` 同时等队列锁时先后次序不保证，故合成一条）。被停的运行在 `results.log` 各有 `NOTE`，其结果行是有界结果或不存在。
- 运行途中对模块的改动（运行开始时才复制模块，进行中的运行不受影响；各有 `NOTE`）：`CoreV9D1Auth.tla` (i) 删去起初放进去的四个候选改法开关（协调方指示；改用性质前提 `blkA / blkR / blkK` 隔离成因）；(ii) 两处纯状态空间约简——悬垂幽灵量在 27 天饱和、`smallDl` 只记“有无越过日落的小届批准”，毕业锁存只取届界当天或次日；(iii) **订正前提幽灵量 `blkR`**：原先同一条记录的提案在途时也置位，使 `InvRecoverReachP` 在主路径上近乎空真；订正后 `D9r_text_prem*`、`D9n_rule4`、`D9n_rec_matured`、`D9x_M1b_cell_ownrec` 在 `lists/07_follow.sh` 重跑，R7-7 取重跑结果。`CoreV9VetoCap.tla` 先后加 `RecNewer` 与“两次重锚相隔 ≥ 21 天”（单格 + 时间锁）；后者加入前的 `C9_vo5_recover_newer` 不作数。
- 作废 / 不作数的结果：`WS9h_h2_b2_pre` 的 `InvJoinBound` 违例（幽灵量定义问题，`WS9h_pre2_h2_b2` 代之）；`WS9x_M2_latejoin`、`WS9o_M2_latejoin_inset`（`InvJoinReach` 在瞬态上触发，`*_q` 两项代之）；`D9x_M1_cell_stay129`（谓词只约束末两届，轨迹里 Working 中途回落，`D9x_M1_cell_mono` 代之）；清单 03b 的 `B9_repin_at16 / _lag1 / _lag2`（`CoreV8BA` 把龄记成停滞 + 1，这三行实为龄 17 天被拒，不是龄 16 天违例；`B9_repin_at15`、`B9_repin_age16_lag1` 才是龄 16 天）；`P9n_at18_by38` 是“第 39 天当天生效”的成立行，不是负控；`D9r_regbug_d2honest` 与 `D9r_text_prem` 状态图相同（伪造提案在 D2 诚实时不可使能）。

### R7-7 全部运行一览（由 `v9/results.log` 生成；同名运行取最后一次）

| 运行 | 模块 | 结果 | 不同状态数 | 深度 | 用时 | 追踪量 |
|---|---|---|---|---|---|---|
| `WS9r_bind_holdall2_blip2_i2` | CoreV9WdSet | 成立（穷尽） | 20942 | 15 | 6 s |  |
| `WS9r_sign_holdall2_blip2_i2` | CoreV9WdSet | 成立（穷尽） | 17831 | 14 | 6 s |  |
| `WS9r_bind_hold2_blip1_i2` | CoreV9WdSet | 成立（穷尽） | 17689 | 15 | 9 s |  |
| `WS9s_v9_h2_b2` | CoreV9WdSet | 成立（穷尽） | 46612 | 16 | 9 s |  |
| `WS9_n5_t4_nolag` | CoreV9WdSet | 成立（穷尽） | 103223 | 19 | 13 s |  |
| `WS9_n5_t5_nolag` | CoreV9WdSet | 成立（穷尽） | 205651 | 21 | 20 s |  |
| `WS9_n5_h_t4` | CoreV9WdSet | 成立（穷尽） | 40961 | 18 | 9 s |  |
| `WS9_n5_inst3_t5` | CoreV9WdSet | 成立（穷尽） | 204451 | 23 | 19 s |  |
| `VS9_n5_t4` | CoreV9WdSet | 成立（穷尽） | 104102 | 16 | 18 s |  |
| `WS9n_emptyrevert_n5` | CoreV9WdSet | 违例 InvTolerant | 1280 | 7 | 3 s |  |
| `WS9n_noleft_n5` | CoreV9WdSet | 违例 InvTolerant | 7420 | 9 | 3 s |  |
| `WS9h_h1_b1` | CoreV9WdSet | 成立（穷尽） | 65936 | 17 | 10 s |  |
| `WS9h_h2_b1` | CoreV9WdSet | 成立（穷尽） | 65936 | 17 | 12 s |  |
| `WS9h_h2_b2` | CoreV9WdSet | 成立（穷尽） | 72411 | 17 | 12 s |  |
| `WS9h_h2_b2_i3` | CoreV9WdSet | 成立（穷尽） | 73179 | 18 | 13 s |  |
| `WS9h_h2_b2_pre` | CoreV9WdSet | 违例 InvJoinBound | 16467 | 10 | 5 s |  |
| `WS9h_h2_b2_vw2` | CoreV9WdSet | 成立（穷尽） | 75393 | 17 | 11 s |  |
| `WS9g_h1_b2` | CoreV9WdSet | 违例 InvNoStaleVoid | 6556 | 9 | 4 s |  |
| `WS9g_h2_b3` | CoreV9WdSet | 违例 InvNoStaleVoid | 17422 | 10 | 5 s |  |
| `WS9a_h1_b2` | CoreV9WdSet | 成立（穷尽） | 346988 | 21 | 28 s |  |
| `WS9a_h2_b3` | CoreV9WdSet | 成立（穷尽） | 356724 | 23 | 26 s |  |
| `WS9a_h2_free` | CoreV9WdSet | 成立（穷尽） | 235666 | 21 | 31 s |  |
| `WS9a_h1_free` | CoreV9WdSet | 成立（穷尽） | 477321 | 21 | 54 s |  |
| `D9s_smoke` | CoreV9D1Auth | 成立（穷尽） | 325230 | 68 | 7 s |  |
| `WS9n_nobind_h2_b2` | CoreV9WdSet | 违例 InvNoStaleVoid | 20811 | 10 | 6 s |  |
| `WS9n_nobind_join` | CoreV9WdSet | 违例 InvJoinBound | 124 | 5 | 2 s |  |
| `WS9n_noR5_h2_b2` | CoreV9WdSet | 违例 InvNoStaleVoid | 16995 | 10 | 5 s |  |
| `WS9n_holdinst_h2` | CoreV9WdSet | 违例 InvRelease | 70 | 5 | 2 s |  |
| `WS9n_v8hold_h2_b2` | CoreV9WdSet | 违例 InvNoStaleVoid | 9965 | 9 | 5 s |  |
| `WS9o_signonly_h2_b2` | CoreV9WdSet | 成立（穷尽） | 85609 | 18 | 11 s |  |
| `WS9o_v8bind_h2_b2` | CoreV9WdSet | 成立（穷尽） | 67710 | 18 | 12 s |  |
| `WS9_n7_t4_nolag` | CoreV9WdSet | 成立（穷尽） | 270964 | 19 | 171 s |  |
| `D9s_smoke2` | CoreV9D1Auth | 违例 InvRecoverReach | 93896 | 58 | 4 s |  |
| `WS9h_n7_h2_b2` | CoreV9WdSet | 成立（穷尽） | 98524 | 17 | 102 s |  |
| `D9s_smoke3` | CoreV9D1Auth | 成立（穷尽） | 5798471 | 78 | 23 s |  |
| `D9_auth_h28_e35` | CoreV9D1Auth | **有界**（未跑完，无违例） | 58034056 | 66(progress) | 202 s |  |
| `D9x_M1_cell_text` | CoreV9D1Auth | 违例 InvRecoverReach | 1200959 | 56 | 9 s |  |
| `D9x_M1_cell_witok` | CoreV9D1Auth | 违例 InvRecoverReach | 112482 | 58 | 4 s |  |
| `D9x_M1b_cell_ownrec` | CoreV9D1Auth | 违例 InvRecoverReachNoA | 315717 | 78 | 5 s |  |
| `D9x_H1_forged_small` | CoreV9D1Auth | 违例 InvRecoverReachNoCell | 548274 | 42 | 6 s |  |
| `D9x_H1_forged_small_witok` | CoreV9D1Auth | 违例 InvRecoverReachNoCell | 65004 | 43 | 4 s |  |
| `D9x_H2a_forged129_sunset` | CoreV9D1Auth | 违例 InvAuthHardCap | 42011 | 38 | 4 s |  |
| `D9x_H2a_control_honest` | CoreV9D1Auth | 成立（穷尽） | 1765780 | 93 | 11 s |  |
| `D9x_H2a_forged129_grad` | CoreV9D1Auth | 违例 PG | 12404550 | 31 | 90 s |  |
| `D9x_H2b_forgedboot` | CoreV9D1Auth | 违例 PB | 9085100 | 32 | 53 s |  |
| `D9x_H2b_forgedboot_max` | CoreV9D1Auth | **有界**（未跑完，无违例） | 64170062 | 42(progress) | 369 s | ovhc=25 ovhf=37 ovh=25 |
| `D9r_text_prem` | CoreV9D1Auth | 成立（穷尽） | 1491869 | 93 | 10 s |  |
| `D9r_text_prem_exit` | CoreV9D1Auth | 成立（穷尽） | 175245 | 93 | 6 s |  |
| `D9r_text_prem_cap` | CoreV9D1Auth | 成立（穷尽） | 4602779 | 94 | 21 s |  |
| `D9r_text_coop_fast` | CoreV9D1Auth | 成立（穷尽） | 24344 | 99 | 3 s |  |
| `D9r_regbug_d2honest` | CoreV9D1Auth | 成立（穷尽） | 21982946 | 95 | 73 s |  |
| `D9n_rec_nod2` | CoreV9D1Auth | 违例 InvRecoverTwoDomain | 348628 | 38 | 5 s |  |
| `D9n_rec_noself` | CoreV9D1Auth | 违例 InvRecoverTwoDomain | 127304 | 40 | 4 s |  |
| `D9n_rec_displace` | CoreV9D1Auth | 违例 InvRecoverNoDisplace | 46846 | 34 | 4 s |  |
| `D9n_rule4` | CoreV9D1Auth | 违例 InvRecoverReachP | 10732 | 41 | 2 s |  |
| `D9n_rec_matured` | CoreV9D1Auth | 违例 InvRecoverReachP | 4906 | 43 | 2 s |  |
| `D9x_M1_cell_stay129` | CoreV9D1Auth | 违例 PM1 | 552344 | 56 | 6 s |  |
| `D9e_roster_n10` | CoreV9D1Auth | 成立（穷尽） | 179447 | 103 | 6 s |  |
| `D9n_fix99_n10` | CoreV9D1Auth | 违例 InvNoForcedExitByEnd | 1483 | 16 | 2 s |  |
| `D9e_roster_n40` | CoreV9D1Auth | 成立（穷尽） | 179447 | 104 | 7 s |  |
| `D9n_fix99_n40` | CoreV9D1Auth | 违例 InvNoForcedExitByEnd | 1414 | 16 | 2 s |  |
| `D9e_roster_n128` | CoreV9D1Auth | 成立（穷尽） | 179447 | 103 | 7 s |  |
| `D9n_fix99_n128` | CoreV9D1Auth | 违例 InvNoForcedExitByEnd | 1541 | 16 | 2 s |  |
| `D9n_fix99_n10_exitday` | CoreV9D1Auth | 违例 PE | 69280 | 50 | 4 s |  |
| `D9e_roster_grad` | CoreV9D1Auth | **有界**（未跑完，无违例） | 62350769 | 79(progress) | 301 s |  |
| `D9e_nofreeze` | CoreV9D1Auth | 成立（穷尽） | 74489282 | 110 | 271 s |  |
| `D9e_nofreeze_grad` | CoreV9D1Auth | **有界**（未跑完，无违例） | 140163211 | 47(progress) | 602 s |  |
| `D9o_ovh_coop` | CoreV9D1Auth | 成立（穷尽） | 1143 | 98 | 2 s | ovhc=6 |
| `D9o_ovh_coop_n6` | CoreV9D1Auth | 成立（穷尽） | 247927 | 93 | 6 s | ovhc=25 |
| `D9o_ovh_nocoop` | CoreV9D1Auth | 成立（穷尽） | 869432 | 95 | 8 s | ovhc=25 ovh=25 |
| `D9o_ovh_nocoop_e30` | CoreV9D1Auth | 成立（穷尽） | 677077 | 94 | 8 s | ovhc=14 ovh=14 |
| `D9o_ovh_grad` | CoreV9D1Auth | 成立（穷尽） | 9841443 | 95 | 36 s | ovhc=25 ovh=25 |
| `D9o_ovh_bound25` | CoreV9D1Auth | 成立（穷尽） | 869432 | 95 | 9 s |  |
| `D9n_ovh_nonode10_24` | CoreV9D1Auth | 违例 P25 | 11854 | 43 | 2 s |  |
| `D9o_ovh_coop_bound7` | CoreV9D1Auth | 成立（穷尽） | 1143 | 98 | 2 s |  |
| `D9n_v8wc_dropstuck` | CoreV9D1Auth | 违例 InvChainAlive | 274 | 23 | 3 s |  |
| `D9n_v8wc_transient` | CoreV9D1Auth | 违例 InvNoTransientEnd | 76 | 14 | 2 s |  |
| `D9n_nolatch` | CoreV9D1Auth | 违例 InvNoReEnable | 4714 | 40 | 3 s |  |
| `D9n_nodl` | CoreV9D1Auth | 违例 InvAuthBound | 49 | 13 | 2 s |  |
| `D9n_noproof` | CoreV9D1Auth | 违例 InvNoPostEndSmallTo129 | 2998 | 38 | 2 s |  |
| `D9_auth_h28_e35_a` | CoreV9D1Auth | 成立（穷尽） | 1042531 | 79 | 9 s |  |
| `D9_auth_h28_e35_b` | CoreV9D1Auth | 成立（穷尽） | 312857 | 79 | 7 s |  |
| `D9_auth_h28_e35_grad_a` | CoreV9D1Auth | 成立（穷尽） | 34637763 | 80 | 114 s |  |
| `D9_auth_h28_e35_grad_cap` | CoreV9D1Auth | 成立（穷尽） | 79349972 | 84 | 316 s |  |
| `D9_auth_h35_e35_a` | CoreV9D1Auth | 成立（穷尽） | 288633 | 77 | 6 s |  |
| `D9_auth_h35_e35_b` | CoreV9D1Auth | 成立（穷尽） | 78133 | 77 | 5 s |  |
| `D9_auth_h35_e35_grad_a` | CoreV9D1Auth | 成立（穷尽） | 35095720 | 80 | 114 s |  |
| `D9_auth_h35_e35_grad_cap` | CoreV9D1Auth | 成立（穷尽） | 79709230 | 84 | 310 s |  |
| `D9_auth_h42_e35_a` | CoreV9D1Auth | 成立（穷尽） | 291407 | 77 | 6 s |  |
| `D9_auth_h42_e35_b` | CoreV9D1Auth | 成立（穷尽） | 80327 | 77 | 6 s |  |
| `D9_auth_h42_e35_grad_a` | CoreV9D1Auth | 成立（穷尽） | 35752457 | 80 | 115 s |  |
| `D9_auth_h42_e35_grad_cap` | CoreV9D1Auth | 成立（穷尽） | 80167585 | 84 | 315 s |  |
| `D9_auth_h35_e35_grad_b` | CoreV9D1Auth | 成立（穷尽） | 9679503 | 81 | 37 s |  |
| `D9_auth_h28_e56_cap` | CoreV9D1Auth | 成立（穷尽） | 1795880 | 81 | 13 s |  |
| `P9w_chain1_vl0` | CoreV9Repin | 成立（穷尽） | 7431 | 42 | 2 s |  |
| `P9w_chain1_vb4_vl0` | CoreV9Repin | 成立（穷尽） | 204706 | 42 | 6 s |  |
| `P9w_chain2_vl0` | CoreV9Repin | 成立（穷尽） | 45807 | 42 | 3 s |  |
| `P9w_chain2_vb8_vl0` | CoreV9Repin | 成立（穷尽） | 518201 | 42 | 6 s |  |
| `P9w_chain1_vl1` | CoreV9Repin | 成立（穷尽） | 7900 | 42 | 3 s |  |
| `P9w_chain1_vb4_vl1` | CoreV9Repin | 成立（穷尽） | 257163 | 42 | 6 s |  |
| `P9w_chain2_vl1` | CoreV9Repin | 成立（穷尽） | 62108 | 42 | 3 s |  |
| `P9w_chain2_vb8_vl1` | CoreV9Repin | 成立（穷尽） | 1144806 | 42 | 7 s |  |
| `P9w_chain1_h12` | CoreV9Repin | 成立（穷尽） | 70444 | 81 | 4 s |  |
| `P9w_chain1_vb4_h12` | CoreV9Repin | 成立（穷尽） | 4944944 | 81 | 14 s |  |
| `P9w_chain2_h12` | CoreV9Repin | 成立（穷尽） | 981406 | 81 | 7 s |  |
| `P9w_chain2_vb8_h12` | CoreV9Repin | 成立（穷尽） | 26175289 | 81 | 57 s |  |
| `P9t_vl1d_vb8` | CoreV9Repin | 成立（穷尽） | 367505 | 42 | 6 s |  |
| `P9t_vl1d_vb12` | CoreV9Repin | 成立（穷尽） | 655195 | 42 | 7 s |  |
| `P9t_vl1d_vb13` | CoreV9Repin | 成立（穷尽） | 720173 | 42 | 6 s |  |
| `P9t_vl1d_vb14` | CoreV9Repin | 违例 InvRepinLands | 648242 | 41 | 5 s |  |
| `P9t_vl1d_vb15` | CoreV9Repin | 违例 InvRepinLands | 680537 | 41 | 6 s |  |
| `P9t_vl1d_vb16` | CoreV9Repin | 违例 InvRepinLands | 713481 | 41 | 5 s |  |
| `P9t_vl1d_vb17` | CoreV9Repin | 违例 InvRepinLands | 753350 | 41 | 5 s |  |
| `P9t_vl1d_vb18` | CoreV9Repin | 违例 InvRepinLands | 782137 | 41 | 6 s |  |
| `P9t_vl12h_vb16` | CoreV9Repin | 成立（穷尽） | 21503304 | 81 | 48 s |  |
| `P9t_vl12h_vb24` | CoreV9Repin | 成立（穷尽） | 35630746 | 81 | 75 s |  |
| `P9t_vl12h_vb28` | CoreV9Repin | 违例 InvRepinLands | 37821507 | 80 | 78 s |  |
| `P9t_vl12h_vb30` | CoreV9Repin | 违例 InvRepinLands | 40253462 | 80 | 83 s |  |
| `P9t_vl12h_vb32` | CoreV9Repin | 违例 InvRepinLands | 42086835 | 80 | 86 s |  |
| `P9t_vl12h_vb34` | CoreV9Repin | 违例 InvRepinLands | 43606661 | 80 | 89 s |  |
| `P9t_vl12h_vb36` | CoreV9Repin | 违例 InvRepinLands | 45688633 | 80 | 93 s |  |
| `P9t_vl0_vb4` | CoreV9Repin | 成立（穷尽） | 86134 | 42 | 3 s |  |
| `P9t_vl0_vb40` | CoreV9Repin | 成立（穷尽） | 413680 | 42 | 6 s |  |
| `P9c_vl1d_chains1` | CoreV9Repin | 成立（穷尽） | 257163 | 42 | 6 s |  |
| `P9c_vl1d_chains2` | CoreV9Repin | 成立（穷尽） | 1144806 | 42 | 8 s |  |
| `P9c_vl1d_chains3` | CoreV9Repin | 违例 InvRepinLands | 1454837 | 41 | 8 s |  |
| `P9c_vl1d_chains4` | CoreV9Repin | 违例 InvRepinLands | 1460321 | 41 | 7 s |  |
| `P9c_vl1d_chains6` | CoreV9Repin | 违例 InvRepinLands | 1147408 | 41 | 7 s |  |
| `P9c_vl12h_chains1` | CoreV9Repin | 成立（穷尽） | 4944944 | 81 | 15 s |  |
| `P9c_vl12h_chains2` | CoreV9Repin | 成立（穷尽） | 26175289 | 81 | 57 s |  |
| `P9c_vl12h_chains3` | CoreV9Repin | 成立（穷尽） | 61387308 | 81 | 128 s |  |
| `P9c_vl12h_chains4` | CoreV9Repin | 成立（穷尽） | 100406632 | 81 | 207 s |  |
| `P9c_vl12h_chains6` | CoreV9Repin | 违例 InvRepinLands | 135876793 | 80 | 287 s |  |
| `P9c_vl12h_chains8` | CoreV9Repin | 违例 InvRepinLands | 124868220 | 80 | 268 s |  |
| `P9m_at16_by37` | CoreV9Repin | 成立（穷尽） | 42 | 42 | 2 s |  |
| `P9n_last_chain2_vl0` | CoreV9Repin | 违例 InvRepinLands | 115334 | 41 | 4 s |  |
| `P9n_last_chain2_vl1` | CoreV9Repin | 违例 InvRepinLands | 143553 | 41 | 4 s |  |
| `P9n_last_chain1_vl1` | CoreV9Repin | 违例 InvRepinLands | 10696 | 42 | 3 s |  |
| `P9n_last_chain1_vb4_vl0` | CoreV9Repin | 违例 InvRepinLands | 356034 | 41 | 5 s |  |
| `P9r_last_chain1_vl0` | CoreV9Repin | 成立（穷尽） | 9417 | 42 | 3 s |  |
| `P9n_at18_by38` | CoreV9Repin | 成立（穷尽） | 42 | 42 | 2 s |  |
| `P9n_at18_refused` | CoreV9Repin | 违例 InvRepinLands | 41 | 41 | 2 s |  |
| `B9_repin_at15` | CoreV8BA | 成立（穷尽） | 76 | 76 | 2 s | pv=38 anch=38 stall=37 |
| `B9_repin_at16` | CoreV8BA | 违例 InvNoExit | 50 | 50 | 3 s | pv=49 stall=48 |
| `B9_repin_at16_lag1` | CoreV8BA | 违例 InvNoExit | 50 | 50 | 2 s | pv=49 stall=48 |
| `B9_repin_at16_lag2` | CoreV8BA | 违例 InvNoExit | 50 | 50 | 3 s | pv=49 stall=48 |
| `B9n_repin_at16_lag3` | CoreV8BA | 违例 InvNoExit | 50 | 50 | 2 s | pv=49 stall=48 |
| `B9n_repin_at17` | CoreV8BA | 违例 InvNoExit | 50 | 50 | 2 s | pv=49 stall=48 |
| `B9n_repin_at18_v8` | CoreV8BA | 违例 InvNoExit | 50 | 50 | 3 s | pv=49 stall=48 |
| `K9_strict_7_128` | CoreV8Class2 | 成立（穷尽） | 8357 | 1 | 2 s |  |
| `K9_strict_21_385` | CoreV8Class2 | 成立（穷尽） | 74460 | 1 | 5 s |  |
| `K9_strict_d1_129` | CoreV8Class2 | 成立（穷尽） | 130 | 1 | 2 s |  |
| `K9n_text_7_128` | CoreV8Class2 | 违例 InvVoidable | - | (progress) | 2 s |  |
| `K9o_brakeM_strict` | CoreV8Class2 | 违例 InvBrakeReachM | - | (progress) | 2 s |  |
| `C9r_vo5_lag26_re47` | CoreV9VetoCap | 成立（穷尽） | 6679958 | 135 | 28 s |  |
| `C9_vo5_recover` | CoreV9VetoCap | 违例 InvVo | 1504 | 8 | 2 s |  |
| `C9o_vo5_recover_left` | CoreV9VetoCap | **有界**（未跑完，无违例） | 166115985 | 48(progress) | 602 s | left=7 |
| `M9_n129_hs22_a22_spd4` | CoreV8Wd2 | 成立（穷尽） | 94 | 34 | 3 s | blk=29 hold=1 |
| `M9_n129_hs22_a22_spd4_fine` | CoreV8Wd2 | 成立（穷尽） | 153 | 34 | 5 s | blk=29 hold=1 |
| `M9_n129_hs22_a22_1h` | CoreV8Wd2 | 成立（穷尽） | 974 | 194 | 10 s | blk=169 hold=1 |
| `M9_n129_hs14_a30_spd4` | CoreV8Wd2 | 成立（穷尽） | 195 | 35 | 3 s | blk=29 hold=1 |
| `M9_n129_hs14_a30_spd4_fine` | CoreV8Wd2 | 成立（穷尽） | 254 | 34 | 5 s | blk=29 hold=1 |
| `M9_n129_hs14_a30_1h` | CoreV8Wd2 | 成立（穷尽） | 1305 | 194 | 9 s | blk=169 hold=1 |
| `M9_n129_hs1_a43_spd4` | CoreV8Wd2 | 成立（穷尽） | 195 | 34 | 4 s | blk=29 hold=1 |
| `M9_n129_hs1_a43_spd4_fine` | CoreV8Wd2 | 成立（穷尽） | 254 | 34 | 4 s | blk=29 hold=1 |
| `M9_n129_hs1_a43_1h` | CoreV8Wd2 | 成立（穷尽） | 1305 | 194 | 9 s | blk=169 hold=1 |
| `M9_n24_hs4_a5_1h` | CoreV8Wd2 | 成立（穷尽） | 2639 | 194 | 41 s | blk=169 hold=1 |
| `M9_n24_hs1_a8_1h` | CoreV8Wd2 | 成立（穷尽） | 2639 | 194 | 48 s | blk=169 hold=1 |
| `M9_n59_hs10_a10_1h` | CoreV8Wd2 | 成立（穷尽） | 974 | 193 | 11 s | blk=169 hold=1 |
| `M9_n59_hs1_a19_1h` | CoreV8Wd2 | 成立（穷尽） | 1305 | 195 | 9 s | blk=169 hold=1 |
| `M9_n59_hs1_a19_spd4` | CoreV8Wd2 | 成立（穷尽） | 195 | 35 | 3 s | blk=29 hold=1 |
| `M9n_v7_n129_hs30_a14` | CoreV8Wd2 | 违例 InvNoAdvEnd | 24 | 8 | 3 s | hold=1 |
| `M9n_v7_n129_hs22_a22` | CoreV8Wd2 | 违例 InvNoAdvEnd | 24 | 8 | 3 s | hold=1 |
| `M9o_v8_n129_hs14_a30_any` | CoreV8Wd2 | 违例 InvNoAdvEndAny | 26 | 7 | 2 s | hold=1 |
| `M9r_v8_n129_hs30_a43` | CoreV8Wd2 | 成立（穷尽） | 2568 | 195 | 28 s | blk=169 hold=1 |
| `M9r_v8_n129_hs43_a64_spd4` | CoreV8Wd2 | 成立（穷尽） | 3515 | 36 | 21 s | blk=29 hold=1 |
| `R9n_v7bind_replay` | CoreV8Root | 违例 InvNoCrossReplay | 14058 | 4 | 3 s |  |
| `R9r_v8` | CoreV8Root | 成立（穷尽） | 3381654 | 16 | 95 s |  |
| `WS9r2_h2_b2` | CoreV9WdSet2 | 成立（穷尽） | 72411 | 17 | 12 s |  |
| `WS9x_M2_latejoin` | CoreV9WdSet2 | 违例 InvJoinReach | 149 | 6 | 2 s |  |
| `WS9x_M2_stranded` | CoreV9WdSet2 | 违例 InvNewNotStranded | 69 | 5 | 3 s |  |
| `WS9o_M2_latejoin_inset` | CoreV9WdSet2 | 违例 InvJoinReach | 165 | 5 | 2 s |  |
| `WS9x_M2_i49_lit_n5` | CoreV9WdSet2 | 成立（穷尽） | 678828 | 22 | 45 s |  |
| `WS9x_M2_i49_lit_n5b` | CoreV9WdSet2 | 成立（穷尽） | 186880 | 20 | 20 s |  |
| `WS9h_lit_h1_b1` | CoreV9WdSet2 | 成立（穷尽） | 90499 | 18 | 12 s |  |
| `WS9h_lit_h2_b2` | CoreV9WdSet2 | 成立（穷尽） | 98049 | 18 | 12 s |  |
| `WS9h_lit_late_h2_b2` | CoreV9WdSet2 | 成立（穷尽） | 967700 | 22 | 50 s |  |
| `WS9h_pre2_h2_b2` | CoreV9WdSet2 | 成立（穷尽） | 79795 | 18 | 12 s |  |
| `WS9g_lit_h2_b3` | CoreV9WdSet2 | 违例 InvNoStaleVoid | 31282 | 11 | 7 s |  |
| `WS9a_lit_h2_free` | CoreV9WdSet2 | 成立（穷尽） | 233118 | 20 | 30 s |  |
| `WS9a_lit_late_h2_free` | CoreV9WdSet2 | 成立（穷尽） | 1384180 | 24 | 75 s |  |
| `WS9n_lit_noR5_h2_b2` | CoreV9WdSet2 | 违例 InvNoStaleVoid | 17066 | 10 | 5 s |  |
| `A9x_M3_add_after_end` | CoreV9Add | 违例 AddKeepsGov | 7 | 3 | 2 s |  |
| `A9x_M3_add_after_end_3` | CoreV9Add | 违例 AddKeepsGov | 23 | 4 | 2 s |  |
| `A9o_M3_add_in_window` | CoreV9Add | 成立（穷尽） | 9 | 3 | 2 s |  |
| `Gr9_base` | CoreV9Grad | 成立（穷尽） | 2999650 | 15 | 123 s |  |
| `Gr9_sune_first` | CoreV9Grad | 成立（穷尽） | 3185201 | 15 | 131 s |  |
| `Gr9_height_first` | CoreV9Grad | 成立（穷尽） | 3223406 | 15 | 130 s |  |
| `Gr9_newshard` | CoreV9Grad | 成立（穷尽） | 2057447 | 15 | 85 s |  |
| `Gr9_g5_m5k4` | CoreV9Grad | 成立（穷尽） | 9471534 | 16 | 278 s |  |
| `Gr9_forgedbit` | CoreV9Grad | **有界**（未跑完，无违例） | 4298127 | 15(progress) | 421 s |  |
| `Gr9n_kofm` | CoreV9Grad | 违例 InvGradNeedsRun | 437 | 7 | 3 s |  |
| `Gr9n_noreset` | CoreV9Grad | 违例 InvGradNeedsRun | 6787 | 8 | 3 s |  |
| `Gr9n_clock` | CoreV9Grad | 违例 InvNoClockGrad | 97 | 6 | 2 s |  |
| `Gr9n_nolastbad` | CoreV9Grad | 违例 InvGradCross | 11604 | 9 | 4 s |  |
| `Gr9n_restart` | CoreV9Grad | 违例 InvDepositPostGrad | 8169 | 9 | 3 s |  |
| `Gr9n_restart2` | CoreV9Grad | 违例 InvNoRestart | 8545 | 9 | 3 s |  |
| `Gr9n_bspay` | CoreV9Grad | 违例 InvBackstopDepositOnly | 21849 | 10 | 4 s |  |
| `Gr9n_eligalways` | CoreV9Grad | 违例 InvNoColdForNewShard | 954 | 7 | 3 s |  |
| `Gr9n_forged_cross` | CoreV9Grad | 违例 InvGradCross | 1770 | 7 | 2 s |  |
| `Gr9p_grad` | CoreV9Grad | 违例 ProbeNoGrad | 2735 | 8 | 3 s |  |
| `Gr9p_newshard_grad` | CoreV9Grad | 违例 ProbeNoGrad | 2173 | 8 | 3 s |  |
| `Gr9p_lategrad_dep` | CoreV9Grad | 违例 ProbeNoLateGradDeposit | 3162 | 8 | 3 s |  |
| `Gr9p_lagdep` | CoreV9Grad | 违例 ProbeNoLagDeposit | 22128 | 10 | 4 s |  |
| `Gr9x_flip_laterbad` | CoreV9Grad | 违例 InvFlipNotBlockedByLaterBad | 11161 | 9 | 3 s |  |
| `Gr9x_flip_laterbad_newshard` | CoreV9Grad | 违例 InvFlipNotBlockedByLaterBad | 11374 | 9 | 4 s |  |
| `U9_dual_off` | CoreV9Dual | 成立（穷尽） | 339 | 11 | 2 s |  |
| `U9_dual_advE` | CoreV9Dual | 成立（穷尽） | 687 | 11 | 2 s |  |
| `U9_dual_advG` | CoreV9Dual | 成立（穷尽） | 687 | 11 | 3 s |  |
| `U9n_single_advE` | CoreV9Dual | 违例 InvDualGate | 31 | 6 | 2 s |  |
| `U9n_flags_advG` | CoreV9Dual | 违例 InvDualGate | 34 | 9 | 2 s |  |
| `U9n_repin_Eonly_pair` | CoreV9Dual | 违例 InvSetTtlPair | 27 | 9 | 2 s |  |
| `U9n_repin_Eonly_frozen` | CoreV9Dual | 违例 InvNoFrozenDual | 82 | 11 | 2 s |  |
| `U9p_stall_advG` | CoreV9Dual | 违例 ProbeNoStall | 56 | 7 | 2 s |  |
| `WS9g_lit_h1_b3` | CoreV9WdSet2 | 违例 InvNoStaleVoid | 15068 | 9 | 5 s |  |
| `WS9_lit_n7_t4_nolag` | CoreV9WdSet2 | 成立（穷尽） | 265318 | 18 | 156 s |  |
| `WS9_n7_t5_nolag` | CoreV9WdSet | 成立（穷尽） | 557254 | 21 | 317 s |  |
| `D9x_M1_cell_mono` | CoreV9D1Auth | 违例 InvRecoverReachNoK | 9868 | 57 | 3 s |  |
| `D9x_H1_forged_small_mono` | CoreV9D1Auth | 违例 InvRecoverReachNoCell | 3242 | 48 | 2 s |  |
| `D9e_roster_grad_n10` | CoreV9D1Auth | 成立（穷尽） | 4808273 | 92 | 20 s |  |
| `WS9x_M2_latejoin_q` | CoreV9WdSet2 | 违例 PM2 | 286 | 6 | 3 s |  |
| `WS9o_M2_latejoin_q_inset` | CoreV9WdSet2 | 成立（穷尽） | 960813 | 22 | 48 s |  |
| `C9_vo5_recover_newer` | CoreV9VetoCap | 违例 InvVo | 2783058 | 57 | 13 s |  |
| `P9m_at16_by36` | CoreV9Repin | 成立（穷尽） | 42 | 42 | 2 s |  |
| `P9n_at18_by37` | CoreV9Repin | 违例 InvLandsBy | 39 | 39 | 2 s |  |
| `B9_repin_age16_lag1` | CoreV8BA | 成立（穷尽） | 78 | 76 | 2 s | pv=39 anch=39 stall=38 |
| `B9o_repin_age16_lag2` | CoreV8BA | 违例 InvNoExit | 89 | 76 | 2 s | pv=49 anch=39 stall=48 |
| `P9t_vl12h_vb25` | CoreV9Repin | 成立（穷尽） | 37196982 | 81 | 77 s |  |
| `P9t_vl12h_vb26` | CoreV9Repin | 成立（穷尽） | 38704481 | 81 | 82 s |  |
| `P9t_vl12h_vb27` | CoreV9Repin | 违例 InvRepinLands | 36500997 | 80 | 77 s |  |
| `G2_E3b_ms4_halt_advalive` | CoreV8 (main) | 成立（穷尽） | 407 | 63 | 3 s | stall<=0 live<=1 |
| `G2_B05s4_ad4_M_b2` | CoreV8 (main) | 成立（穷尽） | 424578 | 64 | 114 s | stall<=55 live<=35 |
| `C9_vo5_recover2` | CoreV9VetoCap | 违例 InvVo | 1378 | 8 | 2 s |  |
| `C9_vo5_recover2_newer` | CoreV9VetoCap | 成立（穷尽） | 23198127 | 122 | 84 s |  |
| `C9r2_vo5_lag26_re47` | CoreV9VetoCap | 成立（穷尽） | 6679958 | 136 | 27 s |  |

`results.log` 的 `NOTE` 行（清单替换、按 PID 停止的运行、脚本改动）：

- `16:19:45 NOTE lists/00_smoke.sh finished`
- `16:30:59 NOTE lists/01_c1_ws.sh finished`
- `16:34:55 NOTE lists/02_c1_d1.sh stopped by PID during its first run (D9_auth_h28_e35, 5 NVals: > 36 M states at depth 61, no result line); replaced by lists/02b_c1_d1.sh (same items, reordered: joint-review probes and #4 / #5 / #9 first, the wide #3 runs split and last)`
- `16:35:11 NOTE run9.sh: the two 'rm -rf states jtmp' lines inherited from run8.sh replaced by a find -delete confined to runs/<name>/{states,jtmp} (edited while no JVM was running); D9_auth_h28_e35 line above = run cut by the stop at about 3 min (bounded); D9_auth_h28_e35_grad was started by the list after the first kill and stopped at 6 s (no result)`
- `16:45:12 NOTE D9x_H2b_forgedboot_max stopped by PID after about 6 min (measurement run, bounded; the violation itself is D9x_H2b_forgedboot)`
- `16:49:50 NOTE lists/02b_c1_d1.sh stopped by PID during D9r_text_prem (TMAX = 112 with witness breaks and Vault exit: > 71 M states at depth 98 after 5 min; the remaining G-REC runs of that size would not fit); the waiting lists 03 / 04 / 05 were stopped before they started; everything is re-queued in ONE script lists/10_master.sh (D1 runs with TMAX = 84 as lists/02c_c1_d1.sh)`
- `17:03:31 NOTE CoreV9D1Auth.tla edited while the queue was running (runs copy the module when they start): ghosts ovh / ovhF saturate at 27 d and smallDl keeps only 'a small-epoch deadline >= BOOT_SUNSET_ETH exists' (pure state-space reduction: no transition or invariant changes; TrackOvh values above 27 are no longer distinguished). Runs up to D9n_fix99_n10_exitday used the unreduced module. D9e_roster_grad (unreduced, > 69 M states at depth 37) stopped by PID after 5 min; it is repeated in lists/07_follow.sh`
- `17:03:57 NOTE CoreV9D1Auth.tla second reduction (queue running): with GradMay the graduation latch is set only at an epoch boundary or the day after it (the day inside an epoch matters only through its position relative to the boundary; the day after the boundary is the worst case for the overhang). Runs started after this line use it`
- `17:07:26 NOTE CoreV9D1Auth.tla: premise ghost blkR corrected (it was also set while a proposal for the SAME record was pending, which made InvRecoverReachP nearly vacuous on the main path); the D9r_text_prem* / D9n_rule4 / D9n_rec_matured / D9x_M1b_cell_ownrec lines ABOVE this note used the uncorrected ghost and are superseded by the re-runs of lists/07_follow.sh`
- `17:42:26 NOTE lists/02c_c1_d1.sh finished`
- `18:29:37 NOTE WS9x_M2_latejoin / WS9o_M2_latejoin_inset (InvJoinReach) fired in a transient state (the late seat had signed, the other honest seats had not yet): not the R9-M2 counterexample; superseded by WS9x_M2_latejoin_q / WS9o_M2_latejoin_q_inset (lists/07_follow.sh)`
- `18:32:50 NOTE lists/03b_c1_rest.sh finished`
- `18:53:05 NOTE lists/04_c2_grad.sh finished`
- `18:53:23 NOTE lists/05_c2_dual.sh finished`
- `19:01:21 NOTE lists/06_long.sh finished`
- `19:01:21 NOTE lists/10_master.sh finished`
- `19:10:56 NOTE C9_vo5_recover_newer (lists/07) is NOT a valid counterexample: its trace has an aged re-anchor and a recovery re-anchor 4 days apart, impossible with one chainOp cell and a 21 d time lock; CoreV9VetoCap.tla now keeps any two re-anchors >= 21 d apart when RecoverOn; re-run as lists/08_vo.sh`
- `19:14:41 NOTE lists/07_follow.sh finished`
- `19:16:34 NOTE lists/08_vo.sh finished`

附录 C.4 数值复算（`stats9.py` / `stats9.out`）：

```
#42 183 1096 15782400 94694400 (expect 183 1096 15782400 94694400);  94694400 s = 1096 d
#43 recovery: propose age <= 3 d, + 21 d lock = 24 d <= RECOVER_EXEC_AGE_MAX 25 d = 25.0 d = CRV_MAX_AGE 26 d - 1 d; final after T_PEND 2 d => proposal window = days 2..3 of the record, execution margin = 1 .. 2 d; rotation margin after it = 1 .. 3 d
#44 re-pin: 16 + 21 = 37 <= 39, margin 2 d; 1382400 s = 16.0 d; v8 18 + 21 = 39 margin 0
#47 EV-G: 33 + 8 = 41 < 43
F* = 5.836e-14  F*35 = 3.839e-10
#46 T(n) = floor(n/2)+1 for every n in 408..512: True [] ; holds from n = 400 on (within 380..512)
#46 n in 513..1024 (every 7th and 1024): binomial terms <= floor(n/2)+1: True []
#45 forge n=1024: 30% 3.16e-41  1/3 1.59e-28  40% 4.06e-11   (text: 3.2e-41 / 1.6e-28 / 4.1e-11)
#45 block n=1024 (>= 512 absent): 35% 5.73e-23  40% 6.15e-11  1/3+10% 1.04e-05   (text: 6.1e-24 / 8.3e-12 / 5.6e-6)
#45 smallest n > 512 with P[block | 40%%] <= 1e-6: 553 (text GR_GRAD_N = 523); n = 522: 2.387e-06  523: 1.893e-06  524: 2.287e-06
R9-M5 arithmetic: smallest x of abstaining outsiders that blocks a 24 + x recheck set: 12 ; n = 24 alone tolerates 7 missing
R9-M3(2): execution margin 1..2 d < VOID_DELAY 3 d => one voided veto of another shard's D1 chain makes the proposal miss RECOVER_EXEC_AGE_MAX
#45 note: the blocking figures of the text (6.1e-24 / 8.3e-12 / 5.6e-6; GR_GRAD_N = 523) are NOT reproduced by an i.i.d. binomial with p = adversary + non-responding (5.7e-23 / 6.2e-11 / 1.0e-5; smallest n = 553) nor with p = a + (1 - a) d (1.2e-27 / 1.6e-17 / 6.2e-11); the forging figures are reproduced.  The sampling model of the GR design (not among the inputs of this round) is needed.
```

---

## 第八轮（v10）：ES-D11-CORE v10 的 TLA+ 复验

> 任务：T4 形式化验证第八轮 · 2026-11-28 · 只写 `〈模型目录〉/v10/**` 与本 README 末尾的本节；未改设计稿、未改仓库、未派子代理。
> 对象：`〈内部文稿 es-d11-core-v10〉`（附录 C；§4.5.3 / §4.5.4 与说明 16 v10、20、21、22；§4.6.6 §7.2；§4.6.7.2a / §4.6.7.5；§5.7 I-64…I-73）、`〈内部文稿 es-d3-v12〉`（只用到其与 CORE v10 相接的口径）、`〈源机器数据盘〉/niumeta-seed-beacon-spec-v2.8.md`（§4.6、§8.5 第 10 条、§19）。运行中途（20:06）协调方追加：联合复审 v10（`〈源机器数据盘〉/niumeta-joint-review-v10.md`）§6 末的配置——R10-H1、R10-M1 在 A 组之后优先，**在 v10 文本上复现并给最短轨迹，不把候选改法放进模型**；有余力再跑 R10-M4。
> 优先级：① 附录 C.1 A 组 15 项 → ② 复审 v10 的 R10-H1 / R10-M1（及 R10-M4、R10-M5、R10-L2）→ ③ B 组 9 项。
> 全部数字取自 `v10/results.log` 与 `v10/runs/<名称>/tlc.log`；反例在 `v10/traces/`；全部运行一览在 R8-7。前七轮各节原样保留。运行条件：**全程串行、任一时刻一个 JVM、8 线程、堆 6 GiB + 堆外 6 GiB**；A 组单次上限 1 800 s（实际最长 557 s），其余 ≤ 420 s（A 组清单内的 D1 运行统一设 900 s）；等待一律 `sleep` / `tail --pid` 阻塞，没有 `pgrep` 轮询；操作记录见 R8-6。

### R8-0 结论

**A 组 15 项（阻不可变 CRV 冻结）**

| # | 项 | 状态 | 说明 |
|---|---|---|---|
| 1 | 小届轮换带证明（N7-2） | **闭合**；I-64 须带前提 | N7-2 的 43 步反例消除，被俘获小届写不进伪造记录；“自 t₀ 起 Working 保持 129”下 23 天内恢复（穷尽）。I-64 **原式**违例（N8-2：提案后 Working 回落、小届带 final 证明继续轮换）。届长 7–9 天：{7, 9} 缩小配置穷尽、{7, 8, 9} 有界 |
| 2 | 小届 → 129 一律成熟证明（N7-1 (a)） | **闭合** | `InvAuthHardCap`、`PG` 穷尽成立（3 162 万个状态）；v9 规则负控复现 |
| 3 | 毕业做硬（N7-1 (b)） | **闭合** | 伪造 `d1Boot` 记录上不了链、`ovhF = 0`、毕业后小届授权 ≤ 25 天，穷尽（第七轮只有有界测量） |
| 4 | 重锚次序判据 + P-ii + 被俘获 129 席届 | **不闭合** | 次序判据本身成立（P-i / P-iii；P-ii 在隔离配置下 24 天内执行，2 100 万个状态穷尽）、v9 判据负控复现；但 **P-ii 在 v10 文本上可被永久挡住**（N8-1 = R10-H1 (a)(b)） |
| 5 | P-iii 执行复核与 `vo` 容量（N7-4） | **P-i / P-iii 闭合；I-67 末句不成立** | 执行时选记录下 `InvVo` 穷尽成立（6 089 万）；P-ii 入区违例（N8-3，6 步） |
| 6 | P-ii / P-iii 顶替 P-i（N7-3） | **闭合** | 带前提成立；“无顶替”“P-i 可顶替 P-iii”两个负控查出 |
| 7 | 死提案清除 | **P-i / P-iii 闭合；P-ii 不闭合** | `authGen` 判据不清活提案、旧提案不复活；P-ii 的 `recHash` 判据清掉活提案、`InvDeadClearSafe` 违例（N8-1） |
| 8 | `STOP_JOIN` 并集门限、少数不续期、RESUME-7 | **闭合** | N = 5（含迟到席）、N = 7（含迟到席，154 万个状态）全套成立；三个新负控与两个旧负控查出；残余 (γ) 照旧 |
| 9 | `ADD(s)` 核新片 D1 可授权 | **闭合** | 一步 / 两步（含执行时重核）成立；“只在提案时核”也被查出 |
| 10 | 执行时选记录：作废否决下的余量 | **闭合（Working 保持 129）** | k = 1…3 次作废否决：t₀ + 23 d + k × (3 d + 作废时延)；固定提案记录一次否决即错过；执行者可择优见 N8-5 |
| 11 | P-iii 须 D2 关窗 | **按附录口径闭合**；另有旁路 | I-70 成立、去前置负控查出；同一伪造名册经带成熟证明的 `rotate` 照样写入（N8-4 = R10-M4，取决于 D2-12） |
| 12 | D1 授权模型全集 | **闭合** | I-48 (a)–(h) 在 14 个配置穷尽成立（最大 6 994 万个状态）；TLA-7 五个负控全部复现 |
| 13 | G-REC 全集（无前提幽灵量） | **带“Working 保持 129”前提闭合** | 见证链可断 / 金库已退出 / 小届被俘获 / final 读口出错，23 天；五个负控全部复现（`rec_displace` 只在长信任窗内可达） |
| 14 | 悬垂界对一切小届 | **闭合** | 被俘获小届 ≤ 25 天、`ovhF = 0`（3 109 万个状态穷尽）；守 CRV-NODE-10 时 8 天（= 7 d + `T_PEND`，O8-2） |
| 15 | 第七轮闭合项回归 | **逐值相同** | D1 模型成对运行、消息层、`vo` 容量、加片、重钉、类计数、类界、双层闸 |

**即：15 项中 2、3、6、8、9、12、14、15 闭合；1、10、13 在“Working 自 t₀ 起保持 129”的前提下闭合（I-64 原式须改，N8-2）；11 按附录口径闭合但其目的另受 D2-12 制约（N8-4）；4、5、7 不闭合——三者都落在背离重锚 P-ii 上：v10 给 P-ii 新加的死判据与沿用的提案前置（N8-1，高）、P-ii 入区的 `vo` 容量（N8-3，中低）。另 N8-5（P-iii 执行可择优）须冻结前定。按本轮结果，不可变 CRV 尚不能冻结。N7-1 / N7-2 在 v10 改法下消除；129 席届保留纯签名轮换没有带出小届一侧的新反例，带出的是 N8-1（被俘获的 129 席届用它清掉 P-ii）。**

**复审 v10 的配置**：R10-H1 (a)(b)、R10-M1、R10-M4、R10-M5 (a)(b)、R10-L2 全部在 v10 文本上复现（R8-4.15），R10-L1 的 48 窗复算一致。

**B 组 9 项（阻相应可换部件 / NiuMeta 侧上线）**

| # | 项 | 状态 |
|---|---|---|
| 16 | 复核层单向锁存 | 所查性质成立（缩小常量），四个负控查出；残余两处复现（N8-6 = R10-M5） |
| 17 | 毕业交叉核段尾 | N7-5 消除，回归逐值相同；对伪造毕业位的纵深变弱（N8-7，低） |
| 18 | 双层闸其余性质 | **部分**：三条回归 + 锁存相接部分；其余 6 条未做 |
| 19 | 方案 C + D4-25 | 成立，两个负控查出 |
| 20 | 退出后换库可达 | 成立（抽象），规则 4 负控查出 |
| 21 | 额度算术、`G2 / liftBoot`、多片 | **未做** |
| 22 | 侧树 | 所查三条成立（缩小实例），三个负控查出 |
| 23 | 信标搁置上限 / 后继钥轮 / 怠工观测 | 成立，四个负控查出；O8-4（= R10-L2） |
| 24 | 复核宇宙与锁存的耦合 | 净增上限成立；**48 窗**（文稿约 52，N8-8）；抽样冻结 / 钥龄未建 |

**无盗取、多付、改去向类问题。**

### R8-1 文件清单（`v10/`）

| 文件 | 内容 |
|---|---|
| `CoreV10D1Auth.tla`（由 `../v9/CoreV9D1Auth.tla` 改写） | **D1 授权模型的 v10 版**（A 组第 1–4、6、7、10–14 项；B 组第 20 项；复审 v10 R10-H1 / M1 / M4）。v10 合约规则作成开关集合 `V10`：`sp`（说明 20：`act[0].n < 129` 的 `rotate` 必带证明，目标小届读 final、目标 129 席读成熟）、`ord`（重锚次序判据 `rec ≠ act[0]` + 快照先后，P-i 执行须仍超龄）、`disp`（P-ii / P-iii 顶替 P-i）、`dead`（死提案清除与 `authGen`）、`xsel`（P-iii 执行时选记录）、`xnew`（只取 N7-4 一条：固定提案记录须新于 `act[0]`）、`d2w`（P-iii 须同片 D2 关窗）；模型特征 `pii`（背离重锚 P-ii：提案按字面须成熟状态里已有 `act[0].k` 号记录、同片 D2 联署、21 d、执行只核 `rec ≠ act[0]` 与龄窗；`pii_xhash` = 另一读法“执行也核 `recHash`”）。新对手能力：`Cap129`（129 席届被俘获，纯签名写伪造记录，快照取合约允许的任一值）、`RForge`（被俘获的小 Working 终结一块写入伪造 129 席名册：`d2cap` = 须被俘获 / 基金会 D2 联署检查点，`any` = D2-12 不成立时诚实 D2 也照签）、`VK / VLAT`（另一片 D1 链对待生效 P-iii 的否决 k 次，各在 `VLAT` 天后被作废，作废后延迟 72 h）。`ELEN` = 真实届长取值集合（`CRV_EPOCH_MIN` 仍 7 d）。`T0Stay` = I-64 的前提“自 t₀ 起 Working 保持 129”。`V10 = {}` 且新常量取中性值时状态图 = `CoreV9D1Auth`（逐值回归，`D10v_* / D10r_*` 成对运行）。**模块内没有任何候选改法**（协调方 20:06 指示；起初放入的 `pii_any / pii_nodead` 两个开关在任何结果产生前删去） |
| `CoreV10WdSet2.tla`（`mkset10.py` 由 `CoreV9WdSet2.tla` 逐处替换生成） | **消息层的 v10 并入规则**（A 组第 8 项）：`JoinRule = "v10"`（`STOP_JOIN`：`|S| ≥ 1 ∧ |stopSet ∪ S| ≥ T_stop ∧ (|S| ≥ T_stop ∨ S ⊄ stopSet)`；`|S| < T_stop` 不改 `stopUntil`）/ `"v9"`（= 第七轮模块）/ `"v10ext"`（负控：并集门限但任何并入都续期）；`R7`（RESUME-7；`FALSE` = 负控）；幽灵量 `mext` |
| `CoreV10VetoCap.tla`（`CoreV9VetoCap` + 背离重锚入区 `DevOn`） | **`vo` 容量引理**（A 组第 5 项；I-67 末句）：v10 的 P-iii = `RecNewer = TRUE` 且写入值为龄 2…25 d 的任一 final 记录；P-ii 写入成熟头记录、不要求新于 `act[0]` |
| `CoreV10Add.tla`（`CoreV9Add` + 前置与两步） | **`ADD(s)`**（A 组第 9 项；I-69）：`AddPre = none / prop / v10`、提案与执行两步（其间窗可终止、新片 Working 可变） |
| `CoreV10Latch.tla`（新写） | **复核层单向锁存**（B 组第 16、24 项；复审 v10 R10-M5）：宇宙 = 基金会席 + 诚实社区 + 对手身份，净增上限，逐窗签名 / 弃签 / 签假，锁存计数、冲突举证置停、换库继承；`LatchMode = v10 / v9 / size / clear` |
| `CoreV10Grad.tla`（`CoreV9Grad` + `CrossMode = "v10"`） | **毕业交叉核段尾 `grad_height`**（B 组第 17 项；I-72）；`TrackBad` 幽灵量记全部亲见不合格窗 |
| `CoreV10Stale.tla`、`CoreV10Side.tla`、`CoreV10Pin.tla`（新写小模型） | 方案 C + D4-25（第 19 项）；侧树窗作用域键 / 逐窗绝对核对 / 逐窗自审（第 22 项）；信标钉高的份额、怠工记录、搁置上限与后继钥轮（第 23 项；复审 v10 R10-L2） |
| 沿用模块（经 `gen10.sh` 从 `../v9`、`../v8` 复制进运行目录）：`CoreV9D1Auth`、`CoreV9Repin`、`CoreV9Dual`、`CoreV8Wd2`、`CoreV8Class2` | 逐值回归的对照方与第 15 项 |
| `run10.sh` / `gen10.sh` / `runlist.sh` / `waitl.sh` / `rv.sh`；`d1x.sh`、`d1v9.sh`、`ws10.sh`、`gr10.sh`、`rp10.sh`、`wd10.sh`；`lists/*.sh` | 运行脚本（一把运行锁 + 一把队列锁，任一时刻一个 JVM；模块在每次运行开始时复制进运行目录）与各批清单 |
| `trc.py` / `mktrace.sh` / `traces/`；`summ9.py`；`stats10.py` / `stats10.out`；`parts/`、`build_readme10.py`、`results.log` | 反例压缩、结果转表、附录 C.4 与复审 v10 数值的精确复算、本节各部分、每次运行一行的日志 |

### R8-2 规约与抽象（相对第七轮）

**(1) v10 规则怎么进 `CoreV10D1Auth`。** 每条合约改动是 `V10` 里的一个开关（R8-1），`V10 = ALL` 即 v10 合约全集，正控一律在它上面跑；负控是“去掉其中一条”（回到 v9 的那一条规则，其余 v10 规则照留）或 `Mode` 里的变异。记录的 `f` 字段由第七轮的布尔值改为 0 / 1 / 2：0 = NiuMeta 已提交；1 = 伪造（未提交，钥在对手手里，只能由 129 席届纯签名或经锚登记缺陷写入）；2 = “伪造名册但已提交”（被俘获的小 Working 以其共识门限终结一块写入的 129 席名册——对锚登记的 final / 成熟读口而言它就是已提交记录，`RForge`）。带证明轮换的可选目标是 `{head, prev, l129}` 里满足“快照已被 final（或成熟）状态覆盖”的记录；P-iii 执行时的候选是“龄 ≤ 25 d 的全部已提交 129 席记录”`c129` 加提案记录（至多 4 + 1 条），自证签名按 `XSelf`：`latest`（CRV-NODE-13 v10 字面：只有最新 final 129 席届的成员在执行时签；提案记录的那份可复用）或 `any`。

**(2) I-64 的两种读法都查了。** `T0Stay = FALSE` 是 I-64 字面（t₀ = 链无授权时首条 129 席记录的快照，之后 Working 任意）；`T0Stay = TRUE` 是“自 t₀ 起每个届界都成形 129 席记录”（Working 一回落即把 t₀ 清掉，下次回到 129 时重计），`Mono`（动作约束 `w′ ≥ w`）是更强的同一前提。字面读法在 v10 下违例（N8-2）；带前提成立。A 组各项的“正控”按带前提的读法判，并把字面读法的违例单列。

**(3) 背离重锚 P-ii 进模型（TLA-7 未建）。** 提案前置照 §4.5.4 字面：`currentReg.crvRecord(c, act[0].k)`（**成熟**状态）给出的已提交记录 ≠ `act[0]`——模型里即“`act[0]` 是伪造记录 ∧ 成熟头记录的届号 ≥ `act[0].k`”（那一格须已存在）；同片 D2 诚实、当天联署；执行只核 `rec ≠ act[0]`、龄窗与 n 合规，写入成熟头记录；格内记提案时的 `act[0]`，死判据 = 现 `act[0]` ≠ 所记。诚实方不覆盖自己待生效的 P-ii，只在格被清掉 / 过期后重提（清格的是对手：`CancelDead` 任何人可调）。`InvDevReach`：`act[0]` 成为伪造记录起 `DEVB` = 24 天内被换成已提交记录（成熟约 2 天 + 21 天时间锁 + 1）。

**(4) 否决与作废（第 10 项）。** 另一片的 D1 链只以“对待生效 P-iii 的否决”出现：对手至多发 `VK` 次，每次在 `VLAT` 天后被该届诚实多数作废，作废后 72 h 内不得执行。天步长下 12 h 的作废时延取整为 1 天（对对手有利的一侧）。

**(5) 消息层、`vo` 容量、加片。** `CoreV10WdSet2` 只改 `SubmitStop` 的接受条件与 `stopUntil` 的更新；诚实席何时签哪一种消息沿第七轮（`InSetJoin = FALSE` = 集内席位不再签 `STOP_JOIN`，文稿字面）。第七轮模块里“被别人先开出实例后改签 `STOP_JOIN`”本来就是诚实席的行为（即 RESUME-7），`R7 = FALSE` 把它关掉作负控；`InvNewNotStranded` 因此改成静止态形式（`Quiet`：此刻该签的诚实席都已签）。`CoreV10VetoCap` 沿第二轮的最坏口径（每届随时可叫停、从不作废、每 7 天一届、同一链两次重锚相隔 ≥ 21 天），P-iii 的写入值取龄 2…25 天的任一已提交届且须新于头届；P-ii 的写入值取龄 ≤ `MaxProofLag` 的任一已提交届、**不要求新于头届**（v10 §4.5.4 P-ii 行）。`CoreV10Add` 把 `ADD` 拆成提案 / 执行两步，其间信任窗可终止、新片 Working 可变、已登记片 Working 可回落。

**(6) B 组小模型的缩小常量。** 锁存：基金会席 4（代 24）、`GR_LATCH_N` = 8（代 563）、`GR_LATCH_RUN` = 2 / 3（代 7）、净增上限 `max(1, ⌈n/16⌉)`、门限取 BFT 法定数、宇宙 ≤ 13。毕业：沿第七轮（G = 4 代 183）。方案 C：天步长，真实常量（宽限 7 d、退出 35 d、集有效期 30 d、26 d）。侧树：2 窗、2–3 个诚实账户 + 1 个对手账户、1–2 个桶、金额 0…1（或 2）。信标：4 名持钥成员、门限 3、`DUE` = 1 窗、`SHELVE` = 7 窗、退出上界 5 窗（代 43 d）。

**(7) 模型没有的。** D1 模型仍只有一片一条 D1 链：叫停本身、P-ii 的否决、多片的 `okCount` 都不在内；诚实方的紧迫步是“当天完成”（ES-D6 的收集时延未建）。`RForge` 之后 NiuMeta 侧照常演化（没有建“伪造名册接管共识”之后的世界），只用来判“伪造记录能否写进 CRV”。真实届长可变（7–9 天）的配置只跑了较短的时域。B 组第 18 项其余性质、第 21 项（额度算术、`G2 / liftBoot`、多片）没有建。

### R8-3 性质（前七轮之外新增或改写的）

| 性质 | 模块 | 含义 |
|---|---|---|
| `InvRecoverReach`（I-64；`T0Stay` / `Mono` 给前提）、`TrackRec` | `D1Auth` | t₀ + 25 d 内真实 129 席届成为 `act[0]`；量出 `now − t₀` 的最大值 |
| `InvNoForgedBySmall`、`InvNoForgedRecord`（I-48 (f)(h)） | `D1Auth` | 小届从不写入未经 NiuMeta 提交的记录；`act[0]` 若 n < 129 则是已提交记录 |
| `InvGradHardAuth`（I-48 (g)）、`OvhC / ovh / ovhF` | `D1Auth` | 窗真实终止后被接受的小届 `approve / signAlive`：签名届快照早于终止、届龄 ≤ 26 d；伪造记录从不签出（`ovhF = 0`） |
| `InvAuthHardCap`、`PG` | `D1Auth` | 沿第七轮：`BOOT_SUNSET_ETH` 起 / 毕业 26 天后无伪造记录签出授权 |
| `InvReanchorNotBlockedByK`、`InvNoRegress`（I-67） | `D1Auth` | 次序判据不把“记录新于 `act[0]`”的诚实 P-iii 提案挡在门外，也不挡已到期且有新鲜成熟记录可写的 P-i / P-ii 执行；P-i / P-iii 写入后 `act[0]` 快照严格增大 |
| `InvDevReach` | `D1Auth` | 伪造的 `act[0]` 在 24 天内经 P-ii 换成已提交记录（同片 D2 诚实、见证链完好） |
| `InvDeadClearSafe`、`InvNoResurrect`（I-68 后半） | `D1Auth` | 死判据为真过的提案从不执行；`authGen` 变过的 P-iii 从不执行 |
| `InvRecoverReachVeto`、`InvWriteFresh` | `D1Auth` | k 次被作废否决后仍在 t₀ + 25 d + k × (3 + `VLAT`) 内恢复；写入记录龄 ≤ 25 d 且不旧于提案记录 |
| `InvRecoverNoFoundation`（I-70）、`InvRecoverTwoDomain`、`InvForgedNeedsD2` | `D1Auth` | 被接受的 P-iii 提案 / 执行 ⇒ D2 已关窗；伪造记录经 P-iii 写入 ⇒ D2 被俘获；（观察）“已提交的伪造名册”成为 `act[0]` ⇒ D2 被俘获 |
| `PM1`、`PC4`、`PD2`、`TrackLeft`（复审 v10 R10-M1 的探针） | `D1Auth` | P-iii 写入届的剩余届龄 ≥ 17 d；一次执行的可选记录不到 4 条；写入的就是 D2 明签的那条 |
| `PRepl`、`ProbeNoRepl`（第 20 项） | `D1Auth` | `Vault` 退出后 D1 一有授权换库即在途 / 可达 |
| `InvNoMinorityExtend`、`InvJoinReach10(T)`、`InvNewNotStrandedQ`（I-65 v10） | `WdSet2` | `|S| < T_stop` 的并入不改 `stopUntil`；持并入签名的迟到诚实席仅凭诚实签名可并入（`T` 版限实例仍在门限之上）；静止态下无诚实席只握着已无处可用的 `STOP_NEW` |
| `AddKeepsGov`（改为“执行前有法定数 ⇒ 执行后仍有”）、`AddNewHasAuth`（I-69） | `Add` | — |
| `InvLatchMonotone`、`InvLatchNeedsRun`、`InvPreLatchNoBlock`、`InvPostLatchDual`、`InvDualGateLatched`、`InvFillSlow`（I-71） | `Latch` | 锁存只 0 → 1（含换库）；锁存 ⇒ 此前连续 `RUN` 条成熟条目都实际获得复核且 `n ≥ LN ∧ GF_CAN_SIGN = 0`；真实锁存条件达成前，无冲突证据时诚实专家摘要必被消费；锁存后被消费 ⇒ 两层同签；锁存后伪造摘要被消费 ⇒ 对手身份自达复核门限；宇宙灌到 `LN` 的窗数下界 |
| `InvGradCross10`、`InvForgedFlipCleanG`（I-72） | `Grad` | 翻 `Grad` ⇒ L3 位为真 ∧ 段 `[W_g − (G − 1), W_g]` 内无亲见不合格窗；（观察）伪造的毕业位在“最近 G 窗内有亲见不合格窗”时翻不了档 |
| `InvStaleExitReach`、`InvNoMutualWait`、`InvVoidNoFalseStale`（I-66） | `Stale` | — |
| `InvSideTotal`、`InvSelfAuditCatches`、`InvKeyOneWindow`（I-73） | `Side` | 复核通过且每个诚实叶 = 其本人余额 ⇒ PV 桶总量不低于诚实余额之和（改变总量的伪造须动某片诚实叶或用负数）；通过复核的再分配被当窗自审发现；叶键不跨窗 |
| `InvShelveBounded`、`InvRerollUnknown`、`InvWithholdNoSlash`、`InvPinExitBounded`、`InvHonestExitFree`、`InvWithholdComplete`、`InvPinnedUnique` | `Pin` | 信标 v2.8 §19 第 1、3–6 项 |

### R8-4 逐项结果

状态数取自 `v10/results.log`（“不同状态数 / 深度 / 用时”见 R8-7）。“成立”一律指该配置内**穷尽**无违例；未跑完的写“有界”。A 组 D1 侧的正控都在 `V10 = ALL`（v10 合约全集）上跑，窗在第 14 天终止（另注者除外）、Working 每届界任取 {10, 129}、至第 84 天。

#### R8-4.0　A 组第 15 项：回归 —— **逐值相同**

- `CoreV10D1Auth`（`V10 = {}`）对第七轮定稿模块 `CoreV9D1Auth` 成对运行（同一常量），不同状态数逐对相同：`H2a_control_honest` 51 054、`text_prem_exit` 175 245、`text_prem_cap` 4 602 779、`text_coop_fast` 1 639、`roster_n10` 12 007、`auth_h28_e35_a` 1 042 531、`auth_h35_e35_grad_b` 9 679 503、`auth_h28_e56_cap` 1 795 880、`ovh_grad` 9 841 443；另 `text_prem` 1 491 869、`ovh_nocoop` 869 432 与 R7-7 相同。**定稿模块**（加完 `c129 / xblk` 等之后）在 `lists/07` 再成对跑一遍（`D10v2_* / D10r2_*`），仍逐对相同：`text_prem` 1 491 869、`text_prem_cap` 4 602 779、`H2a_control_honest` 51 054、`auth_h28_e35_a` 1 042 531、`roster_n10` 12 007、`nofreeze_short` 18 237 919；`D10r2_auth_h35_e35_grad_cap` **79 709 230**，与 R7-7 的 `D9_auth_h35_e35_grad_cap` 相同。说明：R7-7 里 17:07 之前的几行（如 `D9x_H2a_control_honest` 1 765 780）出自第七轮运行途中约简之前的模块版本，不能与定稿模块比，所以一律改用成对运行。
- `CoreV10WdSet2`（`JoinRule = "v9"`）：186 880 / 98 049 / 72 411，与 `CoreV9WdSet2` 的 `WS9x_M2_i49_lit_n5b / WS9h_lit_h2_b2 / WS9r2_h2_b2` 逐值相同（生成状态数也相同）。`CoreV10VetoCap`（`DevOn = FALSE`）：6 679 958 / 23 198 127，与 `C9r2_vo5_lag26_re47 / C9_vo5_recover2_newer` 相同。`CoreV10Add`（`AddPre = none`）：7 / 23 / 9，与 `A9x_* / A9o_*` 相同。
- 第七轮第 5 项（R8-H1）：`roster_n10` 一对与 `nofreeze_short` 一对（`lists/07`）。第 6、7、8 项与双层闸三条：模块无 v10 开关（v10 没有改它们依赖的规则），`lists/08` 从 `../v9`、`../v8` 原样取模块重跑代表配置，与 R7-7 逐值相同：重钉 `P10r_chain1_vl0 / chain2_vl0` 7 431 / 45 807；类计数 `M10r_v8_n129_hs30_a43` 2 568；类界 `K10r_strict_7_128 / d1_129` 8 357 / 130；双层闸 `U10r_dual_off / advE / advG` 339 / 687 / 687（三个负控照旧查出）。
- “全开时性质不变”：见下各项（第七轮性质在 `V10 = ALL` 上重查的是第 12、13、14 项与消息层全部配置）。

#### R8-4.1　第 1 项：小届轮换带证明（R9-H1 / N7-2）—— **改法有效；I-64 须带前提（N8-2）**

- **正控**（被俘获小届，`SmallCap`）：前提“自 t₀ 起 Working 保持 129”下 `InvRecoverReach`、`InvNoForgedBySmall` 成立——`D10_1_stay_witok`（见证链完好，至第 112 天，921 836）、`D10_1_stay`（见证链可断，2 580 887）、`D10_1_forged_small_mono`（Working 不回落，114 151）；量出的 `now − t₀` 最大值都是 **23 天**（文稿 24 d + 1）。第七轮的 43 步反例不再可达：小届写不进伪造记录（`InvNoForgedRecord`）。
- **真实届长 7–9 天可变**：`D10_1_stay_elen`（{7, 8, 9}）4 分钟未跑完（3 040 万个状态，无违例，**有界**）；缩小配置（{7, 9}，至第 70 天）**穷尽成立**：`D10_1_stay_e79`（被俘获小届，4 628 104）、`D10_13_text_e79`（见证链可断，**54 034 881**，340 s），`now − t₀` 最大仍 23 天。
- **I-64 原式（无前提）违例**：`D10_1_forged_small_witok`、`D10_1_forged_small`、`D10_6_cell_text_lit`（N8-2）。这不是第七轮的那条反例：格没有被占、`act[0]` 都是已提交记录。
- **负控**：v9 的 `rotate` 规则 + 其余 v10 规则 ⇒ `D10n_1_v9rotate_witok`（`InvRecoverReach` 带前提仍违例）、`D10n_1_v9rotate_forged`（`InvNoForgedRecord`）；v9 文本整体 ⇒ `D10r_x_H1_forged_small_witok`（`InvRecoverReachNoCell`，即第七轮 43 步反例）。

#### R8-4.2　第 2 项：小届 → 129 一律成熟证明（R9-H2 (a) / N7-1 (a)）—— **闭合**

`InvAuthHardCap`、`PG`、`InvNoForgedBySmall`：`D10_2_forged129_sunset`（107 472）、`D10_2_forged129_grad`（毕业任一届界锁存、至第 84 天，**31 624 007 个状态，穷尽**）、对照 `D10_2_control_honest`。负控（证明条件带 `¬hasAuth`）：`D10n_2_v9rotate_sunset`（`InvAuthHardCap`）、`D10n_2_v9rotate_grad`（`PG`）。

#### R8-4.3　第 3 项：毕业做硬（R9-H2 (b) / N7-1 (b)）—— **闭合**

`InvNoForgedRecord`、`InvNoForgedBySmall`、`InvGradHardAuth`（I-48 (g)）、`ovhF = 0`：`D10_3_forgedboot`（毕业 + 被俘获小届，31 624 007，**穷尽**——第七轮同配置只有有界测量）、`D10_3_forgedboot_sunh`（兜底高度第 28 天，1 189 848）。量出：窗真实终止后真实小届合约上仍有授权至多 **25 天**（天步长下“届龄 ≤ 26 d”）。负控：`D10n_3_v9rotate_forgedboot`（`ovhF > 26`，即“毕业后第 27 天起仍签出授权”）。

#### R8-4.4　第 4 项：重锚次序判据 + P-ii + 129 席届被俘获 —— **次序判据本身成立；P-ii 可达性按文稿违例（N8-1 = 复审 v10 R10-H1）**

- **次序判据**：`InvReanchorNotBlockedByK`、`InvNoRegress` 在“被俘获 129 席届纯签名写伪造小届记录（快照任取）”下成立，其后 P-iii 23 天内恢复（`D10_4_cap129_small_stay`，654 708）。P-ii 的隔离正控（D2 窗开 ⇒ P-iii 不介入；无死判据；真实届长恒 7 天；129 席届被俘获、按 7 天节拍纯签名写伪造记录）：`InvDevReach`（24 天内换回已提交记录）、`InvReanchorNotBlockedByK`、`InvNoRegress` 成立——`D10_4_dev_e7_isolated`（伪造 129 席记录，10 183 889）、`D10_4_dev_e7_isolated_fn`（伪造 10 / 129 席记录，**20 998 976**）。即：去掉死判据、届号不领先时，v10 的次序判据确实让 P-ii 走得通。
- **负控**：v9 判据 `k* ≥ act[0].k`、真实届长 {7, 9} ⇒ `InvReanchorNotBlockedByK` 违例（`D10n_4_v9order_e79`；隔离版 `D10n_4_v9order_e79_isolated`）。
- **P-ii 可达性 `InvDevReach` 在 v10 文本上违例**，两种成因，见 R8-4.15（复审 v10 的配置）与 N8-1。`lists/04` 里的 `D10_4_dev_e7_nodeadrule` 与 `D10x_R10H1b_k_leads_*` 三行是在“无死判据”的开关集上跑的，轨迹里挡住 P-ii 的是格内一份已执行不了的 P-iii（N7-3 变体），**不是**所问的机制，作废；以 `lists/07` 的隔离配置为准。

#### R8-4.5　第 5 项：P-iii 执行核“新于 `act[0]`”与 `vo` 容量（N7-4）—— **P-iii / P-i 成立；P-ii 入区违例（N8-3）**

- **正控**：`C10_vo5_xsel`（写入值 = 龄 2…25 天、新于头届的任一已提交届，即执行时选记录；**60 889 968 个状态，穷尽**）`InvVo` 成立、`voMax = 0`（没有带在期叫停的届项被挤出）。
- **负控**：无执行时复核 ⇒ `C10n_vo5_recover2`（即 `C9_vo5_recover2`）、`C10n_vo5_xsel_norecheck` 违例。
- **I-67 末句（三类重锚入区）**：加上 P-ii（写入成熟头记录、不要求新于头届）⇒ `C10_vo5_dev` **违例**（6 步，N8-3）；与成熟状态落后多少无关：写入值限为龄 ≤ 6 / 13 / 20 / 21 天的四个配置都违例（`C10o_vo5_dev_lag*`）。

#### R8-4.6　第 6 项：P-ii / P-iii 顶替 P-i（R9-M1 / N7-3）—— **闭合**

`InvRecoverReach`（带前提）：`D10_6_cell_witok`（921 836）、`D10_6_cell_text`（见证链可断，2 580 887）、`D10_6_cell_mono`（114 151）；对手随时可提 P-i、可清死提案。负控：无顶替 ⇒ `D10n_6_nodisp_mono` 违例（R9-M1 的“Working 保持 129、见证链已断”形态；`D10n_6_nodisp_witok` 在带前提的性质下成立——第七轮那条 58 步轨迹靠 Working 回落，落在前提之外）；“P-i 可顶替 P-iii”⇒ `D10n_6_pi_displaces` 违例（对手反复顶替）。

#### R8-4.7　第 7 项：死提案清除（N7-3 变体）—— **P-i / P-iii 的判据成立；P-ii 的判据违例（N8-1）**

- **正控**：`InvRecoverReach`、`InvDeadClearSafe`、`InvNoResurrect`、`InvWriteFresh`、`InvNoRegress`：`D10_7_cell_ownrec`、`D10_7_cell_ownrec_cap`（各 2 580 887）；“授权恢复后再失去”在 Working 任取 {10, 129} 的每个配置里都可达。P-i 的判据（链未超龄）在模型里不可达为真（超龄的链只能经重锚变年轻，而重锚执行即清格 / 顶替）；P-iii 的 `authGen` 判据成立后其执行条件恒假，清除不丢失可执行提案。
- **负控**：死判据改“此刻 `hasAuth ∧ ¬超龄`”⇒ `InvNoResurrect`、`InvDeadClearSafe` 违例（`D10n_7_dead_now`、`D10n_7_dead_now_safe`）。“无清除”：在 v10 的执行时选记录下，格里那份旧 P-iii 仍可拿新记录执行，所以去掉死判据并不复现 N7-3 变体（`D10n_7_nodead_ownrec` 成立）；复现须同时回到 v9 的固定提案记录（`D10n_7_nodead_fixedrec` 违例）。顺带的对照：“固定记录 + N7-4 复核 + 死判据”三者并用时，旧提案既执行不了（不新于 `act[0]`）又不满足死判据（`authGen` 未变），照样占格（`D10o_7_fixedrec_dead` 违例）——v10 靠执行时选记录化解这一点；没有更新的 129 席记录时它仍占格到过期（N8-2 末段）。
- **P-ii**：`InvDeadClearSafe` 违例（`D10x_R10H1a_deadsafe`），清除被滥用（`D10x_R10H1a_cancel_live_pii`）——N8-1。

#### R8-4.8　第 8 项：`STOP_JOIN` 并集门限与少数不续期（R9-M2 / N7-6；RESUME-7）—— **闭合**

N = 5（3 诚实 + 2 对手，`T_stop` = 2）与 N = 7（4 + 3，`T_stop` = 3），文稿字面读法（集内席位不再签并入）。

| 配置 | 结果 |
|---|---|
| 迟到席并入 / 不被搁浅 / 少数不续期（`WS10_M2_latejoin_q` 921 934、`WS10_M2_stranded_q` 83 473） | `InvJoinReach10`、`InvNewNotStrandedQ`、`InvNoMinorityExtend` 成立 |
| I-49 与第七轮第 1 项全套（`WS10_i49_lit_n5` 814 785 含迟到席、`_n5b` 214 875、`WS10_i49_n5_t5` 210 254；**N = 7**：`WS10_lit_n7_t4_nolag` 317 059、含迟到席 `WS10_lit_n7_late_t4` 1 537 748） | `InvNoAdvEnd`、`InvTolerant`、`InvNoReplay(V)`、`InvNoRejoin`、`InvNoHarm`、`InvNoStaleVoid`、`InvNoHoard`、`InvBanned`、`InvQuorumV8`、`InvJoinBound`、`InvNoMinorityExtend`、`InvJoinReach10(T)` 成立 |
| 第七轮第 2 项各配置（`WS10h_lit_h1_b1`、`_h2_b2`、`WS10h_lit_late_h2_b2` 1 395 426、`WS10h_h2_b2`；原因任意：`WS10a_lit_h2_free`、`WS10a_lit_late_h2_free` 1 887 130） | `InvNoStaleVoid`（前提式）、`InvJoinBound`、`InvRelease`、`InvNoStaleAlpha`、`InvNoReplay(V)`、`InvNoMinorityExtend` 成立；残余 (γ) 照旧（`WS10g_lit_h2_b3` 违例 = 文稿残余） |
| 负控 | v9 `|S| ≥ T_stop` ⇒ `InvJoinReach10` 违例（`WS10n_v9join_latejoin_q`）；并集门限但少数也续期 ⇒ `InvNoMinorityExtend` 违例（`WS10n_ext_minority`）；无 RESUME-7 ⇒ `InvNewNotStrandedQ` 违例（`WS10n_noR7_stranded`）；无 RESUME-5、`EmptyWd = revert` 两个旧负控照旧查出 |

观察（O8-1，不判违例）：实例在撤回后“低于门限继续在期”（情形 i′）时，并集条件要求一次并入把 `|stopSet ∪ S|` 抬回 `T_stop`，单个迟到席并不进去——`T_stop` = 3 的 N = 7 里不可达（`WS10o_join_below_n7` 成立），人为取 `T_stop` = 4 时可达（`WS10o_join_below_T4`）。真实 D1（`T_stop` = 44）在 i′ 状态下 `stopCount` 可低到 22，迟到席须凑够 `44 − stopCount` 人同笔并入；与 v8 相同，不是 v10 引入的。类计数模型（真实规模）未按 v10 并入重写（文稿：效果与 v8 并入相同；对手的并入能力在 v10 下多出“少于 `T_stop` 人的并入”，消息层 N = 5 / 7 的 I-49 全套成立，真实规模未查，R8-6）。

#### R8-4.9　第 9 项：`ADD(s)` 须新片 D1 可授权（R9-M3 (a) / N7-7）—— **闭合**

`AddKeepsGov`、`AddNewHasAuth`：一步模型 `A10_add_after_end`（2 片）、`_3`（3 片）；提案 / 执行两步、其间窗可终止、新片与已登记片 Working 可变 `A10_add_twostep_3`、`A10_add_twostep_fall_4`（4 片，562 个状态）。负控：无前置 ⇒ `A10n_v9_add_after_end`（3 步反例复现）、`_3`；只在提案时核 ⇒ `A10n_add_prop_only`、`_gov` 违例（执行时重核是必要的）。

#### R8-4.10　第 10 项：恢复重锚执行时选记录（R9-M3 (b) / N7-7）—— **闭合（Working 保持 129）；执行者可择优（复审 v10 R10-M1，N8-5）**

- **正控**（见证链可断、至第 98 天、Working 保持 129）：k 次被作废的否决后仍恢复，`InvRecoverReachVeto`、`InvWriteFresh`、`InvNoRegress` 成立；量出的 `now − t₀` 最大值：

| 否决次数 k | 作废当天完成 | 作废晚 1 天（12 h 取整） |
|---|---|---|
| 1 | 26 d（`D10_10_veto1_lat0_mono`） | 27 d |
| 2 | 29 d | 31 d |
| 3 | 32 d（4 738 047 个状态） | 35 d（6 073 598） |

即 t₀ + 23 d + k × (3 d + 作废时延)，与文稿式一致。提案后 Working 可回落的配置：`D10_10_veto2_lat1_fallback` 5.5 分钟未跑完（4 830 万个状态，无违例，**有界**），缩小配置 `D10_10_veto1_lat1_fallback`（1 次否决、作废晚 1 天、至第 77 天，2 017 442）在前提 `T0Stay` 下穷尽成立，最大 27 天。
- **负控**：固定写入提案记录（v9 规则 + N7-4 复核）⇒ 一次作废否决即错过（`D10n_10_fixedrec_veto1`，`traces/C1-10_neg_…`）；无否决时同规则成立（`D10r_10_fixedrec_veto0`）。

#### R8-4.11　第 11 项：P-iii 须 D2 关窗（R9-M4）—— **按附录口径成立；同一伪造名册另有不经 P-iii 的路（N8-4 = 复审 v10 R10-M4）**

- **正控**：`InvRecoverNoFoundation`（I-70）、`InvRecoverTwoDomain`：D2 窗关、锚登记 final 读口可出错（`D10_11_d2closed_twodomain`，795 306）。“D2 窗开 ∧ D2 被俘获 ∧ 小 Working 伪造 129 席名册”的两个大配置（至第 70 天、见证链可断）未跑完（`D10_11_d2open_nofoundation` 7 860 万个状态、`D10_11_d2closed_d2cap` 2 040 万，无违例，**有界**）；缩小配置（至第 49 / 42 天）穷尽成立：`D10_11b_d2open_nofoundation`（1 847 038）、见证链可断的 `_wb`（3 369 791）、`D10_11b_d2closed_d2cap`（5 363 585）。
- **负控**：去掉前置 ⇒ D2 窗开时 P-iii 被接受（`D10n_11_nod2w_foundation`，`InvRecoverNoFoundation`）、伪造名册经 P-iii 取得授权（`D10n_11_nod2w_forged_roster`）。
- **但**同一份伪造名册在 **v10 全集**下经“带成熟证明的 `rotate`”照样写入：`D10x_R10M4_rotate_d2open`（D2 窗开，10 步以内）——见 R8-4.15 与 N8-4。

#### R8-4.12　第 12 项：D1 授权模型全集（v10 规则）—— **闭合**

`InvAuthBound`、`InvNoReEnable`、`InvChainAlive`、`InvNoTransientEnd`、`InvNoPostEndSmallTo129`、`BootLatch`、`InvAuthHardCap`、`InvNoForgedBySmall`、`InvGradHardAuth`（即 I-48 (a)–(h)），天步长至第 70 天：兜底高度与 `BOOT_SUNSET_ETH` 三种先后（第 28 / 35 / 42 天对第 35 天）× Working {6, 10, 129} 或 {7, 128, 129}，带 / 不带毕业，被俘获小届——**全部穷尽成立**：`D10_12_h28_e35_a` 1 730 776、`_b` 820 266、`_grad_a` **68 577 446**（411 s）、`_grad_cap` 8 588 053；`h35`：403 873 / 171 128 / **69 145 198** / 8 639 520；`h42`：403 873 / 171 128 / **69 935 628** / 8 714 491；`D10_12_h35_e35_grad_b` 32 847 056；`D10_12_h28_e56_cap` 376 980。（`h35` 与 `h42` 的两个无毕业配置状态数相同：`BOOT_SUNSET_ETH` 先到之后，届记录的 `d1Boot` 位在 v10 规则下不再影响任何可达行为，两个状态图同构。）被俘获配置比第七轮小一个量级（小届写不进伪造记录）。负控：TLA-7 的五个在 v9 文本（`V10 = {}`）上全部复现（`D10n_12_v8wc_dropstuck / _transient / _nolatch / _nodl / _noproof`）；v10 全集下 `nodl` 仍被查出（`D10n_12_nodl_v10`），`nolatch` 须配“129 席届被俘获”才可达（`D10n_12_nolatch_v10`：小届自己已写不出 `d1Boot = 1` 的伪造记录）。

#### R8-4.13　第 13 项：G-REC 全集（v10 规则，无前提幽灵量）—— **带“Working 保持 129”前提成立；五个负控全部复现**

- **正控**（`InvRecoverReach`、`InvRecoverTwoDomain`、`InvRecoverNoDisplace`、`InvRecoverNoFoundation`、`InvDeadClearSafe`、`InvNoResurrect`、`InvWriteFresh`、`InvNoRegress`）：见证链可断 `D10_13_text`（2 580 887）、`Vault` 可退出 `D10_13_exit`（445 933，= `InvRecoverAfterExit`）、小届被俘获 `D10_13_cap`、final 读口可出错而 D2 诚实 `D10_13_regbug_d2honest`；`now − t₀` 最大 23 天。见证链完好且小届配合时 t₀ + 3 天（`D10_13_coop_fast`：`InvRecoverFast` 与**无前提**的 `InvRecoverReach` 都成立）。D2 窗开（P-iii 不可用）、见证链可断：恢复只剩路径 (i) / (iii)，无上界（`D10_13_d2open_paths` 量到 70 天 = 时域上限）——文稿已披露的代价。
- **负控**：无 D2 联署 ⇒ `D10n_13_rec_nod2`；无自证 ⇒ `D10n_13_rec_noself`；v8 规则 4 ⇒ `D10n_13_rule4`；恢复读成熟证明 ⇒ `D10n_13_rec_matured`，四个都违例。**不要求 `¬hasAuth`（`rec_displace`）在窗第 14 天终止的配置里不违例**（`D10n_13_rec_displace` 穷尽成立，3 550 768）：v10 的 `authGen` 判据与“写入值新于 `act[0]`”已经把“顶替有授权且未超龄的 `act[0]`”挡掉大半，只剩“窗内有授权的小届”一种；长窗配置（窗到第 70 天）`D10n_13_rec_displace_inwindow` 违例，第五个负控也复现。

#### R8-4.14　第 14 项：悬垂界对一切小届 —— **闭合；配合时 7 天应读作 7 d + `T_PEND`**

被俘获小届：`OvhC ≤ 25`、`ovhF = 0`、`InvGradHardAuth`、`InvNoForgedBySmall`——`D10_14_ovh_cap`（2 692 318）、`D10_14_ovh_cap_bound25`、毕业触发的 `D10_14_ovh_grad_cap`（**31 088 861，穷尽**）；不守 CRV-NODE-10 的真实小届 25 天（`D10_14_ovh_nocoop`）。负控：`≤ 24` 违例（`D10n_14_ovh_bound24`）；v9 `rotate` 规则下被俘获小届 `ovhF > 0`（`D10n_14_v9rotate_ovhF`）。**观察（O8-2）**：守 CRV-NODE-10 / 12 的诚实小届，合约上的悬垂由第七轮的 6 天变为 **8 天**（`D10_14_ovh_coop`；`≤ 7` 违例 `D10o_14_ovh_coop_bound7`、`≤ 9` 成立）——v10 下轮换到下一条记录须等其 final（`T_PEND` 2 天）；这期间诚实小届按 CRV-NODE-10 不签授权（实际签出的悬垂为 0），文稿“约 7 天”宜写“约 7 天 + `T_PEND`”。

#### R8-4.15　联合复审 v10 §6 的配置（协调方 20:06 追加；在 v10 文本上复现，模型不含改法）

| 复审项 | 运行 | 结果 | 轨迹 |
|---|---|---|---|
| R10-H1 (a) 被俘获 129 席届轮换一次后 `cancelChainOp` 清掉活的 P-ii | `D10x_R10H1a_cancel_live_pii`（`InvDevReach`）、`D10x_R10H1a_deadsafe`（`InvDeadClearSafe`）、`D10x_R10H1a_xhash`；隔离版 `D10x_R10H1a_isolated` | **复现** | `traces/N8-1_R10-H1a_*.txt`（两份） |
| R10-H1 (b) 伪造 k 领先成熟头记录时 P-ii 提不进去 | `D10x_R10H1b_isolated_e9 / _e79`（`InvDevReach`，24 天界；最短反例只是“提案被推迟 4 天、第 25 天才执行”）；`D10x_R10H1b_isolated_e9_devb45`（45 天内换不回，556 万个状态处违例）、`D10x_R10H1b_isolated_e9_never`（伪造届在位 60 天而 P-ii 始终提不进去）；对照：真实届长恒 7 天时 24 天界成立（`D10_4_dev_e7_isolated*`）；`lists/04` 的同名非隔离版作废（R8-4.4） | **复现** | `traces/N8-1_R10-H1b_*.txt` |
| R10-M1 P-iii 执行时在至多 4 条候选中择优 | `D10x_R10M1_pick_oldest`（剩余届龄 < 17 d）、`_four_candidates`（4 条可选）、`_left_measure`（写入龄最大 25 d）、`_not_the_approved_record` | **复现** | `traces/R10-M1_*.txt` |
| R10-M4 Working 名册不受约束时伪造 129 席名册 | `D10x_R10M4_rotate_d2open`（经带成熟证明的 `rotate`，D2 窗开）、`_honest_d2_rotate / _hardcap / _piii`（诚实 D2 不核名册） | **复现** | `traces/R10-M4_*.txt`（两份） |
| R10-M5 (a)(b) 锁存前自成门限的冲突举证、锁存后宇宙缩小 | `L10x_R10M5a_prelatch_conflict_stop`、`L10x_R10M5b_postlatch_small_block` | **复现** | `traces/R10-M5*.txt` |
| R10-L2 后继钥轮“发牌已截止、尚未定稿” | `Pn10x_R10L2_dealt_not_final`；基线内不可达 `Pn10o_R10L2_baseline` | **复现**（须该方在后继轮过半） | `traces/R10-L2_*.txt` |
| R10-L1 48 窗 | `stats10.out` | 48（文稿约 52） | — |

#### R8-4.16　B 组第 16、24 项：复核层单向锁存 —— **所查性质成立；两处残余复现（N8-6）**

缩小常量（基金会 4 席、`LN` = 8、`RUN` = 2 / 3、净增 1 / 窗）。

- **正控**：`InvLatchMonotone`、`InvLatchNeedsRun`、`InvPreLatchNoBlock`、`InvPostLatchDual`、`InvDualGateLatched`、（专家层诚实时）`InvNoForged`：`L10_latch_base`（1 502）、宇宙可缩小 `L10_latch_shrink`（3 165）、专家层被俘获 `L10_latch_advE`（4 858；锁存后伪造摘要被消费 ⇒ 对手身份自达复核门限，即两层同破）、`RUN = 3` `L10_latch_run3`；锁存可达（`L10p_latch_reachable`）。换库继承：`InvLatchMonotone` 含 `Replace` 步。
- **负控**：自创世合取（v9）⇒ `InvPreLatchNoBlock` 违例（`L10n_v9_from_genesis`：4 席之外 2 个弃签身份，即“24 席之外 12 个”）；规模达标即锁 ⇒ `InvLatchNeedsRun` 违例且锁存后立即不成熟（`L10n_size_only`、`L10n_size_only_block`）；换库不继承 ⇒ `InvLatchMonotone` 违例（`L10n_b_inherit_drop`）；锁存可清除 ⇒ 违例（`L10n_c_clearable`，`lists/12`：须宇宙可缩小才清得掉——宇宙只增时计数不会断，`L10n_b_clearable` 成立；`lists/06` 的同名两行没有查到性质，作废）。合取的固有代价照旧：锁存后对手身份占到 `n − T*(n) + 1` 即可弃签挡放款（`L10o_b_block_after_latch` 可达）。
- **第 24 项（净增上限）**：`L10_24b_fill_slow`（宇宙到 `LN` ≥ 4 窗、锁存 ≥ 第 5 窗，成立）；再紧一窗即违例（`L10n_24b_one_earlier`）；无净增上限 ⇒ 宇宙一窗灌满（`L10n_24b_nocap_fill` 违例）。真实常量下 24 → 563 为 **48 窗**（N8-8）。`InvDrawFrozen`（抽样冻结）与钥龄、`Draining` 剔除的细节未建。
- **复审 v10 R10-M5**：(a) `L10x_R10M5a_prelatch_conflict_stop`——锁存前对手身份自成门限（缩小：4 席之外 9 个，n = 13、T = 9），对诚实专家摘要签一份内容不同的复核 ⇒ 证据型停止。对照：把锁存前的冲突改为只告警时该状态不可达（`L10o_R10M5a_warn_only`；这是文稿所列的另一口径，只用来确认停止确由“锁存前冲突置停”一条引起，**不是**对任何改法的验证）。(b) `L10x_R10M5b_postlatch_small_block`——锁存后诚实守卫者流失、宇宙回落到 `LN` 以下，少数身份弃签即挡全部放款，锁存不可清。

#### R8-4.17　B 组第 17 项：毕业交叉核段尾 `grad_height`（N7-5）—— **N7-5 消除；对伪造毕业位的纵深变弱（N8-7）**

- **回归**：`Gr10r_base`（`CrossMode = "v9"`）2 999 650，与 `Gr9_base` 逐值相同（定稿模块 `Gr10r2_base` 同）。
- **正控**（`CrossMode = "v10"`）：`InvFlipNotBlockedByLaterBad` 与第七轮第 11 / 12 项全部性质成立——`Gr10_base`（2 851 745）、新片 `Gr10_newshard`（2 058 013）；`Grad` 可达（`Gr10p_grad`）。段尾版 `InvGradCross10 / InvGradCrossSeg`（翻档 ⇒ L3 位为真 ∧ 段内无亲见不合格窗）：大配置 `Gr10_cross_segment` 420 s 未跑完（1 225 万个状态，无违例，**有界**），缩小配置 `Gr10_cross_segment_s`（至 11 步、n ∈ {9, 262}）**穷尽成立**（4 690 375）。
- **负控**：v9 交叉核 ⇒ `InvFlipNotBlockedByLaterBad` 违例（`Gr10n_v9cross_laterbad`、`_newshard`，即 N7-5）。“完全不核 `lastBadW`”：毕业位为真时段内各窗本就合格、亲见的不合格窗不可能落在段内，所以该变异**只在毕业位被伪造时**才有区别（`Gr10n_nolastbad_forged_seg2` 违例，`lists/12`；`lists/09` 的 `Gr10n_nolastbad_forged_seg` 把伪造的 `W_g` 固定成了 0，段为空，作废）。`lists/06` 的 `Gr10n_nolastbad_forged`、`Gr10o_v10_forged_segment` 两行查的是 `InvGradCross10`，在 `ForgePV` 下任何伪造翻档都违例，不说明问题，作废。
- **观察（N8-7）**：伪造的毕业位在“最近 G 窗内装入过不合格窗”时，v9 式翻不了档（缩小配置 `Gr10o_v9_forged_cleanG_s` 穷尽成立，3 783 481；大配置有界无违例；按构造成立），v10 式翻得了（`Gr10o_v10_forged_cleanG` 违例，`traces/N8-7_forged_graduation_bit_…txt`）；v10 式下连“所称段内有亲见不合格窗”也照翻（`Gr10o_v10_forged_seg` 违例，`traces/N8-7_forged_bit_flips_…txt`：`lastBadW` 只存最近一条，段内那条被其后一条盖掉）。

#### R8-4.18　B 组第 19、20、22 项

- **第 19 项（方案 C + D4-25）—— 成立**：`CoreV10Stale`，天步长、真实常量（至第 90 天，热库可在任一天停付）。`InvStaleExitReach`（热库停付且叶未付未作废 ⇒ 叶过期 + 7 d + 35 d 时退出已可达；天步长下早一天，`S10n_exit_one_day_earlier` 亦成立）、`InvNoMutualWait`（举证冻结期间装集与 CRV 证明照常）、`InvVoidNoFalseStale`（健康热库在宽限内作废过期叶则不触发举证：作废时延 0 与恰 7 天，`S10_stale_base`、`S10_stale_voidlag7`）。负控：作废晚于宽限 1 天 ⇒ 误举证（`S10n_stale_voidlag8`）；举证冻结内部成熟 ⇒ 互等复现（`S10n_freeze_all`）。模型是一条时间线上的算术，不含两层集的装入细节。
- **第 20 项（退出后换库可达）—— 成立（抽象）**：`Vault` 可在任一天退出时 `InvRecoverReach`（带前提）成立（`D10_13_exit`），其后“D1 有授权 ⇒ 换库提案可提”（`D10_20b_replace_after_exit`，2 859 220）、换库完成可达（`D10p_20_replace_reachable`）；v8 规则 4 ⇒ 恢复不可达、换库提不进去（`D10n_13_rule4`、`D10n_20b_rule4`）。`lists/05` 的 `D10_20_replace_after_exit` 违例是性质写在了紧迫步之前的瞬态上，作废。付款读面不变（I-38）在模型里是构造（退出后只有治理读面前进），不是机检结论。
- **第 22 项（侧树）—— 所查三条成立（缩小实例）**：`InvSideTotal`、`InvSelfAuditCatches`、`InvKeyOneWindow`：2 个诚实账户 + 1 个对手账户、1 个桶（`Sd10b_2hon_1tag` 4 616；金额到 2 的 `_amax2` 30 645）、1 个诚实账户、2 个桶（`Sd10b_1hon_2tags` 156 688）、3 个诚实账户（`Sd10b_3hon_1tag` 5 136），对手对每片叶、额外叶与 PV 总量任取。负控：无金额解码检查（负数）⇒ `InvSideTotal` 违例（`Sd10nb_negative_amount`）；自审只在余额变动时触发 ⇒ 只动侧树的再分配不被发现（`Sd10n_audit_onchange`，R9-L1 复现）；永久键 ⇒ `InvKeyOneWindow` 违例（`Sd10n_perm_keys`）。`lists/06` 的两个正控规模估错（> 10¹⁰ 条迁移），按 PID 停止，只有有界行。“根等于状态根下的侧树根记录”在模型里是构造；整窗供数的带宽不在模型内（C.5）。

#### R8-4.19　B 组第 23 项：信标钉高（v2.8 §4.6 / §8.5 第 10 条）—— **所查性质成立**

`CoreV10Pin`（4 名持钥成员、门限 3、对手 2 名可永不交份额）：`InvPinnedUnique`、`InvShelveBounded`（读者对一个钉高至多等 7 窗）、`InvRerollUnknown`、`InvWithholdNoSlash`、`InvPinExitBounded`（退出至多顺延到上界）、`InvHonestExitFree`（已交份额的成员不被扣）、`InvWithholdComplete`——`Pn10_pin_base`（3 217）、诚实成员份额丢失 `Pn10_pin_lost`、后继轮早已定稿 / 恰在弃置后定稿 `Pn10_pin_fin_early / _fin_just_after`。负控：v2.7（无搁置上限）⇒ 永久搁置（`Pn10n_v27_no_shelve`）；后继取已定稿钥轮 ⇒ 对手可择值（`Pn10n_succ_final`）；v2.6 无界顺延（`Pn10n_v26_exit`）；怠工记录进罚没（`Pn10n_slash`）。**O8-4（= 复审 v10 R10-L2）**：后继轮“发牌已截止、尚未定稿”且对手在该轮过半时 `InvRerollUnknown` 违例（`Pn10x_R10L2_dealt_not_final`）；基线内（对手不过半）不可达（`Pn10o_R10L2_baseline`）。`InvRerollUnknown` 与 `InvWithholdNoSlash` 在这个小模型里基本是规则的直接转写，负控说明性质有判别力，不是独立的机检发现；`sunset(r)` 三支单调（C.2 第 25 项）未做。

#### R8-4.20　B 组第 18、21 项

- **第 18 项（双层见证闸其余性质）—— 只做了与锁存相接的部分**：第七轮三条（`InvDualGate / InvSetTtlPair / InvNoFrozenDual`）与三个负控在 `lists/08` 重跑（`U10r_* / U10n_*`）；锁存后的合取、锁存前后的冲突举证“只停不挪”（冲突当窗不成熟、无伪造摘要被消费）在 `CoreV10Latch` 里成立。`InvSetCustodyG`、`InvUnbondG`、`InvExonerateG`、`InvNoNewLeverG`、`InvIndexAppendOnly / InvDrawFrozen`、`InvAdvanceOrder`、冷启动收紧位**未做**（`InvNoNewLeverG` 在锁存前按 R10-M5 (a) 不成立）。
- **第 21 项（额度算术、`G2 / liftBoot`、多片；`T8_*` 的 v10 口径重跑）—— 未做**。

### R8-5 发现与建议

本轮没有发现盗取、多付、改去向类问题。N8-1、N8-4、N8-5、N8-6 与联合复审 v10 的 R10-H1、R10-M4、R10-M1、R10-M5 是同一问题：复审到达（20:06）之前模型已按 v10 文本建好 P-ii 与死判据，其后按协调方追加指示逐条在 **v10 文本**上复现并取最短轨迹；**模型里没有放任何候选改法**，下面的“候选改法”只是文字。N8-2、N8-3、N8-7 与 O8-1、O8-2 是本轮新增。

#### N8-1（高；= 复审 v10 R10-H1 (a)(b)；CRV `cancelChainOp` / P-ii 前置；**阻冻结**）背离重锚可被被驱逐方自己清掉，或根本提不进去

- **(a) 死判据清掉活提案**：`D10x_R10H1a_cancel_live_pii`（`InvDevReach`；`traces/N8-1_R10-H1a_cancelChainOp_clears_live_P-ii_after_one_rotation.txt`）。某 129 席届（99 / 129 把钥在同一方）纯签名把链轮换到自造的 129 席记录 F₁（第 14 天）；真实记录成熟后诚实方提 P-ii（第 16 天，`readyAt` = 第 37 天，同片 D2 联署）；第 37 天对手纯签名轮换 F₁ → F₂，`keccak(act[0]) ≠ recHash` 成立，任何人调 `cancelChainOp` 清格；重提再等 21 天，对手每 7 天可轮换一次，21 天内必可再清。P-ii 永不执行，这条链不超龄所以 P-i 不可用、有授权所以 P-iii 不可用。隔离配置（D2 窗开、P-iii 不介入）`D10x_R10H1a_isolated` 见 R8-7。
- **I-68 后半对 P-ii 不成立**：`D10x_R10H1a_deadsafe`（`InvDeadClearSafe`；`traces/N8-1_R10-H1a_dead_test_true_but_P-ii_still_executes.txt`）——对手不清格时，死判据为真的 P-ii 照样到期执行（执行只核 `rec ≠ act[0]` 与龄窗）；即“判据为真 ⇒ 执行条件此后恒假”是假的，被清掉的是一份仍会执行、且仍被需要的提案。把执行条件读成“也核 `recHash`”（`pii_xhash`）时不需要清格，轮换一次即令 P-ii 执行不了（`D10x_R10H1a_xhash`，同样违例）。
- **(b) 伪造届号领先已成熟头记录时提不进去**：P-ii 的提案前置按 `act[0].k` 向成熟状态开记录；伪造的 k 按 7 天节拍走，真实届长 9 天时那一格还不存在。`D10x_R10H1b_isolated_e9 / _e79`（真实届长恒 9 天 / 取 {7, 9}；无死判据、D2 窗开）见 R8-7；v10 把**执行**的次序判据改掉了（`InvReanchorNotBlockedByK` 成立），**提案前置**仍读这个 k。
- **严重度**：高。I-17（被俘获的域恢复后能收回自己的链；Phase 0 无条件）在 v10 文本上不成立；v9 下对手须靠届号相位差才挡得住 P-ii。不动资金去向；后果是该 D1（或 D2）链永久归俘获方：全域治理被它否决、其叫停作废不了、可按退出线迫退。
- **候选改法（文字，同复审 v10）**：(a) 删去 P-ii 的 `recHash` 死判据（只留过期与 `vetoCancelable`），或把判据改成“经证明的写入计数”（带证明的 `rotate` 与三类重锚才加一）；(b) 提案前置加“`crvHead` 的 `k_h < act[0].k` 而 `act[0]` 自称的快照 ≤ 已证状态时刻”一支。两条都须重跑 `InvDevReach / InvDeadClearSafe`（本轮未跑任何改法）。

#### N8-2（中低；CRV 文稿 I-64 / 说明 22 / CRV-NODE-12；冻结前定口径）I-64 原式在 v10 下不成立：提案后 Working 回落、小届带 final 证明继续轮换，恢复重锚即无记录可写

- **违例**：`D10_1_forged_small_witok`（`InvRecoverReach`；`traces/N8-2_…txt`）、`D10_1_forged_small`、`D10_6_cell_text_lit`。记录 R（k = 2，129 席，快照第 14 天）final，P-iii 提案（`readyAt` = 第 37 天）；第 21 天 Working 回落、其后各届为小届；无授权的小届 `act[0]` 带 final 证明轮换到更晚的小届记录（第 33 天写入 k = 4，快照第 28 天）——这正是 CRV-NODE-12 v10 要诚实小届做的事；执行时要求 `rec_x.snapshotTime > act[0].snapshotTime`，R 已不新于 `act[0]`，别无 129 席记录，t₀ + 25 天过去。D2 已关窗、见证链完好、读口可用、格未被占、没有伪造记录——I-64 v10 的前提全部成立。
- **与文稿的出入**：说明 22 写“Working 在提案后回落、只有 `rec_p` 可用时，余量回到 v9 的 1–2 天”；模型里小届一旦越过 `rec_p` 轮换，余量是零（N7-4 的改法与它相抵）。被俘获的小届可以故意这样做，诚实小届按 CRV-NODE-12 也会这样做。前提改为“自 t₀ 起 Working 保持 129”（或“执行时存在新于 `act[0]` 的 final 129 席记录”）即成立（`D10_1_stay*`、`D10_6_*`、`D10_7_*`、`D10_13_*`，量出 23 天）；Working 只是间或回落时，格里那份提案到期后拿下一条 129 席记录执行，不必重走 21 天（`T0Stay` 配置里成立）。
- **后果**：授权不恢复到一份已不是当前 Working 的名册——合“Working < 129 ⇒ 无全域治理”的本意，不是安全问题；但 I-64 与 §11.12 第 3 条的时间界须带这个前提。另：这份执行不了的 P-iii 占格至 `readyAt + 30 d`，其间 P-i 不能顶替它（复审 v10 R10-L5 同此）。
- **候选改法（文字）**：I-64 加前提；说明 22 的“余量回到 1–2 天”改为“小届越过 `rec_p` 轮换后即不可执行”；CRV-NODE-12 是否在本链有待生效 P-iii 时暂缓“小届 → 小届”的轮换，由作者定（只约束诚实小届）。

#### N8-3（中低；CRV §4.5.3 说明 4 的容量引理 / I-67 末句；冻结前）`vo` 容量引理在背离重锚入区下不成立

- **违例**：`C10_vo5_dev`（`InvVo`，6 步；`traces/N8-3_vo_capacity_deviation_reanchor_entry.txt`）。成熟状态落后已提交头届 21 天（合约只要求 ≤ 26 天）；`act[2]`（届龄 14 天）发出叫停 → P-ii 执行：`act[0..2]` 入 `vo[0..2]`，写入龄 21 天的成熟头记录（v10：P-ii“只核 `rec ≠ act[0]` 与龄窗”，不要求新于 `act[0]`——`act[0]` 的快照不可信）→ 该届连签三次追到最新届 → 带 7 天在期叫停的届项被挤出 `vo`。
- **与成熟状态落后多少无关**：把写入值限为龄 ≤ 6 / 13 / 20 / 21 天的已提交届，四个配置都违例（`C10o_vo5_dev_lag6 / 13 / 20 / 21`）。`lag6` 的轨迹：链两届没有轮换（头届龄 15 天），`act[2]` 发出叫停，头届连做两次追赶轮换（推入 2 项），P-ii 写入与头届**同一快照**的已提交记录（再推入 3 项），6 天后一次例行轮换把还剩 1 天叫停的届项挤出——5 格容不下“追赶轮换 + 重锚的 3 项 + 一次例行轮换”。与 N7-4 同一机制；v10 给 P-iii 补了“写入值严格新于 `act[0]`”，P-i 要求头届龄 ≥ 47 天，二者入区下引理成立（`C10_vo5_xsel`，6 089 万个状态穷尽）；P-ii 两个条件都没有，也没法照搬（`act[0]` 的快照是伪造方填的）。
- **后果**：同 N7-4——未作废的在期叫停离开届项后照常停补给、停付款，但作废不了、撤回不了（最多 7 天）；I-67“`vo` 容量引理在三类重锚入区下成立”须改。追赶轮换由持有 `act[0]` 的一方做（P-ii 之前即被俘获届自己），所以对手可以在诚实方的 P-ii 到期那天安排它：以某旧届的 `T_stop` 席发一个叫停，再让它在 7 天内离开 `vo`。每次 P-ii 至多一回。不改资金去向。
- **候选改法（文字）**：`rotate` 在将被挤出的 `vo[4]` 仍带在期叫停时回退（把引理变成合约检查）；或 P-ii 执行后的首次 `rotate` 须直达已证头届。本轮未建。

#### N8-4（中；= 复审 v10 R10-M4；guest / D2 签前复算 D2-12，不阻 CRV 字节冻结、阻上线）“已提交 ⇒ 可信”不成立时，伪造的 129 席名册经带成熟证明的 `rotate` 写入，D2 关窗前置拦不住

- `D10x_R10M4_rotate_d2open`（`traces/R10-M4_forged_129_roster_enters_by_rotate_with_matured_proof_D2_window_open.txt`）：D2 窗**开**（P-iii 按规则不可用）；被俘获的小 Working 终结一块写入伪造 129 席名册，D2（创世届）联署检查点，成熟后小届 `act[0]` 带成熟证明轮换到它——说明 22 的关窗前置只守 P-iii，路径 (i)（及 P-i）不经它。
- `D10x_R10M4_honest_d2_rotate / _hardcap / _piii`：D2 **诚实且已关窗**、但签前复算不核名册转移（第 53 项不成立）时，同一份伪造名册成为 `act[0]`（`InvForgedNeedsD2` 违例），在 `BOOT_SUNSET_ETH` 之后照签 `approve`（`InvAuthHardCap` 违例，`traces/R10-M4_forged_roster_with_honest_D2_…txt`），也能经 P-iii 写入；P-ii 证不出背离（它就是已提交记录）。即 I-48 (h)、I-70 与第 2、3 项的结论都以 D2-12 成立为前提。
- **候选改法（文字，同复审 v10）**：D2-12 升为硬约束，落在两套 guest 与 D3 检查点签前复算两处；做到之前 I-48 (h) / I-70 / §11.12 按“不约束”改写。

#### N8-5（中；= 复审 v10 R10-M1；CRV P-iii 执行；冻结前定）执行时选记录可被择优，D2 明签的不是被写入的那条

- `D10x_R10M1_pick_oldest`（`traces/R10-M1_P-iii_executor_writes_the_oldest_candidate.txt`）：Working 保持 129，`readyAt` 时有 4 条可选的 final 129 席记录（`D10x_R10M1_four_candidates`：龄 24 / 17 / 10 / 3 天），执行者写入提案记录本身（其自证可复用），剩余届龄 2–5 天；带一次被作废的否决时写入龄可到 **25 天**（剩 1 天，`D10x_R10M1_left_measure`）。`D10x_R10M1_not_the_approved_record`：被写入的记录不是 D2 `approve` 所绑的那条（只经过 D2 的检查点联署，见 N8-4）。
- 模型不含席位占比，复审的“占到 31 席即令该届签不出轮换”是概率口径（`stats10.out`：对手 20% 时单届 ≥ 31 席 0.151、四选一 0.479；30% 时 0.945），逐值复算一致。
- **候选改法（文字，同复审 v10）**：`rec_x` 取 `crvHeadFinal` 的头记录，仅当头记录不是 129 席时才许“不旧于 `rec_p` 的任一 final 129 席记录”。

#### N8-6（中；= 复审 v10 R10-M5；锚登记，不阻 CRV 冻结）锁存的两处残余

见 R8-4.16：(a) 锁存前对手身份自成复核门限即可用一份内容不同的复核置证据型停止；(b) 锁存后宇宙缩小，少数身份弃签即挡全部放款，且无解除路径。数值：24 席之外 **49** 个身份（n = 73、`T*` = 49），净增上限下 16 窗 + 钥龄 7 窗 = 23 窗；诚实宇宙 24 / 59 / 100 时 12 / 30 / 72 个弃签身份（`stats10.out`）。

#### N8-7（低；锚登记 §4.6.6 §7.2 / I-72；不阻 CRV 冻结）段尾式交叉核对“伪造的毕业位”不再有约束力

见 R8-4.17：v10 式只排除段 `[W_g − 182, W_g]` 内的亲见不合格窗，而 `W_g`（`grad_height`）与毕业位同在 PV-11 里；毕业位为真时该式恒成立（段内各窗本就合格），毕业位为假时伪造者可任取 `W_g` 使 `lastBadW` 落在段外，且 `lastBadW` 只存最近一条，段内的亲见不合格窗会被其后任一不合格窗盖掉。v9 式至少保证“最近 183 窗内无亲见不合格窗”。文稿没有声称交叉核能挡伪造 PV（第七轮 `Gr9n_forged_cross`），所以只记为“N7-5 的改法顺带去掉了一条纵深”；若要保留，可另核 `lastBadW + 183 ≤ window(q.c) ∨ lastBadW > W_g` 之外再加“`W_g` 不早于锚登记首次见到毕业位的条目所在窗 − 1”一类约束，由 ES-D4 定。

#### N8-8（低；数值）灌入窗数 48，不是约 52

`stats10.out`：宇宙由 24 按每窗 `max(1, ⌈N/16⌉)` 长到 563 需 **48 窗**（加钥龄 7 窗 = 55）；附录 C.1 第 24 项与 C.4 第 49 项的“≥ 52”按现文不成立，改 48（= 复审 v10 R10-L1）。其余数值全部复现：`GR_LATCH_N` = 563（首个满足点 553，554–562 偶数 1.21e-6…1.02e-6 超界）；阻断两口径 5.73e-23 / 6.15e-11 / 1.04e-5 与 6.13e-24 / 8.31e-12 / 5.61e-6；伪造 3.16e-41 / 1.59e-28 / 4.06e-11；确定性离线口径下 523。

#### 观察项

- **O8-1**（消息层）：情形 i′（低于门限继续在期）下单个迟到席并不进去（R8-4.8）；与 v8 相同。
- **O8-2**：守 CRV-NODE-10 / 12 的诚实小届，合约上的悬垂 6 → 8 天（R8-4.14）。
- **O8-3**：D2 窗开且见证链断、小届不配合时恢复无上界（`D10_13_d2open_paths`）——文稿已披露。
- **O8-4**（信标，= 复审 v10 R10-L2）：后继钥轮“发牌已截止、尚未定稿”时，在该轮过半的一方于弃置前已可算出后继值（R8-4.19）。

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

### R8-7 全部运行一览（由 `v10/results.log` 生成；同名运行取最后一次）

| 运行 | 模块 | 结果 | 不同状态数 | 深度 | 用时 | 追踪量 |
|---|---|---|---|---|---|---|
| `D10r_text_prem` | CoreV10D1Auth | 成立（穷尽） | 1491869 | 93 | 12 s |  |
| `D10r_H2a_control_honest` | CoreV10D1Auth | 成立（穷尽） | 51054 | 92 | 4 s |  |
| `D10r_ovh_nocoop` | CoreV10D1Auth | 成立（穷尽） | 869432 | 95 | 11 s | ovhc=25 ovh=25 |
| `D10r_x_H1_forged_small_witok` | CoreV10D1Auth | 违例 InvRecoverReachNoCell | 4757 | 44 | 3 s |  |
| `D10v_H2a_control_honest` | CoreV9D1Auth | 成立（穷尽） | 51054 | 92 | 4 s |  |
| `D10v_text_prem_exit` | CoreV9D1Auth | 成立（穷尽） | 175245 | 94 | 6 s |  |
| `D10r_text_prem_exit` | CoreV10D1Auth | 成立（穷尽） | 175245 | 94 | 9 s |  |
| `D10v_text_prem_cap` | CoreV9D1Auth | 成立（穷尽） | 4602779 | 94 | 21 s |  |
| `D10r_text_prem_cap` | CoreV10D1Auth | 成立（穷尽） | 4602779 | 94 | 27 s |  |
| `D10v_text_coop_fast` | CoreV9D1Auth | 成立（穷尽） | 1639 | 98 | 2 s |  |
| `D10r_text_coop_fast` | CoreV10D1Auth | 成立（穷尽） | 1639 | 98 | 3 s |  |
| `D10v_roster_n10` | CoreV9D1Auth | 成立（穷尽） | 12007 | 102 | 3 s |  |
| `D10r_roster_n10` | CoreV10D1Auth | 成立（穷尽） | 12007 | 103 | 3 s |  |
| `D10v_auth_h28_e35_a` | CoreV9D1Auth | 成立（穷尽） | 1042531 | 79 | 9 s |  |
| `D10r_auth_h28_e35_a` | CoreV10D1Auth | 成立（穷尽） | 1042531 | 79 | 10 s |  |
| `D10v_auth_h35_e35_grad_b` | CoreV9D1Auth | 成立（穷尽） | 9679503 | 80 | 37 s |  |
| `D10r_auth_h35_e35_grad_b` | CoreV10D1Auth | 成立（穷尽） | 9679503 | 80 | 52 s |  |
| `D10v_auth_h28_e56_cap` | CoreV9D1Auth | 成立（穷尽） | 1795880 | 81 | 13 s |  |
| `D10r_auth_h28_e56_cap` | CoreV10D1Auth | 成立（穷尽） | 1795880 | 81 | 16 s |  |
| `D10v_ovh_grad` | CoreV9D1Auth | 成立（穷尽） | 9841443 | 95 | 37 s | ovhc=25 ovh=25 |
| `D10r_ovh_grad` | CoreV10D1Auth | 成立（穷尽） | 9841443 | 95 | 52 s | ovhc=25 ovh=25 |
| `D10_1_forged_small_witok` | CoreV10D1Auth | 违例 InvRecoverReach | 4587 | 47 | 3 s |  |
| `D10_1_forged_small` | CoreV10D1Auth | 违例 InvRecoverReach | 6394 | 45 | 2 s |  |
| `D10_1_forged_small_mono` | CoreV10D1Auth | 成立（穷尽） | 114151 | 91 | 6 s | rec=23 |
| `D10_1_stay_witok` | CoreV10D1Auth | 成立（穷尽） | 921836 | 125 | 11 s | rec=23 |
| `D10_1_stay` | CoreV10D1Auth | 成立（穷尽） | 2580887 | 95 | 21 s | rec=23 |
| `D10_1_stay_elen` | CoreV10D1Auth | **有界**（未跑完，无违例） | 30405769 | 60(progress) | 240 s | rec=23 |
| `D10n_1_v9rotate_witok` | CoreV10D1Auth | 违例 InvRecoverReach | 20672 | 44 | 4 s |  |
| `D10n_1_v9rotate_forged` | CoreV10D1Auth | 违例 InvNoForgedRecord | 33 | 13 | 2 s |  |
| `D10_2_forged129_sunset` | CoreV10D1Auth | 成立（穷尽） | 107472 | 94 | 5 s |  |
| `D10_2_forged129_grad` | CoreV10D1Auth | 成立（穷尽） | 31624007 | 97 | 224 s |  |
| `D10_2_control_honest` | CoreV10D1Auth | 成立（穷尽） | 107472 | 94 | 5 s |  |
| `D10n_2_v9rotate_sunset` | CoreV10D1Auth | 违例 InvAuthHardCap | 12270 | 38 | 4 s |  |
| `D10n_2_v9rotate_grad` | CoreV10D1Auth | 违例 PG | 1291512 | 30 | 18 s |  |
| `D10_3_forgedboot` | CoreV10D1Auth | 成立（穷尽） | 31624007 | 97 | 218 s | ovhc=25 ovh=25 |
| `D10_3_forgedboot_sunh` | CoreV10D1Auth | 成立（穷尽） | 1189848 | 95 | 14 s | ovhc=19 ovh=19 |
| `D10n_3_v9rotate_forgedboot` | CoreV10D1Auth | 违例 PB | 674076 | 31 | 11 s |  |
| `D10_6_cell_witok` | CoreV10D1Auth | 成立（穷尽） | 921836 | 125 | 12 s | rec=23 |
| `D10_6_cell_text` | CoreV10D1Auth | 成立（穷尽） | 2580887 | 95 | 21 s | rec=23 |
| `D10_6_cell_mono` | CoreV10D1Auth | 成立（穷尽） | 114151 | 91 | 6 s | rec=23 |
| `D10_6_cell_text_lit` | CoreV10D1Auth | 违例 InvRecoverReach | 7759 | 47 | 3 s |  |
| `D10n_6_nodisp_witok` | CoreV10D1Auth | 成立（穷尽） | 1183920 | 125 | 13 s |  |
| `D10n_6_nodisp_mono` | CoreV10D1Auth | 违例 InvRecoverReach | 10162 | 57 | 3 s |  |
| `D10n_6_pi_displaces` | CoreV10D1Auth | 违例 InvRecoverReach | 3636 | 48 | 3 s |  |
| `D10_7_cell_ownrec` | CoreV10D1Auth | 成立（穷尽） | 2580887 | 95 | 22 s |  |
| `D10_7_cell_ownrec_cap` | CoreV10D1Auth | 成立（穷尽） | 2580887 | 95 | 22 s |  |
| `D10n_7_nodead_ownrec` | CoreV10D1Auth | 成立（穷尽） | 3244794 | 95 | 23 s |  |
| `D10n_7_dead_now` | CoreV10D1Auth | 违例 InvNoResurrect | 13745 | 50 | 3 s |  |
| `D10n_7_dead_now_safe` | CoreV10D1Auth | 违例 InvDeadClearSafe | 12179 | 49 | 4 s |  |
| `D10_4_dev_e7_nodeadrule` | CoreV10D1Auth | 违例 InvDevReach | 1306957 | 47 | 17 s |  |
| `D10_4_cap129_small_stay` | CoreV10D1Auth | 成立（穷尽） | 654708 | 95 | 10 s | rec=23 |
| `D10n_4_v9order_e79` | CoreV10D1Auth | 违例 InvReanchorNotBlockedByK | 2592157 | 44 | 28 s |  |
| `D10x_R10H1a_cancel_live_pii` | CoreV10D1Auth | 违例 InvDevReach | 9597982 | 49 | 90 s |  |
| `D10x_R10H1a_deadsafe` | CoreV10D1Auth | 违例 InvDeadClearSafe | 2385535 | 46 | 25 s |  |
| `D10x_R10H1a_xhash` | CoreV10D1Auth | 违例 InvDevReach | 3403883 | 45 | 33 s |  |
| `D10x_R10H1b_k_leads_e9` | CoreV10D1Auth | 违例 InvDevReach | 370709 | 48 | 8 s |  |
| `D10x_R10H1b_k_leads_e79` | CoreV10D1Auth | 违例 InvDevReach | 17526339 | 47 | 166 s |  |
| `D10_10_veto1_lat0_mono` | CoreV10D1Auth | 成立（穷尽） | 1086947 | 108 | 15 s | rec=26 |
| `D10_10_veto1_lat1_mono` | CoreV10D1Auth | 成立（穷尽） | 1095535 | 108 | 14 s | rec=27 |
| `D10_10_veto2_lat0_mono` | CoreV10D1Auth | 成立（穷尽） | 2835196 | 110 | 28 s | rec=29 |
| `D10_10_veto2_lat1_mono` | CoreV10D1Auth | 成立（穷尽） | 3501874 | 110 | 34 s | rec=31 |
| `D10_10_veto3_lat0_mono` | CoreV10D1Auth | 成立（穷尽） | 4738047 | 112 | 43 s | rec=32 |
| `D10_10_veto3_lat1_mono` | CoreV10D1Auth | 成立（穷尽） | 6073598 | 112 | 54 s | rec=35 |
| `D10_10_veto2_lat1_fallback` | CoreV10D1Auth | **有界**（未跑完，无违例） | 48278585 | 89(progress) | 346 s | rec=31 |
| `D10n_10_fixedrec_veto1` | CoreV10D1Auth | 违例 InvRecoverReachVeto | 14814 | 49 | 3 s |  |
| `D10r_10_fixedrec_veto0` | CoreV10D1Auth | 成立（穷尽） | 199601 | 106 | 9 s |  |
| `D10x_R10M1_pick_oldest` | CoreV10D1Auth | 违例 PM1 | 1504 | 50 | 2 s |  |
| `D10x_R10M1_left_measure` | CoreV10D1Auth | 成立（穷尽） | 69509 | 93 | 6 s | xage=25 |
| `D10x_R10M1_four_candidates` | CoreV10D1Auth | 违例 PC4 | 1373 | 50 | 2 s |  |
| `D10x_R10M1_not_the_approved_record` | CoreV10D1Auth | 违例 PD2 | 1651 | 51 | 2 s |  |
| `D10_11_d2open_nofoundation` | CoreV10D1Auth | **有界**（未跑完，无违例） | 78625205 | 74(progress) | 395 s |  |
| `D10_11_d2closed_twodomain` | CoreV10D1Auth | 成立（穷尽） | 795306 | 80 | 11 s |  |
| `D10_11_d2closed_d2cap` | CoreV10D1Auth | **有界**（未跑完，无违例） | 20368730 | 60(progress) | 164 s |  |
| `D10n_11_nod2w_foundation` | CoreV10D1Auth | 违例 InvRecoverNoFoundation | 132 | 21 | 2 s |  |
| `D10n_11_nod2w_forged_roster` | CoreV10D1Auth | 违例 PF | 273598 | 40 | 7 s |  |
| `D10x_R10M4_rotate_d2open` | CoreV10D1Auth | 违例 PCF | 59 | 16 | 2 s |  |
| `D10x_R10M4_honest_d2_rotate` | CoreV10D1Auth | 违例 InvForgedNeedsD2 | 72 | 17 | 2 s |  |
| `D10x_R10M4_honest_d2_hardcap` | CoreV10D1Auth | 违例 InvAuthHardCap | 186 | 20 | 2 s |  |
| `D10x_R10M4_honest_d2_piii` | CoreV10D1Auth | 违例 PX | 302660 | 41 | 6 s |  |
| `A10n_v9_add_after_end` | CoreV10Add | 违例 AddKeepsGov | 7 | 3 | 2 s |  |
| `A10n_v9_add_after_end_3` | CoreV10Add | 违例 AddKeepsGov | 23 | 4 | 2 s |  |
| `A10r_v9_add_in_window` | CoreV10Add | 成立（穷尽） | 9 | 3 | 3 s |  |
| `A10_add_after_end` | CoreV10Add | 成立（穷尽） | 7 | 3 | 2 s |  |
| `A10_add_after_end_3` | CoreV10Add | 成立（穷尽） | 23 | 4 | 2 s |  |
| `A10_add_twostep_3` | CoreV10Add | 成立（穷尽） | 41 | 6 | 2 s |  |
| `A10_add_twostep_fall_4` | CoreV10Add | 成立（穷尽） | 562 | 12 | 2 s |  |
| `A10n_add_prop_only` | CoreV10Add | 违例 AddNewHasAuth | 36 | 6 | 2 s |  |
| `A10n_add_prop_only_gov` | CoreV10Add | 违例 AddKeepsGov | 40 | 6 | 2 s |  |
| `C10r_vo5_lag26_re47` | CoreV10VetoCap | 成立（穷尽） | 6679958 | 136 | 28 s |  |
| `C10r_vo5_recover2_newer` | CoreV10VetoCap | 成立（穷尽） | 23198127 | 121 | 84 s |  |
| `C10n_vo5_recover2` | CoreV10VetoCap | 违例 InvVo | 2318 | 9 | 2 s |  |
| `C10n_vo5_xsel_norecheck` | CoreV10VetoCap | 违例 InvVo | 1515 | 8 | 2 s |  |
| `C10_vo5_xsel` | CoreV10VetoCap | 成立（穷尽） | 60889968 | 113 | 219 s |  |
| `C10_vo5_dev` | CoreV10VetoCap | 违例 InvVo | 2474 | 9 | 3 s |  |
| `WS10r_i49_lit_n5b` | CoreV10WdSet2 | 成立（穷尽） | 186880 | 20 | 21 s |  |
| `WS10r_lit_h2_b2` | CoreV10WdSet2 | 成立（穷尽） | 98049 | 18 | 11 s |  |
| `WS10r_h2_b2` | CoreV10WdSet2 | 成立（穷尽） | 72411 | 17 | 13 s |  |
| `WS10_M2_latejoin_q` | CoreV10WdSet2 | 成立（穷尽） | 921934 | 22 | 68 s |  |
| `WS10_M2_stranded_q` | CoreV10WdSet2 | 成立（穷尽） | 83473 | 19 | 14 s |  |
| `WS10_i49_lit_n5` | CoreV10WdSet2 | 成立（穷尽） | 814785 | 22 | 67 s |  |
| `WS10_i49_lit_n5b` | CoreV10WdSet2 | 成立（穷尽） | 214875 | 20 | 28 s |  |
| `WS10_i49_n5_t5` | CoreV10WdSet2 | 成立（穷尽） | 210254 | 21 | 24 s |  |
| `WS10h_lit_h1_b1` | CoreV10WdSet2 | 成立（穷尽） | 127045 | 19 | 18 s |  |
| `WS10h_lit_h2_b2` | CoreV10WdSet2 | 成立（穷尽） | 135773 | 20 | 19 s |  |
| `WS10h_lit_late_h2_b2` | CoreV10WdSet2 | 成立（穷尽） | 1395426 | 22 | 102 s |  |
| `WS10h_h2_b2` | CoreV10WdSet2 | 成立（穷尽） | 73987 | 17 | 15 s |  |
| `WS10g_lit_h2_b3` | CoreV10WdSet2 | 违例 InvNoStaleVoid | 41394 | 11 | 7 s |  |
| `WS10a_lit_h2_free` | CoreV10WdSet2 | 成立（穷尽） | 286475 | 21 | 37 s |  |
| `WS10a_lit_late_h2_free` | CoreV10WdSet2 | 成立（穷尽） | 1887130 | 24 | 143 s |  |
| `WS10n_v9join_latejoin_q` | CoreV10WdSet2 | 违例 InvJoinReach10 | 211 | 6 | 2 s |  |
| `WS10n_ext_minority` | CoreV10WdSet2 | 违例 InvNoMinorityExtend | 722 | 7 | 2 s |  |
| `WS10n_noR7_stranded` | CoreV10WdSet2 | 违例 InvNewNotStrandedQ | 74 | 5 | 2 s |  |
| `WS10n_lit_noR5_h2_b2` | CoreV10WdSet2 | 违例 InvNoStaleVoid | 18460 | 10 | 6 s |  |
| `WS10n_emptyrevert_n5` | CoreV10WdSet2 | 违例 InvTolerant | 1871 | 8 | 3 s |  |
| `WS10_lit_n7_t4_nolag` | CoreV10WdSet2 | 成立（穷尽） | 317059 | 19 | 208 s |  |
| `WS10_lit_n7_late_t4` | CoreV10WdSet2 | 成立（穷尽） | 1537748 | 21 | 557 s |  |
| `WS10o_join_below_n7` | CoreV10WdSet2 | 成立（穷尽） | 1443690 | 21 | 531 s |  |
| `WS10o_join_below_T4` | CoreV10WdSet2 | 违例 InvJoinReach10 | 19614 | 10 | 7 s |  |
| `D10_13_text` | CoreV10D1Auth | 成立（穷尽） | 2580887 | 95 | 21 s | rec=23 |
| `D10_13_exit` | CoreV10D1Auth | 成立（穷尽） | 445933 | 94 | 9 s | rec=23 |
| `D10_13_cap` | CoreV10D1Auth | 成立（穷尽） | 2580887 | 95 | 23 s | rec=23 |
| `D10_13_coop_fast` | CoreV10D1Auth | 成立（穷尽） | 5298 | 99 | 3 s |  |
| `D10_13_regbug_d2honest` | CoreV10D1Auth | 成立（穷尽） | 2580887 | 95 | 22 s |  |
| `D10_13_d2open_paths` | CoreV10D1Auth | 成立（穷尽） | 2673960 | 91 | 20 s | rec=70 |
| `D10n_13_rec_nod2` | CoreV10D1Auth | 违例 InvRecoverTwoDomain | 26075 | 39 | 4 s |  |
| `D10n_13_rec_noself` | CoreV10D1Auth | 违例 InvRecoverTwoDomain | 8203 | 41 | 3 s |  |
| `D10n_13_rec_displace` | CoreV10D1Auth | 成立（穷尽） | 3550768 | 98 | 31 s |  |
| `D10n_13_rule4` | CoreV10D1Auth | 违例 InvRecoverReach | 12123 | 42 | 4 s |  |
| `D10n_13_rec_matured` | CoreV10D1Auth | 违例 InvRecoverReach | 7028 | 44 | 3 s |  |
| `D10_20_replace_after_exit` | CoreV10D1Auth | 违例 PRepl | 261 | 16 | 2 s |  |
| `D10p_20_replace_reachable` | CoreV10D1Auth | 违例 ProbeNoRepl | 2936 | 26 | 3 s |  |
| `D10n_20_rule4` | CoreV10D1Auth | 违例 PRepl | 154 | 20 | 2 s |  |
| `D10_14_ovh_coop` | CoreV10D1Auth | 成立（穷尽） | 3531 | 98 | 3 s | ovhc=8 |
| `D10_14_ovh_nocoop` | CoreV10D1Auth | 成立（穷尽） | 2692318 | 97 | 25 s | ovhc=25 ovh=25 |
| `D10_14_ovh_cap` | CoreV10D1Auth | 成立（穷尽） | 2692318 | 97 | 24 s | ovhc=25 ovh=25 |
| `D10_14_ovh_grad_cap` | CoreV10D1Auth | 成立（穷尽） | 31088861 | 97 | 210 s | ovhc=25 ovh=25 |
| `D10_14_ovh_cap_bound25` | CoreV10D1Auth | 成立（穷尽） | 2692318 | 97 | 24 s |  |
| `D10n_14_ovh_bound24` | CoreV10D1Auth | 违例 P24 | 29617 | 42 | 4 s |  |
| `D10o_14_ovh_coop_bound7` | CoreV10D1Auth | 违例 P7 | 276 | 49 | 3 s |  |
| `D10o_14_ovh_coop_bound9` | CoreV10D1Auth | 成立（穷尽） | 3531 | 98 | 2 s |  |
| `D10n_14_v9rotate_ovhF` | CoreV10D1Auth | 违例 PF0 | 249 | 19 | 3 s |  |
| `D10_12_h28_e35_a` | CoreV10D1Auth | 成立（穷尽） | 1730776 | 81 | 16 s |  |
| `D10_12_h28_e35_b` | CoreV10D1Auth | 成立（穷尽） | 820266 | 81 | 11 s |  |
| `D10_12_h28_e35_grad_a` | CoreV10D1Auth | 成立（穷尽） | 68577446 | 83 | 411 s |  |
| `D10_12_h28_e35_grad_cap` | CoreV10D1Auth | 成立（穷尽） | 8588053 | 82 | 63 s |  |
| `D10_12_h35_e35_a` | CoreV10D1Auth | 成立（穷尽） | 403873 | 79 | 8 s |  |
| `D10_12_h35_e35_b` | CoreV10D1Auth | 成立（穷尽） | 171128 | 79 | 7 s |  |
| `D10_12_h35_e35_grad_a` | CoreV10D1Auth | 成立（穷尽） | 69145198 | 83 | 408 s |  |
| `D10_12_h35_e35_grad_cap` | CoreV10D1Auth | 成立（穷尽） | 8639520 | 82 | 64 s |  |
| `D10_12_h42_e35_a` | CoreV10D1Auth | 成立（穷尽） | 403873 | 79 | 9 s |  |
| `D10_12_h42_e35_b` | CoreV10D1Auth | 成立（穷尽） | 171128 | 79 | 8 s |  |
| `D10_12_h42_e35_grad_a` | CoreV10D1Auth | 成立（穷尽） | 69935628 | 82 | 446 s |  |
| `D10_12_h42_e35_grad_cap` | CoreV10D1Auth | 成立（穷尽） | 8714491 | 82 | 64 s |  |
| `D10_12_h35_e35_grad_b` | CoreV10D1Auth | 成立（穷尽） | 32847056 | 82 | 220 s |  |
| `D10_12_h28_e56_cap` | CoreV10D1Auth | 成立（穷尽） | 376980 | 80 | 9 s |  |
| `D10n_12_v8wc_dropstuck` | CoreV10D1Auth | 违例 InvChainAlive | 278 | 23 | 2 s |  |
| `D10n_12_v8wc_transient` | CoreV10D1Auth | 违例 InvNoTransientEnd | 75 | 14 | 3 s |  |
| `D10n_12_nolatch` | CoreV10D1Auth | 违例 InvNoReEnable | 4727 | 40 | 3 s |  |
| `D10n_12_nodl` | CoreV10D1Auth | 违例 InvAuthBound | 49 | 13 | 2 s |  |
| `D10n_12_noproof` | CoreV10D1Auth | 违例 InvNoPostEndSmallTo129 | 2975 | 38 | 3 s |  |
| `D10n_12_nodl_v10` | CoreV10D1Auth | 违例 InvAuthBound | 33 | 14 | 2 s |  |
| `D10n_12_nolatch_v10` | CoreV10D1Auth | 违例 InvNoReEnable | 9050 | 40 | 3 s |  |
| `L10_latch_base` | CoreV10Latch | 成立（穷尽） | 1502 | 11 | 3 s |  |
| `L10_latch_shrink` | CoreV10Latch | 成立（穷尽） | 3165 | 11 | 6 s |  |
| `L10_latch_advE` | CoreV10Latch | 成立（穷尽） | 4858 | 11 | 4 s |  |
| `L10_latch_run3` | CoreV10Latch | 成立（穷尽） | 1834 | 12 | 3 s |  |
| `L10_24_fill_slow` | CoreV10Latch | 违例 PLat | 130 | 8 | 2 s |  |
| `L10n_24_nocap` | CoreV10Latch | 违例 PLat | 238 | 6 | 3 s |  |
| `L10p_latch_reachable` | CoreV10Latch | 违例 ProbeNoLatch | 107 | 8 | 2 s |  |
| `L10n_v9_from_genesis` | CoreV10Latch | 违例 InvPreLatchNoBlock | 30 | 5 | 3 s |  |
| `L10n_clearable` | CoreV10Latch | 成立（穷尽） | 1502 | 11 | 3 s |  |
| `L10n_size_only` | CoreV10Latch | 违例 InvLatchNeedsRun | 58 | 7 | 2 s |  |
| `L10n_size_only_block` | CoreV10Latch | 违例 ProbeNoBlockRightAfterLatch | 147 | 8 | 3 s |  |
| `L10o_run_block_after` | CoreV10Latch | 成立（穷尽） | 1502 | 11 | 3 s |  |
| `L10n_inherit_drop` | CoreV10Latch | 成立（穷尽） | 8801 | 17 | 6 s |  |
| `L10x_R10M5a_prelatch_conflict_stop` | CoreV10Latch | 违例 ProbeNoAdvStopPreLatch | 491 | 11 | 2 s |  |
| `L10o_R10M5a_warn_only` | CoreV10Latch | 成立（穷尽） | 538 | 11 | 2 s |  |
| `L10x_R10M5b_postlatch_small_block` | CoreV10Latch | 违例 ProbeNoPostLatchBlockSmall | 218 | 9 | 3 s |  |
| `Gr10r_base` | CoreV10Grad | 成立（穷尽） | 2999650 | 15 | 145 s |  |
| `Gr10_base` | CoreV10Grad | 成立（穷尽） | 2851745 | 15 | 158 s |  |
| `Gr10_newshard` | CoreV10Grad | 成立（穷尽） | 2058013 | 15 | 119 s |  |
| `Gr10_cross_segment` | CoreV10Grad | **有界**（未跑完，无违例） | 12250200 | 15(progress) | 422 s |  |
| `Gr10n_v9cross_laterbad` | CoreV10Grad | 违例 InvFlipNotBlockedByLaterBad | 11897 | 9 | 4 s |  |
| `Gr10n_v9cross_laterbad_newshard` | CoreV10Grad | 违例 InvFlipNotBlockedByLaterBad | 11776 | 9 | 3 s |  |
| `Gr10n_nolastbad_forged` | CoreV10Grad | 违例 InvGradCross10 | 1807 | 7 | 3 s |  |
| `Gr10o_v10_forged_segment` | CoreV10Grad | 违例 InvGradCross10 | 1855 | 7 | 3 s |  |
| `Gr10o_v10_forged_cleanG` | CoreV10Grad | 违例 InvForgedFlipCleanG | 8605 | 8 | 4 s |  |
| `Gr10o_v9_forged_cleanG` | CoreV10Grad | **有界**（未跑完，无违例） | 6371762 | 13(progress) | 422 s |  |
| `Gr10p_grad` | CoreV10Grad | 违例 ProbeNoGrad | 1185 | 7 | 3 s |  |
| `S10_stale_base` | CoreV10Stale | 成立（穷尽） | 4186 | 91 | 2 s |  |
| `S10_stale_voidlag7` | CoreV10Stale | 成立（穷尽） | 4186 | 91 | 2 s |  |
| `S10n_stale_voidlag8` | CoreV10Stale | 违例 InvVoidNoFalseStale | 293 | 46 | 2 s |  |
| `S10n_freeze_all` | CoreV10Stale | 违例 InvNoMutualWait | 1179 | 55 | 3 s |  |
| `S10n_exit_one_day_earlier` | CoreV10Stale | 成立（穷尽） | 4186 | 91 | 2 s |  |
| `Sd10_side_base` | CoreV10Side | **有界**（未跑完，无违例） | 2359360 | 3(progress) | 215 s |  |
| `Sd10_side_3acct_1tag` | CoreV10Side | **有界**（未跑完，无违例） | - | (progress) | 4 s |  |
| `Sd10n_negative_amount` | CoreV10Side | Error: TLC threw an unexpected exception. | - | (progress) | 0 s |  |
| `Sd10n_audit_onchange` | CoreV10Side | 违例 InvSelfAuditCatches | 1112 | 2 | 2 s |  |
| `Sd10n_perm_keys` | CoreV10Side | 违例 InvKeyOneWindow | 262216 | 3 | 5 s |  |
| `Pn10_pin_base` | CoreV10Pin | 成立（穷尽） | 3217 | 13 | 3 s |  |
| `Pn10_pin_lost` | CoreV10Pin | 成立（穷尽） | 1201 | 13 | 2 s |  |
| `Pn10_pin_fin_early` | CoreV10Pin | 成立（穷尽） | 3217 | 13 | 3 s |  |
| `Pn10_pin_fin_just_after` | CoreV10Pin | 成立（穷尽） | 3217 | 13 | 3 s |  |
| `Pn10n_v27_no_shelve` | CoreV10Pin | 违例 InvShelveBounded | 1192 | 8 | 2 s |  |
| `Pn10n_succ_final` | CoreV10Pin | 违例 InvRerollUnknown | 1192 | 9 | 2 s |  |
| `Pn10n_v26_exit` | CoreV10Pin | 违例 InvPinExitBounded | 229 | 6 | 2 s |  |
| `Pn10n_slash` | CoreV10Pin | 违例 InvWithholdNoSlash | 2 | 2 | 2 s |  |
| `Pn10x_R10L2_dealt_not_final` | CoreV10Pin | 违例 InvRerollUnknown | 2761 | 8 | 3 s |  |
| `Pn10o_R10L2_baseline` | CoreV10Pin | 成立（穷尽） | 3217 | 13 | 3 s |  |
| `D10_4_dev_e7_isolated` | CoreV10D1Auth | 成立（穷尽） | 10183889 | 97 | 111 s |  |
| `D10_4_dev_e7_isolated_fn` | CoreV10D1Auth | 成立（穷尽） | 20998976 | 99 | 181 s |  |
| `D10n_4_v9order_e79_isolated` | CoreV10D1Auth | 违例 InvReanchorNotBlockedByK | 2055309 | 44 | 23 s |  |
| `D10x_R10H1b_isolated_e9` | CoreV10D1Auth | 违例 InvDevReach | 354838 | 48 | 8 s |  |
| `D10x_R10H1b_isolated_e79` | CoreV10D1Auth | 违例 InvDevReach | 11993231 | 46 | 112 s |  |
| `D10x_R10H1a_isolated` | CoreV10D1Auth | 违例 InvDevReach | 9822985 | 48 | 93 s |  |
| `D10n_7_nodead_fixedrec` | CoreV10D1Auth | 违例 InvRecoverReach | 28605 | 58 | 3 s |  |
| `D10o_7_fixedrec_dead` | CoreV10D1Auth | 违例 InvRecoverReach | 25411 | 58 | 4 s |  |
| `D10_10_veto1_lat1_fallback` | CoreV10D1Auth | 成立（穷尽） | 2017442 | 89 | 20 s | rec=27 |
| `D10_11b_d2open_nofoundation` | CoreV10D1Auth | 成立（穷尽） | 1847038 | 56 | 16 s |  |
| `D10_11b_d2open_nofoundation_wb` | CoreV10D1Auth | 成立（穷尽） | 3369791 | 48 | 24 s |  |
| `D10_11b_d2closed_d2cap` | CoreV10D1Auth | 成立（穷尽） | 5363585 | 59 | 43 s |  |
| `C10o_vo5_dev_lag6` | CoreV10VetoCap | 违例 InvVo | 918751 | 29 | 8 s |  |
| `C10o_vo5_dev_lag13` | CoreV10VetoCap | 违例 InvVo | 724738 | 22 | 6 s |  |
| `C10o_vo5_dev_lag20` | CoreV10VetoCap | 违例 InvVo | 138688 | 14 | 4 s |  |
| `C10o_vo5_dev_lag21` | CoreV10VetoCap | 违例 InvVo | 1345 | 8 | 2 s |  |
| `D10n_13_rec_displace_inwindow` | CoreV10D1Auth | 违例 InvRecoverNoDisplace | 1961 | 39 | 3 s |  |
| `D10_20b_replace_after_exit` | CoreV10D1Auth | 成立（穷尽） | 2859220 | 96 | 26 s |  |
| `D10n_20b_rule4` | CoreV10D1Auth | 违例 PRepl3 | 18 | 9 | 3 s |  |
| `D10_1_stay_e79` | CoreV10D1Auth | 成立（穷尽） | 4628104 | 80 | 36 s | rec=23 |
| `D10_13_text_e79` | CoreV10D1Auth | 成立（穷尽） | 54034881 | 80 | 340 s | rec=23 |
| `D10v2_text_prem` | CoreV9D1Auth | 成立（穷尽） | 1491869 | 93 | 10 s |  |
| `D10r2_text_prem` | CoreV10D1Auth | 成立（穷尽） | 1491869 | 94 | 12 s |  |
| `D10v2_text_prem_cap` | CoreV9D1Auth | 成立（穷尽） | 4602779 | 94 | 20 s |  |
| `D10r2_text_prem_cap` | CoreV10D1Auth | 成立（穷尽） | 4602779 | 94 | 28 s |  |
| `D10v2_H2a_control_honest` | CoreV9D1Auth | 成立（穷尽） | 51054 | 92 | 4 s |  |
| `D10r2_H2a_control_honest` | CoreV10D1Auth | 成立（穷尽） | 51054 | 92 | 3 s |  |
| `D10v2_auth_h28_e35_a` | CoreV9D1Auth | 成立（穷尽） | 1042531 | 79 | 8 s |  |
| `D10r2_auth_h28_e35_a` | CoreV10D1Auth | 成立（穷尽） | 1042531 | 79 | 11 s |  |
| `D10v2_roster_n10` | CoreV9D1Auth | 成立（穷尽） | 12007 | 102 | 3 s |  |
| `D10r2_roster_n10` | CoreV10D1Auth | 成立（穷尽） | 12007 | 103 | 3 s |  |
| `D10v2_nofreeze_short` | CoreV9D1Auth | 成立（穷尽） | 18237919 | 81 | 72 s |  |
| `D10r2_nofreeze_short` | CoreV10D1Auth | 成立（穷尽） | 18237919 | 81 | 108 s |  |
| `D10r2_auth_h35_e35_grad_cap` | CoreV10D1Auth | 成立（穷尽） | 79709230 | 84 | 486 s |  |
| `P10r_chain1_vl0` | CoreV9Repin | 成立（穷尽） | 7431 | 42 | 3 s |  |
| `P10r_chain2_vl0` | CoreV9Repin | 成立（穷尽） | 45807 | 42 | 3 s |  |
| `M10r_v8_n129_hs30_a43` | CoreV8Wd2 | 成立（穷尽） | 2568 | 194 | 27 s | blk=169 hold=1 |
| `K10r_strict_7_128` | CoreV8Class2 | 成立（穷尽） | 8357 | 1 | 3 s |  |
| `K10r_strict_d1_129` | CoreV8Class2 | 成立（穷尽） | 130 | 1 | 2 s |  |
| `U10r_dual_off` | CoreV9Dual | 成立（穷尽） | 339 | 11 | 2 s |  |
| `U10r_dual_advE` | CoreV9Dual | 成立（穷尽） | 687 | 11 | 2 s |  |
| `U10r_dual_advG` | CoreV9Dual | 成立（穷尽） | 687 | 11 | 3 s |  |
| `U10n_single_advE` | CoreV9Dual | 违例 InvDualGate | 25 | 5 | 2 s |  |
| `U10n_flags_advG` | CoreV9Dual | 违例 InvDualGate | 37 | 9 | 2 s |  |
| `U10n_repin_Eonly_frozen` | CoreV9Dual | 违例 InvNoFrozenDual | 98 | 10 | 3 s |  |
| `L10_24b_fill_slow` | CoreV10Latch | 成立（穷尽） | 1502 | 11 | 2 s |  |
| `L10n_24b_one_earlier` | CoreV10Latch | 违例 PLat | 119 | 8 | 3 s |  |
| `L10n_24b_nocap_fill` | CoreV10Latch | 违例 PFill | 66 | 5 | 2 s |  |
| `L10n_b_clearable` | CoreV10Latch | 成立（穷尽） | 1502 | 11 | 3 s |  |
| `L10n_b_inherit_drop` | CoreV10Latch | 违例 InvLatchMonotone | 215 | 9 | 2 s |  |
| `L10o_b_block_after_latch` | CoreV10Latch | 违例 ProbeNoBlockAfterLatch | 168 | 8 | 2 s |  |
| `Gr10_cross_segment_s` | CoreV10Grad | 成立（穷尽） | 4690375 | 12 | 106 s |  |
| `Gr10n_nolastbad_forged_seg` | CoreV10Grad | **有界**（未跑完，无违例） | 6051713 | 13(progress) | 422 s |  |
| `Gr10o_v10_forged_seg` | CoreV10Grad | 违例 InvGradCrossSeg | 29071 | 9 | 14 s |  |
| `Gr10o_v9_forged_cleanG_s` | CoreV10Grad | 成立（穷尽） | 3783481 | 11 | 177 s |  |
| `Sd10b_2hon_1tag` | CoreV10Side | 成立（穷尽） | 4616 | 3 | 3 s |  |
| `Sd10b_1hon_2tags` | CoreV10Side | 成立（穷尽） | 156688 | 3 | 66 s |  |
| `Sd10b_3hon_1tag` | CoreV10Side | 成立（穷尽） | 5136 | 3 | 5 s |  |
| `Sd10b_2hon_1tag_amax2` | CoreV10Side | 成立（穷尽） | 30645 | 3 | 10 s |  |
| `Sd10nb_negative_amount` | CoreV10Side | 违例 InvSideTotal | 786 | 2 | 2 s |  |
| `Sd10nb_audit_onchange` | CoreV10Side | 违例 InvSelfAuditCatches | 52 | 2 | 2 s |  |
| `D10x_R10H1b_isolated_e9_devb45` | CoreV10D1Auth | 违例 InvDevReach | 5562431 | 84 | 63 s |  |
| `D10x_R10H1b_isolated_e9_never` | CoreV10D1Auth | 违例 PNeverProp | 14260821 | 98 | 153 s |  |
| `D10_4_dev_e7_isolated_devb45` | CoreV10D1Auth | 成立（穷尽） | 24570164 | 112 | 256 s |  |
| `D10v3_cov_text_coop_fast` | CoreV9D1Auth | 成立（穷尽） | 1639 | 98 | 3 s |  |
| `D10r3_cov_text_coop_fast` | CoreV10D1Auth | 成立（穷尽） | 1639 | 98 | 2 s |  |
| `L10n_c_clearable` | CoreV10Latch | 违例 InvLatchMonotone | 188 | 9 | 3 s |  |
| `Gr10n_nolastbad_forged_seg2` | CoreV10Grad | 违例 InvGradCrossSeg | 8295 | 8 | 5 s |  |
| `Gr10r2_base` | CoreV10Grad | 成立（穷尽） | 2999650 | 15 | 152 s |  |

`results.log` 的 `NOTE` 行（清单替换、按 PID 停止的运行、模块改动）：

- `20:01:23 NOTE lists/00_smoke.sh finished`
- `20:14:10 NOTE lists/01_reg_d1.sh stopped by PID during D10v_regbug_nod2 (TypeOK-only run with RegBug + rec_nod2: > 6 min, a poor regression choice); pairs up to ovh_grad are complete; the remaining pair (auth_h35_e35_grad_cap) moves to lists/01b`
- `20:18:57 NOTE D10_1_stay_elen stopped by PID after ~4 min (ELEN = {7, 8, 9} with WitBreak and SmallCap: queue still growing at 30 M states); bounded line only; replaced by smaller variable-epoch configs in lists/04`
- `20:29:39 NOTE lists/02_a_d1.sh finished`
- `20:30:08 NOTE CoreV10D1Auth.tla: ghost xblk added (ripe P-i / P-ii kept from executing by the order test only) before lists/04; lists 00-02 ran without it (no effect on their properties). Earlier, during lists/01 (20:07-20:09): c129 / XSelf / minLeft added and the switches pii_any / pii_nodead removed (coordinator: no candidate repair in the model)`
- `20:45:17 NOTE D10_10_veto2_lat1_fallback stopped by PID after ~5.5 min (TMAX 98, WitBreak, 2 vetoes, Working free: 48 M states, queue growing); bounded line only, no violation; a smaller fallback configuration (D10_10_veto1_lat1_fallback) is in lists/07`
- `20:52:18 NOTE D10_11_d2open_nofoundation stopped by PID after ~6.5 min (forged-roster choice at every boundary x WitBreak, TMAX 70: 79 M states, queue growing); bounded line only, no violation; reduced configurations in lists/07 (D10_11b_*)`
- `20:55:14 NOTE D10_11_d2closed_d2cap stopped by PID after ~3 min (same blow-up as D10_11_d2open_nofoundation); replaced by D10_11b_d2closed_d2cap in lists/07`
- `20:55:36 NOTE lists/04_a_r10.sh finished`
- `21:33:19 NOTE lists/03_a_rest.sh finished`
- `22:10:10 NOTE lists/05_a_full.sh finished`
- `22:32:48 NOTE CoreV10Grad.tla: ghost segFlip / InvGradCrossSeg added after the Grad runs of lists/06 (used by lists/09 only). lists/06: Gr10n_nolastbad_forged and Gr10o_v10_forged_segment check InvGradCross10 under ForgePV, where ANY forged flip violates it (uninformative, superseded by the *_seg runs of lists/09); L10n_clearable / L10n_inherit_drop did not check the property (argument position), L10_24_fill_slow asked for one window too many: superseded by lists/09`
- `22:36:19 NOTE Sd10_side_base and Sd10_side_3acct_1tag stopped by PID (the adversary's presentation is a free choice of every leaf, total and extra leaf in both windows: > 10^10 transitions; my sizing error); bounded lines only; reduced instances Sd10b_* in lists/09`
- `22:36:50 NOTE lists/06_b.sh finished`
- `22:36:50 NOTE lists/10_master.sh finished`
- `22:37:02 NOTE CoreV10Side.tla: constant XLo replaced by XNeg (Sd10n_negative_amount of lists/06 failed on the configuration file: negative number); rerun as Sd10nb_negative_amount in lists/09`
- `23:07:25 NOTE lists/07_follow.sh finished`
- `23:08:17 NOTE lists/08_reg_rest.sh finished`
- `23:08:17 NOTE lists/11_master2.sh finished`
- `23:22:57 NOTE CoreV10Grad.tla: forged grad_height (fgh) is now a free choice for every CrossMode but v9 (was: v10 only); Gr10n_nolastbad_forged_seg (lists/09, bounded, W_g fixed to 0) superseded by Gr10n_nolastbad_forged_seg2; L10n_b_clearable (no ShrinkMay) superseded by L10n_c_clearable; Gr10r2_base = regression of the final CoreV10Grad`
- `23:29:56 NOTE lists/09_b_follow.sh finished`
- `23:32:36 NOTE lists/12_last.sh finished`

附录 C.4 与复审 v10 数值复算（`stats10.py` / `stats10.out`）：

```
#48 GR_LATCH_N = 563 (text 563); first n in 27..1024 with block <= 1e-6: 553 (text 553)
#48 n = 553..564: 553:1.000e-06 554:1.208e-06 555:9.584e-07 556:1.158e-06 557:9.185e-07 558:1.110e-06 559:8.803e-07 560:1.063e-06 561:8.437e-07 562:1.019e-06 563:8.086e-07 564:9.767e-07
#48 n = 600 / 700 / 1024: 4.55e-07 / 5.49e-08 / 6.15e-11   (text 4.55e-7 / 5.49e-8 / 6.15e-11)
#45 block, independent absence 35% / 40% / 1/3+10%: 5.73e-23 / 6.15e-11 / 1.04e-05  (text 5.73e-23 / 6.15e-11 / 1.04e-5)
#45 block, deterministic offline 30%+5% / 30%+10% / 1/3+10%: 6.13e-24 / 8.31e-12 / 5.61e-06  (text 6.13e-24 / 8.31e-12 / 5.61e-6)
#45 forge 30% / 1/3 / 40%: 3.16e-41 / 1.59e-28 / 4.06e-11  (text 3.16e-41 / 1.59e-28 / 4.06e-11)
#45 same criterion under the deterministic-offline convention: n0 = 523 (text 523)
#49 windows 24 -> 563 at max(1, ceil(N/16)) per window: 48 (CORE text "about 52", joint review v10 R10-L1: 48); + GR_KEY_MIN_AGE 7 = 55
R10-M5(a): smallest x with x >= T*(24 + x): 49 n = 73 T* = 49 ; windows 24 -> 73 : 16 (+ 7 key age = 23 )
R10-M5(b): honest universe 24: 12 abstaining identities block (n = 36, T* = 25)
R10-M5(b): honest universe 59: 30 abstaining identities block (n = 89, T* = 60)
R10-M5(b): honest universe 100: 72 abstaining identities block (n = 172, T* = 101)
#50 recovery: proposal at record age 2..3 d (final after T_PEND 2 d, RECOVER_PROPOSE_AGE_MAX 3 d) + 21 d = t0 + 23..24 d; Working stays 129: newest final 129 record has age <= 7 + 2 = 9 d (epoch 7 d; <= 11 d with 9-day epochs) << 25 d; expiry readyAt + 30 d => up to 10 voided vetoes of 72 h each fit before expiry
R10-M1: at readyAt rec_p has age 23..24 d; final 129 records not older than it: ages [24, 17, 10, 3] (the newest is final only if age >= 2) -> up to 4 candidates; remaining epoch age 26 - age: [2, 9, 16, 23]
R10-M1: adversary share 1/5: P[>= 31 of 129 seats] = 0.151, best of 4 independent epochs = 0.479
R10-M1: adversary share 3/10: P[>= 31 of 129 seats] = 0.945, best of 4 independent epochs = 1.000
#51 beacon: TB_PIN_SHARE_DUE 14400 blocks = 1 window, TB_PIN_SHELVE_MAX 100800 blocks = 7 windows; m re-rolls of one reader take >= 7 m windows; with TB_PIN_MAX_OUTSTANDING 8 the limit does not shorten it (an abandoned pin + its successor count as one)
```

---

## 第九轮（v11）：ES-D11-CORE v11 的 TLA+ 复验

> 任务：T4 形式化验证第九轮（W108 起跑、W108r 接手续做）· 2026-11-29 · 只写 `〈模型目录〉/v11/**` 与本 README 末尾的本节；未改设计稿、未改仓库、未派子代理；未读联合复审 v11（复审独立）。
> 对象：`〈内部文稿 es-d11-core-v11〉`（附录 C；§4.5.3 / §4.5.4 与说明 23–27；§4.6.6 §7.2 v11；§4.6.7；§4.10；§5.7 I-74…I-77），配套 `〈内部文稿 es-d3-v13〉`、`〈源机器数据盘〉/niumeta-seed-beacon-spec-v2.9.md`（只用到与 CORE v11 相接的口径）、`〈源机器数据盘〉/niumeta-guardian-recheck-design.md` §9.4（C.2 第 15 项各性质的定义）。
> 接手说明：首位代理建好 `CoreV11D1Auth / VetoCap / Grad / Pin` 四个模块与 `lists/00–04`，跑完 `lists/00` 与 `lists/01` 的前 21 条（至 01:43）后因额度中止、未留回报。W108r 自 `lists/01b` 起续跑（不重跑已完成的 21 条），补写 `CoreV11Latch / Dual / Adv / GrSet / GrBond / Quota` 六个模块与 `lists/06–13`，并写本节。
> 全部数字取自 `v11/results.log` 与 `v11/runs/<名称>/tlc.log`；反例在 `v11/traces/`；全部运行一览在 R9-7。前八轮各节原样保留。运行条件：**全程串行、任一时刻一个 JVM、8 线程、堆 6 GiB + 堆外 6 GiB**；C.1 单次上限 1 800 s，其余 420–1 500 s；等待一律 `tail --pid` 阻塞，没有 `pgrep / pkill`；操作记录见 R9-6。

### R9-0 结论

**C.1 冻结前必须项（10 项，阻不可变 CRV 冻结）**

| # | 项 | 状态 | 说明 |
|---|---|---|---|
| 1 | P-ii 死判据改 `provGen` + 执行核（N8-1 (a)） | **闭合** | `InvDevReach`、`InvNoAdvClear`、`InvDeadClearSafe`、`InvNoResurrect` 穷尽成立（隔离 2 918 万、非隔离 6 031 万、伪造 10 / 129 席 5 039 万）；六个负控全部查出 |
| 2 | P-ii 提案前置第二支（N8-1 (b)） | **改法有效；正文的 `≤` 不成立（N9-1），取 `<` 后闭合**；届长 {7, 9} / {7, 8, 9} 有界 | 仓库的块头时间是非严格单调：`≤` 下诚实领先被判背离（`InvNoFalseDev` 违例，无对手）；`<` 下诚实领先不误判、伪造领先 28 天界内可达（1 994 万穷尽，量出 24 天）、`_never` 转为成立；四个负控查出 |
| 3 | P-iii 执行写入头记录、D2 绑被写入记录（N8-5） | **头为 129 席时闭合**；回落支不闭合（N9-2） | `PC1`、`PM1h`、`PD2` 穷尽成立（至 3 348 万），写入龄 ≤ 2 d（带否决 ≤ 6 d）；回落支在“提案签名可复用”下两条可写；否决后的恢复界比附录式多 1–2 天（O9-3） |
| 4 | P-iii 保留与 I-64 v11（N8-2） | **闭合**（已越过 `rec_p` 轮换的保留情形） | `InvRecoverReachHeld`（复回后 2 天）、`InvHeldWitness`、23 天回归穷尽成立（1 568 万）；五个负控查出；小届不轮换时仍按 30 天过期（O9-4，措辞） |
| 5 | `rotate` 不挤出在期叫停（N8-3） | **闭合（I-67 v11 / I-76 口径）**：写入值龄 ≤ 20 d 穷尽，≤ 26 d 有界 | `InvVoRot`、`InvVoRe`、`InvRotateEventually` 在 3.74 亿个状态穷尽成立，全范围 3.94 亿有界无违例；被挡等待 ≤ 7 d；P-ii 入区残余量出 2 d；`ReGuard` 负控查出。D1 侧叫停动作未建 |
| 6 | (A′) 窗内小届 `approve` 至届龄 51 天 | **闭合** | `OvhC ≤ 50`、`OvhA ≤ 25`、`ovhF = 0`、`InvOutageWindow` 穷尽成立（最大 1.60 亿）；五个负控 / 探针查出 |
| 7 | TLA-8 A 组第 4 项重跑 | **闭合**（届长恒 7 天，隔离 + 非隔离）；{7, 9} / {7, 8, 9} 有界 | 非隔离 4 221 万 / 7 769 万穷尽成立，23 天；两个负控查出。`lists/04` 的四条违例是幽灵量误报，已订正重跑（R9-6） |
| 8 | TLA-8 A 组第 5 项重跑（`vo` 容量，三类入区合并） | **同第 5 项**；附录正控栏的“`InvVo`、`voMax = 0`”按字面不成立 | 只有轮换 / P-i / P-iii 入区时 `InvVo` 穷尽成立且检查从不触发（6 089 万，与 TLA-8 逐值相同）；P-ii 入区自身挤出在期叫停是 I-67 v11 已披露的残余（O9-2） |
| 9 | TLA-8 A 组第 7 项重跑（死提案清除，三类） | **闭合** | 三类都成立；P-ii 与 P-iii 先后进格 4 807 万穷尽；三个负控查出 |
| 10 | 全集回归 | **闭合**：(a) 逐值相同；(b) 性质不变（第 14 项按 51 天界），TLA-8 负控 14 条在 `V11` 全开下照旧查出 | (a) `CoreV11D1Auth / VetoCap / Grad / Pin / Latch / Dual` 的开关全关配置与第八轮（或第七轮）定稿模块不同状态数逐对相同；(b) A 组第 1、2、3、6、11、12、13 项的代表配置在 `V11` 全开下全部穷尽成立（最大 4 360 万），`D11a_13_text_e79` 有界；第 10、14 项见第 3、6 项；第 8、9 项的模块无 v11 开关（SHA-256 相同）未重跑 |

**即：C.1 的 10 项里，1、4、6、9 闭合；5 / 8、7 在所列范围内闭合（各有一段只有有界结果）；2 与 3 各带一条须在冻结前定的文稿问题——2 是比较符（N9-1，CRV 字节，须改 `<`），3 是回落支的签名复用（N9-2，可只动节点规则）。TLA-8 没有闭合的 A 组第 4 / 5 / 7 项本轮都落地：N8-1 (a)(b) 的改法在模型内消除了第八轮的全部反例，N8-3 的 `rotate` 检查把“追赶轮换挤出在期叫停”关掉，N8-2、N8-5 的改法各自成立。按本轮结果：改 N9-1、定 N9-2 与 N9-3（`addOp` 位宽）之后，TLA 一侧不再有阻不可变 CRV 冻结的项；`G-CRV-BYTES` 字节码闸不在本轮范围。**

**C.2 第九轮其余必须项（6 项，阻相应部件上线，不阻 CRV 冻结）**

| # | 项 | 状态 |
|---|---|---|
| 11 | 毕业交叉核两式并用（N8-7） | **闭合（所查实例内）**：N7-5 不回来（新片 14 窗、有信任窗 12 窗穷尽，14 窗有界）；段覆盖与“未毕业时所见不合格窗”两条在伪造毕业位下成立（6 窗穷尽，7–14 窗有界无违例）；v10 式、v9 式、去 (iii)、去 `gradHSeen` 四个负控查出；对伪造位的纵深只及于伪造开始之前所见的不合格窗，`gradHSeen` 写一次有副作用（O9-5，低） |
| 12 | 信标后继钥轮（O8-4） | **闭合**：O8-4 的配置转为成立，v2.8 规则与“取顺延副本”两个负控查出 |
| 13 | D2-12 硬约束下伪造名册不可达（N8-4） | **闭合（模型内）**：`d212` 下四条性质成立（含 D2 被俘获），`d2cap / any` 复现 R10-M4；前提是 D2-12 落在两套 guest |
| 14 | 复核锁存残余（维持）的回归与量出（N8-6 / N8-8） | **闭合**：回归逐值相同；`InvConflictStopNeedsQuorum`、`InvForgedStops`、`InvNoNewLeverG` 成立；“带人数地板”“冲突只告警”两个负控查出；49 / 73 / 23 窗、12 / 30 / 72、48 / 55 窗复算一致 |
| 15 | TLA-8 B 组第 18 项：双层见证闸其余性质 | **闭合（缩小常量 / 抽象，四个小模型）**：`InvSetCustodyG`、`InvUnbondG`（43 d，真实天数）、`InvExonerateG`、`InvNoNewLeverG`、`InvIndexAppendOnly / InvDrawFrozen`、`InvAdvanceOrder`、`InvCrossConflictStopOnly`、收紧位全部成立，第七轮三条回归逐值相同，各有负控 |
| 16 | TLA-8 B 组第 21 项：额度算术、`G2 / liftBoot` 与多片 | **闭合（缩小常量）**：`InvCapBound`、`InvG2NeedsAll`、`InvLiftNeedsTwo`、`InvNoColdForNewShard`、收紧位在两片（含首个毕业后激活的新片、片退出、锚登记谎报、伪造 PV、兜底）穷尽成立，新片恰等 G 窗（紧）；“`liftBoot` 不核片数”“`G2` 不须全部片毕业”等四个负控查出；单片下谎报 / 伪造都解除不了天花板 |

**无盗取、多付、改去向类问题。新增：N9-1（高，阻冻结）、N9-2（中低）、N9-3（低，数值）与观察 O9-1…O9-8（R9-5）。**

### R9-1 文件清单（`v11/`）

| 文件 | 内容 |
|---|---|
| `CoreV11D1Auth.tla`（`mkd1v11.py` 由 `CoreV10D1Auth.tla` 逐处替换生成） | **D1 授权模型的 v11 版**（C.1 第 1–4、6、7、9、10 项；C.2 第 13 项）。v11 合约规则作成开关集合 `V11`：`pgen`（说明 23 (a)：`provGen` 只计带证明写入，P-ii 死判据 = `provGen ≠ genSnap`，执行另核）、`pii2`（说明 23 (b)：P-ii 提案前置第二支 `k_h < act[0].k ∧ act[0].snapshotTime ≤ t_state`，变量 `mt` = 所证成熟状态块的块头时间）、`xhead`（说明 24：头为 129 席时 P-iii 只写头记录）、`d2x`（说明 24：执行时同片 D2 对被写入记录的签名；提案那份在其 `deadline` 内可复用，`D2Reuse`）、`hold`（说明 25：`piiiHeld`，保留期间不过期、可在 `readyAt + 30 d` 之后执行）、`apx`（说明 27 (A′)：有授权的小届 `approve` 至届龄 `ASM` = 51 d）。**`V10` 恒取全开**（`ALL` / `ALLP`）。新常量：`TS`（NiuMeta 块头时间 `strict` / `nonstrict`：非严格时所证成熟状态块可与届界块同时间戳而在其前，即“头记录够龄那一天状态里还没有它，而 `t_state` 已等于它的快照”）、`CMP`（第二支时刻合取用 `le` / `lt`）、`RegOut`（锚登记自某天起不出任何证明）、`D2Reuse`、`ASM`。`Mode` 里的第九轮变异：`pgen_all`、`pgen_noxchk`、`pii2_notime`、`pii2_rev`、`d2_anysig`、`hold_void`、`pi_disp_held`、`varB`、`apx_alive`。`RForge` 增读法 `d212`（D2-12 为硬约束：两套 guest 都按特性 197 重放 Working 名册变更，伪造名册即使 D2 被俘获也提交不了——模块里即“不产生 `f = 2` 的记录”，与 `d2cap` / `any` 对照）。`V11 = {}`、`TS = strict`、`RegOut = 999` 时状态图 = `CoreV10D1Auth`（`D11v_* / D11r_*`、`D11x_* / D11y_*` 成对运行） |
| `CoreV11VetoCap.tla`（`mkveto11.py`） | **`vo` 容量**（C.1 第 5、8 项；说明 26）：`CoreV10VetoCap` + `RotGuard`（`rotate` 在将被挤出的 `vo[4]` 仍带在期叫停时回退）、`ReGuard`（三类重锚也回退，只作负控）、`Split`（按入区种类分记被挤出的在期叫停 `vbRot / vbRe / vbDev`、P-ii 挤出项的最大剩余 `voMaxD`、P-ii 被 `ReGuard` 连续挡住的天数 `devBlk`）。三者全关 = `CoreV10VetoCap` |
| `CoreV11Grad.tla`（`mkgrad11.py`） | **毕业交叉核两式并用**（C.2 第 11 项；§4.6.6 §7.2 v11）：锚登记加存 `pgb`（`preGradBadW`）、`lz`（`lastZeroW`）、`ghs`（`gradHSeen`）；`CrossMode = v11`（四项）/ `v11_no3`（去一致性核）/ `v11_noseen`（去 `gradHSeen`）/ `v11b`（候选读法，**不是文稿**）；幽灵量 `zbW`（以毕业位 0 装入的不合格窗） |
| `CoreV11Pin.tla`（`mkpin11.py`） | **信标后继钥轮**（C.2 第 12 项；信标 v2.9 §8.5 第 11 条）：钥轮 2 / 3 各有发牌窗起点 `DSr`、发牌截止 `DEALr`、定稿 `FINr`；`ShelveMode = v29`（后继 = 发牌窗起点晚于弃置高度且**自己定稿**的首个钥轮）/ `v29carry`（变异：失败顺延的钥轮也算）；`Fail2`、`AdvMaj2 / AdvMaj3` |
| `CoreV11Latch.tla`（W108r；`CoreV10Latch` + 三个幽灵量 + 一个变异） | **复核锁存残余**（C.2 第 14 项）：`advStopSmall`（锁存前对诚实专家摘要置停而对手身份不足复核门限）、`forgedNoStop`（锁存前专家层伪造摘要在复核层已对真摘要达门限时仍成熟）、`leverBad`（诚实专家摘要未成熟而对手 + 离线身份 < `n − T(n) + 1`）；`LatchMode = floor`（变异：锁存后人数低于 `LN` 即不再要求复核） |
| `CoreV11Dual.tla`（W108r；`CoreV9Dual` + 锁存 + 冲突置停 + 集的保管） | **双层见证闸其余性质**（C.2 第 15 项）：`latched / lrun`（锁存前只要专家层）、`ConfOn / ConfTTL`（同条目两份内容不同的有效签名 ⇒ 证据型停止，直到定向重钉；过期集的钥不作数）、`Custody`（被消费的伪造摘要把伪造方的集装进去）、`GOff`（诚实复核层某窗缺席）、`OldKeys`（局外人持有已过期集的门限钥）。开关全取中性值 = `CoreV9Dual`（`U11r_*` 逐值回归） |
| `CoreV11Adv.tla`（W108r，新写小模型） | `advanceSets` 的处理次序（GR 设计 §9.4 第 10 项；§4.6 第 13 条 (b) v8）：`AdvMode = v8`（按 c 升序逐条、两集同笔）/ `latest`（v7：只取最新）/ `split`（两集分开推进） |
| `CoreV11GrSet.tla`（W108r，新写小模型） | 复核索引与逐窗抽样（GR 设计 §9.4 第 9 项；I-56）：只增数组、置空不复用、`AGE` 窗前的长度快照、按格号抽位；`DrawMode = live`、`IndexMode = reuse` 两个变异 |
| `CoreV11GrBond.tla`（W108r，新写小模型） | 复核钥解绑与出罪（GR 设计 §9.4 第 5、6 项；I-59，例外 83 / 85）：一名守卫者、天步长、**真实常量**（30 / 33 / 8 / 43 天），块头时间与块数两只钟、可停链；`UNB = 35`、`Freeze = FALSE`、`SigTTL = FALSE`、`ExOrder = slashFirst` 作对照与负控 |
| `CoreV11Quota.tla`（W108r，新写） | **额度算术、`G2 / liftBoot` 与两片**（C.2 第 16 项）：片 1 自创世、片 2 在任一天激活（可在首个毕业 / 兜底之后）；每片的 L3 计数与锚登记档位、`Q(n̂)`、`ΣQ`、按片近似、`Intake` G7、`liftBoot`、上限上调；对手 `ForgePV`、`RegLie`；变异 `LiftMode = nocount`、`G2Mode = self`、`EligMode = always`、`TightMode = nof` |
| 沿用模块（`gen11.sh` 复制进运行目录）：`CoreV10D1Auth`（成对回归的对照方）、`CoreV10WdSet2`、`CoreV10Add`、`CoreV9Dual`（三者与 `../v10`、`../v9` 的 SHA-256 相同，无 v11 开关） | C.1 第 10 项 (a) |
| `run11.sh` / `gen11.sh` / `runlist.sh` / `rv.sh`；`d1x.sh`（`CoreV10D1Auth`）、`d1y.sh`（`CoreV11D1Auth`）、`gr11.sh`；`lists/*.sh` | 运行脚本（一把运行锁 `.lock` + 一把队列锁 `.qlock`，任一时刻一个 JVM；模块在每次运行开始时复制进运行目录）与各批清单；`lists/00`、`01` 为首位代理所跑，`01b` 起为接手后（W108r）所跑 |
| `trc.py` / `mktrace.sh` / `traces/`；`summ11.py`；`stats10.py` / `stats11.out`；`parts/`、`build_readme11.py`、`results.log` | 反例压缩、结果转表、数值复算、本节各部分、每次运行一行的日志 |

### R9-2 规约与抽象（相对第八轮）

**(1) v11 规则怎么进 `CoreV11D1Auth`。** 同第八轮的做法：每条合约改动是 `V11` 里的一个开关，`V11 = ALL` 即 v11 合约全集，正控一律在 `V10 = ALL(P) ∧ V11 = ALL` 上跑；负控是“去掉其中一条”（回到 v10 的那一条）或 `Mode` 里的变异。`provGen` 不作计数器存，而是在待生效的 P-ii 格上记一位 `pgc`（“提案后发生过带证明写入”），与 `provGen ≠ genSnap` 等价；`advClr` 记“某次**纯签名**轮换使一份原本活着的 P-ii 的死判据变真”（`InvNoAdvClear`）。

**(2) P-ii 第二支与块头时间口径（本轮的关键建模点）。** 成熟状态 = 时刻 `now − TP` 的已提交状态；`mt` = 该状态块的块头时间；第二支 `Dev2C = mh.k < act[0].k ∧ act[0].snap ⊲ mt`，`⊲` 取 `≤`（`CMP = le`，v11 正文）或 `<`（`CMP = lt`，说明 23 的退路）。`TS = strict` 时“状态时刻 ≥ 届界块时刻 ⇔ 状态已含该届记录”；`TS = nonstrict` 多一种可能：头记录够龄的那一天，所证状态块与届界块**同时间戳而在其前**（`lag`），于是 `mt` 已等于该记录的快照而 `mh` 仍是前一条。**主会话已核实仓库口径为非严格单调**（`mc-consensus` `check_header_timestamp`：`header_ts >= parent_ts`；守卫者委员会链 `NonMonotonicTimestamp` 同为 `>=`），所以 **`TS = nonstrict` 才是现实档**，`TS = strict` 只作对照。天步长把“一个时间戳粒度”放大成一天：`<` 相对 `≤` 少判的“一瞬”、非严格下同时间戳的一串块，在模型里都是 1 天；量出的天数只对“成熟时延 + 若干个粒度”的**形状**负责，不是真实秒数。

**(3) “可提案”的两种计法。** 模块里的 `npd` 是“`act[0]` 为伪造记录且两支同假”的连续 `Tick` 数，只在 `Tick` 上更新——同一天内“P-ii 执行 → 被俘获届立刻再伪造一次”不经过 `Tick`，所以 `npd` 会把**两次不同的背离**连着数（R9-4.2 的 `InvDevProposable` 违例即此）。接手后另加按次计法（`MCEXTRA`，不改模块）：`PEp(b) := devT0 ≥ 0 ∧ act[0] 伪造 ∧ now ≥ devT0 + b ⇒ 格内已有 P-ii ∨ 两支之一为真`，`devT0` = 本次背离的首日；诚实方的提案是紧迫步（当天完成）。

**(4) P-iii 执行（`xhead / d2x`）与保留（`hold`）。** 头记录 `fh`（final 读口）为 129 席时候选集收为 `{fh}`；否则回落 v10 候选（龄 ≤ 25 d 的已提交 129 席记录 + 提案记录）。D2 执行时签名 `D2X(r)`：诚实 D2 只签本机头记录（129 席且已 final）或头非 129 席时“最新一条已提交 129 席记录”（GBC-29 v13 (e) / CRV-NODE-13 v11），`d2_anysig` = 对任一 final 129 席记录照签；提案时那份签名在 `提案时刻 + ACTION_WINDOW` 内可复用于 `rec_x = rec_p`。保留谓词 `PiiiHeld`、`Expired` 与执行窗照说明 25。幽灵量 `ripe / hT`：本次无授权期内已有 P-iii 过了 `readyAt`，且“Working 复回 129 并保持、已有新于 `act[0]` 的已提交 129 席头记录”自 `hT` 起成立（`InvRecoverReachHeld` 的计时起点）。

**(5) (A′)（`apx`）。** `ApxOK`：有授权的小届、届龄 ≤ `ASM` 时 `approve` 可在超龄后继续；`rotate`、`signAlive` 不放宽（`apx_alive` = 一并放宽的负控，`varB` = 窗内小届之间纯签名轮换的 (B) 变体）。`OvhC`（`approve` 的悬垂）与 `OvhA`（`signAlive` 的悬垂）分开量。

**(6) `vo` 容量。** `CoreV11VetoCap` 沿第二轮的最坏口径（每届随时可叫停、从不作废、每 7 天一届、同一链两次重锚相隔 ≥ 21 天）；`RotGuard` 把“将被挤出的 `vo[4]` 带在期叫停”变成 `rotate` 的前置。P-i / P-ii / P-iii 三类入区合在一个配置里（`RecoverOn ∧ DevOn`）。附录 C.1 第 5 项另要求的“在 `CoreV11D1Auth` 的 `Cap129` 配置加 `act[j]` 发叫停动作”**没有建**（R9-6）。

**(7) 接手后新写的小模型（缩小常量 / 抽象）。**
- `CoreV11Dual`：一片、一步一窗；层签名取 `{真, 假}` 的子集；被俘获层任取；`ConfOn` 下任一对内容不同的有效签名即置停（假定有人举证）；重钉（D1 ∧ D2，抽象）清停并装入两集。锁存条件里的 `n ≥ GR_LATCH_N ∧ GF_CAN_SIGN = 0` 抽象成一位许可。
- `CoreV11GrSet`：索引 ≤ 4 格、`AGE` = 2（代 7）、每集 2 席、每窗抽 3 个位置；种子任取（模型遍历全部种子）。
- `CoreV11GrBond`：真实天数；跟踪一名成员的一份签名与一份证据；证据时效“块头时间差 ≤ 33 d **或**块数差 ≤ 33 d 的块”，解绑“两者都满”；停链总天数 ≤ 10。定向重钉装入的集其有效期自 `τ*`（派生该集的块）起算，与正常装入同一算术，所以不另设动作。
- `CoreV11Quota`：G = 3（代 183）、3 取 2（代 10 取 7）、n̂ 取最近 2 窗（代 7）、n ∈ {3, 10, 262}；金额以 1 000 万 USDC 为单位（`Q_FLOOR` = 1、`Q_CEIL` = `TVL_CAP_INITIAL` = 5）；负债 `C` 取为金库余额（无富余、无在途）；毕业交叉核不在内（在 `CoreV11Grad`）；片 2 的加片时间锁与“新片 D1 可授权”不在内（第八轮 `CoreV10Add`）。
- `CoreV11Adv`：只有“成熟条目序列”与两条集链、两只计数环。

**(8) 模型没有的。** 同 R8-2 (7)：D1 模型仍只有一片一条 D1 链，叫停本身、P-ii 的否决、多片 `okCount` 不在内；`CoreV11D1Auth` 里“执行时 D2 在线”的时延未建（诚实步当天完成）。多片的跨片复核子集合成、`T8_k7m10_n2 / T8_k5m7_n3` 那两组较大的环在两片下跑不完，只跑了单片（R9-4.16）。

### R9-3 性质（前八轮之外新增或改写的）

| 性质 | 模块 | 含义 |
|---|---|---|
| `InvNoAdvClear`（I-68 v11 / I-74） | `D1Auth` | 纯签名轮换从不使一份活着的 P-ii 的死判据变真 |
| `InvDeadClearSafe`（改写，含 P-ii） | `D1Auth` | 死判据为真过的提案从不执行（P-ii 由执行核 `provGen == genSnap` 保证） |
| `InvNoFalseDev`（I-74） | `D1Auth` | `act[0]` 为已提交记录时 P-ii 提案前置两支恒假 |
| `InvDevProposable`、`PNpd3 / PNpd4`、`TrackDev`（`NEWNPD`） | `D1Auth` | `npd`（连续计法，R9-2 (3)）≤ `TP + 1` / `TP + 2`；量出最大值 |
| `PEp0 … PEp3`（W108r，`MCEXTRA`） | `D1Auth` | 按次计法：本次背离第 `TP − 1` / `TP` / `TP + 1` / `TP + 2` 天起，格内已有 P-ii 或两支之一为真 |
| `InvDevReach`（界随配置：24 + `TP` + 1 … + 3） | `D1Auth` | 伪造的 `act[0]` 在 `DEVB` 天内换回已提交记录；`NEWDEV` 量出最大值 |
| `PC1`、`PC1f`（I-77） | `D1Auth` | 头为 129 席时可写入记录恰 1 条；头非 129 席、D2 诚实时可写入记录 ≤ 1 条 |
| `PM1h`、`TrackLeftH`（`NEWHAGE`） | `D1Auth` | 头为 129 席时写入记录剩余届龄 ≥ 17 d；量出写入龄最大值 |
| `PD2`（改写） | `D1Auth` | 被写入的不是提案记录时，D2 在执行时对它明签过 |
| `InvRecoverReachHeld`、`TrackHeld`（`NEWHELD`）（I-64 v11 后半） | `D1Auth` | 提案已过 `readyAt` 后 Working 复回 129 并保持 ⇒ `T_PEND` + 1 d（另加每次被作废否决 3 d + 作废时延）内恢复 |
| `InvHeldWitness`（I-75） | `D1Auth` | `piiiHeld` ⇒ `act[0]` 是已提交小届且快照 > `recSnap` |
| `P50 / P49 / P9`、`PA25`、`PF0`、`InvOutageWindow`、`ProbeNoApx51`（说明 27） | `D1Auth` | `approve` 悬垂 ≤ 50 / 49 / 9、`signAlive` 悬垂 ≤ 25、`ovhF = 0`；锚登记停出证明时窗内小届至届龄 51 d 仍可 `approve` |
| `InvVoRot`、`InvVoRe`、`InvVoDev`（I-76 / I-67 v11） | `VetoCap` | 轮换 / P-i 与 P-iii / P-ii 入区不挤出在期叫停（第三条在无 `ReGuard` 时**预期不成立**，即文稿披露的残余） |
| `InvRotateEventually`、`TrackRot`（`NEWROTWAIT / NEWROTAGE / NEWLEFTDEV`）、`InvRotNoAge` | `VetoCap` | 被挡的轮换至多等 7 d；量出等待最大值、解挡时 `act[0]` 届龄、P-ii 挤出项的最大剩余；被挡不致超龄 |
| `InvDevExec`、`InvDevBlkShort`（`NEWDEVBLK`） | `VetoCap` | 无 `ReGuard` 时 P-ii 到期即可执行；`ReGuard` 下被连续挡住的天数 |
| `InvGradCross11`、`InvForgedFlipCleanG11`、`InvForgedSegCovered`（I-72 v11） | `Grad` | 翻档 ⇒ L3 位真 ∧ 四项成立；伪造位在“以毕业位 0 装入的不合格窗落在最近 G 窗内”时翻不了；所称段内有任一亲见不合格窗时翻不了 |
| `InvSuccLate1` | `Pin` | v2.9 的后继钥轮至多比 v2.8 晚一轮 |
| `InvConflictStopNeedsQuorum`、`InvForgedStops`、`InvNoNewLeverG` | `Latch` | 锁存前对诚实专家摘要置停 ⇒ ≥ `T(n)` 个身份签了假摘要（各可被 EV-G1 罚）；锁存前专家层伪造摘要在复核层达门限时不成熟；挡住诚实摘要须 ≥ `n − T(n) + 1` 个身份 |
| `InvDualGateLatched`、`InvForgedNeedsGAbsent`、`InvSetCustodyG`、`InvCrossConflictStopOnly`、`InvPreLatchAbsentNoBlock` | `Dual` | 锁存后无伪造摘要被消费；锁存前伪造摘要只在诚实复核层缺席的窗被消费；`grSets` 只由成熟条目（锁存后须双层同签）或已执行的钉写入；冲突只停不挪，无有效门限钥的局外人置不了停；锁存前复核缺席不挡诚实摘要 |
| `InvAdvanceOrder` | `Adv` | 两集同步推进，计数环按序、不丢窗 |
| `InvIndexAppendOnly`、`InvDrawFrozen` | `GrSet` | 格号不复用、登记窗不变；快照后登记者不入选，快照时入选且仍合格者不被挤出 |
| `InvUnbondG`、`InvExonerateG`（I-59） | `GrBond` | 签名使条目成熟时、证据受理时、应诉窗结束前质押都仍锁定；诚实复核人不被罚（含停链跨应诉窗尾） |
| `InvCapBound`、`InvLiftNeedsTwo`、`InvG2NeedsAll`、`InvNoColdForNewShard`、`InvNewShardWaitsG`、`InvTightenF`、`InvShardWithinOwnQuota` | `Quota` | `liftBoot` 前金库 ≤ 5 000 万、低于 G2 的片入金不超 `ΣQ`、单片时天花板不解除；解除时未退出片 ≥ 2；`G2` 须 ≥ 2 片且全部已激活片 ≥ `Grad`；晚激活片不进 `Cold`、自激活起 ≥ G 窗无出入金；毕业后入金须现值 `n̂ ≥ 262 ∧ F̂ = 0`；（观察）单片敞口不超本片额度 |

### R9-4 逐项结果

状态数取自 `v11/results.log`（“不同状态数 / 深度 / 用时”见 R9-7）。“成立”一律指该配置内**穷尽**无违例；未跑完的写“有界”。C.1 的 D1 侧正控都在 `V10 = ALL(P) ∧ V11 = ALL` 上跑，窗在第 14 天终止（另注者除外）、至第 84 天。

#### R9-4.0　回归：`V11 = {}` = 第八轮定稿模块 —— **逐值相同**

- `CoreV11D1Auth`（`V11 = {}`）对 `CoreV10D1Auth` 成对运行，不同状态数逐对相同、且等于 R8-7：`H2a_control_honest` 51 054（`D11v_ / D11r_`）、`text_prem` 1 491 869；定稿前后各跑一遍（`lists/00` 与 `lists/08`，后者在模块的两处接手后改动之后）：`D11x_ / D11y_12_h28_e35_a` 1 730 776、`_12_h35_e35_b` 171 128、`_12_h28_e56_cap` 376 980、`_13_text` 2 580 887、`_14_ovh_cap` 2 692 318——逐对相同，且与 R8-7 的 `D10_12_* / D10_13_text / D10_14_ovh_cap` 相同；`D11s_13_text`（`V11 = ALL`，首位代理的冒烟）15 008 681。
- `CoreV11VetoCap`（三个开关全关）：`C11r_vo5_xsel`（`RotGuard = ReGuard = Split = FALSE`、`DevOn = FALSE`）**60 889 968** = TLA-8 `C10_vo5_xsel`（R8-7）。
- `CoreV11Grad`（`CrossMode = v9`）`Gr11r_base` **2 999 650** = `Gr10r_base` = `Gr9_base`；`CoreV11Pin`（`ShelveMode = v28`）`Pn11r_pin_base` 3 217 = `Pn10_pin_base`；`CoreV11Latch` `L11r_latch_base` 1 502 = `L10_latch_base`；`CoreV11Dual` `U11r_dual_off / advE / advG` 339 / 687 / 687 = `U10r_*`。
- `CoreV10WdSet2`、`CoreV10Add`（C.1 第 10 项 (a) 点名的 `WS10_i49_lit_n5`、`A10_add_twostep_fall_4`）在 v11 没有开关，`v11/` 里的副本与 `../v10/` 的 SHA-256 相同（`85818b7a…`、`0d3f9d49…`），未重跑；`addOp` 格式不入模型。

#### R9-4.1　C.1 第 1 项：P-ii 死判据改 `provGen` + 执行核（N8-1 (a) / R10-H1 (a)；说明 23 (a)）—— **闭合**

- **正控**（129 席届被俘获 `Cap129`、P-ii 待生效期间按 7 天节拍纯签名轮换、快照任取合约允许值、真实届长恒 7 天）：`InvDevReach`（24 天界）、**`InvNoAdvClear`**、`InvDeadClearSafe`、`InvNoResurrect` 成立——隔离版（D2 窗开、P-iii 不介入）`D11_1_pgen_isolated`（伪造 129 席记录，**29 183 526 个状态，穷尽**）、`D11_1_pgen_isolated_fn`（伪造 10 / 129 席记录，**50 389 953**）；非隔离版（D2 窗关、P-iii 可介入；TLA-8 `_cancel_live_pii` 的配置）`D11_1_pgen_cancel_live`（**60 309 583，穷尽**）。量出自背离起到换回已提交记录的最大值 **23 天**（`NEWDEV`）。
- **负控**（全部查出）：`pgen` 关（v10 `recHash` 判据）⇒ N8-1 (a) 的两条轨迹复现——`D11n_1_recHash_cancel_live`（`InvDevReach`）、`D11n_1_recHash_deadsafe`（`InvDeadClearSafe`），另 `D11n_1_recHash_advclear`（`InvNoAdvClear`，984 个状态处）；`provGen` 也计纯签名轮换 ⇒ `D11n_1_pgen_all_advclear`（`InvNoAdvClear`）、`D11n_1_pgen_all_devreach`（`InvDevReach`）；去掉执行核 ⇒ `D11n_1_noxchk_deadsafe`（`InvDeadClearSafe`：背离方把链轮换到小届记录、小届带证明轮换回已提交记录后，那份 P-ii 仍到期执行）。
- 结论：说明 23 (a) 的改法在模型内消除 N8-1 (a)；I-68 v11 后半对 P-ii 成立。

#### R9-4.2　C.1 第 2 项：P-ii 提案前置第二支（N8-1 (b) / R10-H1 (b)；说明 23 (b)）—— **改法有效；v11 正文的 `≤` 在非严格块头时间下不成立（N9-1），取 `<` 后闭合；真实届长 {7, 9} / {7, 8, 9} 有界**

四档都跑了（`TS` × `CMP`），**现实档是 `TS = nonstrict`**（R9-2 (2)）。隔离配置：`Cap129`、真实届长恒 9 天（伪造届号按 7 天节拍领先）、D2 窗开。

| 块头时间 | 比较 | 伪造领先下可达（`InvDevReach`） | 诚实领先不误判（`InvNoFalseDev`） | 量出 |
|---|---|---|---|---|
| 严格 | `≤`（v11 正文） | 成立，界 27 d：`D11_2_pii2_isolated_e9`（13 768 706，穷尽；另 `InvDevProposable`、`InvNoAdvClear`、`InvDeadClearSafe`） | 成立：同上；`D11_2_lead_strict_le_tp1 / 2 / 3`（成熟时延 1 / 2 / 3 天，682 657 / 592 855 / 511 005） | 背离至换回最大 23 d；`npd` 最大 2 |
| 严格 | `<` | 成立，界 28 d：`D11_2b_ep_strict_lt`（15 444 936，穷尽；另 `InvNoFalseDev`、`InvNoAdvClear`、`InvDeadClearSafe`、`PEp2`、`npd ≤ TP + 2`） | 成立（同上） | 最大 24 d；`npd` 最大 4（`D11o_2_pii2_lt_npd`，15 444 936，`≤ TP + 2` 穷尽成立） |
| **非严格** | `≤`（v11 正文） | 成立：`D11_2_pii2_ns_le_isolated_e9`（17 124 396） | **违例**：`D11x_2_lead_ns_le_tp1 / 2 / 3`（423 / 503 / 548 个状态处；**N9-1**） | — |
| **非严格** | **`<`** | **成立**，界 29 d：`D11_2_pii2_ns_lt_isolated_e9`（**19 940 911，穷尽**） | **成立**：同上；`D11_2_lead_ns_lt_tp1 / 2 / 3`（946 372 / 801 145 / 1 750 733） | 最大 24 d；`npd` 最大 4 |

- **现实档的非隔离配置**（非严格、`<`；D2 窗关、P-iii 可介入、真实届长恒 7 天；即须冻结的文本）：`D11_2c_ns_lt_cancel_live` **84 193 929 个状态，穷尽**——`InvDevReach`（29 天界，量出 24 天）、`InvNoFalseDev`、`InvNoAdvClear`、`InvDeadClearSafe`、`InvNoResurrect` 成立。
- **`_never` 转为成立**：`D11_2_pii2_isolated_e9_never`（至第 105 天，34 467 112，穷尽）——“伪造届在位 60 天而格里始终没有 P-ii”不再可达。
- **负控**（全部查出）：`pii2` 关（只第一支，v10）⇒ `D11n_2_nopii2_never`（`_never` 复现，3 168 万个状态处）、`D11n_2_nopii2_devreach`（`InvDevReach`）；第二支去掉时刻合取项 ⇒ `D11n_2_notime_lead`（诚实领先被判背离）；时刻合取写反 ⇒ `D11n_2_rev_lead`（同）。
- **`InvDevProposable` 在 `D11_2_pii2_lt_isolated_e9`（严格、`<`）的违例——定性：计数器跨两次背离连数，是界与计法的出入，不是设计违例。** 轨迹（`traces/O9-1_…txt`）：第 41 天伪造轮换（快照 41）→ 第 42、43 天两支同假（`npd` = 1、2；`<` 比 `≤` 多一天）→ 第 43 天**早先那份 P-ii 到期执行**，`act[0]` 换回已提交记录 → 被俘获届**当天**再伪造一次（快照 43）→ 第 44、45 天同假（`npd` = 3、4）→ 第 46 天可提案。`npd` 只在 `Tick` 上清零，同一天内“执行 → 再伪造”没有经过 `Tick`，于是把两次背离连成 4 > `TP + 1` = 3。按次计法（R9-2 (3)）：`<` 下“本次背离第 `TP + 1` 天起格内已有 P-ii 或可提案”穷尽成立（`D11_2b_ep_strict_lt` 的 `PEp2`，15 444 936；非严格块头时间下同样成立，`D11_2b_ep_ns_lt` 的 `PEp3` 与 `D11o_2b_ep_ns_lt_p2` 的 `PEp2`，各 19 940 911），再紧一天即违例（`D11n_2b_ep_strict_lt_tight`）；`≤` 下是第 `TP` 天起（`D11_2b_ep_strict_le` 的 `PEp1`，13 768 706；`D11n_2b_ep_strict_le_tight` 违例）。即**每次背离内**两支同假的时长：`≤` 为成熟时延，`<` 为成熟时延 + 一个时间戳粒度（模型里 1 天），都在附录的“成熟时延 + 1 d”之内；连续计数 `npd` 的上界在 `<` 下是 `TP + 2`（两次背离首尾相接），`InvDevProposable` 的 `TP + 1` 只对 `≤` 成立。I-74 的界应写成“每次背离起”，不要写成对 `act[0]` 伪造状态的连续时长。
- **真实届长可变**：`{7, 9}`（`D11_2_pii2_isolated_e79`，严格、`≤`）1 800 s 未跑完（1.29 亿个状态，无违例，**有界**）；`{7, 8, 9}`（`D11_2_pii2_isolated_e789`，至第 70 天）1 800 s 未跑完（1.36 亿，无违例，**有界**）；非严格、`<` 的 `{7, 9}`（`D11_2b_ns_lt_e79`，至第 63 天）900 s 未跑完（6 424 万，无违例，**有界**）。恒 9 天的四档都穷尽。
- 天数与文稿的对应（C.5 第 56 项）：两支同时为假的最长连续时长，`≤` 下 = 成熟时延（模型 `TP` = 2 天，含伪造当天），`<` 下 = 成熟时延 + 一个时间戳粒度（模型里放大成 1 天）；自背离起到 P-ii 执行 ≤ 成熟时延 + 粒度 + 21 d，量出 23 / 24 天（附录写的“24 d + 成熟时延 + 1”是宽界）。

#### R9-4.3　C.1 第 3 项：P-iii 执行写入头记录、D2 绑被写入记录（N8-5 / R10-M1；说明 24）—— **头为 129 席时闭合；回落支在“提案签名可复用”下仍有两条可写（N9-2）；否决后的恢复界比附录式多 1–2 天（O9-3）**

`V10 = ALL ∧ V11 = ALL`，见证链完好或可断，D2 已关窗。

- **负控**（全部查出）：`xhead` 关（v10“任一”）⇒ `D11n_3_noxhead_pick_oldest`（`PM1`：写入剩余届龄 < 17 d，R10-M1 复现）；`d2x` 关（D2 只绑 `rec_p`）⇒ `D11n_3_nod2x_not_the_signed_record`（`PD2`）；回落支下 D2 对任一 final 129 席记录照签 ⇒ `D11n_3_anysig_fallback`（`PC1f`）。
- **正控，头为 129 席**（Working 保持 129，`Mono`）：`PM1h`（写入剩余届龄 ≥ 17 d）、**`PC1`**（可写入记录恰 1 条）、`PD2`、`InvRecoverReachVeto`、`InvWriteFresh`、`InvNoRegress` 成立——`D11_3_xhead_mono`（10 117）与 k = 1…3 次被作废否决 × 作废当天 / 晚 1 天的六个配置（最大 `D11_3_xhead_veto3_lat1_mono` **33 483 400，穷尽**）。写入记录的龄：无否决时最大 **2 d**（剩余 24 d；v10 是 24 / 17 / 10 / 3 d 四选一），带否决时最大 5–6 d（剩余 ≥ 20 d）。
- **恢复时刻 `now − t₀` 的最大值**（Working 保持 129）：

| 否决次数 k | 作废当天完成 | 作废晚 1 天（12 h 取整） | v10（R8-4.10） |
|---|---|---|---|
| 0 | 23 d | — | 23 d |
| 1 | 26 d | 27 d | 26 / 27 d |
| 2 | **30 d** | 31 d | 29 / 31 d |
| 3 | **33 d** | **37 d** | 32 / 35 d |

  模型里的界 `t₀ + 25 d + k × (3 d + 作废时延)` 都成立；但**附录 C.1 第 3 项写的 `t₀ + 23 d + k × (3 d + 作废时延)` 在 k = 2、3 时被超出 1–2 天**（30 对 29、33 对 32、37 对 35），I-64 v11 的 `t₀ + 24 d + 累计推迟` 在 k = 3、作废晚 1 天时差 1 天（37 对 36）。成因见 O9-3：合约在执行时读 final 头记录，而 GBC-29 v13 (e3)(e4) 让诚实 D2 只签“本机头记录且已 final”——每个届界之后约 `T_PEND` 内两者指向不同的记录，P-iii 执行不了；作废后的 72 h 一旦落进这段，就再等到新头记录 final。
- **正控，提案后 Working 可回落**（`T0Stay` 前提）：`PC1`、`PD2`、`InvWriteFresh`、`InvNoRegress`、`InvRecoverReach` 成立（`D11_3_xhead_fallback`，208 602；最大 23 d）。
- **回落支（头非 129 席）的可写入记录数——N9-2**：按文稿（提案时那份 D2 签名在其 `deadline` 内可复用，`D2Reuse = TRUE`）`PC1f` **违例**（`D11x_3_fallback_pc1f_text`，2 589 个状态处；`traces/N9-2_…txt`）：`rec_p` = 第 2 届（第 16 天提案、`readyAt` = 第 37 天），Working 在第 4 届又是 129、第 5 届回落；第 37 天头记录为小届，`rec_p`（龄 23 d，凭提案时的 D2 签名）与第 4 届记录（龄 9 d，D2 执行时按 (e3) 新签）**都可写入**，由抢到执行的一方择。不许复用时 `PC1f` 成立（`D11o_3_fallback_pc1f_noreuse`，192 129），恢复仍可达、仍是 23 天（`D11o_3_fallback_noreuse_reach`，185 386）。

#### R9-4.4　C.1 第 4 项：P-iii 保留与 I-64 v11（N8-2、R10-L5；说明 25）—— **闭合（“小届已越过 `rec_p` 轮换”的保留情形）；I-64 v11 “提案后回落即保留”的写法偏宽（O9-4）**

- **负控**（全部查出）：`hold` 关（v10）⇒ N8-2 以“提案已到期、Working 复回 129 并保持，却要重走 21 天”的形态复现——`D11n_4_nohold_witok`（被俘获小届、见证链完好）、`D11n_4_nohold_lit`（`traces/C1-4_neg_…txt`）；I-64 原式 `D11n_4_nohold_i64lit`（`InvRecoverReach`）；“Working 回落即作废”⇒ `D11n_4_hold_void`；“P-i 可顶替保留中的 P-iii”⇒ `D11n_4_pi_disp_held`（对手反复顶替）。
- **正控**（TLA-8 中 I-64 原式违例的三个配置，Working 每届界任取 {10, 129}）：**`InvRecoverReachHeld`**、**`InvHeldWitness`**、`InvNoResurrect`、`InvDeadClearSafe`、`InvWriteFresh`、`InvNoRegress` 成立——`D11_4_hold_forged_small_witok`（被俘获小届、至第 112 天，1 012 827）、`D11_4_hold_forged_small`（见证链可断，**15 679 171，穷尽**）、`D11_4_hold_cell_text_lit`（15 679 171）。量出：Working 复回 129 并保持后 **2 天**（= `T_PEND`）内恢复，不重走 21 天（`NEWHELD` = 2）。带前提的 23 天回归：`D11_4_hold_stay_23d`（`InvRecoverReach`、`InvNoForgedBySmall`，15 008 681，最大 23 d）；被俘获的 129 席届写伪造小届记录时 `InvHeldWitness`、`InvNoResurrect` 成立（`D11_4_heldwitness_cap129`，628 533）。
- **观察（O9-4）**：`D11o_4_hold_veto1`（一次被作废的否决）`InvRecoverReachHeld` **违例**（160 万个状态处）——不是否决造成的。轨迹：`act[0]` 是第 1 届小届记录（快照 7）；第 16 天对第 2 届（129 席）提 P-iii（`readyAt` = 37）；第 3 届起 Working 回落，**小届没有把链轮换过 `rec_p`**（`act[0]` 仍是快照 7 的记录，第 34 天起超龄、此后也轮换不了）；`piiiHeld` 要求 `act[0].snapshotTime > recSnap`，为假；`rec_p` 在第 40 天龄超 25 d 写不进去；提案在 `readyAt + 30 d` = 第 67 天照常过期；Working 第 70 天复回 129，只能重提、再等 21 天。即保留只覆盖“小届已越过 `rec_p` 轮换”这一种回落；小届不轮换（被俘获的小届可以不轮换，超龄的链也轮换不了）而 Working 在 `readyAt + 30 d` 之后才复回的，仍要重走 21 天。

#### R9-4.5　C.1 第 5、8 项：`rotate` 不挤出在期叫停；`vo` 容量（N8-3；说明 26；= TLA-8 A 组第 5 项重跑）—— **闭合（I-67 v11 / I-76 的口径）：写入值龄 ≤ 20 d 穷尽、≤ 26 d 有界；附录写的“`InvVo`、`voMax = 0`”按字面不成立，是文稿已披露的 P-ii 入区残余**

`CoreV11VetoCap`，P-i / P-ii / P-iii 三类入区合在一个配置里（`RecoverOn ∧ DevOn`），`RotGuard = TRUE`。

- **负控先行**：`RotGuard = FALSE`（v10）⇒ N8-3 复现为“一次**轮换**挤出带在期叫停的届项”（`InvVoRot`）：`C11n_vo5_dev_noguard`（2 455 个状态处；`traces/C1-5_neg_…txt`）、成熟状态只落后 6 天的 `C11n_vo5_dev_noguard_lag6`。
- **正控**（`InvVoRot`：轮换不挤出在期叫停；`InvVoRe`：P-i / P-iii 入区不挤出；`InvRotateEventually`：被挡的轮换至多等该叫停的剩余时间）：
  - P-ii 写入值龄 ≤ 6 d：`C11_vo5_dev_lag6` **199 631 236 个状态，穷尽**（979 s）；被挡等待最大 2 d，解挡时 `act[0]` 届龄最大 9 d。
  - P-ii 写入值龄 ≤ 20 d：`C11_vo5_dev_lag20` **373 819 590 个状态，穷尽**（1 778 s）；被挡等待最大 **7 d**，解挡时届龄最大 **23 d**（不超龄）。
  - P-ii 写入值龄 ≤ 26 d（合约允许的全范围）：`C11_vo5_dev` 1 800 s 未跑完（**3.94 亿个状态，无违例，有界**）；有界内量出等待最大 7 d、解挡时届龄最大 30 d（> 26 d，即会超龄）。
- **引理（说明 4）**：只有轮换 / P-i / P-iii 入区时 `RotGuard` 从不触发，且 `InvVo`（全式）成立、`voMax = 0`——`C11_vo5_xsel_guard_idle` **60 889 968 个状态，穷尽**，与 TLA-8 `C10_vo5_xsel` 的状态数**逐值相同**（检查从未改变任何可达行为）；`C11n_vo5_xsel_norecheck_guard`（无执行时复核 ⇒ 检查会触发）、`C11n_vo5_xsel_norecheck`、`C11n_vo5_recover2` 两个旧负控照旧查出。
- **P-ii 入区的残余（文稿 I-67 v11 / §11.14 第 5 条已披露；附录 C.1 第 5、8 项正控栏写的“`InvVo`（P-ii 入区下）、`voMax = 0`”按字面不成立）**：P-ii 执行自己挤出 `vo[2..4]` 三项，其中可带在期叫停——`C11o_vo5_dev_invvo_all`（`InvVo`）、`C11o_vo5_dev_p2_entry`（`InvVoDev`）违例：某届项带着剩 1 天的叫停停在 `vo[2]`，P-ii 执行把它挤出。量出被 P-ii 挤出项的最大剩余 **2 天**（`lag6 / lag20` 穷尽，`lag26` 有界内同为 2），小于文稿写的“至多 7 天”；每次 P-ii 一回。附录该栏应改写为“`InvVoRot ∧ InvVoRe`；P-ii 入区残余 ≤ 7 d（量出 2 d）”。
- **被挡的轮换会不会超龄**（C.5 第 57 项）：写入值龄 ≤ 20 d 时不会（上条，23 d）；≤ 26 d 时会（`C11o_vo5_dev_rotnoage`，`InvRotNoAge` 违例，514 万个状态处）——与说明 26“仅当 P-ii 写入值龄 > 19 d 时可能超龄、转由超龄重锚恢复”相容，模型里的门槛还要高一些（20 d 仍不超龄）。`C11o_vo5_dev_rotnoage_lag19` 因与 `lag20` 重复，约 9 分钟后按 PID 停止（有界行）。
- **为什么重锚不加此检查**（`ReGuard`，负控）：重锚也回退 ⇒ 背离方持续把带叫停的届项推进 `vo[2..4]`，到期的 P-ii 执行不了，`InvDevExec` 违例（`C11n_vo5_reguard_devexec`，1 625 万个状态处）。量“被连续挡多久”的 `C11o_vo5_reguard_blk` 约 10 分钟后按 PID 停止（有界内最长 2 天；不是文稿采用的规则）。
- **回归**：`C11r_vo5_xsel`（`RotGuard = ReGuard = Split = FALSE`、`DevOn = FALSE`）**60 889 968** = TLA-8 `C10_vo5_xsel`（R8-7）。
- **未建**：附录要求的“在 `CoreV11D1Auth` 的 `Cap129` 配置加 `act[j]` 发叫停动作”。`CoreV11D1Auth` 里重锚执行不受 `vo` 检查影响（说明 26），`RotGuard` 只会拦背离方自己的纯签名轮换与 P-ii 之后的追赶轮换，所以它对 `InvDevReach` 只能是无影响或有利；这一句是推断，没有机检。

#### R9-4.6　C.1 第 6 项：(A′) 窗内小届 `approve` 至届龄 51 天（R10-M3；说明 27）—— **闭合**

`V11 ∋ apx`；被俘获小届 / 真实小届；窗在第 15 天（或毕业时）终止。

- **负控**（全部查出）：`OvhC ≤ 49` 违例（界紧，`D11n_6_ovh_bound49`）；(B) 变体（窗内小届之间纯签名轮换）⇒ `ovhF > 0`（`D11n_6_varB_ovhF`，R9-H2 (b) 复现）；`signAlive` 一并放宽 ⇒ `OvhA ≤ 25` 违例（`D11n_6_alive_relaxed`）；去掉 (A′) 而锚登记自第 10 天起停出一切证明 ⇒ `InvOutageWindow` 违例（`D11n_6_noapx_outage`：窗内小届到届龄 26 天即签不出换库授权）；“届龄恰 51 天仍可 `approve`”可达（`D11p_6_apx51_reachable`）。
- **正控**：`OvhC ≤ 50`（`approve`，天步长）∧ `ovhF = 0`、**`OvhA ≤ 25`**（`signAlive`）、`InvGradHardAuth`（51 天版）、`InvNoForgedBySmall` 成立——被俘获小届 `D11_6_ovh_cap`（3 471 661）、不守 CRV-NODE-10 的真实小届 `D11_6_ovh_nocoop`（3 471 661）、带 `Vault` 退出与存活联署的 `D11_6_ovh_cap_exit`（至第 70 天，**160 113 918 个状态，穷尽**，1 533 s）、毕业触发的 `D11_6_ovh_grad_cap`（**41 912 305，穷尽**）；量出 `approve` 悬垂最大 **50 天**、`signAlive` 悬垂最大 **25 天**。守 CRV-NODE-10 时 `≤ 9`（量出 8 天 = 7 d + `T_PEND`，O8-2 不变；`D11_6_ovh_coop`）。**`InvOutageWindow`**：`RegOut` 下窗内小届至 `act[0]` 届龄 51 d 仍可签出换库授权，同时 `InvGradHardAuth`、`InvNoForgedBySmall` 成立（`D11_6_regout_window`，244 282）。
- 与文稿的对应（C.5 第 55 项）：届龄上界 51 d = `AGED_STOP_MAX`，天步长模型界 50；(A′) 只放宽 `approve`，`rotate` 仍须带证明、`signAlive` 仍 26 天。

#### R9-4.7　C.1 第 7 项：TLA-8 A 组第 4 项重跑（次序判据 + P-ii + 被俘获 129 席届；`V11` 全开）—— **闭合（真实届长恒 7 天：隔离与非隔离都穷尽）；届长 {7, 9} / {7, 8, 9} 有界**

`Cap129`（129 席届被俘获）、`V10 = ALLP ∧ V11 = ALL`。带 `InvReanchorNotBlockedByK` 的各行以订正幽灵量 `xblk` 之后的 `lists/17`（`D11_7b_*`）为准；`lists/04` 的四条同名违例作废（R9-6：第八轮的幽灵量把“已被 v11 死判据判死的 P-ii”算作“被次序判据挡住”，四条轨迹都停在“背离方把链轮换回已提交小届记录、小届再带证明轮换、格里那份 P-ii 已死”这一种状态，其时 `act[0]` 已是已提交记录）。

- **负控**：v9 次序判据（`k* ≥ act[0].k`）、真实届长 {7, 9} ⇒ `D11n_7_v9order_e79_isolated`（`InvReanchorNotBlockedByK`）；`V11 = {}`（v10 文本）⇒ `D11n_7_v10text_devreach`（`InvDevReach`，959 万个状态处）。
- **正控**（`InvDevReach` 24 天界、`InvReanchorNotBlockedByK`、`InvNoRegress`、`InvNoAdvClear`、`InvDeadClearSafe`）：
  - 隔离（D2 窗开、P-iii 不介入）：`D11_7b_dev_e7_isolated` **18 134 266，穷尽**。
  - **非隔离**（D2 窗关、P-iii 可介入；TLA-8 该行作废后本轮首次有结果）：`D11_7b_dev_e7`（伪造 129 席记录）**42 209 876，穷尽**；`D11_7b_dev_e7_fn`（伪造 10 / 129 席记录）**77 685 392，穷尽**。
  - 背离至换回已提交记录最大 **23 天**（三个配置相同）。
  - 被俘获 129 席届纯签名写伪造小届记录、其后 P-iii 恢复：`D11_7_cap129_small_stay`（`InvReanchorNotBlockedByK`、`InvNoRegress`、`InvWriteFresh`、`InvRecoverReach`，620 798，最大 23 天）。
- **真实届长可变**：`{7, 9}` 非隔离 `D11_7b_dev_e79` 1 200 s 未跑完（8 646 万个状态，无违例，**有界**）；`{7, 8, 9}` 非隔离 `D11_7_dev_e789`（订正后的模块，至第 70 天）1 800 s 未跑完（1.40 亿，无违例，**有界**）。恒 9 天的可达性在 R9-4.2（隔离）穷尽。

#### R9-4.9　C.1 第 9 项：TLA-8 A 组第 7 项重跑（死提案清除；三类）—— **闭合（三类；P-ii 的判据在 v11 下成立）**

- **负控**（`V11 = ALL` 下照旧查出）：死判据改“此刻 `hasAuth ∧ ¬超龄`”⇒ `D11n_9_dead_now`（`InvNoResurrect`）、`D11n_9_dead_now_safe`（`InvDeadClearSafe`）；固定提案记录而无清除 ⇒ `D11n_9_nodead_fixedrec`（`InvRecoverReach`，N7-3 变体）。
- **正控**：`InvRecoverReach`（带前提）、`InvDeadClearSafe`、`InvNoResurrect`、`InvWriteFresh`、`InvNoRegress`——`D11_9_cell_ownrec`、`D11_9_cell_ownrec_cap`（各 15 008 681；“授权恢复后再失去”在 Working 任取 {10, 129} 的配置里可达）。**P-ii 与 P-iii 先后进格**（129 席届被俘获且可让链超龄、伪造 10 / 129 席记录、D2 窗关、至第 77 天）：`InvDeadClearSafe`、`InvNoResurrect`、`InvNoAdvClear`、`InvDevReach`、`InvHeldWitness` 成立——`D11_9_pii_then_piii`（**48 068 138，穷尽**；背离至换回最大 23 天）。
- 第八轮在这一项下的 P-ii 违例（`D10x_R10H1a_deadsafe / _cancel_live_pii`）由 C.1 第 1 项的改法消除（R9-4.1）。

#### R9-4.10　C.1 第 10 项：全集回归 —— **闭合**：(a) 逐值相同；(b) 性质不变（第 14 项按 51 天界），TLA-8 负控 14 条在 `V11` 全开下照旧查出

- **(a) `V11 = {}` ⇒ 与 TLA-8 定稿模块成对运行**：见 R9-4.0，全部逐值相同（D1 五对、`C11r_vo5_xsel`、`Gr11r_base`、`Pn11r_pin_base`、`L11r_latch_base`、`U11r_*`）。`WS10_i49_lit_n5`、`A10_add_twostep_fall_4` 的模块没有 v11 开关、字节与第八轮相同，未重跑。
- **(b) `V11` 全开重跑 TLA-8 A 组的代表配置**（`lists/08`，`D11a_*`；全部**穷尽成立**，另注者除外）：

| TLA-8 项 | 运行（不同状态数） | 量出 |
|---|---|---|
| 第 1 项（小届轮换带证明） | `D11a_1_stay_witok`（970 743）、`D11a_1_stay`（15 008 681）；届长 {7, 9}：`D11a_1_stay_e79`（4 149 074） | `now − t₀` 最大 23 d；**{7, 9} 时 25 d**（v10 为 23 d，O9-3） |
| 第 2 项（小届 → 129 成熟证明） | `D11a_2_forged129_sunset`（100 258）、`D11a_2_forged129_grad`（**43 598 037**） | — |
| 第 3 项（毕业做硬） | `D11a_3_forgedboot_sunh`（2 123 727）、`D11a_3_forgedboot`（**43 598 037**） | 小届 `approve` 悬垂最大 44 / 50 d（(A′) 的 51 天界，v10 为 25 d） |
| 第 6 项（顶替 P-i） | `D11a_6_cell_witok`（970 743）、`_cell_text`（15 008 681）、`_cell_mono`（672 864） | 23 d |
| 第 11 项（P-iii 须 D2 关窗） | `D11a_11b_d2open_nofoundation`（1 887 339）、`D11a_11b_d2closed_d2cap`（5 404 531）、`D11a_11_d2closed_twodomain`（15 008 681） | — |
| 第 12 项（D1 授权模型全集） | `D11a_12_h28_e35_a`（2 349 561）、`_h35_e35_b`（166 171）、`_h42_e35_a`（395 786）、`_h28_e56_cap`（645 985）、`_h35_e35_grad_cap`（8 472 431）、`_h35_e35_grad_b`（**33 767 432**） | I-48 (a)–(h) 的九条不变量 + `BootLatch` |
| 第 13 项（G-REC 全集） | `D11a_13_text`、`_cap`、`_regbug_d2honest`（各 15 008 681）、`_exit`（417 203）、`_coop_fast`（5 298）；届长 {7, 9}：`D11a_13_text_e79` 900 s 未跑完（1.17 亿，无违例，**有界**） | 23 d（{7, 9} 有界内 25 d） |

  第 10 项（执行时选记录、作废否决）= R9-4.3；第 14 项（悬垂界）= R9-4.6（51 天版）；第 4、5、7 项 = R9-4.7、R9-4.5、R9-4.9。
- **TLA-8 各项负控在 `V11` 全开下照旧查出**（14 条，`D11an_*`）：`_1_v9rotate_witok / _forged`、`_2_v9rotate_sunset`、`_3_v9rotate_forgedboot`、`_6_nodisp_mono`、`_6_pi_displaces`、`_11_nod2w_foundation`、`_12_nodl`、`_12_nolatch`（须配 `Cap129`，同第八轮）、`_13_rec_nod2`、`_13_rec_noself`、`_13_rule4`、`_13_rec_matured`、`_13_rec_displace_inwindow`。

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

### R9-5 发现与建议

本轮没有发现盗取、多付、改去向类问题。N8-1 (a)(b)、N8-2、N8-3、N8-5、N8-7、O8-4 的 v11 改法在模型内都起作用（各自的正控成立、v10 规则或指定变异下的负控全部查出）。新增一条须在冻结前改正文的（N9-1），其余为订正、观察与须主会话定口径的点。模型里没有放任何 v11 文稿之外的候选改法（`CMP = lt` 是说明 23 自己写明的退路；`CoreV11Grad` 的 `v11b` 是首位代理留下的候选读法，只作观察、不作结论）。

#### N9-1（高；CRV §4.5.4 P-ii 第二支 / 说明 23 (b) / I-74 / CRV-NODE-6 v11；**阻冻结——比较符在不可变合约里**）v11 正文的 `act[0].snapshotTime ≤ t_state` 在仓库实际的块头时间口径下把诚实领先判成背离，须按说明 23 的退路取 `<`

- **前提已定**：NiuMeta 块头时间是**非严格**单调（`mc-consensus/src/proposal_prevote_checks.rs` `check_header_timestamp`：`header_ts >= parent_ts`；守卫者委员会链 `NonMonotonicTimestamp` 同为 `>=`——主会话核实）。说明 23 写明“`≤` 的成立前提是块头时间严格递增；不成立时实现取 `<`”，§12.4 第 63 项把它列为待核查——**核查结果是不成立**，所以冻结的字节必须是 `<`，不能留 `≤`。
- **违例**：`D11x_2_lead_ns_le_tp1 / 2 / 3`（`InvNoFalseDev`；`traces/N9-1_nonstrict_header_time_le_judges_honest_leading_epoch_deviating.txt`，无对手）。129 席届在届界当刻（第 14 天）纯签名轮换到第 2 届记录（快照 14）；第 16 天所证成熟状态块的块头时间 = 14，但它与届界块同时间戳而在其前，状态里的头记录仍是第 1 届：`k_h = 1 < act[0].k = 2 ∧ act[0].snapshotTime = 14 ≤ t_state = 14`，第二支为真。真实系统里这是“届界块与其前一块同时间戳”的那一瞬——**届界块的出块人把自己的块头时间取成父块的值即可造出**（`>=` 允许），不需要运气。
- **后果**：合约层的 P-ii 前置对一条诚实的链为真。提案还须同片另一域动作门限联署。CRV-NODE-6 v11（§9.2 D2-14）给诚实席位的本机判据是“本机已提交状态中头记录 `k_h < act[0].k` 而 `act[0].snapshotTime` **不晚于**本机某个已成熟状态块的块头时间”：`k_h` 若按本机**最新**已提交状态读，诚实席位不会签，须另一域（如 D2）被俘获；若与时刻取自同一个成熟状态块，诚实席位在那一瞬也会签——这条节点规则同样要改成 `<` 并写明 `k_h` 的读取点。按较弱的一种读法：**单域被俘 + 一名届界出块人配合**即可对另一域诚实的链提背离重锚：Phase 0 单片时无其它片同域链可否决，21 天后执行，写入的虽是已提交头记录，但 `gen += 1`（该链此前的全部签名作废）、3 个届项入 `vo`（N8-3 同形的在期叫停被挤出）、且每 21 天可重来。不动资金去向；破坏的是 I-17 / 两域分立（一域不能单方动另一域的链）。`≤` 换来的只是“快照恰等于状态时刻”那一瞬的早判，没有对应的收益。
- **`<` 下全部成立**（非严格块头时间，R9-4.2）：诚实领先不误判（`D11_2_lead_ns_lt_tp1 / 2 / 3`，成熟时延 1–3 天）；伪造领先下 P-ii 可达（`D11_2_pii2_ns_lt_isolated_e9`，1 994 万个状态穷尽，28 天界内，量出 24 天）；非隔离配置（P-iii 可介入）同样穷尽成立（`D11_2c_ns_lt_cancel_live`，8 419 万）；每次背离内两支同假 ≤ 成熟时延 + 一个时间戳粒度（`D11o_2b_ep_ns_lt_p2`）。`<` 的代价 = 少判“快照等于状态时刻”的那一串同时间戳块，状态再前进到块头时间更大的一块即判出。
- **建议改法**：§4.5.4 P-ii 行、说明 23 (b)、文首“主会话已定”与变更表第 2 行、§4.10 函数表、I-74、CRV-NODE-6 v11、D3 v13 §18.2 第 43 行、A.8 第 67 行一律写 `act[0].snapshotTime < t_state`；删去“`≤` / 严格递增前提 / 退路”三处表述并结 §12.4 第 63 项的前半；I-74 与附录 C 的界写成“**每次背离起**两支同假 ≤ 成熟时延 + 一个块头时间粒度”（R9-4.2：按连续时长写的 `InvDevProposable` 在 `<` 下会被“执行后当天再伪造”连数成 `TP + 2`）。**不建议**反过来把共识改成严格递增来保 `≤`：那是为合约的一个比较符去动 `mc-consensus` 的出块规则（多版本并存下的兼容面），且合约仍依赖一条它自己验证不了的链上性质。
- **三原则**：① 不降安全——`<` 消除对诚实链的误判面，伪造方得到的只是一个粒度的延后；② 不引入中心化——无新角色、无开关，仍是两个已提交量的比较；③ 治本——把正确性放在合约自己的比较符上，不依赖“块头时间严格递增”这一合约外假设。

#### N9-2（中低；CORE 说明 24 末句 / §4.10 (a)、D3 v13 GBC-29 v13；不改 CRV 字节，冻结前定口径）P-iii 回落支在“提案签名可复用”下仍有两条记录可写，执行者可择

- **违例**：`D11x_3_fallback_pc1f_text`（`PC1f`；`traces/N9-2_fallback_branch_two_writable_records_with_honest_D2.txt`）。第 16 天对第 2 届（129 席）提 P-iii，D2 当时对 `RECOVER(rec_p)` 的签名 `deadline` 至第 42 天；第 4 届 Working 又是 129、第 5 届回落。`readyAt` = 第 37 天时头记录为小届（回落支）：`rec_p`（龄 23 d，凭那份旧签名）与第 4 届记录（龄 9 d，D2 按 GBC-29 v13 (e3) 对“本机最新一条 129 席记录”新签）都满足合约条件。说明 24 写的“诚实 D2 下可写入的仍只有一条”与同段的“`rec_x = rec_p` 时提案时那两份在各自 `deadline` 内可复用”合在一起不成立。
- **后果**：与 N8-5 同类、范围窄得多——只在回落支、只在旧签名 `deadline` 尚未过的几天（`readyAt` 之后至多约 5 天）、只有两条可选；抢到执行的一方可以写入剩余届龄只有 2–3 天的 `rec_p`（随即超龄），或对手席位更多的那一届。头为 129 席时无此问题（`PC1` 成立）。
- **去掉复用后**：`PC1f` 成立（`D11o_3_fallback_pc1f_noreuse`），恢复时间不变（`D11o_3_fallback_noreuse_reach`，23 天；保留支 2 天）。复用本来只在“`readyAt` 时 `rec_p` 仍可写”才用得上：头为 129 席时那要求 21 天内没有出过新届记录，回落支时正是出问题的情形。
- **建议改法**（主会话定）：删去“可复用”——(a) 节点规则一侧（不动 CRV 字节）：GBC-29 提案时联署的 `deadline` MUST ≤ 本机时间 + 3 d（严格小于 21 天时间锁），使它到不了 `readyAt`；说明 24、§4.10 (a)、GBC-29 v13 末句的“可复用”删去，执行一律要 (e) 的新签。(b) 若要合约自己保证：`executeChainOp` 对 P-iii 的 D2 签名加 `deadline″ ≤ now + 2 d`（新鲜度），属 CRV 字节改动。推荐 (a)：唯一性本来就以“D2 诚实”为前提（`PC1f` 的定义），在同一处收口即可。**三原则**：① 去掉执行者的择取面，不降安全；代价只是执行时 D2 必须在线，v11 已是如此；② 无新角色、无开关；③ 消掉第二份有效签名本身，而不是指望执行者选对。

#### N9-3（低；数值，CRV 存储布局 §4.5.2 / §4.10 (c)、C.5 第 58 项；冻结前订正）`addOp` 首槽是 88 位，不是 80 位

`kind u8 · readyAt u64 · shard u16` = 8 + 64 + 16 = **88** 位；文稿两处写 80 位（§4.10 (c) 表、C.5 第 58 项）。80 位对应 `shard u8`。其余两项复算一致：每链 `gen u32 · retired bool · authGen u32 · provGen u32` = 104 位，`chainOp` 首槽 `kind u8 · readyAt u64 · genSnap u32 · recSnap u64` = 168 位。请定 `shard` 的位宽（`u16` ⇒ 改 88；`u8` ⇒ 改字段类型），与 ES-C1 的存储向量对齐；不涉及模型。

#### 观察项

- **O9-1（`InvDevProposable` 的计法）**：`CMP = lt` 下 `npd` 到 4 > `TP + 1`（`D11_2_pii2_lt_isolated_e9`）是连续计数跨两次背离所致，按次计法成立（R9-4.2）。不是设计违例；I-74 / 附录的界改按“每次背离起”写。
- **O9-2（附录 C.1 第 5、8 项正控栏的写法）**：“`InvVo`（P-ii 入区下）、`voMax = 0`”与 I-67 v11 自己披露的 P-ii 入区残余相抵，按字面不成立（`C11o_vo5_dev_invvo_all / _p2_entry`）；应写“`InvVoRot ∧ InvVoRe`，P-ii 入区残余 ≤ 7 d”。量出残余至多 2 天（R9-4.5）。
- **O9-3（D3 GBC-29 v13 (e3)(e4) 与合约读取点差一个 `T_PEND`；低，节点规则，不阻 CRV 冻结）**：合约在 P-iii 执行时写入 `crvHeadFinal` 的头记录；GBC-29 v13 让诚实 D2 只签“本机已提交的头记录”且“已 final”。新届记录提交后、final 之前（约 `T_PEND`），合约读到的仍是上一条，而 D2 的 (e3) 已指向新的一条、(e4) 又不让签——**每个届界之后约 2 天谁也签不出可用的执行签名**。它不使提案失效，只推迟：否决作废后的 72 h 若落进这一段要再等到新头记录 final，量出的恢复时刻因此比 v10 多 1–2 天（R9-4.3：30 / 33 / 37 天对 29 / 32 / 35 天），超出附录 C.1 第 3 项的式子，k = 3、作废晚 1 天时也超出 I-64 v11 的 `t₀ + 24 d + 累计推迟` 1 天。成因已用模型确认：把附录的 `t₀ + 23 d + …` 当性质时最短轨迹正是这一段（`D11o_3_veto2_lat0_bound23`，`traces/O9-3_…txt`：第二次作废后的 72 h 止于第 42 天，同一天第 6 届记录提交、第 44 天才 final，执行落在 `t₀ + 30 d`）；在**候选**读法“诚实 D2 签合约会读到的那条已 final 头记录”下（`Mode = d2_final`，不是文稿），量出值回到 29 / 32 / 35 天，`PC1`、`PM1h`、`PD2` 照旧成立（`D11c_3_d2final_veto2_lat0 / veto3_lat0 / veto3_lat1_mono`，至 3 376 万个状态穷尽），回落、保留与无复用的配置同样成立（`D11c_3_d2final_fallback2`、`D11c_3_d2final_pc1f_noreuse`、`D11c_4_d2final_hold`）。**不带否决也有同一效应**：真实届长 {7, 9} 时恢复量出 25 天（`D11a_1_stay_e79`，v10 为 23 天，超出 I-64 v11 的 24 天），候选读法下回到 23 天（`D11c_1_d2final_stay_e79`）；届长恒 7 天时 21 天恰是三个届长，新头记录在 `readyAt` 当天 final，所以该配置量不出这一差别。 **建议**：(e3) 改为“`rec_x` 等于本机已提交且**已 final** 的头记录（即合约此刻会从 `crvHeadFinal` 读到的那一条）”，回落支同理取“已 final 的最新 129 席记录”；I-64 v11 与附录的界按量出值订正。三原则：① 签的仍是唯一的一条已 final 头记录，不降安全；② 无新角色；③ 让节点规则与合约读同一个点，而不是把这 2 天算进界里。
- **O9-4（I-64 v11 / I-75 的措辞偏宽；低，活性）**：“Working 在提案后回落：提案保留”只在**小届已把链轮换过 `rec_p`**（`piiiHeld` 的第二合取项）时成立。小届不轮换（被俘获的小届可以不轮换；`act[0]` 已超龄的链根本轮换不了）时提案按 30 天执行窗过期，Working 在其后才复回 129 的仍须重提、再等 21 天（`D11o_4_hold_veto1`，R9-4.4）。不涉安全；与 v10 相比不更差。**建议**（主会话定）：取 (A) 订正措辞——I-64 v11 第二句与说明 25、§11.12 写明“保留以小届已越过 `rec_p` 轮换为条件；否则按 `readyAt + 30 d` 的执行窗”；不取 (B) 把保留扩到“锚登记证明头记录为小届且新于 `rec_p`”（要在不可变合约的过期判定里加一次锚登记读与证明参数，为一个 7 周以上停摆才出现的 21 天延后加字节与读口）。三原则：(A) 不动合约、不降安全、不加角色；它如实写出边界而不是掩盖。
- **O9-5（v11 毕业交叉核对伪造位的纵深与 `gradHSeen` 写一次；低，锚登记可换部件，不阻 CRV 冻结）**：(a) 两式并用找回的是“伪造位首次出现**之前**所见不合格窗”的约束，其后装入的不合格窗不推迟翻档（R9-4.11，`Gr11o_forged_cleanG_allbad_s`），比 v9 式弱、与文稿措辞一致；所称 `W_g` 可以早到所称连续段伸出该片激活之前（轨迹里 `W_g = 2`、G = 4），锚登记若另核 `W_g ≥ 激活窗 + GRAD_RUN_WINDOWS − 1` 可挡掉这类显然为假的段。(b) `gradHSeen` 只写一次且随 `inheritBA` 继承：一条伪造毕业位的条目被装入后，`gradHSeen` 即定在它所称的 `W_g`；此后该片**真实**毕业时 PV 里的 `grad_height` 与之不等，(iii) 永不成立，该片在本实例及其继承者上再也翻不到 `Grad`（`Gr11o_ghs_poison` 可达，`traces/O9-5b_…txt`）——`G2 / liftBoot` 与兜底后的入金恢复随之卡住，直到换入一个不继承该值的锚登记。方向是 fail-closed（不放宽任何资金条件），但把“一次伪造”变成了“永久不毕业”。 两点都以“伪造 PV 被装入”（两层见证同破）为前提，文稿已声明交叉核不是对伪造 PV 的防线；交 ES-D4 定是否加 (a) 的下界核与 (b) 的处置口径。
- **O9-6（多片额度；观察）**：入金闸的 `ΣQ` 对全部未 G2 片求和，没有“按片近似”一支时，一片的入金可以吃到另一片的额度（`Q11o_no_pershard`：两片都在 `Cold`、n̂ = 10，片 1 收到 2 个单位而本片额度 1）；带上按片条件 `C_s + a ≤ Q_s` 即成立（`InvShardWithinOwnQuota`）。文稿把它写成“多片时另加按片近似，ES-D4 定细节”——它是多片下“单片敞口 ≤ 本片额度”成立的必要条件，宜在 D4-18 里写成硬约束。Phase 0 单片不受影响。
- **O9-7（锁存前的基线，预期）**：锁存前专家层被俘获而复核层缺席的窗，伪造摘要被消费（`U11o_forged_prelatch_G_absent`）= 文稿“锁存前放款安全 = v8 基线”；复核层在场时由冲突置停挡住。R10-M5 (a)(b) 两处残余按文稿保留并复现（R9-4.14）。
- **O9-8（C.6 观察项的对应）**：`t_state` 非严格时第二支的漏判时长 = 一个时间戳粒度（N9-1 / R9-4.2）；保留中 P-iii 占格期间小届不轮换的情形见 O9-4；P-iii 执行时 D2 在线的时延见 O9-3；回落支出现的条件见 N9-2。其余（`RecheckAbsent` 频率、整窗供数带宽、`bootEnd` 时差）不在模型内。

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

### R9-7 全部运行一览（由 `v11/results.log` 生成；同名运行取最后一次）

| 运行 | 模块 | 结果 | 不同状态数 | 深度 | 用时 | 追踪量 |
|---|---|---|---|---|---|---|
| `D11v_H2a_control_honest` | CoreV10D1Auth | 成立（穷尽） | 51054 | 92 | 4 s |  |
| `D11r_H2a_control_honest` | CoreV11D1Auth | 成立（穷尽） | 51054 | 92 | 5 s |  |
| `D11r_text_prem` | CoreV11D1Auth | 成立（穷尽） | 1491869 | 93 | 12 s |  |
| `D11s_13_text` | CoreV11D1Auth | 成立（穷尽） | 15008681 | 96 | 117 s | rec=23 held=2 |
| `D11_1_pgen_isolated` | CoreV11D1Auth | 成立（穷尽） | 29183526 | 101 | 357 s | npd=1 dev=23 |
| `D11_1_pgen_cancel_live` | CoreV11D1Auth | 成立（穷尽） | 60309583 | 101 | 788 s | npd=1 dev=23 |
| `D11_1_pgen_isolated_fn` | CoreV11D1Auth | 成立（穷尽） | 50389953 | 100 | 528 s | npd=1 dev=23 |
| `D11n_1_recHash_cancel_live` | CoreV11D1Auth | 违例 InvDevReach | 7889001 | 47 | 83 s |  |
| `D11n_1_recHash_advclear` | CoreV11D1Auth | 违例 InvNoAdvClear | 984 | 31 | 3 s |  |
| `D11n_1_recHash_deadsafe` | CoreV11D1Auth | 违例 InvDeadClearSafe | 1924466 | 44 | 23 s |  |
| `D11n_1_pgen_all_advclear` | CoreV11D1Auth | 违例 InvNoAdvClear | 939 | 29 | 2 s |  |
| `D11n_1_pgen_all_devreach` | CoreV11D1Auth | 违例 InvDevReach | 1940376 | 47 | 24 s |  |
| `D11n_1_noxchk_deadsafe` | CoreV11D1Auth | 违例 InvDeadClearSafe | 795154 | 45 | 12 s |  |
| `D11_2_pii2_isolated_e9` | CoreV11D1Auth | 成立（穷尽） | 13768706 | 97 | 180 s | npd=2 dev=23 |
| `D11_2_pii2_isolated_e79` | CoreV11D1Auth | **有界**（未跑完，无违例） | 129289401 | 64(progress) | 1801 s | npd=2 dev=23 |
| `D11_2_pii2_isolated_e9_never` | CoreV11D1Auth | 成立（穷尽） | 34467112 | 119 | 395 s | npd=2 dev=23 |
| `D11_2_pii2_lt_isolated_e9` | CoreV11D1Auth | 违例 InvDevProposable | 1102983 | 57 | 18 s | npd=3 dev=24 |
| `D11o_2_pii2_lt_npd` | CoreV11D1Auth | 成立（穷尽） | 15444936 | 98 | 203 s | npd=4 dev=24 |
| `D11_2_pii2_ns_le_isolated_e9` | CoreV11D1Auth | 成立（穷尽） | 17124396 | 97 | 237 s | npd=2 dev=23 |
| `D11_2_lead_strict_le_tp1` | CoreV11D1Auth | 成立（穷尽） | 682657 | 66 | 12 s |  |
| `D11_2_pii2_ns_lt_isolated_e9` | CoreV11D1Auth | 成立（穷尽） | 19940911 | 97 | 273 s | npd=4 dev=24 |
| `D11_2_lead_ns_lt_tp1` | CoreV11D1Auth | 成立（穷尽） | 946372 | 66 | 13 s |  |
| `D11x_2_lead_ns_le_tp1` | CoreV11D1Auth | 违例 InvNoFalseDev | 423 | 22 | 3 s |  |
| `D11_2_lead_strict_le_tp2` | CoreV11D1Auth | 成立（穷尽） | 592855 | 66 | 10 s |  |
| `D11_2_lead_ns_lt_tp2` | CoreV11D1Auth | 成立（穷尽） | 801145 | 63 | 13 s |  |
| `D11x_2_lead_ns_le_tp2` | CoreV11D1Auth | 违例 InvNoFalseDev | 503 | 22 | 2 s |  |
| `D11_2_lead_strict_le_tp3` | CoreV11D1Auth | 成立（穷尽） | 511005 | 63 | 10 s |  |
| `D11_2_lead_ns_lt_tp3` | CoreV11D1Auth | 成立（穷尽） | 1750733 | 64 | 19 s |  |
| `D11x_2_lead_ns_le_tp3` | CoreV11D1Auth | 违例 InvNoFalseDev | 548 | 23 | 3 s |  |
| `D11n_2_nopii2_never` | CoreV11D1Auth | 违例 PNeverProp | 31684681 | 102 | 400 s |  |
| `D11n_2_nopii2_devreach` | CoreV11D1Auth | 违例 InvDevReach | 1833387 | 63 | 27 s |  |
| `D11n_2_notime_lead` | CoreV11D1Auth | 违例 InvNoFalseDev | 227 | 20 | 2 s |  |
| `D11n_2_rev_lead` | CoreV11D1Auth | 违例 InvNoFalseDev | 219 | 20 | 2 s |  |
| `D11_2_pii2_isolated_e789` | CoreV11D1Auth | **有界**（未跑完，无违例） | 135936553 | 49(progress) | 1801 s | npd=2 dev=23 |
| `L11r_latch_base` | CoreV11Latch | 成立（穷尽） | 1502 | 11 | 3 s |  |
| `L11_latch_base` | CoreV11Latch | 成立（穷尽） | 1502 | 11 | 3 s |  |
| `L11_latch_shrink` | CoreV11Latch | 成立（穷尽） | 3165 | 11 | 6 s |  |
| `L11_latch_advE` | CoreV11Latch | 成立（穷尽） | 4858 | 11 | 4 s |  |
| `L11_latch_advE_shrink` | CoreV11Latch | 成立（穷尽） | 12458 | 11 | 14 s |  |
| `L11_latch_run3` | CoreV11Latch | 成立（穷尽） | 1834 | 12 | 4 s |  |
| `L11_R10M5a_quorum` | CoreV11Latch | 成立（穷尽） | 542 | 11 | 2 s |  |
| `L11x_R10M5a_prelatch_conflict_stop` | CoreV11Latch | 违例 ProbeNoAdvStopPreLatch | 475 | 11 | 2 s |  |
| `L11x_R10M5b_postlatch_small_block` | CoreV11Latch | 违例 ProbeNoPostLatchBlockSmall | 200 | 8 | 3 s |  |
| `L11n_floor_postlatch` | CoreV11Latch | 违例 InvPostLatchDual | 530 | 7 | 3 s |  |
| `L11n_warn_forged` | CoreV11Latch | 违例 InvForgedStops | 2 | 2 | 2 s |  |
| `L11n_v9_from_genesis` | CoreV11Latch | 违例 InvPreLatchNoBlock | 33 | 6 | 2 s |  |
| `L11n_size_only` | CoreV11Latch | 违例 InvLatchNeedsRun | 57 | 7 | 2 s |  |
| `L11_24_fill_slow` | CoreV11Latch | 成立（穷尽） | 1502 | 11 | 3 s |  |
| `U11r_dual_off` | CoreV11Dual | 成立（穷尽） | 339 | 11 | 3 s |  |
| `U11r_dual_advE` | CoreV11Dual | 成立（穷尽） | 687 | 11 | 2 s |  |
| `U11r_dual_advG` | CoreV11Dual | 成立（穷尽） | 687 | 11 | 3 s |  |
| `U11n_single_advE` | CoreV11Dual | 违例 InvDualGate | 28 | 6 | 2 s |  |
| `U11n_flags_advG` | CoreV11Dual | 违例 InvDualGate | 48 | 8 | 2 s |  |
| `U11n_repin_Eonly_frozen` | CoreV11Dual | 违例 InvNoFrozenDual | 96 | 10 | 2 s |  |
| `U11_dual_off` | CoreV11Dual | 成立（穷尽） | 921 | 11 | 5 s |  |
| `U11_dual_off_goff` | CoreV11Dual | 成立（穷尽） | 1106 | 11 | 6 s |  |
| `U11_dual_advE` | CoreV11Dual | 成立（穷尽） | 6379 | 11 | 14 s |  |
| `U11_dual_advG` | CoreV11Dual | 成立（穷尽） | 1530 | 11 | 5 s |  |
| `U11_dual_advE_latched` | CoreV11Dual | 成立（穷尽） | 1165 | 11 | 5 s |  |
| `U11_dual_advG_latched` | CoreV11Dual | 成立（穷尽） | 1165 | 11 | 4 s |  |
| `U11p_latch_reachable` | CoreV11Dual | 违例 ProbeNoLatch | 168 | 7 | 3 s |  |
| `U11o_forged_prelatch_G_absent` | CoreV11Dual | 违例 ProbeNoForgedPreLatch | 40 | 6 | 2 s |  |
| `U11o_advG_can_stop` | CoreV11Dual | 违例 ProbeNoStop | 17 | 9 | 2 s |  |
| `U11o_flags_advG_conf` | CoreV11Dual | 成立（穷尽） | 1530 | 11 | 6 s |  |
| `U11n_single_advE_latched` | CoreV11Dual | 违例 InvDualGateLatched | 48 | 6 | 2 s |  |
| `U11n_single_custody` | CoreV11Dual | 违例 InvSetCustodyG | 37 | 5 | 2 s |  |
| `U11n_conf_no_ttl` | CoreV11Dual | 违例 InvCrossConflictStopOnly | 31 | 6 | 3 s |  |
| `U11n_repin_Eonly` | CoreV11Dual | 违例 InvNoFrozenDual | 70 | 11 | 2 s |  |
| `AD11_order` | CoreV11Adv | 成立（穷尽） | 28 | 10 | 2 s |  |
| `AD11n_latest` | CoreV11Adv | 违例 InvAdvanceOrder | 23 | 8 | 2 s |  |
| `AD11n_split` | CoreV11Adv | 违例 InvAdvanceOrder | 13 | 8 | 2 s |  |
| `GS11_draw_base` | CoreV11GrSet | 成立（穷尽） | 4765 | 6 | 7 s |  |
| `GS11_draw_g3` | CoreV11GrSet | 成立（穷尽） | 2792 | 5 | 8 s |  |
| `GS11n_live` | CoreV11GrSet | 违例 InvDrawFrozen | 11 | 6 | 3 s |  |
| `GS11n_reuse` | CoreV11GrSet | 违例 InvIndexAppendOnly | 116 | 6 | 2 s |  |
| `GS11n_reuse_draw` | CoreV11GrSet | 违例 InvDrawFrozen | 127 | 6 | 3 s |  |
| `GB11_unbond43` | CoreV11GrBond | 成立（穷尽） | 25702311 | 75 | 32 s |  |
| `GB11_unbond43_nofreeze` | CoreV11GrBond | 成立（穷尽） | 25702311 | 75 | 32 s |  |
| `GB11o_unbond35_freeze` | CoreV11GrBond | 成立（穷尽） | 25702311 | 75 | 32 s |  |
| `GB11n_unbond35_nofreeze` | CoreV11GrBond | 违例 InvUnbondG | 5536999 | 42 | 10 s |  |
| `GB11n_sig_no_ttl` | CoreV11GrBond | 违例 InvUnbondG | 9562640 | 49 | 13 s |  |
| `GB11_exonerate` | CoreV11GrBond | 成立（穷尽） | 25702311 | 75 | 34 s |  |
| `GB11n_slash_first` | CoreV11GrBond | 违例 InvExonerateG | 28262 | 16 | 3 s |  |
| `GB11p_unlock` | CoreV11GrBond | 违例 ProbeNoUnlock | 7685176 | 47 | 12 s |  |
| `GB11p_slash` | CoreV11GrBond | 违例 ProbeNoSlash | 22455 | 14 | 2 s |  |
| `Q11_single` | CoreV11Quota | 成立（穷尽） | 37313 | 14 | 7 s |  |
| `Q11_single_reglie` | CoreV11Quota | 成立（穷尽） | 37313 | 14 | 7 s |  |
| `Q11_single_forgepv` | CoreV11Quota | 成立（穷尽） | 28959 | 12 | 9 s |  |
| `Q11n_lift_nocount` | CoreV11Quota | 违例 InvLiftNeedsTwo | 48 | 8 | 2 s |  |
| `Q11n_lift_nocount_cap` | CoreV11Quota | 违例 InvCapBound | 1831 | 10 | 4 s |  |
| `Q11_two_tiers` | CoreV11Quota | **有界**（未跑完，无违例） | 1849413 | 12(progress) | 421 s |  |
| `Q11_two_money` | CoreV11Quota | **有界**（未跑完，无违例） | 2402190 | 11(progress) | 421 s |  |
| `Q11p_lift` | CoreV11Quota | 违例 ProbeNoLift | 145268 | 9 | 19 s |  |
| `Q11p_newopen` | CoreV11Quota | 违例 ProbeNoNewOpen | 701655 | 11 | 116 s |  |
| `Q11p_newwait_tight` | CoreV11Quota | 违例 ProbeNewShardWaitsG1 | 628421 | 11 | 103 s |  |
| `Q11n_g2_self` | CoreV11Quota | 违例 InvG2NeedsAll | 3396 | 10 | 4 s |  |
| `Q11n_elig_always` | CoreV11Quota | 违例 InvNoColdForNewShard | 136500 | 10 | 20 s |  |
| `Q11n_tight_nof` | CoreV11Quota | 违例 InvTightenF | 2055 | 11 | 3 s |  |
| `Q11o_no_pershard` | CoreV11Quota | 违例 InvShardWithinOwnQuota | 16429 | 9 | 5 s |  |
| `Gr11r_base` | CoreV11Grad | 成立（穷尽） | 2999650 | 15 | 160 s |  |
| `Gr11_base` | CoreV11Grad | **有界**（未跑完，无违例） | 5415009 | 15(progress) | 422 s |  |
| `Gr11_newshard` | CoreV11Grad | **有界**（未跑完，无违例） | 5116064 | 15(progress) | 421 s |  |
| `Gr11p_grad` | CoreV11Grad | 违例 ProbeNoGrad | 2127 | 8 | 3 s |  |
| `Gr11_cross_segment_s` | CoreV11Grad | 成立（穷尽） | 6070693 | 12 | 205 s |  |
| `Gr11_forged_cleanG_s` | CoreV11Grad | **有界**（未跑完，无违例） | 1830809 | 10(progress) | 422 s |  |
| `Gr11_forged_seg_s` | CoreV11Grad | **有界**（未跑完，无违例） | 1841977 | 9(progress) | 421 s |  |
| `Gr11o_forged_cleanG_allbad_s` | CoreV11Grad | 违例 InvForgedFlipCleanG | 85753 | 8 | 13 s |  |
| `Gr11_forged_cleanG` | CoreV11Grad | **有界**（未跑完，无违例） | 1485451 | 10(progress) | 421 s |  |
| `Gr11n_v10_forged_cleanG` | CoreV11Grad | 违例 InvForgedFlipCleanG | 7875 | 8 | 5 s |  |
| `Gr11n_v10_forged_seg` | CoreV11Grad | 违例 InvForgedSegCovered | 27149 | 9 | 14 s |  |
| `Gr11n_v9cross_laterbad` | CoreV11Grad | 违例 InvFlipNotBlockedByLaterBad | 11197 | 9 | 3 s |  |
| `Gr11n_no3_cleanG` | CoreV11Grad | **有界**（未跑完，无违例） | 1832207 | 9(progress) | 422 s |  |
| `Gr11n_no3_seg` | CoreV11Grad | 违例 InvForgedSegCovered | 969370 | 9 | 181 s |  |
| `Gr11n_noseen_cleanG` | CoreV11Grad | **有界**（未跑完，无违例） | 1821049 | 10(progress) | 422 s |  |
| `Gr11n_noseen_seg` | CoreV11Grad | 违例 InvForgedSegCovered | 998125 | 9 | 189 s |  |
| `Gr11o_v11b_seg` | CoreV11Grad | 违例 InvForgedFlipCleanG | 75584 | 8 | 14 s |  |
| `Pn11r_pin_base` | CoreV11Pin | 成立（穷尽） | 3217 | 13 | 2 s |  |
| `Pn11_pin_base` | CoreV11Pin | 成立（穷尽） | 3217 | 13 | 2 s |  |
| `Pn11_pin_lost` | CoreV11Pin | 成立（穷尽） | 1201 | 13 | 3 s |  |
| `Pn11_pin_fin_early` | CoreV11Pin | 成立（穷尽） | 3217 | 13 | 2 s |  |
| `Pn11_pin_fin_just_after` | CoreV11Pin | 成立（穷尽） | 3217 | 13 | 3 s |  |
| `Pn11_R10L2_dealt_not_final` | CoreV11Pin | 成立（穷尽） | 12673 | 13 | 5 s |  |
| `Pn11_advmaj_successor` | CoreV11Pin | 成立（穷尽） | 12673 | 13 | 4 s |  |
| `Pn11_succ_fails_carry` | CoreV11Pin | 成立（穷尽） | 12673 | 13 | 5 s |  |
| `Pn11_deal_starts_at_abandon` | CoreV11Pin | 成立（穷尽） | 12673 | 13 | 5 s |  |
| `Pn11n_v28_R10L2` | CoreV11Pin | 违例 InvRerollUnknown | 2761 | 8 | 2 s |  |
| `Pn11n_v29carry` | CoreV11Pin | 违例 InvRerollUnknown | 2425 | 8 | 3 s |  |
| `Pn11n_v27_no_shelve` | CoreV11Pin | 违例 InvShelveBounded | 1192 | 9 | 3 s |  |
| `Pn11n_succ_final` | CoreV11Pin | 违例 InvRerollUnknown | 1209 | 9 | 2 s |  |
| `Pn11n_slash` | CoreV11Pin | 违例 InvWithholdNoSlash | 2 | 2 | 2 s |  |
| `D11_13_d212_d2open_d2cap` | CoreV11D1Auth | 成立（穷尽） | 162060 | 76 | 8 s |  |
| `D11_13_d212_honest_d2` | CoreV11D1Auth | 成立（穷尽） | 4384498 | 80 | 37 s |  |
| `D11_13_d212_d2closed_d2cap` | CoreV11D1Auth | 成立（穷尽） | 10577 | 57 | 3 s |  |
| `D11n_13_d2cap_rotate_d2open` | CoreV11D1Auth | 违例 PCF | 82 | 18 | 3 s |  |
| `D11n_13_any_honest_d2_rotate` | CoreV11D1Auth | 违例 InvForgedNeedsD2 | 77 | 17 | 2 s |  |
| `D11n_13_any_honest_d2_hardcap` | CoreV11D1Auth | 违例 InvAuthHardCap | 180 | 20 | 3 s |  |
| `D11n_13_any_honest_d2_piii` | CoreV11D1Auth | 违例 PX | 3091963 | 40 | 22 s |  |
| `D11_2b_ep_strict_le` | CoreV11D1Auth | 成立（穷尽） | 13768706 | 97 | 180 s | npd=2 dev=23 |
| `D11n_2b_ep_strict_le_tight` | CoreV11D1Auth | 违例 PEp0 | 286 | 27 | 3 s |  |
| `D11_2b_ep_strict_lt` | CoreV11D1Auth | 成立（穷尽） | 15444936 | 98 | 209 s | npd=4 dev=24 |
| `D11n_2b_ep_strict_lt_tight` | CoreV11D1Auth | 违例 PEp1 | 278 | 26 | 3 s |  |
| `D11_2b_ep_ns_lt` | CoreV11D1Auth | 成立（穷尽） | 19940911 | 97 | 273 s | npd=4 dev=24 |
| `D11o_2b_ep_ns_lt_p2` | CoreV11D1Auth | 成立（穷尽） | 19940911 | 97 | 278 s |  |
| `D11o_2b_ns_lt_devb28` | CoreV11D1Auth | 成立（穷尽） | 19940911 | 97 | 266 s |  |
| `D11_2b_ns_lt_e79` | CoreV11D1Auth | **有界**（未跑完，无违例） | 64235797 | 53(progress) | 902 s | npd=4 dev=24 |
| `D11_2b_ns_lt_cancel_live` | CoreV11D1Auth | **有界**（未跑完，无违例） | 62116405 | 85(progress) | 902 s | npd=2 dev=24 |
| `C11n_vo5_dev_noguard` | CoreV11VetoCap | 违例 InvVoRot | 2455 | 9 | 2 s |  |
| `C11n_vo5_dev_noguard_lag6` | CoreV11VetoCap | 违例 InvVoRot | 921352 | 29 | 8 s |  |
| `C11_vo5_dev` | CoreV11VetoCap | **有界**（未跑完，无违例） | 394089480 | 72(progress) | 1802 s | rotwait=7 rotage=30 leftdev=2 left=2 |
| `C11_vo5_dev_lag6` | CoreV11VetoCap | 成立（穷尽） | 199631236 | 149 | 979 s | rotwait=2 rotage=9 leftdev=2 |
| `C11_vo5_dev_lag20` | CoreV11VetoCap | 成立（穷尽） | 373819590 | 135 | 1778 s | rotwait=7 rotage=23 leftdev=2 |
| `C11o_vo5_dev_invvo_all` | CoreV11VetoCap | 违例 InvVo | 18357343 | 30 | 62 s |  |
| `C11o_vo5_dev_p2_entry` | CoreV11VetoCap | 违例 InvVoDev | 18392471 | 29 | 59 s |  |
| `C11o_vo5_dev_rotnoage` | CoreV11VetoCap | 违例 InvRotNoAge | 5147758 | 21 | 20 s |  |
| `C11o_vo5_dev_rotnoage_lag19` | CoreV11VetoCap | **有界**（未跑完，无违例） | 119406366 | 62(progress) | 554 s | rotwait=7 rotage=23 leftdev=2 |
| `C11_vo5_xsel_guard_idle` | CoreV11VetoCap | 成立（穷尽） | 60889968 | 113 | 266 s |  |
| `C11n_vo5_xsel_norecheck_guard` | CoreV11VetoCap | 违例 PIdle | 689 | 7 | 2 s |  |
| `C11n_vo5_xsel_norecheck` | CoreV11VetoCap | 违例 InvVo | 1602 | 8 | 2 s |  |
| `C11n_vo5_recover2` | CoreV11VetoCap | 违例 InvVo | 1928 | 9 | 3 s |  |
| `C11n_vo5_reguard_devexec` | CoreV11VetoCap | 违例 InvDevExec | 16248638 | 29 | 53 s |  |
| `C11o_vo5_reguard_blk` | CoreV11VetoCap | **有界**（未跑完，无违例） | 152503775 | 52(progress) | 583 s | devblk=2 |
| `C11r_vo5_xsel` | CoreV11VetoCap | 成立（穷尽） | 60889968 | 113 | 239 s |  |
| `D11n_3_noxhead_pick_oldest` | CoreV11D1Auth | 违例 PM1 | 1572 | 52 | 2 s |  |
| `D11n_3_nod2x_not_the_signed_record` | CoreV11D1Auth | 违例 PD2 | 1609 | 51 | 3 s |  |
| `D11n_3_anysig_fallback` | CoreV11D1Auth | 违例 PC1f | 2341 | 41 | 3 s |  |
| `D11_3_xhead_mono` | CoreV11D1Auth | 成立（穷尽） | 10117 | 92 | 3 s | rec=23 hage=2 |
| `D11_3_xhead_veto1_lat0_mono` | CoreV11D1Auth | 成立（穷尽） | 6198628 | 108 | 65 s | rec=26 hage=5 |
| `D11_3_xhead_veto1_lat1_mono` | CoreV11D1Auth | 成立（穷尽） | 6251208 | 108 | 64 s | rec=27 hage=6 |
| `D11_3_xhead_veto2_lat0_mono` | CoreV11D1Auth | 成立（穷尽） | 15826287 | 110 | 160 s | rec=30 hage=6 |
| `D11_3_xhead_veto2_lat1_mono` | CoreV11D1Auth | 成立（穷尽） | 19706834 | 110 | 184 s | rec=31 hage=6 |
| `D11_3_xhead_veto3_lat0_mono` | CoreV11D1Auth | 成立（穷尽） | 25939577 | 112 | 237 s | rec=33 hage=6 |
| `D11_3_xhead_veto3_lat1_mono` | CoreV11D1Auth | 成立（穷尽） | 33483400 | 112 | 318 s | rec=37 hage=6 |
| `D11_3_xhead_fallback` | CoreV11D1Auth | 成立（穷尽） | 208602 | 95 | 7 s | rec=23 |
| `D11x_3_fallback_pc1f_text` | CoreV11D1Auth | 违例 PC1f | 2589 | 43 | 3 s |  |
| `D11o_3_fallback_pc1f_noreuse` | CoreV11D1Auth | 成立（穷尽） | 192129 | 95 | 7 s |  |
| `D11o_3_fallback_noreuse_reach` | CoreV11D1Auth | 成立（穷尽） | 185386 | 95 | 7 s | rec=23 held=2 |
| `D11n_4_nohold_witok` | CoreV11D1Auth | 违例 InvRecoverReachHeld | 103253 | 81 | 5 s |  |
| `D11n_4_nohold_lit` | CoreV11D1Auth | 违例 InvRecoverReachHeld | 3374208 | 78 | 27 s |  |
| `D11n_4_hold_void` | CoreV11D1Auth | 违例 InvRecoverReachHeld | 45239 | 45 | 5 s |  |
| `D11n_4_pi_disp_held` | CoreV11D1Auth | 违例 InvRecoverReachHeld | 271516 | 58 | 6 s |  |
| `D11n_4_nohold_i64lit` | CoreV11D1Auth | 违例 InvRecoverReach | 30637 | 44 | 4 s |  |
| `D11_4_hold_forged_small_witok` | CoreV11D1Auth | 成立（穷尽） | 1012827 | 126 | 14 s | held=2 |
| `D11_4_hold_forged_small` | CoreV11D1Auth | 成立（穷尽） | 15679171 | 96 | 127 s | held=2 |
| `D11_4_hold_cell_text_lit` | CoreV11D1Auth | 成立（穷尽） | 15679171 | 96 | 118 s | held=2 |
| `D11_4_hold_stay_23d` | CoreV11D1Auth | 成立（穷尽） | 15008681 | 96 | 117 s | rec=23 held=2 |
| `D11o_4_hold_veto1` | CoreV11D1Auth | 违例 InvRecoverReachHeld | 1607801 | 84 | 19 s | held=6 |
| `D11_4_heldwitness_cap129` | CoreV11D1Auth | 成立（穷尽） | 628533 | 95 | 11 s |  |
| `D11n_6_ovh_bound49` | CoreV11D1Auth | 违例 P49 | 569493 | 67 | 9 s |  |
| `D11n_6_varB_ovhF` | CoreV11D1Auth | 违例 PF0 | 182 | 12 | 2 s |  |
| `D11n_6_alive_relaxed` | CoreV11D1Auth | 违例 PA25 | 34078 | 42 | 5 s |  |
| `D11n_6_noapx_outage` | CoreV11D1Auth | 违例 InvOutageWindow | 261 | 30 | 2 s |  |
| `D11p_6_apx51_reachable` | CoreV11D1Auth | 违例 ProbeNoApx51 | 12805 | 52 | 4 s |  |
| `D11_6_ovh_cap` | CoreV11D1Auth | 成立（穷尽） | 3471661 | 96 | 34 s | ovhc=50 ovha=25 ovh=50 |
| `D11_6_ovh_nocoop` | CoreV11D1Auth | 成立（穷尽） | 3471661 | 96 | 34 s | ovhc=50 ovha=25 ovh=50 |
| `D11_6_ovh_coop` | CoreV11D1Auth | 成立（穷尽） | 3531 | 98 | 3 s | ovhc=8 |
| `D11_6_ovh_cap_exit` | CoreV11D1Auth | 成立（穷尽） | 160113918 | 84 | 1533 s | ovhc=50 ovha=25 ovh=50 |
| `D11_6_regout_window` | CoreV11D1Auth | 成立（穷尽） | 244282 | 83 | 9 s |  |
| `D11_6_ovh_grad_cap` | CoreV11D1Auth | 成立（穷尽） | 41912305 | 97 | 351 s | ovhc=50 ovha=25 ovh=50 |
| `D11n_7_v9order_e79_isolated` | CoreV11D1Auth | 违例 InvReanchorNotBlockedByK | 1607865 | 44 | 21 s |  |
| `D11n_7_v10text_devreach` | CoreV11D1Auth | 违例 InvDevReach | 9594768 | 48 | 99 s |  |
| `D11_7_cap129_small_stay` | CoreV11D1Auth | 成立（穷尽） | 620798 | 96 | 10 s | rec=23 |
| `D11_7_dev_e7_isolated` | CoreV11D1Auth | 违例 InvReanchorNotBlockedByK | 588147 | 45 | 11 s | npd=1 dev=23 |
| `D11_7_dev_e7` | CoreV11D1Auth | 违例 InvReanchorNotBlockedByK | 659765 | 46 | 13 s | npd=1 dev=23 |
| `D11_7_dev_e7_fn` | CoreV11D1Auth | 违例 InvReanchorNotBlockedByK | 648705 | 44 | 10 s | npd=1 dev=23 |
| `D11_7_dev_e79` | CoreV11D1Auth | 违例 InvReanchorNotBlockedByK | 8975603 | 46 | 103 s | npd=1 dev=23 |
| `D11_7_dev_e789` | CoreV11D1Auth | **有界**（未跑完，无违例） | 140037948 | 49(progress) | 1801 s | npd=2 dev=23 |
| `D11n_9_dead_now` | CoreV11D1Auth | 违例 InvNoResurrect | 60880 | 45 | 5 s |  |
| `D11n_9_dead_now_safe` | CoreV11D1Auth | 违例 InvDeadClearSafe | 66482 | 46 | 5 s |  |
| `D11n_9_nodead_fixedrec` | CoreV11D1Auth | 违例 InvRecoverReach | 249359 | 58 | 6 s |  |
| `D11_9_cell_ownrec` | CoreV11D1Auth | 成立（穷尽） | 15008681 | 96 | 110 s |  |
| `D11_9_cell_ownrec_cap` | CoreV11D1Auth | 成立（穷尽） | 15008681 | 96 | 111 s |  |
| `D11_9_pii_then_piii` | CoreV11D1Auth | 成立（穷尽） | 48068138 | 92 | 548 s | npd=1 dev=23 |
| `D11_7b_dev_e7_isolated` | CoreV11D1Auth | 成立（穷尽） | 18134266 | 98 | 215 s | npd=1 dev=23 |
| `D11_7b_dev_e7` | CoreV11D1Auth | 成立（穷尽） | 42209876 | 100 | 541 s | npd=1 dev=23 |
| `D11_7b_dev_e7_fn` | CoreV11D1Auth | 成立（穷尽） | 77685392 | 100 | 843 s | npd=1 dev=23 |
| `D11_7b_dev_e79` | CoreV11D1Auth | **有界**（未跑完，无违例） | 86461085 | 59(progress) | 1202 s | npd=2 dev=23 |
| `D11_2c_ns_lt_cancel_live` | CoreV11D1Auth | 成立（穷尽） | 84193929 | 99 | 1192 s | npd=2 dev=24 |
| `Gr11o_ghs_poison` | CoreV11Grad | 违例 PPoison | 20132 | 7 | 6 s |  |
| `D11o_3_veto2_lat0_bound23` | CoreV11D1Auth | 违例 PB23 | 250980 | 50 | 7 s |  |
| `D11c_3_d2final_veto2_lat0_mono` | CoreV11D1Auth | 成立（穷尽） | 15887418 | 110 | 147 s | rec=29 hage=8 |
| `D11c_3_d2final_veto3_lat0_mono` | CoreV11D1Auth | 成立（穷尽） | 26221318 | 112 | 233 s | rec=32 hage=8 |
| `D11c_3_d2final_veto3_lat1_mono` | CoreV11D1Auth | 成立（穷尽） | 33763871 | 112 | 321 s | rec=35 hage=8 |
| `D11c_3_d2final_veto2_lat0_bound23` | CoreV11D1Auth | 成立（穷尽） | 15887418 | 110 | 149 s |  |
| `D11c_3_d2final_fallback` | CoreV11D1Auth | Error: The invariant PD2 specified in the configuration file | - | (progress) | 0 s |  |
| `Q11b_two_tiers` | CoreV11Quota | 成立（穷尽） | 682404 | 11 | 165 s |  |
| `Q11b_two_money` | CoreV11Quota | **有界**（未跑完，无违例） | 2447088 | 14(progress) | 601 s |  |
| `Q11c_two_money` | CoreV11Quota | 成立（穷尽） | 2893080 | 16 | 399 s |  |
| `Q11c_two_exit` | CoreV11Quota | 成立（穷尽） | 11841564 | 22 | 532 s |  |
| `Q11c_two_reglie` | CoreV11Quota | 成立（穷尽） | 8133481 | 20 | 1156 s |  |
| `Q11c_two_forgepv` | CoreV11Quota | 成立（穷尽） | 1843603 | 19 | 707 s |  |
| `Q11c_two_backstop` | CoreV11Quota | 成立（穷尽） | 1893649 | 20 | 300 s |  |
| `Q11cp_bal_after_lift` | CoreV11Quota | 违例 ProbeBalLe5 | 1378675 | 12 | 184 s |  |
| `Q11co_reglie_lifts_without_g2` | CoreV11Quota | 违例 ProbeNoLift | 98 | 5 | 2 s |  |
| `Q11_t8_fastchain` | CoreV11Quota | 成立（穷尽） | 149335 | 14 | 25 s |  |
| `Q11_t8_k7m10_n2` | CoreV11Quota | 成立（穷尽） | 32546 | 18 | 6 s |  |
| `Q11_t8_k5m7_n3` | CoreV11Quota | 成立（穷尽） | 212786 | 16 | 14 s |  |
| `D11x_12_h28_e35_a` | CoreV10D1Auth | 成立（穷尽） | 1730776 | 81 | 16 s |  |
| `D11x_12_h35_e35_b` | CoreV10D1Auth | 成立（穷尽） | 171128 | 79 | 7 s |  |
| `D11x_12_h28_e56_cap` | CoreV10D1Auth | 成立（穷尽） | 376980 | 80 | 9 s |  |
| `D11x_13_text` | CoreV10D1Auth | 成立（穷尽） | 2580887 | 95 | 22 s | rec=23 |
| `D11x_14_ovh_cap` | CoreV10D1Auth | 成立（穷尽） | 2692318 | 97 | 24 s | ovhc=25 ovh=25 |
| `D11y_12_h28_e35_a` | CoreV11D1Auth | 成立（穷尽） | 1730776 | 81 | 17 s |  |
| `D11y_12_h35_e35_b` | CoreV11D1Auth | 成立（穷尽） | 171128 | 79 | 8 s |  |
| `D11y_12_h28_e56_cap` | CoreV11D1Auth | 成立（穷尽） | 376980 | 80 | 9 s |  |
| `D11y_13_text` | CoreV11D1Auth | 成立（穷尽） | 2580887 | 95 | 25 s | rec=23 |
| `D11y_14_ovh_cap` | CoreV11D1Auth | 成立（穷尽） | 2692318 | 97 | 27 s | ovhc=25 ovh=25 |
| `D11a_1_stay_witok` | CoreV11D1Auth | 成立（穷尽） | 970743 | 126 | 14 s | rec=23 |
| `D11a_1_stay` | CoreV11D1Auth | 成立（穷尽） | 15008681 | 96 | 114 s | rec=23 |
| `D11a_1_stay_e79` | CoreV11D1Auth | 成立（穷尽） | 4149074 | 80 | 38 s | rec=25 |
| `D11a_2_forged129_sunset` | CoreV11D1Auth | 成立（穷尽） | 100258 | 95 | 6 s |  |
| `D11a_2_forged129_grad` | CoreV11D1Auth | 成立（穷尽） | 43598037 | 97 | 343 s |  |
| `D11a_3_forgedboot_sunh` | CoreV11D1Auth | 成立（穷尽） | 2123727 | 96 | 23 s | ovhc=44 ovh=44 |
| `D11a_3_forgedboot` | CoreV11D1Auth | 成立（穷尽） | 43598037 | 97 | 376 s | ovhc=50 ovh=50 |
| `D11a_6_cell_witok` | CoreV11D1Auth | 成立（穷尽） | 970743 | 127 | 14 s | rec=23 |
| `D11a_6_cell_text` | CoreV11D1Auth | 成立（穷尽） | 15008681 | 96 | 110 s | rec=23 |
| `D11a_6_cell_mono` | CoreV11D1Auth | 成立（穷尽） | 672864 | 91 | 12 s | rec=23 |
| `D11a_11b_d2open_nofoundation` | CoreV11D1Auth | 成立（穷尽） | 1887339 | 56 | 17 s |  |
| `D11a_11b_d2closed_d2cap` | CoreV11D1Auth | 成立（穷尽） | 5404531 | 58 | 50 s |  |
| `D11a_11_d2closed_twodomain` | CoreV11D1Auth | 成立（穷尽） | 15008681 | 96 | 124 s |  |
| `D11a_12_h28_e35_a` | CoreV11D1Auth | 成立（穷尽） | 2349561 | 82 | 22 s |  |
| `D11a_12_h35_e35_b` | CoreV11D1Auth | 成立（穷尽） | 166171 | 80 | 7 s |  |
| `D11a_12_h42_e35_a` | CoreV11D1Auth | 成立（穷尽） | 395786 | 80 | 9 s |  |
| `D11a_12_h28_e56_cap` | CoreV11D1Auth | 成立（穷尽） | 645985 | 81 | 11 s |  |
| `D11a_12_h35_e35_grad_cap` | CoreV11D1Auth | 成立（穷尽） | 8472431 | 82 | 72 s |  |
| `D11a_12_h35_e35_grad_b` | CoreV11D1Auth | 成立（穷尽） | 33767432 | 82 | 270 s |  |
| `D11a_13_text` | CoreV11D1Auth | 成立（穷尽） | 15008681 | 96 | 116 s | rec=23 |
| `D11a_13_exit` | CoreV11D1Auth | 成立（穷尽） | 417203 | 95 | 10 s | rec=23 |
| `D11a_13_cap` | CoreV11D1Auth | 成立（穷尽） | 15008681 | 96 | 114 s | rec=23 |
| `D11a_13_coop_fast` | CoreV11D1Auth | 成立（穷尽） | 5298 | 98 | 3 s |  |
| `D11a_13_regbug_d2honest` | CoreV11D1Auth | 成立（穷尽） | 15008681 | 96 | 117 s |  |
| `D11a_13_text_e79` | CoreV11D1Auth | **有界**（未跑完，无违例） | 117433530 | 71(progress) | 901 s | rec=25 |
| `D11an_1_v9rotate_witok` | CoreV11D1Auth | 违例 InvRecoverReach | 21236 | 44 | 4 s |  |
| `D11an_1_v9rotate_forged` | CoreV11D1Auth | 违例 InvNoForgedRecord | 33 | 13 | 3 s |  |
| `D11an_2_v9rotate_sunset` | CoreV11D1Auth | 违例 InvAuthHardCap | 12449 | 38 | 4 s |  |
| `D11an_3_v9rotate_forgedboot` | CoreV11D1Auth | 违例 PB | 204 | 11 | 2 s |  |
| `D11an_6_nodisp_mono` | CoreV11D1Auth | 违例 InvRecoverReach | 63336 | 56 | 5 s |  |
| `D11an_6_pi_displaces` | CoreV11D1Auth | 违例 InvRecoverReach | 17806 | 44 | 3 s |  |
| `D11an_11_nod2w_foundation` | CoreV11D1Auth | 违例 InvRecoverNoFoundation | 455 | 19 | 3 s |  |
| `D11an_12_nodl` | CoreV11D1Auth | 违例 InvAuthBound | 33 | 14 | 3 s |  |
| `D11an_12_nolatch` | CoreV11D1Auth | 违例 InvNoReEnable | 16824 | 40 | 4 s |  |
| `D11an_13_rec_nod2` | CoreV11D1Auth | 违例 InvRecoverTwoDomain | 150539 | 38 | 6 s |  |
| `D11an_13_rec_noself` | CoreV11D1Auth | 违例 InvRecoverTwoDomain | 50736 | 40 | 4 s |  |
| `D11an_13_rule4` | CoreV11D1Auth | 违例 InvRecoverReach | 53262 | 41 | 5 s |  |
| `D11an_13_rec_matured` | CoreV11D1Auth | 违例 InvRecoverReach | 22276 | 41 | 3 s |  |
| `D11an_13_rec_displace_inwindow` | CoreV11D1Auth | 违例 InvRecoverNoDisplace | 1981 | 40 | 3 s |  |
| `Gr11b_base` | CoreV11Grad | **有界**（未跑完，无违例） | 10309462 | 15(progress) | 902 s |  |
| `Gr11b_newshard` | CoreV11Grad | 成立（穷尽） | 9155312 | 15 | 793 s |  |
| `Gr11b_forged_t9` | CoreV11Grad | Error: TLC threw an unexpected exception. | 1 | 1(trace) | 3 s |  |
| `D11c_3_d2final_fallback2` | CoreV11D1Auth | 成立（穷尽） | 208602 | 95 | 7 s | rec=23 |
| `D11c_3_d2final_pc1f_noreuse` | CoreV11D1Auth | 成立（穷尽） | 192129 | 96 | 7 s |  |
| `D11c_4_d2final_hold` | CoreV11D1Auth | 成立（穷尽） | 15679171 | 96 | 127 s | held=2 |
| `D11c_1_d2final_stay_e79` | CoreV11D1Auth | 成立（穷尽） | 4203826 | 81 | 38 s | rec=23 |
| `Gr11c_base_t12` | CoreV11Grad | 成立（穷尽） | 2834949 | 13 | 199 s |  |
| `Gr11c_newshard_t12` | CoreV11Grad | 成立（穷尽） | 2290754 | 13 | 166 s |  |
| `Gr11c_forged_t9` | CoreV11Grad | **有界**（未跑完，无违例） | 4760370 | 10(progress) | 1201 s |  |
| `Gr11c_forged_t8` | CoreV11Grad | **有界**（未跑完，无违例） | 4628957 | 9(progress) | 1201 s |  |
| `Gr11c_forged_t8_nohalt` | CoreV11Grad | **有界**（未跑完，无违例） | 1692254 | 9(progress) | 360 s |  |
| `Gr11c_forged_t7` | CoreV11Grad | **有界**（未跑完，无违例） | 1827354 | 8(progress) | 385 s |  |
| `Gr11c_forged_t6` | CoreV11Grad | 成立（穷尽） | 1123776 | 7 | 248 s |  |
| `Gr11cn_noseen_seg_t6` | CoreV11Grad | 违例 InvForgedSegCovered | 425471 | 7 | 70 s |  |
| `Gr11cn_no3_seg_t6` | CoreV11Grad | 违例 InvForgedSegCovered | 425486 | 7 | 71 s |  |

`results.log` 的 `NOTE` 行（清单替换、按 PID 停止的运行、模块改动）：

- `00:20:55 NOTE lists/00_smoke.sh finished`
- `11:40:04 NOTE W108r resume: master queue 01b,02,03,04 started`
- `11:59:50 NOTE W108r queued lists 06_c2, 07_c2_grad_pin, 08_c1_reg behind the running list (runlist.sh / .qlock); new modules CoreV11Latch, CoreV11Dual, CoreV11Adv, CoreV11GrSet, CoreV11GrBond, CoreV11Quota`
- `12:23:17 NOTE lists/01b_c1_pii_resume.sh finished`
- `12:47:46 NOTE lists/06_c2.sh finished`
- `12:51:18 NOTE W108r: the waiting runlist processes of lists 08 and 09 (not started) were stopped by PID and re-queued behind the resume master: order is now 07, 02, 03, 04, 09, 08`
- `14:42:23 NOTE lists/07_c2_grad_pin.sh finished`
- `14:42:47 NOTE W108r: lists/10_tail_master.sh (still waiting, nothing started) stopped by PID and replaced by lists/13_tail_master.sh (12, 09, 08 after the resume master); lists/11 waits on the queue lock`
- `16:10:11 NOTE W108r: C11o_vo5_dev_rotnoage_lag19 stopped by PID (java 2968780) after about 9 min: redundant, C11_vo5_dev_lag20 (exhaustive) already measured NEWROTAGE = 23 <= 26 for written values of age <= 20 d; its line is a bounded result`
- `16:25:21 NOTE W108r: C11o_vo5_reguard_blk stopped by PID (java 3113951) after about 10 min: observation on a rule the draft does NOT adopt (ReGuard); the negative control C11n_vo5_reguard_devexec already shows it; its line is a bounded result`
- `16:25:35 NOTE W108r: lists/11_grad_b.sh (waiting on the queue lock, nothing started) stopped by PID and replaced by lists/11b_grad.sh (900 s, without the t10 instance), which runs last (lists/14_tail2.sh)`
- `16:29:18 NOTE lists/02_c1_vo.sh finished`
- `16:54:35 NOTE lists/03_c1_piii.sh finished`
- `16:58:20 NOTE W108r: CoreV11D1Auth.tla edited while lists/04 runs (modules are copied at the start of each run): one new Mode value d2_final (candidate for O9-3, not the text) in the definition D2Loc; without that Mode value the definition is unchanged`
- `17:30:41 NOTE W108r: CoreV11D1Auth.tla ghost xblk corrected at 17:30:41 (a P-ii with pgc = TRUE, i.e. dead by the v11 test, is excluded): D11_7_dev_e7_isolated (17:29) violated InvReanchorNotBlockedByK only because the round-8 ghost counted a dead P-ii as blocked by the order test; runs started before this time with that invariant are void and repeated in lists/17`
- `18:15:17 NOTE lists/04_c1_rest.sh finished`
- `18:15:17 NOTE lists/05_master_resume.sh finished`
- `19:01:59 NOTE lists/17_c1_7_again.sh finished`
- `19:21:57 NOTE lists/12_addons.sh finished`
- `19:36:14 NOTE lists/15_addons2.sh finished`
- `19:54:16 NOTE W108r: lists/09_c2_quota_b.sh stopped by PID during Q11b_two_money_a1 (list script, its gen11 / run11 and java 9562): the two-shard ledger runs do not finish at this size (Q11b_two_money: bounded at 600 s); lists/09c_c2_quota.sh (n in {10, 262}, 1200 s) replaces the rest; Q11b_two_money_a1 has no result line`
- `20:49:39 NOTE lists/09c_c2_quota.sh finished`
- `21:41:30 NOTE lists/08_c1_reg.sh finished`
- `21:41:30 NOTE lists/13_tail_master.sh finished`
- `22:09:48 NOTE lists/11b_grad.sh finished`
- `22:09:48 NOTE lists/14_tail2.sh finished`
- `22:10:03 NOTE W108r: Gr11b_forged_t9 (lists/11b) is void: the unquoted NSet={9,262} was brace-expanded, TLC stopped on NSet = 262; lists/25 repeats it as Gr11c_forged_t9.  lists/15 D11c_3_d2final_fallback is void (PD2 undefined in that call); lists/19 repeats it`
- `22:12:09 NOTE lists/19_last.sh finished`
- `22:12:47 NOTE lists/21_last2.sh finished`
- `22:18:53 NOTE lists/23_grad_c.sh finished`
- `22:38:55 NOTE lists/25_grad_d.sh finished`
- `22:58:56 NOTE lists/27_grad_e.sh finished`
- `23:04:59 NOTE W108r: Gr11c_forged_t8_nohalt stopped by PID (java 385960) after about 6 min (as large as the 8-window run with halts, which did not finish in 1200 s); bounded line; Gr11c_forged_t7 / _t6 follow`
- `23:11:22 NOTE lists/29_grad_f.sh finished`
- `23:11:25 NOTE W108r: Gr11c_forged_t7 stopped by PID (java 397643) after about 7 min: with ForgePV a state has several hundred successors (about 70 000 states expanded a minute), 7 windows do not fit in 1200 s either; bounded line; the 6-window instance follows (lists/31)`
- `23:17:51 NOTE lists/31_grad_g.sh finished`
- `23:18:14 NOTE W108r: all lists finished; README section rebuilt (build_readme11.py)`

附录 C.5 数值复算（`stats10.py` 原样重跑 / `stats11.out`）：

```
#48 GR_LATCH_N = 563 (text 563); first n in 27..1024 with block <= 1e-6: 553 (text 553)
#48 n = 553..564: 553:1.000e-06 554:1.208e-06 555:9.584e-07 556:1.158e-06 557:9.185e-07 558:1.110e-06 559:8.803e-07 560:1.063e-06 561:8.437e-07 562:1.019e-06 563:8.086e-07 564:9.767e-07
#48 n = 600 / 700 / 1024: 4.55e-07 / 5.49e-08 / 6.15e-11   (text 4.55e-7 / 5.49e-8 / 6.15e-11)
#45 block, independent absence 35% / 40% / 1/3+10%: 5.73e-23 / 6.15e-11 / 1.04e-05  (text 5.73e-23 / 6.15e-11 / 1.04e-5)
#45 block, deterministic offline 30%+5% / 30%+10% / 1/3+10%: 6.13e-24 / 8.31e-12 / 5.61e-06  (text 6.13e-24 / 8.31e-12 / 5.61e-6)
#45 forge 30% / 1/3 / 40%: 3.16e-41 / 1.59e-28 / 4.06e-11  (text 3.16e-41 / 1.59e-28 / 4.06e-11)
#45 same criterion under the deterministic-offline convention: n0 = 523 (text 523)
#49 windows 24 -> 563 at max(1, ceil(N/16)) per window: 48 (CORE text "about 52", joint review v10 R10-L1: 48); + GR_KEY_MIN_AGE 7 = 55
R10-M5(a): smallest x with x >= T*(24 + x): 49 n = 73 T* = 49 ; windows 24 -> 73 : 16 (+ 7 key age = 23 )
R10-M5(b): honest universe 24: 12 abstaining identities block (n = 36, T* = 25)
R10-M5(b): honest universe 59: 30 abstaining identities block (n = 89, T* = 60)
R10-M5(b): honest universe 100: 72 abstaining identities block (n = 172, T* = 101)
#50 recovery: proposal at record age 2..3 d (final after T_PEND 2 d, RECOVER_PROPOSE_AGE_MAX 3 d) + 21 d = t0 + 23..24 d; Working stays 129: newest final 129 record has age <= 7 + 2 = 9 d (epoch 7 d; <= 11 d with 9-day epochs) << 25 d; expiry readyAt + 30 d => up to 10 voided vetoes of 72 h each fit before expiry
R10-M1: at readyAt rec_p has age 23..24 d; final 129 records not older than it: ages [24, 17, 10, 3] (the newest is final only if age >= 2) -> up to 4 candidates; remaining epoch age 26 - age: [2, 9, 16, 23]
R10-M1: adversary share 1/5: P[>= 31 of 129 seats] = 0.151, best of 4 independent epochs = 0.479
R10-M1: adversary share 3/10: P[>= 31 of 129 seats] = 0.945, best of 4 independent epochs = 1.000
#51 beacon: TB_PIN_SHARE_DUE 14400 blocks = 1 window, TB_PIN_SHELVE_MAX 100800 blocks = 7 windows; m re-rolls of one reader take >= 7 m windows; with TB_PIN_MAX_OUTSTANDING 8 the limit does not shorten it (an abandoned pin + its successor count as one)
```

---

## 第十轮（v12）：ES-D11-CORE v12 的 TLA+ 复验

> 任务：T4 形式化验证第十轮（W-TLA10）· 2026-11-30 · 只写 `〈模型目录〉/v12/**` 与本 README 末尾的本节（追加前 936 562 字节的 SHA-256 `7af1c9e2…2822` 在追加前后核对相同，见 `v12/README_before_round10.sha / .size`）；未改设计稿、未改仓库、未派子代理；未读联合复审 v12（复审独立）。
> 对象：`〈内部文稿 es-d11-core-v12〉`（附录 C、D；§4.5.3 / §4.5.4 与说明 23–27 v12；§4.6.3 v12；§4.6.6 §7.2 v12；§4.6.7.7 v12；§5.2 / §5.7 I-15、I-16、I-74、I-75、I-79；§9.2 D2-14 / D2-15），配套 `〈内部文稿 es-d3-v14〉`（GBC-29 v14、检查点前置第 12 项）、`〈源机器数据盘〉/niumeta-seed-beacon-spec-v2.10.md`（§4.6、§8.5 第 11 条）、`〈源机器数据盘〉/niumeta-guardian-recheck-design.md` §9.4（第二人复核用）。
> 全部数字取自 `v12/results.log` 与 `v12/runs/<名称>/tlc.log`；反例在 `v12/traces/`；全部运行一览在 R10-7。前九轮各节原样保留。运行条件：**只在源机器、全程串行、任一时刻一个 JVM**；常规 8 线程、堆 6 GiB + 堆外 6 GiB，源机器无重编译时放宽到 16 线程（逐次记 `NOTE`）；单次上限 420–3 600 s；操作记录见 R10-6。

### R10-0 结论

**C.1 冻结前必须项（10 项，阻不可变 CRV 冻结）**

| # | 项 | 状态 | 说明 |
|---|---|---|---|
| 1 | P-ii 第二支 `<` 在非严格块头时间下 | **(a)(c) 闭合；(b) 有界**（{7, 9} 在“Working 单调”前提下穷尽，{7, 8, 9} 只有界） | 诚实链从不被判背离：目标为诚实 D2 链（n = 24）、被俘获的 D1 自定块头时间（同时间戳串 0–3 个粒度）并联署一切，至 9 452 万个状态穷尽；`≤` 下违例且那份 P-ii 到期执行（负控）。真实届长 {7, 9}：加“Working 单调”前提穷尽（至第 84 天 1.46 亿；非隔离至第 63 天 6 244 万），不加前提 3 600 s、2.12 亿未完；{7, 8, 9}：D1 链 9 922 万未完（D2 链 {7, 8, 9} 穷尽）。按前缀分情形无效（O10-7） |
| 2 | I-74 按每次背离计 | **闭合** | `PEp2` 在严格 / 非严格、`<` 下穷尽成立，紧一天违例；总时长量出 47 天（界 50） |
| 3 | `provGen` 的角色条件 + 小届跳板落回 | **闭合**（恒 7 天的跳板穷尽；{7, 9} 的跳板有界） | D2 链 {7}、{9}、{7, 9}、{7, 8, 9} 全部穷尽；去角色条件 ⇒ 被俘获 D2 纯签名轮换一次清掉 P-ii（负控）；跳板落回可达、落点届诚实时不再起一次 |
| 4 | `piiiHeld` v12 式 | **两合取项各自有效、`InvHeldWitness`（字面）与 `vetoTab` ≤ 6 闭合；“缺口 ≤ 17 天”按附录式不闭合（N10-1）** | 去“未超龄”项缺口随时域增长、去 `authGen` 项伪造小届被判保留（负控）；v12 文稿下 P-iii 顶替临到期的 P-i，无刹车量出 36 天（带一次被作废否决 85 天）；候选节点规则 `NoDispPi` 下 18 天穷尽成立。`InvRecoverReachHeld` 须带“链未超龄”前提（带前提穷尽成立） |
| 5 | P-iii 执行在 v12 节点规则下 | **闭合** | `PC1`、`PC1f`、`PM1h`、`PD2` 成立；恢复时刻 23 / 26 / 27 / 29 / 31 / 32 / 35 天，与附录式逐值相同（非严格块头时间 + 1 个粒度）；{7, 9} 23 天；三个负控查出；(e5) 是回落支唯一性的必要条件（O10-2） |
| 6 | R11-H1 (b)：B 模型 + I-79；R11-M4 量出 | **闭合（带一处边界订正，N10-2）** | `U_E = 35 d` 复现 R11-H1；53 天在时钟差 < 2 天时 I-15 / I-79 成立，恰 2 天整违例；52 天须 < 1 天，51 天不成立；起算两句各自足够；R11-M4 量出 30–41 天；(A′) 回归 50 / 25 / 0 |
| 7 | (A′) 的适用边界 | **闭合**；(b) 可达（观察） | `InvPiiCosignAge` 成立、去 P-ii 行自核即违例；届龄 > 26 天的小届 `approve` 被接受可达，交复审 v12 |
| 8 | `<`、保留、跳板合跑 | **闭合** | 合跑配置 9 463 万个状态穷尽成立（去掉无 `PiUrg` 时不适用的缺口性质）；`V12 = {}` 的两条负控在合跑配置里照旧查出 |
| 9 | `vo` 容量与 `rotate` 不挤出在期叫停 | **闭合，全范围首次穷尽** | `InvVoRot ∧ InvVoRe ∧ InvRotateEventually` 在写入值龄 ≤ 26 天的全范围 **5.61 亿个状态穷尽成立**（TLA-9 有界）；被挡等待 ≤ 7 天、P-ii 入区残余 2 天；D1 侧叫停按过近似补建，`InvDevReach` 不变（5 583 万穷尽） |
| 10 | 全集回归 | **闭合** | (a) 九对逐值相同（`D11_1_pgen_isolated` 一对按定稿模块，O10-6），最终模块再跑一遍相同；(b) `V12` 全开重放 TLA-9 的 C.1 第 1、6、7、9 项 20 条与 A 组 23 条全部穷尽成立，TLA-9 的 48 条负控 / 探针照旧查出 |

**即：C.1 的 10 项里，2、5、7、8、9、10 闭合；3 在所列范围内闭合；6 闭合但文字须订正一处不等式（N10-2）；1 的 (a)(c) 闭合、(b) 的 {7, 8, 9} 只有界；4 的合约改动有效，但附录式的“刹车缺口 ≤ 17 天”不成立（N10-1），须主会话在“加一句节点规则”与“改披露的数”之间定。N10-1、N10-2 都不动 CRV 字节。按本轮结果：TLA 一侧对 v12 的三处 CRV 判据改动（`<`、`piiiHeld` 两合取项、`rotate` 角色条件）没有发现须改字节的问题；附录 D 第 1 项要“C.1 全部闭合”，尚差第 4 项的口径裁定与第 1 项 (b) 的 {7, 8, 9}（有界、无违例，另有 D2 链与 {7, 9} 的穷尽结果）。**

**C.2 第十轮其余必须项（6 项，阻相应部件上线，不阻 CRV 冻结）**

| # | 项 | 状态 |
|---|---|---|
| 11 | 零权重读者两支 + 后继值表述 | **闭合**：两支下被审查一窗的诚实成员恒零权重，单支负控查出；“弃置决策时不可知”成立，后继轮过半方发牌后可择可达（观察，与 v2.10 表述一致） |
| 12 | 毕业交叉核按高度比较 | **闭合（缩小实例）**：两条必备向量在高度式 + “`W_g` = 连续段最后一个合格窗”下不再翻不了档；窗号式 / `W_g` 取前一窗两个负控查出；伪造位下的两条性质与去 (iii) 的负控照旧 |
| 13 | 复核锁存：EV-G1 / G2 成立即除名 | **闭合**：`InvConflictStopOnce` 成立，去除名负控查出；再停一次须另备同样多的新身份 |
| 14 | B18 / B21 新模型的第二人复核 | **已做**（R10-4.14）：正控结论不变；每模块一条新变异全部查出；记四处缺口 |
| 15 | 移交 ES-D4 项的模型 | **不能闭合**：ES-D4 无定稿口径，只查了候选（R10-4.15） |
| 16 | TLA-9 C.2 第 12、13、15、16 项回归 | **闭合**：性质不变、已重放的各条逐值相同，原负控照旧查出；个别次要重放未跑（R10-4.16） |

**无盗取、多付、改去向类问题。新增：N10-1（中，节点规则或披露）、N10-2（低，文字）与观察 O10-1…O10-8（R10-5）。**

### R10-1 文件清单（`v12/`）

| 文件 | 内容 |
|---|---|
| `CoreV12D1Auth.tla`（`mkd1v12.py` 由 `../v11/CoreV11D1Auth.tla` 逐处替换生成，每处断言恰好命中一次） | **CRV 链模型的 v12 版**（C.1 第 1–5、7–10 项）。v12 合约规则是开关集合 `V12`：`hold12`（说明 25 v12：`piiiHeld` 加“`authGen == genSnap`”与“链未超龄”）、`pgenrole`（§4.5.3 `rotate` 行 v12：`provGen` 只在 `role(c) == D1 ∧ act[0].n < 129` 的轮换加一；关 = v11 函数表字面，D2 链每次纯签名轮换都加一）。TLA-9 的候选在 v12 是文稿：`CMP = "lt"`、`D2Reuse = FALSE`、`Mode ∋ "d2_final"`（运行脚本 `d1z.sh` 的 `TEXT=1` 预设）。第十轮新常量（中性值下不改变状态图）：`Role`（`"D1"` / `"D2"`：D2 链无小届带证明规则、恒有授权、无 P-iii，另一域 = 同片 D1）、`OthCap`（另一域被俘获：合约接受的 P-ii 它都联署）、`LagX`（0–3：出块方自定块头时间——不回退、不超前、至多落后 `LagX` 天；届记录快照 = 届界块的块头时间）、`ESEQ`（固定届长序列，十进制数位，备分情形用）、`CapTo`（只俘获快照早于该日的届）、`PiUrg`（P-i 当天提）、`StopOn`（`vo[4]` 检查的过近似：对手可随时令 `rotate` 回退 7 天）、`CosOn`（本链作为另一域联署 P-ii）、`SigKeep / E5`（D2 的执行联署可在 `readyAt` 前签出，`deadline″` = 签名日 + `E5`）、`PLAT`（提案联署收集时延）。`Mode` 新变异：`h12_noage`、`h12_noauth`、`oldfinal`、`pii_cos_noage`。新幽灵量：`bgap / bgapH`（D1 刹车缺口）、`lcs`（末个被俘获已提交 129 席届的快照）、`fx`（对已提交 `act[0]` 提出 / 执行的 P-ii）、`cosBad`、`osig / osdl` |
| `CoreV12BKey.tla`（新写小模型） | **R11-H1 (b)：I-15 / I-16 / I-79**（C.1 第 6 项）：窗内小届 D1 链、两只钟（以太坊时间与 NiuMeta 块头时间，差 `DELTA`）、每 7 天一个届界、锚登记停证日 `cut`、席位的退出请求与“最后入届”、解绑期 `UE`（起算 `StartMode = late / req`，`NoSelect` = 解绑中不入选）、对手买已出解绑期的钥并凑 `TACT` 把签 `approve`、21 天后装入对手热库；`Pure = TRUE` 为纯签名轮换的链（129 席届 / D2）。另含 R11-M4 的量出：诚实换库的签名届龄与 `executeHot` 时两只退出时钟是否已满（`HonSwap`） |
| `CoreV12VetoCap.tla`（`mkcopies12.sh`：`CoreV11VetoCap` 改模块名，正文逐字节相同） | `vo` 容量与 `vetoTab` 容量（C.1 第 4 项 (c)、第 9 项） |
| `CoreV12Latch / CoreV12Pin / CoreV12Grad.tla`（`mkside12.py` 由第九轮模块逐处替换生成） | `Latch`：EV-G1 成立即除名（`ExpelOn`）、定向重钉（`RepinMay`）、对手身份总数 `AB`，幽灵量 `pa / reuse / nstop`；复核人变异 `ConfMin = "one"`（C.2 第 13、14 项）。`Pin`：怠工记录的读者（`ReaderMode = v210 / v29`）、被提议者审查的诚实成员 `CensM / CENSW`、`pick`（后继轮过半方发牌后可择）（C.2 第 11 项）。`Grad`：一致性核按高度（`IiiMode = height / window`）、`W_g` 的差一约定（`WgConv = last / prev`）、毕业窗内较早的未毕业条目（`EarlyOn`）、`WgLow`（ES-D4 候选，非文稿），幽灵量 `stuck`（C.2 第 12、15 项） |
| `CoreV12Dual / Adv / GrSet / GrBond / Quota.tla`（`mkrev12.py`） | **第二人复核用**（C.2 第 14 项）：第九轮五个小模型各加一个复核人变异开关（`ConfLazy`、`AdvMode = "skip"`、`DrawMode = "stale"`、`UnbClock = "time"`、`SumMode = "exited"`），`GrSet` 另加两条性质、`Adv` 加逐步式；开关取中性值 = 第九轮模块 |
| 沿用模块（`gen12.sh / rg12.sh` 按 `v12 → ../v11 → …` 查找并复制进运行目录）：`CoreV11D1Auth`（回归对照方）、`CoreV11Dual`、`CoreV11Quota` | C.1 第 10 项 (a)、C.2 第 16 项 |
| `run12.sh` / `gen12.sh` / `log12.sh` / `rg12.sh` / `d1z.sh` / `bk12.sh` / `runlist.sh` / `bg.sh`；`lists/*.sh` | 运行脚本：一把运行锁 `.lock` + 一把队列锁 `.qlock`，任一时刻一个 JVM；JVM 的 PID 写入 `runs/<名称>/jvm.pid`、清单进程的 PID 写入 `.pids`，只对这些 PID 发信号；临时文件全在 `runs/<名称>/`（`/data` 下）。`rg12.sh` 把第九轮某次运行的 `MC_*.tla / .cfg` 原样搬到另一模块上重放（常量可覆盖 / 追加，`INV=` 换不变量，`MCADD / CFGEXTRA` 追加定义） |
| `cmp12.py`、`summ12.py`、`stats12.py / stats12.out`、`trc.py / mktrace.sh / traces/`、`parts/`、`build_readme12.py`、`results.log`、`README_before_round10.sha / .size` | 逐值比对、结果转表、数值复算、反例压缩、本节各部分、每次运行一行的日志、追加前 README 的字节数与 SHA-256 |

### R10-2 规约与抽象（相对第九轮）

**(1) v12 规则怎么进 `CoreV12D1Auth`。** 沿第八、九轮的做法：合约改动是开关集合 `V12` 里的一个开关，正控在 `V10 = ALL(P) ∧ V11 = ALL ∧ V12 = ALL` 上跑，负控是“去掉其中一条”或 `Mode` 里的变异。`hold12`：`PiiiHeld := hold ∧ PastRec ∧ ¬格.agc ∧ ¬Aged`（`agc` = 提案后本链写入过 129 席届，即 `authGen ≠ genSnap`）；`h12_noage / h12_noauth` 各去一项。`pgenrole`：只在 `Role = "D2"` 时有区别——D2 链的轮换一律是纯签名（不走小届带证明规则），关时按 v11 函数表字面“`act[0].n < 129` ⇒ `provGen += 1`”计数。`V12 = {}` 且新常量取中性值时，新变量全程不变，状态图 = `CoreV11D1Auth`（R10-4.0）。

**(2) D2 链作目标（`Role = "D2"`）与另一域被俘获（`OthCap`）。** D2 届 n = 24（`NVals = FN = {24}`），恒有授权，无 P-iii；被俘获的 D2 届用 `SmallCap`。`OthCap = TRUE` 时 P-ii 的提案不再经“诚实另一域只为真实背离联署”这一道过滤——凡合约前置为真就能提，于是 `InvNoFalseDev` 之外另有 `InvNoFalseProp / InvNoFalseExec`（幽灵量 `fx`）：对一条已提交的 `act[0]` 提出的 P-ii 是否进了格、是否到期执行（执行即 `gen += 1`、`act[1..2]` 清空）。

**(3) 块头时间由出块方自定（`LagX`）——本轮的关键建模点。** 第九轮把“成熟状态块与届界块同时间戳而在其前”建成一个粒度的 `lag`（`TS = nonstrict`）。本轮另加：每个 `Tick` 的块头时间 `ht′ ∈ [max(ht, t − LagX), t]`（不回退；不超前于以太坊时间——合约 `t ≤ now`、D3 检查点前置第 12 项；至多落后 `LagX` 天——同一项的 Δ，前提是 D2 诚实），届记录快照 = 届界那天的块头时间，届界须满足 `快照 ≥ 上一届快照 + 7 d`（`CRV_EPOCH_MIN` 是 NiuMeta 侧对已提交记录的约束）。成熟状态 = 实际时刻 `now − TP` 的状态，`t_state` = 那一天的块头时间（`hts` 保存最近 `TP + 1` 天的块头时间），头记录按“届界的实际日期 + `TP` ≤ now”判断是否已含。于是“届界前连续若干天的状态都带着届界块的时间戳”这种串自然出现，长度至多 `LagX` 天。天步长把一个时间戳粒度放大成一天，量出的天数只对“成熟时延 + 若干粒度”的形状负责。**没有建**“D2 也被俘获时块头时间可无限落后”：那时锚登记自身不可信，不在 I-74 的前提内。

**(4) I-74 的两种计法与总时长。** `InvDevReach` 本来就按次计（`devT0` 在 `act[0]` 换回已提交记录时清零）；`PEp2`（本次背离第 `TP + 1` 天起格内已有 P-ii 或两支之一为真）转为主性质，`npd ≤ TP + 1` 只作对照。总时长 `InvDevTotal`：`act[0]` 为非已提交记录时 `now − lcs ≤ 26 + TP + 1 + 21 + LagX`，`lcs` = 末个被俘获的已提交 129 席届的快照（`CapTo` 之前的届被俘获）。

**(5) 刹车缺口（`bgap / bgapH`）。** D1 在以太坊侧的刹车 = `act[0]` 届龄 ≤ 51 天时可发叫停（`act[1..2]` 更早截止）。`bgap` = “`now − act[0].snapshotTime > 51`”的连续天数；`bgapH` = 同时格内是 P-iii 的连续天数（附录 C.1 第 4 项的字面）。`PiUrg = TRUE` 时 P-i 在可提的当天提（超龄重锚是无许可的）。

**(6) P-iii 执行的节点规则（v12 文稿）。** `D2Reuse = FALSE`、`d2_final`（诚实 D2 只签合约会读到的那条已 final 头记录）。R11-L3：`SigKeep` 让诚实 D2 在 GBC-29 (e1)–(e5) 成立时随时签出执行联署（不必等 `readyAt`），签名在 `deadline″ = 签名日 + E5` 内一直可用；`oldfinal` = 锚登记也肯在**较旧**的 final 条目下开 `crvHeadFinal`（候选集加上一条头记录）。`PLAT` = 提案联署凑齐的时延。

**(7) `StopOn`：D1 侧叫停的过近似。** 附录要求在 `Cap129` 配置里补建“`act[j]` 发叫停”。没有把 5 格 `vo` 环搬进 `CoreV12D1Auth`，而是取其上界：对手可在任何时刻令**一切** `rotate` 回退 7 天（`rb`），到期后可立刻再来；重锚执行不受影响（说明 26）。真实规则下被挡的只是“将被挤出的 `vo[4]` 带在期叫停”的那几天，是它的子集；所以在这个过近似下成立的性质，在真实规则下也成立。环本身的容量仍由 `CoreV12VetoCap` 查。

**(8) `CoreV12BKey`（新，R11-H1 (b)）。** 只跟踪对手要买的那 `T_act` 把钥（n = 7 ⇒ 5 把，n = 10 ⇒ 7 把；其余席位从不出售，对找违例无损），席位是带对称性的模型值；退出请求只在届界前后各一天提交（`XD`，否则状态数按天数的 7 次方涨）；块头时间 = 以太坊时间 + `DELTA`（常量，取块头时间超前的方向——对 I-79 最不利）。钥“可买”= 块头时间 ≥ 起算点 + `UE`；合约按以太坊时间算届龄。没有块数那一支（`max(块数, 块头时间)` 只会更晚）。R11-M4 的量出按说明 27 v12 的口径：`lastLiveAt` 自停证日冻结；每周的存活联署在“停滞 ≤ 14 天且届龄 ≤ 26 天”时凑齐，凑齐的那一周 `lastAliveAt` 每天刷新；`executeHot` 当刻两只钟都 ≥ 35 天即记“换库后可立刻进入退出”。

**(9) C.2 的三个改出模块。** `CoreV12Latch`：冲突置停成立时，签了假摘要的对手身份全部除名（计数 `xp`，对手总身份数 ≤ `AB`），`Repin` 清停；“同一身份两次参与成立的冲突停桥”= `reuse`。计数抽象下假定缩减时先走的是参与过的身份。`CoreV12Pin`：被审查成员的份额在审查期后由提议者排序决定“先于他人份额入块”还是“后于补齐而成为无效交易”（`lateC`），读者按 v2.10 两支 / v2.9 单支判零权重。`CoreV12Grad`：条目高度 = 2 × 窗号（窗末），毕业窗内较早的未毕业条目高度 = 2 × 窗号 − 1；`stuck` = 诚实 PV、该片已毕业、最近 M 个已装入集里 K 个合格、真实连续段内没有已装入的不合格窗，而档位仍没翻。

**(10) 模型没有的。** 同 R9-2 (8)。另：`CoreV12D1Auth` 的 D2 角色只有一条 D2 链（多片 D2 的否决不在内）；ES-D4 尚无定稿文本，C.2 第 15 项只按候选开关查（R10-4.15）；C.3 全部未做（R10-6）。

### R10-3 性质（前九轮之外新增或改写的）

| 性质 | 模块 | 含义 |
|---|---|---|
| `InvNoFalseProp`、`InvNoFalseExec`（I-74 v12） | `D1Auth` | 合约从不接受对已提交 `act[0]` 的 P-ii 提案；这样的提案从不执行（`OthCap` 下才有区别；`InvNoFalseDev` 是其状态式） |
| `PEp2`（主性质）、`PEpL`、`PEp1 / PEpLt`（紧一天，预期违例） | `D1Auth` | 每次背离第 `TP + 1`（`LagX` 时再加 `LagX`）天起格内已有 P-ii 或两支之一为真 |
| `InvDevTotal`、`TrackDevTot`（`NEWDEVTOT`） | `D1Auth` | 反复背离的总时长 ≤ 末个被俘获届快照 + 26 + `TP` + 1 + 21（+ `LagX`）天；量出最大值 |
| `InvHeldWitness12`（I-75 v12，按字面） | `D1Auth` | `piiiHeld` ⇒ `act[0]` 是新于提案记录、未超龄的已提交小届，且 `authGen == genSnap`（不再带“格未死”的豁免） |
| `InvBrakeGapBounded`、`InvBrakeGapTotal`、`TrackBrakeGap`（`NEWBGAP / NEWBGAPH`） | `D1Auth` | “`act[0]` 届龄 > 51 天且格内是 P-iii”的连续天数 ≤ 17 + 1；不论格内是什么的连续天数 ≤ 17 + 1；量出最大值 |
| `PB23`、`PB24` | `D1Auth` | 恢复时刻 ≤ t₀ + 23 d + k × (3 d + 作废时延)；带 1 天提案时延时 ≤ t₀ + 24 d |
| `InvPiiCosignAge`、`ProbeApproveOld` | `D1Auth` | 被接受的 P-ii 联署 ⇒ 联署链未超龄（≤ 26 d）；届龄 > 26 d 的窗内小届 `approve` 可达（观察） |
| `PNoLand`、`PReDev`（探针，预期违例 = 可达） | `D1Auth` | 伪造小届带证明落回已提交记录；落回后旧 P-ii 已死而 `act[0]` 再次背离 |
| `InvI15`、`InvI16`、`InvI79` | `BKey` | 装入的热库从未由买来的钥批准；买来的钥从不轮换链；合约会接受 `act[0]` 的授权类签名时，名册内无人已出解绑期 |
| `TrackExitAfterSwap`（`NEWEXITAGEINV / NEWNOEXITAGE / NEWEXITAGEMAX`）、`ProbeNoExitAtExec`、`ProbeExitAlways` | `BKey` | 诚实换库：`executeHot` 时退出已可进入的最小签名届龄（= 100 − 追踪值）、不带退出的最大签名届龄 |
| `InvCap`、`TrackCap`（`NEWCELLS`） | `VetoCap` | 动作寿命不设上限时每链同时有效否决格 ≤ `Slots`；量出最大值 |
| `InvConflictStopOnce`、`InvExpelBudget`、`ProbeNoSecondStop` | `Latch` | 每个身份至多参与一次成立的冲突停桥；在册 + 已除名的对手身份 ≤ 其总身份数；第二次停桥是否可达 |
| `InvZeroWeightCensored`、`InvRerollUnknownAtShelve`、`ProbeNoSuccPick` | `Pin` | 被提议者审查一窗的诚实成员其记录恒按零权重；弃置决策时后继值不可知；后继轮过半方发牌开始后可择（观察） |
| `InvNoStuck`、`InvGradCross12` | `Grad` | 已毕业且 K / M 合格的片不会翻不了档（诚实 PV）；翻档 ⇒ L3 位真 ∧ (i)(ii) ∧ 所选形式的 (iii) |
| `PAdvStep`、`InvSnapCells`、`InvNoBlankMember`、`PDepStep / PBalCeil` | `Adv`、`GrSet`、`Quota` | 第二人复核另立的非转写式（R10-4.14） |

### R10-4 逐项结果

状态数取自 `v12/results.log`（“不同状态数 / 深度 / 用时 / 线程”见 R10-7）。“成立”一律指该配置内**穷尽**无违例；未跑完的写“有界”。D1 侧正控除另注外都在 v12 文稿档上跑：`V10 = ALL(P) ∧ V11 = ALL ∧ V12 = ALL`、`CMP = lt`、`TS = nonstrict`、`D2Reuse = FALSE`、`Mode ∋ d2_final`（`TEXT=1`）；由第九轮运行重放的（`rg12.sh`）沿用该次运行的常量、只覆盖写明的那几个。

#### R10-4.0　回归：`V12 = {}` = 第九轮定稿模块 —— **逐值相同**

- `CoreV12D1Auth`（`V12 = {}`、新常量取中性值）重放第九轮运行，不同状态数与 R9-7 逐对相同：`D12r_text_prem` 1 491 869、`D12r_y13_text` 2 580 887、`D12r_y14_ovh_cap` 2 692 318、`D12r_4_hold_forged_small` 15 679 171、`D12r_3_xhead_veto3_lat1_mono` 33 483 400、`D12r_7b_dev_e7` 42 209 876、`D12r_9_pii_then_piii` 48 068 138、`D12r_2c_ns_lt_cancel_live` 84 193 929、`D12r_6_ovh_cap_exit` 160 113 918（生成状态数也逐对相同）。工具链对照：第九轮模块自身重跑 `D12v_text_prem` 1 491 869。
- **`D11_1_pgen_isolated` 一对须说明**：R9-7 记的 29 183 526 出自**订正幽灵量 `xblk` 之前**的模块（`v11/runs/D11_1_pgen_isolated/CoreV11D1Auth.tla` 与定稿模块差 9 行；`lists/00–04` 的运行都是如此）。同一组常量在定稿模块下是 18 134 266（= R9-7 的 `D11_7b_dev_e7_isolated`，两者常量相同）；`D12r_1_pgen_isolated` = **18 134 266**，与定稿模块相同；定稿模块成对重跑见 `D12v_1_pgen_isolated`（R10-7）。即 R9-7 里凡出自 `lists/00–04`、配置含 P-ii 的不同状态数（`D11_1_* / D11_2_*`）不能与定稿模块逐值比对；不含 P-ii 的（`D11_3_* / D11_4_* / D11_6_*`）不受 `xblk` 影响，逐值相同如上。性质结论不受影响（`xblk` 只进 `InvReanchorNotBlockedByK`）。
- 其余模块：`Pn12r_pin_base`、`L12r_latch_base`、`Gr12r_base`、`U12r_*`、`C12r_vo5_xsel` 见 R10-4.11–4.13、4.9 与 R10-7。
- **本轮中途三次重生成 `CoreV12D1Auth.tla`**（`d2_final` 回落支按 GBC-29 v14 (e3) 全文；`ESEQ` 改为前缀；加候选常量 `NoDispPi` 与幽灵量 `agedR`——都只在各自开关 / `V12 ≠ {}` 下生效，见 R10-6），上列回归在最终模块上重跑一遍（`D12f_*`，R10-7）。

#### R10-4.1　C.1 第 1 项：P-ii 第二支 `<` 在非严格块头时间下（R11-M1 / N9-1；说明 23 v12）—— **(a)(c) 闭合（穷尽）；(b) {7, 9} 带前提穷尽、{7, 8, 9} 有界**

- **负控**（全部查出）：`CMP = le`（v11 正文）⇒ 诚实领先被判背离，`D12x_1_lead_ns_le_tp1 / 2 / 3`（`InvNoFalseDev`，398 / 546 / 582 个状态处，N9-1 复现）；**目标为诚实 D2 链**（n = 24，另一域 D1 被俘获、凡合约接受的 P-ii 都联署）：`D12x_1c_d2tgt_le_lag0 / _lag1`（`InvNoFalseDev`），且那份 P-ii **到期执行**——`D12x_1c_d2tgt_le_lag0_exec / _lag3_exec`（`InvNoFalseExec`；`traces/C1-1c_neg_…txt`：第 7 天届界，D2 当天纯签名轮换到第 1 届记录；第 9 天所证成熟状态与届界块同时间戳而在其前，`k_h = 0 < 1 ∧ 7 ≤ 7`，被俘获的 D1 联署提案；第 30 天执行，诚实 D2 链 `gen += 1`、`act[1..2]` 清空）；目标为诚实 D1 链、D2 被俘获同样（`D12x_1c_d1tgt_d2cap_le`）。第二支去时刻合取项 / 写反照旧查出（`D12n_1_notime_lead`、`D12n_1_rev_lead`）。对照：严格块头时间 + `≤` 成立（`D12_1_lead_strict_le_tp2`，593 848）。
- **(a) 恒 9 天四档原样回归（`V12` 全开）**：`D12_1a_lead_ns_lt_tp1 / 2 / 3`（947 959 / 802 930 / 1 757 233）、`D12_1a_pii2_ns_lt_isolated_e9`（13 022 311）、`D12_1a_c_ns_lt_cancel_live`（**84 206 488**，另带 `PEp2`）全部成立；背离至换回最大 24 天。（不同状态数与 R9-7 不等：`V12 ≠ {}` 时本轮幽灵量开启；`_e9` 另有上节所说的 `xblk` 之差。）
- **(c) 同时间戳串，目标为诚实 D2 链（n = 24），被俘获的 D1 自定块头时间并联署一切**：`InvNoFalseDev ∧ InvNoFalseProp ∧ InvNoFalseExec` **穷尽成立**——`D12_1c_d2tgt_lag0`（只有一个粒度的滞后，301 053）、`_lag1`（9 411 150）、`_lag2`（37 920 103）、`_lag3`（**94 524 488**；届长 {7, 9}，至第 84 天）、届长 {7, 8, 9}（`_lag3_e789`，至第 63 天，52 074 684）、成熟时延 1 / 3 天（`_lag3_tp1 / _tp3`，3 141 925 / 21 517 677）；目标为诚实 D1 链、D2 被俘获（`D12_1c_d1tgt_d2cap`，814 539）。即 `<` 下“状态块头时间 > 快照 ⇒ 状态已含该届记录”在块头时间任意停滞（不回退）下成立，与串长无关。
- **被俘获的 D1 自己背离、同时自定块头时间**（附录未列，C.6 第 1 条的量出）：`LagX = 1` 时 `InvDevReach`（30 天界）、`InvNoFalseDev`、`InvNoAdvClear`、`PEpL`（两支同假 ≤ `TP + 1 + LagX`）在 9 500 万个状态内无违例（`D12_1c_d1cap_lag1_e9`，1 800 s 未跑完，**有界**；量出背离至换回 25 天）；再紧一天违例（`D12n_1c_d1cap_lag3_e9_tight`）。即出块方每把块头时间多压后一个粒度，两支同假就多一个粒度——界是“成熟时延 + 1 个粒度 + 块头时间可落后的量”，后者由 D3 检查点前置第 12 项的 Δ 封顶（D2 诚实是 I-74 的前提）。`LagX = 3` 的那一条没有跑（R10-6）。
- **(b) 真实届长 {7, 9} / {7, 8, 9}（D1 链，伪造届号领先）—— {7, 9} 在“Working 单调”前提下穷尽，不加前提有界；{7, 8, 9} 有界**：
  - 不加前提、至第 63 天：`D12_1b_ns_lt_e79_t63` 1 800 s 未跑完（1.05 亿），3 600 s 的重试 `D12_1b_ns_lt_e79_t63x` 仍未跑完（**2.12 亿个状态，无违例，有界**）；`D12_1b_ns_lt_e789_t63` 约 8 分钟后按 PID 停止（3 549 万，有界行）。
  - **按届长前缀分情形不奏效**（附录 C.4 的建议做法）：前三届固定为 7、7、7、其后任取的一支 `D12_1b_e79_p777` 1 800 s、1.10 亿个状态未完——与不拆时一样大，状态主要长在第 21 天之后；其余各支不再跑（O10-7）。
  - **加“Working 单调”前提**（`ACTION_CONSTRAINT Mono`：名册规模不回落，第九轮 P-iii 各配置所用的同一前提；对“129 席届被俘获、伪造 129 席记录”的 P-ii 情形只去掉了“其间 Working 又回落成小届”的分支）：{7, 9} **穷尽成立**——至第 63 天 `D12_1b_e79_mono_t63`（41 308 352）、**至第 84 天** `D12_1b_e79_mono`（**146 155 092**）、非隔离（P-iii 可介入）至第 63 天 `D12_1b_e79_mono_noniso`（62 441 246）；`InvDevReach`（29 天界，量出 24 天）、`InvNoFalseDev`、`InvNoAdvClear`、`InvDeadClearSafe`、`InvNoResurrect`、`PEp2` 全部成立。{7, 8, 9}：带前提至第 63 天 `D12_1b_e789_mono_t63` 1 800 s 未跑完（9 922 万，无违例，**有界**）；至第 56 / 70 天的两条没有跑（R10-6）。
  - **D2 链上的 {7, 9} 与 {7, 8, 9} 是穷尽的**：被俘获 D2 背离（`D12_3a_d2_e79 / _e789`，R10-4.3）与诚实 D2 为目标（`D12_1c_d2tgt_lag3 / _lag3_e789`，上条）。第二支的判断只比较“所证状态的头届号与 `act[0].k`”和“快照与 `t_state`”，与链是 D1 还是 D2 无关；D1 链多出来的是小届 / 授权窗 / 带证明轮换这些与第二支无涉的状态。
  - 结论：{7, 9} 可引“Working 单调前提下穷尽 + 不加前提 2.12 亿有界”；**{7, 8, 9} 的 D1 链只能引有界**（另有 D2 链的穷尽结果）。附录“(b) 全部穷尽”的要求对 {7, 8, 9} 没有达到。

#### R10-4.2　C.1 第 2 项：I-74 按每次背离计（O9-1；I-74 v12）—— **闭合**

- **正控**（按次计法为主性质）：`PEp2`（本次背离第 `TP + 1` 天起格内已有 P-ii 或两支之一为真）在严格 / 非严格块头时间、`<` 下成立——`D12_2_ep_strict_lt`（10 117 780）、`D12_2_ep_ns_lt_p2`（13 022 311）、非隔离 `D12_1a_c_ns_lt_cancel_live`（84 206 488）、D2 链与小届跳板各配置（R10-4.3）；`PEp3` 成立（`D12_2_ep_ns_lt`）。
- **负控 / 对照**：再紧一天（`PEp1`）违例——严格 `D12n_2_ep_strict_lt_tight`、非严格 `D12n_2_ep_ns_lt_tight`；连续计数 `npd ≤ TP + 1` 在 `<` 下违例（`D12o_2_npd_ns_lt`，预期，只作对照；`npd` 量出最大 4）。（后两条首次运行因重放模块里已有同名定义而解析失败，在 `lists/12` 里重跑，结果见 R10-7。）
- **总时长界**：`CapTo = 28`（快照早于第 28 天的届被俘获，其后诚实）时 `InvDevTotal` 成立，量出“`act[0]` 仍为非已提交记录”距末个被俘获届快照最大 **47 天**（界 26 + 2 + 1 + 21 = 50；49 天的紧一档也成立，`D12o_3b_capto28_tot49`）——`D12_3b_spring_capto28_iso`（62 603 550）、非隔离 `D12_3b_spring_capto28`（57 190 853）。

#### R10-4.3　C.1 第 3 项：`provGen` 的角色条件 + 小届跳板落回（R11-L10、R11-L1 (i)）—— **闭合（届长 {7}、{9}、{7, 9}、{7, 8, 9} 的 D2 链与恒 7 天的 D1 跳板穷尽；{7, 9} 的跳板有界）**

- **负控**（全部查出）：`pgenrole` 关（v11 函数表字面）⇒ 被俘获的 D2 **纯签名轮换一次即清掉针对自己的 P-ii**——`D12n_3a_d2_nopgenrole_advclear`（`InvNoAdvClear`，197 个状态处；`traces/C1-3_neg_…txt`）、`_devreach`（`InvDevReach`）；合跑配置同样（`D12n_8_d2_v11`）。`provGen` 也计 129 席纯签名轮换 ⇒ `D12n_3_pgen_all_advclear / _devreach`（TLA-9 `D11n_1_pgen_all_*` 复现）。
- **(a) D2 链为背离目标**（n = 24，被俘获的 D2 按 7 天节拍纯签名轮换，同片 D1 诚实联署）：`InvDevReach`（29 天界）、`InvNoAdvClear`、`InvDeadClearSafe`、`InvNoFalseDev`、`InvNoFalseProp`、`PEp2` 成立——`D12_3a_d2_e7`（54 414）、`_e9`（62 405）、`_e79`（2 390 386）、`_e789`（至第 70 天，6 306 959）；带 P-i 当天提的合跑配置 `D12_8_d2_pii_pi`（41 437）。背离至换回最大 24 天。
- **(b) D1 小届跳板**（129 席届被俘获 → 纯签名轮到自造小届 → 小届带证明落回已提交记录 → 再背离）：落回可达（`D12p_3b_land_reachable`），“落回后旧 P-ii 已死、`act[0]` 再次背离”可达（`D12p_3b_redev_reachable`）；`InvDevReach`（每次背离 29 天界）、`InvNoAdvClear`、`InvDeadClearSafe`、`InvNoResurrect`、`InvNoFalseDev`、`PEp2` 成立——落点届被俘获（全部 129 席届被俘获）`D12_3b_spring_cap_iso`（**46 805 312**）；落点届诚实（`CapTo = 28`，至第 98 天）`D12_3b_spring_capto28_iso`（**62 603 550**）与非隔离（P-iii 可介入）`D12_3b_spring_capto28`（57 190 853）——落点届诚实时不再起一次（`InvDevTotal`，上节）。届长 {7, 9}：`D12_3b_spring_capto28_e79` 1 800 s 未跑完（1.48 亿，无违例，**有界**）。落点可以是头记录、其前一条或最近一条 129 席记录（龄至 19 天以上的都在候选里）。
- **观察（O10-3）**：背离方自己纯签名轮换**回到已提交记录**之后，格里那份 P-ii 不死（`provGen` 没变），到期照常执行——写入成熟头、`gen += 1`、`act[1..2]` 清空（`D12o_3a_d2_exec_after_return`、`D12o_3b_d1_exec_after_return`，R10-7）。与说明 23“清不掉”一致，方向无害（写入的是锚登记证明的头记录），但诚实方也撤不掉这一次多余的重锚。

#### R10-4.4　C.1 第 4 项：`piiiHeld` v12 式（R11-M2 + R11-L8；说明 25 v12）—— **两个合取项各自有效；`InvHeldWitness`（字面）成立；`vetoTab` ≤ 6 成立；但“刹车缺口 ≤ 17 天”按附录式不成立（N10-1），`InvRecoverReachHeld` 须带“链未超龄”前提**

- **负控**（全部查出）：去“链未超龄”合取项 ⇒ 缺口随时域增长——`D12n_4a_noage_gap`、v11 式 `D12n_4a_v11hold_gap`（`InvBrakeGapBounded`）；量出至第 100 天缺口 28 天、至第 120 天 48 天（`D12o_4a_noage_gap_t100 / _t120`：自第 73 天起无刹车，一直到时域末）。去 `authGen` 合取项 ⇒ `D12n_4b_noauth_heldwitness`、v11 式 `D12n_4b_v11hold_heldwitness`（`InvHeldWitness12`，350 / 322 个状态处），R11-L8 原样的“**伪造**小届被判保留”见 `D12n_4b_noauth_forged_held`（R10-7）；合跑配置 `D12n_8_v11_heldwitness`。`hold` 关（v10）、“Working 回落即作废”照旧查出（`D12n_4d_nohold_witok / _nohold_lit / _hold_void`，对 `InvRecoverReachHeld12`）。**“P-i 可顶替保留中的 P-iii”在 v12 下不再可达**：P-i 要链超龄，v12 的保留要链未超龄，二者互斥——`D12n_4c_pi_disp_held`（16 113 297，穷尽）无违例；这条负控在 v12 下是空的。
- **`InvHeldWitness`（I-75 v12，按字面）成立**：`D12_4b_heldwitness_cap129`（1 204 185）与下列各配置；v11 带“格未死”豁免的式子同时成立。
- **保留后的恢复（I-64 v12 后半）**：第九轮的 `InvRecoverReachHeld` 没有“链未超龄”前提，在 v12 下**按字面违例**——`D12_4_hold_stay_23d`（`traces/C1-4_price_…txt`：第 16 天对第 2 届提 P-iii，第 26 天小届越过它轮换到快照 21 的记录后停止轮换，第 48 天起超龄、保留即止，提案在第 67 天后过期；第 70 天 Working 复回 129，第 72 天只能重提，再等 21 天）。这正是说明 25 v12 写明的对价。带前提的 **`InvRecoverReachHeld12`**（提案到期后链未曾超龄 ⇒ Working 复回 129 并保持后 `T_PEND + 1` 天内恢复）穷尽成立：`D12_4d_hold_forged_small_witok`（1 026 919）、`_forged_small`（13 764 626）、`_cell_text_lit`（13 764 626）、非严格块头时间 `_forged_small_ns`（32 313 291）、`D12_4d_hold_stay_23d`（13 097 801，另 `InvRecoverReach` 23 天回归）、带一次被作废否决的 `D12o_4d_hold_veto1`（8 804 249）、`D12_4d_gap_held12`（至第 120 天，1 433 893）；`InvNoResurrect`、`InvDeadClearSafe`、`InvWriteFresh`、`InvNoRegress` 同时成立。
- **刹车缺口（N10-1）**：`PiUrg`（P-i 当天提）、见证链完好、无否决、至第 120 天。
  - 附录式 `InvBrakeGapBounded`（“`act[0]` 届龄 > 51 天 ∧ 格内是 P-iii”连续 ≤ 17 + 1 天）在 v12 文稿下**违例**——`D12_4a_gap`（344 552 个状态处；`traces/N10-1_…txt`）、被俘获小届 `D12_4a_gap_smallcap`、届长 {7, 9} `D12_4a_gap_e79`。迹：第 16 天提 P-iii（第 2 届，`readyAt` 37）；第 28 天小届越过它轮换到快照 21 的记录（保留开始），此后停止轮换；第 48 天链超龄、保留即止；第 68 天提案过期，P-i 当天提（`readyAt` 89）；第 70 天 Working 复回 129，第 72 天其记录 final，诚实方照节点规则提 P-iii——**顶替了还差 17 天到期的 P-i**（说明 21：P-ii / P-iii 可顶替待生效的 P-i），`readyAt` 推到 93；`act[0]` 自第 73 天起届龄 > 51 天，到第 93 天才恢复。量出（`D12o_4a_gap_total_track`，1 429 271，穷尽）：无刹车连续最长 **36 天**，其中格内是 P-iii 的 21 天。即“≤ 17 天”只在“P-i 提出后没有人再提 P-iii”时成立；合约许 P-iii 顶替 P-i，而 P-iii 的提案是诚实方（新 129 席届的自证 + 同片 D2 联署）按现行节点规则会做的事，不需要对手。
  - **带一次被作废的否决**（多片时其它片 D1 链可发；Phase 0 单片没有）：P-iii 到期当天被否决、作废后再等 72 h，提案记录已超 25 天写不进去，Working 又已回落——这份 P-iii 既不满足保留也不算“已不可执行”，占格到 `readyAt + 30 d`，其间 P-i 提不进去。量出（`D12o_4a_gap_veto1_track`，至第 140 天，98 246 827，穷尽）：无刹车连续最长 **85 天**（时域内；每多一次这样的否决再加一轮）。执行时 D2 两三天签不出联署与这次否决同效（模型未建）。
  - **候选节点规则 `NoDispPi`（本轮所加，不是文稿）**：格内有未过期的 P-i 且锚登记成熟读口可用时，诚实方不为 P-iii 提案联署（让 P-i 先到期）。其下 `InvBrakeGapBounded ∧ InvBrakeGapTotal` **穷尽成立**，量出缺口 **18 天**（= 17 天 + 1 个粒度）——`D12c_4a_gap_nodisp`（1 536 656）、`_smallcap`、届长 {7, 9} `_e79`（**125 712 783**）。代价：成熟读口在 P-i 到期前坏掉时恢复变慢——见证链可断的配置里 `t₀ + 25 d` 的界违例（`D12c_a13_text_nodisp`、`D12c_a6_cell_text_nodisp / _mono_nodisp`），量出最大 **44 天**（`D12c_a13_text_nodisp_track`，文稿下 23 天）；见证链完好时仍是 23 天（`D12c_a6_cell_witok_nodisp`）。带一次被作废否决时候选下缺口 **46 天**（`D12c_4a_gap_nodisp_veto1_track`，108 776 635；文稿下 85 天）——否决致“写不进去却占格”的那一段候选规则管不到。
- **(c) `vetoTab` 容量**（`CoreV12VetoCap`，动作寿命不设上限 = 保留可无限延长其寿命的最坏口径，三类重锚入区、只发否决）：每链同时有效否决格 ≤ 6 **穷尽成立**，量出最大恰为 6（`C12_cap6_all`，**291 669 810**）；槽数 4 时违例（`C12n_cap4_all`）。5 格那一条没有跑（R10-6）。
- **对 I-75 v12 的补充核对**：伪造的小届从不被判保留（`D12_4b_forged_never_held`，1 205 976）。

#### R10-4.5　C.1 第 5 项：P-iii 执行在 v12 节点规则下（N9-2、O9-3、R11-L3；说明 24 v12）—— **闭合；恢复时延复算与候选值逐一相同；另见 O10-2（(e5) 是回落支唯一性的必要条件）**

`D2Reuse = FALSE`（GBC-29 v14 (d)(e6)）、`d2_final`（(e3)：头为 129 席签 final 头；回落支签**已 final 的最新** 129 席记录——第九轮候选开关只改了前一半，本轮模块按 v14 全文）。

- **负控**（全部查出）：提案签名可复用（`D2Reuse = TRUE`）⇒ `PC1f` 违例（`D12n_5_reuse_pc1f`，N9-2 复现）；(e3) 取 v13 口径（签本机已提交头而不论 final）⇒ `PB23` 违例（`D12n_5_v13e3_bound23`，O9-3 复现）；回落支 D2 对任一 final 129 席记录照签 ⇒ `D12n_5_anysig_fallback`（`PC1f`）；`d2x` 关 ⇒ `D12n_5_nod2x`（`PD2`）。`xhead` 关（v10“任一”）在 **v12 节点规则下不再违例**（`D12n_5_noxhead_pick_oldest` 成立）：诚实 D2 只签 final 头，执行者择不了；按 TLA-9 的节点规则常量重放时照旧查出（`D12bn_3_noxhead_pick_oldest`，R10-4.10）。
- **正控，头为 129 席**（Working 保持 129）：`PM1h`、`PC1`、`PD2`、**`PB23`**（恢复时刻 ≤ t₀ + 23 d + k × (3 d + 作废时延)）、`InvWriteFresh`、`InvNoRegress` 穷尽成立；量出的恢复时刻：

| 否决次数 k | 作废当天 | 作废晚 1 天 | 附录式 23 + k × (3 + 时延) | TLA-9（v13 口径） |
|---|---|---|---|---|
| 0 | **23 d**（`D12_5_xhead_mono`） | — | 23 | 23 |
| 1 | **26 d**（6 226 757） | **27 d**（6 281 885） | 26 / 27 | 26 / 27 |
| 2 | **29 d**（15 944 251） | **31 d**（19 828 257） | 29 / 31 | 30 / 31 |
| 3 | **32 d**（26 311 369） | **35 d**（33 860 757） | 32 / 35 | 33 / 37 |

  与 TLA-9 候选 `D11c_3_d2final_*` 量出值相同（29 / 32 / 35），与 C.5 第 62 项逐值相符。写入记录的龄最大 2 天（无否决）、8 天（带否决）。**非严格块头时间**（final 读口多滞后一个粒度）下 k = 3、晚 1 天量出 **36 d**（`D12o_5_xhead_veto3_lat1_mono_ns`，88 558 915）——即界是“23 + k × (3 + 时延)，另加一个块头时间粒度”。
- **正控，Working 可回落 / 回落支**：`PC1`、**`PC1f`**（转为成立）、`PD2`、`PB23`、`InvRecoverReach` 成立——`D12_5_xhead_fallback`（189 525，最大 23 d）、`D12_5_fallback_pc1f`（197 803）；届长 {7, 9} 恢复 **23 d**（`D12_5_stay_e79`，4 052 698；TLA-9 文稿档为 25 d）、恒 7 天 23 d（`D12_5_stay_e7`，13 097 801）。
- **(a) R11-L3：较旧 final 条目与在途的执行联署**（`SigKeep`：诚实 D2 在 (e1)–(e5) 成立时随时签，`deadline″` = 签名日 + `E5`）：锚登记只在最新 final 条目下开合、`E5 = 1` 时 `PC1`、`PC1f` 成立（`D12_5a_latest_e5_1`，20 079 103）；**较旧条目也可开** ⇒ `PC1` 违例（`D12n_5a_oldfinal_pc1`；`traces/C1-5_neg_…txt`：头换届的那一天，上一条头凭前一天签出、尚在 `deadline″` 内的联署与新头凭新签都可写）；较旧条目可开但没有在途签名时成立（`D12o_5a_oldfinal_nosigkeep`）——“只在最新条目下开合”与“(e5) 的 1 天上限”确是合起来才封口。**O10-2**：`E5` 放到 26 天（即不设 (e5)）时头为 129 席仍只有一条可写（`D12_5a_latest_e5_26` 的 `PC1` 成立），但**回落支出现两条**（`D12o_5a_latest_e5_26_pc1f`，`PC1f` 违例：较早为上一条 129 席记录签出的联署还没过期，新的一条又已 final）。所以 (e5) 不只是与 D3 对齐的补写，它是 `PC1f` 的必要条件；1 天的上限下 `PC1f` 成立。
- **(b) 提案联署的 `deadline ≤ +3 d`**：提案只在记录龄 ≤ 3 天（`RECOVER_PROPOSE_AGE_MAX`）且已 final（约 2 天）时可提，联署可用于提案的窗口本来只有约 1 天——3 天的 `deadline` 不是紧的那一项。联署晚 1 天凑齐时恢复 **24 d**（`D12_5b_plat1`，`PB24`、`InvRecoverReach` 成立，30 108 957；`PB23` 相应违例，`D12o_5b_plat1_23`）；当天凑齐时不变（上表）。

#### R10-4.6　C.1 第 6 项：R11-H1 (b)——I-15 / I-16 / I-79 与 `U_E^boot`；R11-M4 量出（说明 27 v12；D2-15）—— **`U_E^boot = 53 d` 时成立当且仅当块头时间超前以太坊时钟不足 2 天；恰 2 天整时在届龄恰 51 天处违例（N10-2，边界）；起算口径的两条各自足够；R11-M4 量出 30–41 天**

`CoreV12BKey`（R10-2 (8)）：对手 = 被俘获的 D2（停签检查点联署使小届轮换不了）+ 买来的、签名人已出解绑期的 D1 钥；n = 7（`T_act` = 5 把）与 n = 10（7 把）；退出请求在停证前最后两个届界前后提出，停证日取 4 个值（n = 10 取 2 个）。

- **负控**（复审 v11 R11-H1 的六步序列）：`UE = 35`（现行 `U_E`）⇒ **I-15 违例**（`B12x_ue35_d0_n7`，619 807 个状态处；`traces/C1-6_neg_…txt`：席位在入选届界后提退出，35 天后钥可买，其时 `act[0]` 届龄 35 天 ≤ 51，对手凑 5 把签 `approve`，21 天后装入自己的热库）；I-79 同时违例（`_i79`）。`apx` 关（26 天）时 `UE = 35` 成立（`B12_noapx_ue35_d0_n7`，10 644 158）——问题确由 (A′) 把签名期拉过 35 天而来。
- **`U_E^boot` × 时钟差 δ**（块头时间超前以太坊时钟的天数；`InvI15 ∧ InvI79`；n = 7 各 7 036 778–7 237 188 个状态穷尽）：

| `U_E^boot` | δ = 0 | δ = 1 d | δ = 2 d |
|---|---|---|---|
| **53 d** | **成立** | **成立** | **违例**（`B12_ue53_d2_n7`；n = 10 同，`B12_ue53_d2_n10`） |
| 52 d | 成立 | 违例 | 违例 |
| 51 d | 违例 | 违例 | 违例 |
| 54 d | — | — | 成立（`B12_ue54_d2_n7`） |

  规律（与 `stats12.out` 第 59 项一致）：钥可买的最早时刻是块头时间 = 起算点 + `U`，其时合约看到的届龄 = `U − δ`；`approve` 在届龄 ≤ 51 天时被接受——**I-79 成立 ⇔ `U − δ > 51 d`**。所以 53 天在 δ < 2 d 时成立，δ 恰为 2 d 整时差一个时刻（届龄恰 51 天，`≤` 含等号；`traces/N10-2_…txt`）；52 天在 δ < 1 d 时成立；51 天不成立。附录预期的“`UEboot = 53` 且 δ ≤ 2 成立”在 δ = 2 的端点上不成立。实际的 δ 由“合约拒未来块头时间”的 ε 与 D3 检查点前置第 12 项的 Δ 封顶，远小于 1 天：**2 天裕量足够，且有余**（1 天 + ε 已够）；但文稿的关系式要写成严格不等式并把 δ 的上界点名（R10-5 N10-2）。n = 10（7 把钥）：δ = 0、1 成立（`B12_ue53_d0_n10 / _d1_n10`，1 196 608）。
- **起算口径（D2-15 的两句）**：“自退出请求或最后入届取晚者” 与 “解绑中不入选 Working” 任一成立即够——只按退出请求起算且解绑中仍可入选 ⇒ I-15 违例（`B12n_req_nosel_off`：席位早早提退出、照旧被选进小届，解绑期在该届还能签时就满了）；只留其一都成立（`B12_req_nosel_on`、`B12_late_nosel_off`）。两句并用是纵深。
- **纯签名轮换的链（129 席届 / D2 各届；I-16）**：`rotate / approve` 龄 ≤ 26 天 < 35 天，`InvI15 ∧ InvI16 ∧ InvI79` 成立（`B12_pure_ue35_d0 / _d2`，10 644 158）；解绑期取 26 天时买来的钥可轮换链（`B12n_pure_ue26_d0`，`InvI16` 违例）。
- **(A′) 回归**（`CoreV12D1Auth`，`V12` 全开重放 TLA-9）：`OvhC ≤ 50`、`OvhA ≤ 25`、`ovhF = 0`、`InvGradHardAuth`、`InvNoForgedBySmall` 成立（`D12b_6_ovh_cap`、`_nocoop` 各 3 511 134，量出 50 / 25；`D12b_6_ovh_grad_cap` 42 558 832；带退出时钟的 `D12b_6_ovh_cap_exit` 见 R10-7）；`InvOutageWindow` 成立（`D12b_6_regout_window`）；负控 `D12bn_6_*` 五条照旧（界紧 49、(B) 变体、`signAlive` 放宽、去 (A′) 的停证、51 天可达）。
- **R11-M4 量出（`TrackExitAfterSwap`）**：锚登记自 T_s 起停证、诚实小届在某天签出换库授权并当天 `proposeHot`（`B12m_exit_after_swap`，停证日遍历 15 个值、存活联署的周相位遍历 7 个值，穷尽）：`executeHot` 当刻两只退出时钟**已满**的最小签名届龄 = **30 天**，**未满**的最大签名届龄 = **41 天**——即届龄 ≤ 29 天签出的换库一定“不带退出”，≥ 42 天签出的一定“换库后即可被推入退出”，30–41 天视停证落在届龄的哪一天与存活联署的周相位而定。与说明 27 v12 的“约 30–40 天”、C.5 第 61 项的 30–43 天相符（模型里停证日的届龄为 2–8 天，故上沿 41）。两种情形都可达（`B12m_exit_reachable`、`B12m_noexit_reachable`）。没有接进 `CoreV12D1Auth` 的 `RegOut` 配置（附录的建议位置），而在 `CoreV12BKey` 里按同一口径单独建。

#### R10-4.7　C.1 第 7 项：(A′) 的适用边界（说明 27 v12）—— **闭合；(b) 可达（观察，交复审 v12）**

- (a) `InvPiiCosignAge`（被接受的 P-ii 联署 ⇒ 联署链届龄 ≤ 26 d）成立，同时 `InvGradHardAuth`、`InvNoForgedBySmall` 成立（`D12_7_cos`：被俘获的窗内小届、锚登记自第 10 天停证，15 658 681）；负控：P-ii 行去掉自己的龄核 ⇒ 违例（`D12n_7_cos_noage`：届龄 26–51 天的小届经 (A′) 签出的 `approve` 被用作联署）。这条性质是 §4.5.4 P-ii 行的转写，负控说明它有判别力；要点是那一行**必须自核**，不能只靠 `approve`。
- (b) “届龄 > 26 d 的窗内小届 `approve` 被合约接受”可达（`D12o_7_approve_old_reachable`）——合约分不出 `h` 的类别，`ADD(s)` 的联署同此；是否在合约里另排除 `ADD` 交复审 v12（§12.4 第 70 项）。

#### R10-4.8　C.1 第 8 项：`<`、保留、跳板合跑 —— **闭合**

- 负控（合跑配置里照旧查出）：`V12 = {}` ⇒ `D12n_8_v11_heldwitness`（`InvHeldWitness12`，600 个状态处）、D2 链 `D12n_8_d2_v11`（`InvNoAdvClear`）。
- 正控：D2 链（n = 24）`D12_8_d2_pii_pi` 成立（R10-4.3）。D1 的合跑配置（TLA-9 `D11_9_pii_then_piii` 的常量，至第 77 天）首次运行带了 `InvBrakeGapBounded`，而该配置没有“P-i 当天提”，在 2 944 万个状态处停在这条性质上（`D12_8_pii_then_piii`，同 N10-1，不是新问题）；去掉它重跑：`InvDeadClearSafe`、`InvNoResurrect`、`InvNoAdvClear`、`InvDevReach`（每次背离，29 天界，量出 24 天）、`InvNoFalseDev`、`InvHeldWitness12`、`InvRecoverReachHeld12` **穷尽成立**（`D12_8b_pii_then_piii`，**94 625 846**；非严格块头时间、v12 节点规则）。同一配置加“P-i 当天提”与候选 `NoDispPi`，`InvBrakeGapBounded` 成立（`D12c_8_pii_then_piii_gap`，94 043 576；77 天时域内缺口最多 5 天）。

#### R10-4.9　C.1 第 9 项：`vo` 容量与 `rotate` 不挤出在期叫停 —— **闭合；全范围（写入值龄 ≤ 26 天）首次穷尽；D1 侧补建（过近似）成立**

- **D1 侧**（`StopOn`：对手可随时令一切 `rotate` 回退 7 天，R10-2 (7)）：`InvDevReach`（29 天界）、`InvNoAdvClear`、`InvDeadClearSafe`、`InvNoFalseDev` 成立，量出背离至换回 24 天，与不带叫停的同一配置相同——`D12_9_stop_t63`（伪造 129 席记录，至第 63 天，**55 826 587**，穷尽）对 `D12_9_nostop_t63`（9 811 679）；伪造 10 / 129 席记录、非隔离的 `D12_9_stop_fn_t63` 1 800 s 未跑完（1.44 亿，无违例，**有界**）。第九轮“`RotGuard` 对 `InvDevReach` 只能无影响或有利”的推断由此机检（在比真实规则更强的阻挡下仍成立）。
- **`CoreV12VetoCap`**：负控 `RotGuard = FALSE` ⇒ `C12n_vo5_dev_noguard`（`InvVoRot`）、`ReGuard = TRUE` ⇒ `C12n_vo5_reguard_devexec`（`InvDevExec`）复现；`InvVo` 全式在 P-ii 入区下违例（`C12o_vo5_dev_invvo_all`，预期，观察）。**正控，全范围**（P-ii 写入值龄 ≤ 26 天，即合约允许的全部；P-i / P-ii / P-iii 三类入区合并，`RotGuard = TRUE`）：`InvVoRot ∧ InvVoRe ∧ InvRotateEventually` **穷尽成立**——`C12_vo5_dev`，**561 407 832 个状态**（16 线程，2 090 s；TLA-9 在 3.94 亿处有界）。量出：被挡的轮换最多等 **7 天**；P-ii 入区挤出项的最大剩余 **2 天**（≤ 7 d，I-67 v12、C.5 第 63 项）；解挡时 `act[0]` 届龄最大 30 天（> 26，即写入值龄大时被挡的轮换会超龄、转由超龄重锚恢复，与说明 26 一致）。全范围包含 `lag6 / lag20` 的全部行为，所以这两条与回归 `C12r_vo5_xsel` 没有另跑（模块与 `CoreV11VetoCap` 只差模块名，`mkcopies12.sh` 后 `diff` 为空；TLA-9 的 199 631 236 / 373 819 590 / 60 889 968 仍适用）。

#### R10-4.10　C.1 第 10 项：全集回归 —— (a) 见 R10-4.0；(b) 见下

- **(b) `V12` 全开重放 TLA-9 的运行**（只改 `V12`，其余常量、不变量原样）：C.1 第 1、6、7、9 项与 C.2 第 13 项的 20 条（`D12b_*`：`_1_pgen_isolated` 18 145 687、`_1_pgen_isolated_fn` 30 644 049、`_1_pgen_cancel_live` 42 226 540、`_7b_dev_e7_isolated / _e7 / _e7_fn` 18 145 687 / 42 226 540 / 77 707 274、`_6_ovh_cap_exit` **160 477 487**、`_6_ovh_grad_cap` 42 558 832、`_9_cell_ownrec(_cap)` 15 371 137 等）与 A 组代表配置 23 条（`D12ba_*`，最大 44 256 364）**全部穷尽成立**，量出值与 TLA-9 相同（恢复 23 天；`approve` 悬垂 50 / 44、`signAlive` 25；背离至换回 23 天）；届长 {7, 9} 的 `D12b_a_1_stay_e79`（4 184 840）在 TLA-9 的节点规则常量下仍量出 25 天，v12 节点规则下 23 天（R10-4.5）。
- **TLA-9 的负控与探针 48 条**（`D12bn_*` 33、`D12ban_*` 14、`D12bp_*` 1）在 `V12` 全开下**全部照旧查出**。

#### R10-4.11　C.2 第 11 项：零权重读者两支 + 后继值表述（R11-L5、R11-L9；信标 v2.10 §4.6、§8.5 第 11 条）—— **闭合**

`CoreV12Pin`（4 名持钥成员、门限 3、`DUE` = 1 窗、第 7 窗弃置）。回归：`Pn12r_pin_base` 3 217 = `Pn11r_pin_base`。

- **负控**：读者只认“份额上链”一支（v2.9）⇒ 被提议者审查一窗的诚实成员被计非零权重（`Pn12n_reader_v29_censored`，`InvZeroWeightCensored`；`traces/C2-11_neg_…txt`：第 1 窗其份额被压、钉高仍待补，记录写入；第 2 窗他人份额先行补齐，它的份额成了无效交易，永远上不了链）。v2.8 规则、取顺延副本、无搁置上限、后继取已定稿钥轮、怠工记录进罚没五条旧负控照旧（`Pn12n_*`）。
- **正控**（v2.10 两支）：`InvZeroWeightCensored`（被审查一窗的诚实成员的记录恒按零权重）成立——审查一名 / 两名诚实成员、另有成员丢份额（`Pn12_reader_v210_censored`、`_both`、`_lost`）；`InvRerollUnknownAtShelve`、`InvShelveBounded`、`InvPinnedUnique`、`InvWithholdNoSlash`、`InvWithholdComplete` 同时成立。第九轮 C.2 第 12 项的七个配置在读者开启下全部成立（`Pn12_pin_base … Pn12_deal_starts_at_abandon`）。
- **观察**：连续审查两窗 ⇒ 非零权重（`Pn12o_reader_v210_censored_2w`，文稿“审查连续两窗才产生非零降权”，预期）。**R11-L9**：对手在后继轮过半时，发牌开始后“可在候选组钥间择”可达（`Pn12o_advmaj_successor_pick`），而同一配置的 `InvRerollUnknownAtShelve`（**弃置决策时**不可知）成立（`Pn12_advmaj_successor`）；基线（后继轮不过半）下不可达（`Pn12o_baseline_no_pick`）。与 v2.10 的表述一致。
- `InvZeroWeightCensored` 在这个小模型里接近规则的转写（记录、份额、离开待补三个时刻的比较），负控说明它有判别力；衰减与累计不改资格（C.3 第 20 项）未做。

#### R10-4.12　C.2 第 12 项：毕业交叉核按高度比较（R11-L4；§4.6.6 §7.2 v12）—— **闭合（缩小实例；两条向量各有正负控）**

`CoreV12Grad`（G = 4 代 183、4 取 3、兜底第 9 窗；条目高度 = 2 × 窗号，毕业窗内较早的未毕业条目高度少 1）。回归：`Gr12r_base` 2 999 650 = `Gr11r_base`。两条必备向量各立成负控与正控：(1) “段前一窗不合格且已装入”——`W_g` 取“前一窗”时该片永久翻不了档（`Gr12n_vec_prev_window`，高度式也救不了，`Gr12n_vec_prev_height`：卡在 (ii)）；`W_g` 取连续段最后一个合格窗时 `InvNoStuck`、`InvGradCross12`、`InvFlipNotBlockedByLaterBad`、`InvGradNeedsRun`、`InvDepositPostGrad` 成立（`Gr12_vec_last_height`，6 070 693）。(2) “同窗内 `grad_height` 之前的未毕业条目”——窗号式下 `lastZeroW = W_g`，(iii) 永不成立（`Gr12n_vec_early_window`）；高度式下同一组性质成立（`Gr12_vec_early_height`，6 499 903），且 `Grad` 可达（`Gr12p_grad_early`）。高度式下重放第九轮配置：`Gr12_cross_segment_s`（6 070 693，与窗号式逐值相同——无“同窗较早条目”时两式等价）、伪造毕业位的 `Gr12c_forged_t6`（`InvForgedFlipCleanG11`、`InvForgedSegCovered`，1 123 776）、新片 12 窗 `Gr12c_newshard_t12`（2 290 754）成立；负控去 (iii) ⇒ `Gr12cn_no3_seg_t6`、v9 式 ⇒ `Gr12n_v9cross_laterbad` 照旧查出。去 `gradHSeen`、v10 段尾式两条负控与 14 窗 / 12 窗有信任窗的两条正控为缩短轮末用时没有重放（R10-6）。

#### R10-4.13　C.2 第 13 项：EV-G1 / G2 成立即除名（R11-M3；§4.6.7.7 v12）—— **闭合（缩小常量）**

`CoreV12Latch`（基金会 4 席、`LN` = 8、9 个对手身份自成门限 T(13) = 9）。回归：`L12r_latch_base` 1 502 = `L11r_latch_base`。

- **负控**：不除名 ⇒ 停桥后经定向重钉，同一批身份再停一次（`L12n_noexpel_restop`，`InvConflictStopOnce`，1 200 个状态处）。
- **正控**（除名 + 重钉）：**`InvConflictStopOnce`**、`InvExpelBudget`、`InvConflictStopNeedsQuorum`、`InvNoNewLeverG` 成立——对手总身份数 9（恰够一次）时第二次停桥**不可达**（`L12_expel_once_ab9`，含 `ProbeNoSecondStop`）；总身份数 18 时第二次停桥可达，但用的全是新身份（`L12_expel_once_ab18`、`L12o_expel_second_stop_fresh`）——“约 49 个身份可停桥一次”的“一次”按身份成立，再停一次要另备同样多的新身份并再过一遍净增上限。锁存前的冲突置停本身照旧可达（`L12x_prelatch_conflict_stop`，文稿保留的残余）。第九轮 C.2 第 14 项的其余配置在除名开启下性质不变、不同状态数与第九轮相同（`L12_latch_base` 1 502、`_shrink` 3 165、`_advE` 4 858、`_advE_shrink` 12 458、`_run3` 1 834、`L12_24_fill_slow`），“带人数地板”“冲突只告警”“自创世合取”“规模达标即锁”四条负控照旧查出（`L12n_*`），锁存后少数弃签即挡的残余照旧可达（`L12x_R10M5b_*`）。
- 数值：49 / 73 / 23 窗、12 / 30 / 72、48 / 55 窗由 `../v10/stats10.py` 原样重跑，与第九轮相同（`stats12.out`）。

#### R10-4.14　C.2 第 14 项：B18 / B21 新模型的第二人复核 —— **做了：逐模块重读、对照文稿重推、原负控重跑、每模块一条新变异全部查出；结论：性质成立的结论不变，另记四处“模型比文稿弱 / 幽灵量与规则同源”的缺口（都不改变第九轮的正控结论）**

复核人 = 本轮代理（未参与第九轮建模）。做法：读 `CoreV11Dual / Adv / GrSet / GrBond / Quota` 与 `CoreV11Latch` 的三个新幽灵量的全文；对照 CORE v12 §4.6 第 13、14 条、§4.6.7 与 GR 设计 §9.4 重推每条性质；由 `mkrev12.py` 给每个模块加一个复核人变异开关（中性值 = 第九轮模块，逐值回归见 R10-7 的 `U12v_*`（921 / 1 106 / 6 379 / 1 530 / 1 165 / 1 165）、`AD12_order`、`GS12_draw_*`（4 765 / 2 792）、`GB12_unbond43_nofreeze`（25 702 311）、`Q12_two_exit_step`）；第九轮各负控在新模块下重跑；三条“近于规则转写”的性质另立不同写法的等价式。

| 模块 | 性质定义与文稿一致 | 抽象是否保守 | 负控有判别力（第九轮负控 + 复核人新变异） |
|---|---|---|---|
| `Dual`（双层见证闸） | **基本一致，一处偏弱**：`InvDualGate / InvDualGateLatched / InvSetCustodyG / InvCrossConflictStopOnly / InvPreLatchAbsentNoBlock` 与 §4.6.7、GR §9.4 第 1、3、7 项相符；**`InvNoFrozenDual` 只查“重钉后不冻结”，GR §9.4 第 2 项后半“任一层持续缺席时退出时刻区间 = 第五轮单层值”没有进模型**（第七轮起如此，结转缺口）；第 11 项“`GF` 为 1 时入金为假”按 CORE（只公示）不建，与第九轮相同 | **层签名二值**（“真 / 假”）：保守——多个不同的假摘要并成一个只会少报冲突、多成熟。**锁存条件一位许可**：保守（任取的超集）。**“冲突总有人举证”不保守**：它是 `InvForgedNeedsGAbsent`（锁存前、诚实复核层在场时伪造摘要不成熟）的**前提**，不是模型能证的结论——新变异 `ConfLazy`（冲突可不被举证）下该性质违例（`U12n_conflazy_advE`），而锁存后的 `InvDualGateLatched / InvSetCustodyG` 不依赖举证，照旧成立（`U12_conflazy_advE_postlatch / U12_conflazy_advG`） | 第九轮六条负控照旧查出（`U12vn_*`）；新变异 `ConfLazy` 查出 |
| `Adv`（`advanceSets` 次序） | 一致（GR §9.4 第 10 项）；`InvAdvanceOrder` 是规则的转写——另立逐步式 `PAdvStep`（每次调用两集同幅推进、两环各追加恰好那么多窗、不越过已成熟条目），与状态式互不引用 | 只有“成熟序列 + 两条集链 + 两只环”，条目按 c 升序成熟（检查点按序接受、各等 `T_PEND`）——中性 | `latest`、`split` 照旧查出（`latest` 也被 `PAdvStep` 查出，`AD12n_latest_step`）；新变异 `skip`（追赶时两集直接跳到最新、环只补 `ADVMAX` 窗）被状态式与逐步式分别查出（`AD12n_skip / AD12n_skip_step`） |
| `GrSet`（复核索引与抽样） | 一致（GR §9.4 第 9 项；I-56）；`InvIndexAppendOnly` 用幽灵量 `moved`，是转写——另立 `InvSnapCells`（任一过去的长度快照所计入的格，其登记窗不晚于该快照），不用幽灵量；**原性质没有覆盖“已置空者不入选”**，另立 `InvNoBlankMember` | ≤ 4 格、每集 2 席、种子遍历：小规模，非保守也非不保守（范围内穷尽）；“任何格可被置空”是超集 | `live`、`reuse` 照旧；`reuse` 也被 `InvSnapCells` 查出；新变异 `stale`（按快照时的置空状态取合格集，快照后退出者仍入选）被 `InvNoBlankMember` 查出，而 **`InvDrawFrozen` 对它不敏感**（`GS12o_stale_frozen`，见运行表）——即第九轮的两条性质合起来不排除“退出者仍被抽中” |
| `GrBond`（解绑与出罪） | 一致（GR §9.4 第 5、6 项；I-59）；“定向重钉装入的集与正常装入同一算术”复核成立：集的有效期自派生块 `τ*` 起算、Draining 不入选，所以最后入集时刻 ≤ 签名可被接受的最晚时刻 − 0，与 `Sign` 用的 `oT` 一致 | 一名成员、一份签名（恒为其**最后**进入的那个集所签——对解绑最不利的一份）、一份证据：对 `InvUnbondG` 保守；停链 ≤ 10 天是范围限制 | `unbond35_nofreeze`、`sig_no_ttl`、`slash_first` 照旧；新变异 `UnbClock = "time"`（解绑只按块头时间、不取块数）在停链下被 `InvUnbondG` 查出（`GB12n_timeonly_nofreeze`）——证据时效是“时间**或**块数”，解绑必须是“时间**且**块数”。另量出 43 天的松紧：42 天成立、41 天违例（`GB12o_unbond42_nofreeze / GB12n_unbond41_nofreeze`） |
| `Quota`（额度、`G2 / liftBoot`、两片） | 入金闸与 §4.6 第 14 条逐项相符（`C + a ≤ Σ_{未 G2} Q`、按片近似、G7、三支人数条件）；**`InvCapBound` 的额度合取项用幽灵量 `capBad`，而 `capBad` 与闸引用同一个 `SumQ` 算子——闸式若写错，性质跟着错，查不出**。本轮把闸改引 `GSumQ`（可变异）、幽灵量保留文稿式，并另立不用幽灵量的逐步式 `PDepStep`（任一入金步之后余额 ≤ 入金前按文稿独立写出的 ΣQ）与状态式 `PBalCeil` | “负债 = 余额”：中性——额度条件与 G7 是两个独立合取项，各自成立不依赖二者相等；`G = 2 / 3`、金额以 1 000 万为单位是范围限制；两片模型里“ΣQ 只对未 G2 片求和”与“对全部片求和”**分不开**（一片到 G2 须另一片已 ≥ `Grad`，其时 Q = 上限，天花板先起作用），要第三片才分得开 | 第九轮四条负控照旧（R10-4.16）；新变异 `SumMode = "exited"`（闸把已退出片的额度也算进 ΣQ）被 `InvCapBound` 与 `PDepStep` 分别查出（`Q12n_sum_exited / _step`） |
| `Latch` 的三个幽灵量 | 一致（§4.6.7.2a；GR §9.4 第 8 项）：`advStopSmall`、`forgedNoStop`、`leverBad` 都是门限算术的直接推论（`2 T(n) > n`、`a + off ≤ n − T(n)` ⇔ 诚实在线 ≥ `T(n)`），对 `T(n)` 的取法不敏感 | 身份只计数、同一步内对手身份同签一种：对“所需身份数”类性质无损 | “带人数地板”“冲突只告警”照旧；新变异 `ConfMin = "one"`（一份复核签名即可作冲突证据）被 `InvConflictStopNeedsQuorum` 查出（`L12n_conf_one`），其余两条在该变异下的结果见运行表 |

复核人的判断（独立于第九轮）：(1) 六个模块的正控结论都立得住，范围限制如实；(2) **不宜当闭合引用的两处**——`Dual` 的锁存前保护以“有人在 `T_PEND` 内举证”为前提（文稿已这样写，模型只是把它当了假设）；`InvNoFrozenDual` 没有覆盖 GR §9.4 第 2 项后半；(3) `GrSet` 应把 `InvNoBlankMember` 列为必须性质；(4) `Quota` 的 `ΣQ` 求和范围要到三片模型才有判别力，开第三片之前补。

#### R10-4.15　C.2 第 15 项：移交 ES-D4 项的模型（O9-5、O9-6）—— **不能闭合：ES-D4 没有定稿口径；只查了候选**

- **O9-5 (a) `W_g` 下界**（候选开关 `WgLow`，不是文稿）：锚登记另核 `W_g ≥ 激活窗 + G − 1` 时，TLA-9 `Gr11o_forged_cleanG_allbad_s` 那条轨迹（所称段伸出激活之前）**没有消失**（`Gr12o_forged_cleanG_allbad_wglow`，`InvForgedFlipCleanG` 仍违例：伪造方改报一个不早于 G 的 `W_g` 即可）——该下界只挡“显然为假的段”，伪造位之后装入的不合格窗不推迟翻档这一点不变（文稿措辞如此）；带下界的 `Gr12c_forged_t6_wglow` 没有跑。
- **O9-5 (b) `gradHSeen` 毒化**：在高度式下照旧可达（`Gr12o_ghs_poison`，R10-7）；处置口径（定向重钉时重置 / 换不继承该值的锚登记）ES-D4 未定，没有可建的规则。
- **O9-6 按片近似**：带 `C_s + a ≤ Q_s` 时 `InvShardWithinOwnQuota` 与其余性质成立（R10-4.16 的 `Q12c_*`），去掉 ⇒ `Q12o_no_pershard` 复现。它能否由“观察”转为“必须性质”取决于 D4-18 是否把按片条件写成硬约束——文稿目前仍是“ES-D4 定细节”。

#### R10-4.16　C.2 第 16 项：TLA-9 C.2 第 12、13、15、16 项回归 —— **闭合（性质不变；个别次要重放未跑，写明）**

- 第 12 项（信标后继钥轮）= R10-4.11，七个配置与五个负控在 `CoreV12Pin` 下性质不变。
- 第 13 项（D2-12 硬约束）：`V12` 全开重放 `D12b_13_d212_d2closed_d2cap / _d2open_d2cap / _honest_d2`（10 599 / 163 780 / 4 422 707）成立；负控 `D12bn_13_any_honest_d2_rotate / _hardcap / _piii`、`D12bn_13_d2cap_rotate_d2open` 照旧。
- 第 15 项（双层见证闸其余性质）：`CoreV11Dual` 无 v12 开关，原样重放 `U12r_dual_off / advE / advG`（339 / 687 / 687）、`U12_dual_off / advE / advG`（921 / 6 379 / 1 530）与三条负控，逐值相同；其余见第二人复核的 `CoreV12Dual / Adv / GrSet / GrBond`（R10-4.14）。
- 第 16 项（额度、`G2 / liftBoot`、两片）：`CoreV11Quota` 原样重放 `Q12c_two_money`（2 893 080）、`Q12c_two_exit`（11 841 564）、`Q12b_two_tiers`（682 404）、单片三条（37 313 / 37 313 / 28 959）成立，逐值相同；四条负控与 `Q12o_no_pershard` 照旧查出。`Q12c_two_reglie / _two_forgepv / _two_backstop` 为缩短轮末用时没有重跑（模块无 v12 开关，TLA-9 的结果适用）。

### R10-5 发现与建议

本轮没有发现盗取、多付、改去向类问题。v12 的三处 CRV 判据改动（`<`、`piiiHeld` 两合取项、`rotate` 的角色条件）与三处节点规则改动（不可复用、签已 final 的头、`deadline″ ≤ +1 d`）在模型内都起作用：各自的正控成立，回到 v11 规则或指定变异的负控全部查出。新增两条须主会话定口径的（N10-1、N10-2），都**不改 CRV 字节**；其余为观察与订正。模型里的候选开关只有一个（`NoDispPi`，N10-1 的候选节点规则，不是文稿）。

#### N10-1（中；说明 25 v12 / I-75 v12 / §11.12 第 10 条 / 知-89 / C.5 第 60 项；节点规则或披露，不改 CRV 字节）“D1 刹车缺口至多约 17 天”不成立：P-iii 提案会顶替临到期的 P-i，量出 36 天；带一次被作废否决时 85 天

- **违例**：`D12_4a_gap`（`InvBrakeGapBounded`；`traces/N10-1_…txt`，迹的逐日说明见 R10-4.4）。v12 的“链未超龄”合取项确实让保留在链超龄时终止、P-i 随后可提——但 P-i 的 21 天时间锁内只要 Working 复回 129，诚实方按现行节点规则（CRV-NODE-13 / GBC-29 (d)）就会为新的 final 头记录提 P-iii，而合约许 P-iii 顶替待生效的 P-i（说明 21），时间锁重新起算。P-i 本来在 `act[0]` 届龄 68 天执行（缺口 17 天），被顶替后最迟到约 68 + 21 天。量出：无刹车连续最长 **36 天**（`D12o_4a_gap_total_track`，穷尽）。不需要对手。
- **另一条路（多片，或执行时 D2 两三天签不出）**：P-iii 到期当天被其它片 D1 链否决、作废后再等 72 h，提案记录超过 25 天写不进去而 Working 已回落——它不满足保留，也不是“已不可执行”（死判据只看 `authGen`），占格到 `readyAt + 30 d`，P-i 提不进去。量出 **85 天**（至第 140 天的时域内，`D12o_4a_gap_veto1_track`）。这一条在 v10 就有（复审 v10 R10-L5 的“P-iii 至迟 51 天过期”），不是 v12 引入；v12 说明 25 的“与 v10 同界、约 17 天”只对“保留 → 超龄 → P-i 直到执行都没人再提 P-iii”这一条路成立。
- **后果**：这段时间里 D1 在以太坊侧没有刹车（`act[0]` 的叫停发出权止于届龄 51 天，`act[1..2]` 更早）；D2 的刹车不受影响；小届本无授权，不动资金去向。性质与 R11-M2 相同，只是从“无界”变成“有界但不是 17 天”。
- **候选（已机检，`NoDispPi`）**：节点规则加一句——**格内有未过期的 P-i 且锚登记成熟读口可用时，成员不为同一条链的 P-iii 提案联署**（新 129 席届不签 `RECOVER_SELF`、同片 D2 不签 `RECOVER`），让 P-i 先到期；P-i 写入的就是成熟头，Working 已复回 129 时它直接把授权带回来，且不晚于被它让路的 P-iii。其下缺口 **18 天**（17 天 + 1 个粒度）穷尽成立（`D12c_4a_gap_nodisp / _smallcap / _e79`）。**代价**：成熟读口在 P-i 到期前坏掉时恢复变慢，量出 t₀ + 44 天（文稿 23 天；`D12c_a13_text_nodisp_track`）；见证链完好时仍是 23 天。否决致占格的那一条它管不到（候选下 46 天）。
- **建议（主会话定）**：取候选规则，落在 CRV-NODE-13 与 D3 GBC-29 (d)（提案联署的前置加一项），I-64 v12 的前提加“P-i 待生效期间以 P-i 为先；成熟读口不可用时方提 P-iii”，I-75 v12 / 说明 25 / §11.12 第 10 条 / 知-89 的“约 17 天”写明两个前提（P-i 不被顶替；P-iii 到期时可执行），多片下“被作废的否决使 P-iii 写不进去后仍占格 30 天”如实披露。**不建议**为此动合约（例如“P-iii 不得顶替 P-i”要改 `proposeChainOp` 的字节，且会把 P-i 执行不了时的 P-iii 也挡住——TLA-8 `D10n_6_nodisp_mono` 的反例）。**三原则**：① 刹车属安全、多等属活性，候选把缺口从 36 天收回 18 天，不放宽任何授权条件；② 无新角色、无开关，只是两类既有签名人多核一个链上可读的事实（`chainOpOf(c)`）；③ 治本——缺口的成因是“后来的提案把先到的顶掉”，在提案的签名处收口，而不是把 36 天写进披露了事。若主会话取“只改披露”：把界改为“约 38 天（17 + 21）”，同样须写明否决一支。

#### N10-2（低；§4.6.3 v12 / D2-15 / I-79 / 说明 27 v12 / 附录 C.1 第 6 项；文字，不改 CRV 字节，不改常量）I-79 的关系式须写成严格不等式并点名时钟差上界：`U_E^boot = 53 d` 在块头时间恰超前 2 天整时差一个时刻

- **结果**：`B12_ue53_d2_n7`（`InvI79`）、`B12x_ue53_d2_n7_i15`（`InvI15`；`traces/N10-2_…txt`）。钥可买的最早时刻是块头时间 = 起算点 + 53 d；块头时间超前以太坊时钟 δ 时，合约其时看到的届龄 = 53 d − δ；`approve` 的条件是届龄 `≤ 51 d`。δ = 2 d 整 ⇒ 届龄恰 51 天，被接受。δ = 0、1 天成立；52 天在 δ ≥ 1 天时违例，51 天恒违例，54 天在 δ = 2 天时成立（R10-4.6 的表）。
- **定性**：不是实际风险——δ 受“合约拒未来块头时间”的 ε 与 D3 检查点前置第 12 项的 Δ 约束，是秒到分钟量级；53 天有约两天的余量。问题在文字：§4.6.3 写的是“`U_E^boot ≥ AGED_STOP_MAX + 2 d`”“2 d 为时钟裕量”，附录写“δ ≤ 2 成立”，而成立的条件是 **`AGED_STOP_MAX + δ_max < U_E^boot`（严格）**。
- **建议改法**：I-79 与 D2-15 写成“授权类签名的届龄上界 + 块头时间可超前以太坊时钟的上界 `δ_max` **严格小于** 签名人解绑期”，`δ_max` 引用既有常量（锚登记 ε / D3 Δ，不另立），门禁 68 对拍时按严格不等式核；53 天不动。回答附录的问题：2 天裕量**足够且不紧**（1 天 + ε 即够），**不是必要的最小值**；留 53 天是余量，不必改成 52。**三原则**：① 把端点也关上，不降安全；② 无新角色；③ 治本——把前提写成机器可核的不等式，而不是“约 2 天”。

#### 观察项

- **O10-1（N9-1 的收尾）**：`<` 在块头时间任意停滞（不回退）下对诚实链恒假，与同时间戳串的长度无关（`D12_1c_d2tgt_lag0…3`，至 9 452 万个状态穷尽）；被俘获的出块方把块头时间压后几个粒度，P-ii 两支同假的时长就多几个粒度（`D12_1c_d1cap_lag1_e9`，有界；紧一天违例）——I-74 的“成熟时延 + 一个粒度”里的“一个粒度”实为“块头时间相对实际时间可落后的量”，由 D3 第 12 项的 Δ 封顶，前提是 D2 诚实。建议 I-74 v12 把这一依赖点名。
- **O10-2（(e5) 是必要条件）**：没有“`deadline″` ≤ 签名时本机时间 + 1 d”时，回落支有两条可写（`D12o_5a_latest_e5_26_pc1f`）；v12 把 (e5) 当作“两稿对齐的补写”，实则 `PC1f` 靠它。不改文稿结论，建议说明 24 v12 (3) 把这句话写明，门禁 71 / 72 给 (e5) 一条负例向量。
- **O10-3（已回到已提交记录的链上，待生效 P-ii 照常执行）**：见 R10-4.3。背离方纯签名轮换回已提交记录后，那份 P-ii 清不掉、到期执行（一次多余的重锚：`gen += 1`、`act[1..2]` 清空、三项入 `vo`）。按说明 23 的设计如此（清格权不给被驱逐方）；I-74 / I-68 的文字可补一句“P-ii 的执行不以执行时 `act[0]` 仍为非已提交记录为条件”。
- **O10-4（`InvRecoverReachHeld` 的写法）**：附录 C.1 第 4 项把它原样列为正控；v12 下须带“提案到期后链未曾超龄”的前提（`InvRecoverReachHeld12`），否则按字面违例（`D12_4_hold_stay_23d`）——这是说明 25 v12 自己写明的对价，附录的性质栏与 I-64 v12 的行文应同步。
- **O10-5（空负控）**：“P-i 可顶替保留中的 P-iii”在 v12 下不可达（P-i 要链超龄、保留要链未超龄），附录 C.1 第 4 项的这条负控无从复现（`D12n_4c_pi_disp_held`）；说明 25 里“不取‘P-i 可顶替保留中的 P-iii’”一句在 v12 下已是空话，可删。`xhead` 关的负控在 v12 节点规则下被诚实 D2 掩住（R10-4.5），同理只在 TLA-9 的节点规则常量下复现。
- **O10-6（R9-7 的记录口径）**：第九轮 `lists/00–04` 的运行出自订正 `xblk` 之前的模块，其中含 P-ii 的配置（`D11_1_* / D11_2_*`）的不同状态数与定稿模块不同（`D11_1_pgen_isolated` 29 183 526 对 18 134 266）；性质结论不变。附录 C.1 第 10 项 (a) 所列对照值应以定稿模块为准（R10-4.0）。
- **O10-7（按前缀分情形无效）**：附录 C.4 建议的“按固定届长序列拆配置”对 {7, 9} 不奏效——前三届固定为 7、7、7 的一支与不拆时一样大（`D12_1b_e79_p777`，1 800 s、1.10 亿未完），状态主要长在第 21 天之后。奏效的是加“Working 单调”前提（R10-4.1 (b)）。
- **O10-8（C.6 的对应）**：第 1 条见 O10-1；第 2 条（保留中刹车失效的时长）见 N10-1；第 3 条（D2 在线时延）：提案联署晚 1 天 ⇒ 恢复 24 天（R10-4.5 (b)），执行联署晚到的效果未建；第 7 条（`ADD` 的 (A′) 批准）合约上可达（R10-4.7 (b)）；其余不在模型内。

### R10-6 局限、未做与操作记录

**仅有界（不得当闭合结论引用）**：D1 链、真实届长可变的不加前提配置——`D12_1b_ns_lt_e79_t63`（1 800 s，1.05 亿）与其 3 600 s 的重试（R10-7 的 `D12_1b_ns_lt_e79_t63x`）、`D12_1b_ns_lt_e789_t63`（按 PID 停止，3 549 万）、`D12_1b_e79_p777 / _p779`（前缀分情形，1.10 亿 / 按 PID 停止）、`D12_1b_e789_mono_t63`（带 Working 单调前提仍未完，9 922 万）；`D12_3b_spring_capto28_e79`（1.48 亿）；`D12_1c_d1cap_lag1_e9`（9 500 万）；`D12_9_stop_fn_t63`（1.44 亿）。全部无违例；各有穷尽的相邻配置（恒 7 天 / 恒 9 天；D2 链的 {7, 9} / {7, 8, 9}；带 Working 单调前提的 {7, 9}；`FN = {129}` 的叫停过近似）。量出的最大值在有界行里只是下界。

**局限**

- `CoreV12D1Auth` 仍是一片一条链、天步长；块头时间的“一个粒度”是一天。`LagX` 的前提是 D2 诚实（D3 第 12 项）；`StopOn` 是过近似，不是 `vo` 环本身。`Role = "D2"` 只建了 P-i / P-ii，没有 D2 的 `windowClosed`、多片否决。
- **真实届长 {7, 8, 9} 的 D1 链没有穷尽结果**（{7, 9} 只在“Working 单调”前提下穷尽，R10-4.1 (b)）；按届长前缀分情形不奏效（O10-7）。
- `NoDispPi` 是本轮的候选节点规则，**不是文稿**；它下面的结果只说明该规则的效果与代价，不构成对 v12 文稿的验证。
- `CoreV12BKey` 是新写的小模型：只跟踪 `T_act` 把钥、退出请求日与停证日各取少数几个值、时钟差是常量、解绑只按块头时间（未建块数一支）；R11-M4 的量出按说明 27 v12 的口径建，`Vault` 的待换库闸只体现在“`executeHot` 当刻才看两只钟”。附录建议把退出时钟接进 `CoreV12D1Auth` 的 `RegOut` 配置，没有照做。**本模块无第二人复核。**
- `CoreV12Grad / Pin / Latch` 的本轮新增部分与五个复核人变异开关同为缩小常量 / 抽象，无第二人复核；`InvZeroWeightCensored`、`InvPiiCosignAge`、`InvConflictStopOnce` 近于规则转写，靠负控说明判别力。
- `CoreV12VetoCap` 的 `lag6 / lag20 / xsel` 三条没有重跑（模块正文与第九轮逐字节相同；全范围 `C12_vo5_dev` 本轮穷尽，包含前两条的全部行为）。

**未做**

- C.1 第 1 项 (c) 的 `LagX = 3`、被俘获 D1 自己背离的那一条（`D12_1c_d1cap_lag3_e9`，按 `.skip` 推迟后未跑；`LagX = 1` 有界、紧一天的负控查出）；全时域（84 / 70 天）不加前提的 `D12_1b_ns_lt_e79 / _e789`、带前提的 `D12_1b_e789_mono`（70 天）与 `_mono_t56`；`C12o_cap5_all`（`vetoTab` 取 5 格的观察）。
- 为缩短轮末用时按 `.skip` 没有重放的次要配置（模块无相应 v12 改动或另有等价运行）：`Gr12cn_noseen_seg_t6`、`Gr12n_v10_forged_seg`、`Gr12c_base_t12`、`Gr12b_newshard`、`Gr12c_forged_t6_wglow`、`GB12_unbond43`（带冻结；不带冻结的 `GB12_unbond43_nofreeze` 已跑）、`GB12_exonerate`、`GB12o_timeonly_freeze`、`Q12v_two_exit / _two_money`、`Q12c_two_reglie / _two_forgepv / _two_backstop`。
- C.4：`D11_7b_dev_e79`、`D11_7_dev_e789`、`D11a_13_text_e79` 没有重跑（第九轮 1 200–1 800 s 未完；本轮同构的 {7, 9} 配置在不加前提时同样未完，见上）；`Gr11b_base` 14 窗、`Gr11c_forged_t7 … t9`、`Q11_two_*` 的扩大没有做；`C11o_*` 两条按附录不跑。
- C.2 第 15 项：ES-D4 尚无定稿口径，只按候选开关 `WgLow` 查了 `W_g` 下界、重放了 `gradHSeen` 毒化与按片近似（R10-4.15）；`gradHSeen` 的处置口径无从建模。
- C.3 全部（第 17–21 项）；C.5 第 52–57 项只原样重跑 `stats10.py`；C.6 里不在模型内的观察项。
- 联合复审 v12 未读（按任务要求保持独立）。

**操作记录**

- 全程只在源机器；任一时刻一个 JVM（`.lock`）；常规 8 线程、堆 6 GiB + 堆外 6 GiB；`〈源机器数据盘〉/niumeta-heavy-build.lock.owner` 为空且 1 分钟负载 < 12 时放宽到 16 线程（内存不变），每次放宽在 `results.log` 记 `NOTE relaxed run …`。单次上限 420–3 600 s。没有用 `pgrep -f / pkill -f`；只对 `.pids`（清单进程）与 `runs/<名称>/jvm.pid`（JVM）里记录的 PID 发过信号：按 PID 停止的运行两条（`D12_1b_ns_lt_e789_t63`、`D12_1b_e79_p779`），按 PID 结束的排队清单进程两个（`lists/14`、`lists/M2`，都在开跑前；改为直接启动、逐条取运行锁与主清单交替）；轮末核对 `.pids` 里的进程全部已退出、`runs/*/jvm.pid` 无残留。临时文件全在 `v12/runs/<名称>/`。
- **脚本事故一次**：`rg12.sh` 在 `lists/01` 运行期间被就地改了两次（加 `MCADD / CFGEXTRA`），正在执行的两个实例读到错位的脚本，丢了 `D12r_1_pgen_isolated`、`D12r_7b_dev_e7` 两行日志（运行本身完整，已由各自的 `tlc.log` 用 `log12.sh` 补记，行内注明）。此后凡在用的脚本只做“写新文件 + `mv`”的原子替换（`gen12.sh / rg12.sh / d1z.sh` 各一至两次，见 `NOTE`）。
- **`CoreV12D1Auth.tla` 中途重生成四次**（`mkd1v12.py`；旧文本留作 `CoreV12D1Auth.before_*.tla`）：`d2_final` 的回落支按 GBC-29 v14 (e3) 全文；`ESEQ` 由“定长序列”改为“前缀”；加候选常量 `NoDispPi`（两步）；加幽灵量 `agedR` 与 `InvRecoverReachHeld12`。每次只动各自开关下的分支；`V12 = {}` 的回归在最终模块上重跑（`D12f_*`，逐值相同）。运行目录里各有当次所用模块的副本。
- **清单订正**：`lists/03` 两条因重放模块里已有同名定义而解析失败，在 `lists/12` 重跑；`lists/04`、`lists/06` 里把 `InvBrakeGapBounded` 放进了没有 `PiUrg` 的配置（`D12_4_hold_* / D12_8_pii_then_piii`），运行停在该性质上，不作为这些配置的结论，改由 `lists/15 / 16 / 12` 的 `D12_4d_* / D12_8b_*` 给出；`lists/15` 的 `PHeld12`（前提“此刻未超龄”）被 P-i 执行重置，改为 `lists/16` 的 `InvRecoverReachHeld12`；`lists/13` 的前缀分情形作废（O10-7），余下各支按 `.skip` 不跑。
- `.skip` 机制：`gen12.sh / rg12.sh` 遇到名单里的运行名即记一行 `NOTE deferred` 并跳过，用来把耗时长、优先级低的运行挪到轮末（`lists/90`）。

### R10-7 全部运行一览（由 `v12/results.log` 生成；同名运行取最后一次）

| 运行 | 模块 | 结果 | 不同状态数 | 深度 | 用时 / 线程 | 追踪量 |
|---|---|---|---|---|---|---|
| `D12r_H2a_control_honest` | V12D1Auth | 成立（穷尽） | 51054 | 92 | 4 s/8 |  |
| `S12_d2_lead_lt_lag3` | V12D1Auth | 成立（穷尽） | 8332454 | 60 | 137 s/8 |  |
| `S12x_d2_lead_le_lag3` | V12D1Auth | 违例 InvNoFalseDev | 690 | 11 | 2 s/8 |  |
| `S12x_d2_lead_le_lag3_exec` | V12D1Auth | 违例 InvNoFalseExec | 325451 | 34 | 9 s/8 |  |
| `S12_d2cap_pgenrole` | V12D1Auth | 成立（穷尽） | 25302 | 64 | 4 s/8 | npd=2 dev=24 |
| `S12n_d2cap_nopgenrole` | V12D1Auth | 违例 InvNoAdvClear | 200 | 19 | 2 s/8 |  |
| `D12v_text_prem` | V11D1Auth | 成立（穷尽） | 1491869 | 93 | 12 s/8 |  |
| `D12r_text_prem` | V12D1Auth | 成立（穷尽） | 1491869 | 93 | 14 s/8 |  |
| `D12r_y13_text` | V12D1Auth | 成立（穷尽） | 2580887 | 95 | 27 s/8 | rec=23 |
| `D12r_y14_ovh_cap` | V12D1Auth | 成立（穷尽） | 2692318 | 97 | 28 s/8 | ovhc=25 ovh=25 |
| `D12r_4_hold_forged_small` | V12D1Auth | 成立（穷尽） | 15679171 | 96 | 141 s/8 | held=2 |
| `D12r_3_xhead_veto3_lat1_mono` | V12D1Auth | 成立（穷尽） | 33483400 | 112 | 358 s/8 | rec=37 hage=6 |
| `B12x_ue35_d0_n7` | V12BKey | 违例 InvI15 | 619807 | 61 | 7 s/8 |  |
| `D12r_1_pgen_isolated` | V12D1Auth | 成立（穷尽） | 18134266 | 98 | 251 s/8 | npd=1 dev=23 |
| `D12r_7b_dev_e7` | V12D1Auth | 成立（穷尽） | 42209876 | 100 | 657 s/8 | npd=1 dev=23 |
| `B12_ue53_d0_n7` | V12BKey | 成立（穷尽） | 7036778 | 111 | 56 s/8 |  |
| `D12r_9_pii_then_piii` | V12D1Auth | 成立（穷尽） | 48068138 | 92 | 633 s/8 | npd=1 dev=23 |
| `D12r_2c_ns_lt_cancel_live` | V12D1Auth | 成立（穷尽） | 84193929 | 99 | 1359 s/8 | npd=2 dev=24 |
| `D12r_6_ovh_cap_exit` | V12D1Auth | 成立（穷尽） | 160113918 | 84 | 1695 s/8 | ovhc=50 ovha=25 ovh=50 |
| `D12x_1_lead_ns_le_tp1` | V12D1Auth | 违例 InvNoFalseDev | 398 | 22 | 3 s/8 |  |
| `D12x_1_lead_ns_le_tp2` | V12D1Auth | 违例 InvNoFalseDev | 546 | 23 | 2 s/8 |  |
| `D12x_1_lead_ns_le_tp3` | V12D1Auth | 违例 InvNoFalseDev | 582 | 24 | 3 s/8 |  |
| `D12_1_lead_strict_le_tp2` | V12D1Auth | 成立（穷尽） | 593848 | 66 | 11 s/8 |  |
| `D12n_1_notime_lead` | V12D1Auth | 违例 InvNoFalseDev | 332 | 22 | 2 s/8 |  |
| `D12n_1_rev_lead` | V12D1Auth | 违例 InvNoFalseDev | 252 | 19 | 3 s/8 |  |
| `D12x_1c_d2tgt_le_lag0` | V12D1Auth | 违例 InvNoFalseDev | 156 | 20 | 2 s/8 |  |
| `D12x_1c_d2tgt_le_lag1` | V12D1Auth | 违例 InvNoFalseDev | 221 | 11 | 2 s/8 |  |
| `D12x_1c_d2tgt_le_lag3_exec` | V12D1Auth | 违例 InvNoFalseExec | 325458 | 34 | 9 s/8 |  |
| `D12x_1c_d2tgt_le_lag0_exec` | V12D1Auth | 违例 InvNoFalseExec | 551 | 45 | 3 s/8 |  |
| `D12_1c_d2tgt_lag0` | V12D1Auth | 成立（穷尽） | 301053 | 90 | 8 s/8 |  |
| `D12_1c_d2tgt_lag1` | V12D1Auth | 成立（穷尽） | 9411150 | 90 | 123 s/8 |  |
| `D12_1c_d2tgt_lag2` | V12D1Auth | 成立（穷尽） | 37920103 | 90 | 309 s/16 |  |
| `D12_1c_d2tgt_lag3` | V12D1Auth | 成立（穷尽） | 94524488 | 90 | 1493 s/8 |  |
| `D12_1c_d2tgt_lag3_e789` | V12D1Auth | 成立（穷尽） | 52074684 | 68 | 972 s/8 |  |
| `D12_1c_d2tgt_lag3_tp1` | V12D1Auth | 成立（穷尽） | 3141925 | 60 | 57 s/8 |  |
| `D12_1c_d2tgt_lag3_tp3` | V12D1Auth | 成立（穷尽） | 21517677 | 60 | 354 s/8 |  |
| `D12_1c_d1tgt_d2cap` | V12D1Auth | 成立（穷尽） | 814539 | 63 | 14 s/8 |  |
| `D12x_1c_d1tgt_d2cap_le` | V12D1Auth | 违例 InvNoFalseDev | 529 | 23 | 3 s/8 |  |
| `D12_1a_lead_ns_lt_tp1` | V12D1Auth | 成立（穷尽） | 947959 | 66 | 15 s/8 |  |
| `D12_1a_lead_ns_lt_tp2` | V12D1Auth | 成立（穷尽） | 802930 | 63 | 14 s/8 |  |
| `D12_1a_lead_ns_lt_tp3` | V12D1Auth | 成立（穷尽） | 1757233 | 64 | 24 s/8 |  |
| `D12_1a_pii2_ns_lt_isolated_e9` | V12D1Auth | 成立（穷尽） | 13022311 | 97 | 210 s/8 | npd=4 dev=24 |
| `D12_1a_c_ns_lt_cancel_live` | V12D1Auth | 成立（穷尽） | 84206488 | 99 | 1413 s/8 | npd=2 dev=24 |
| `D12_1c_d1cap_lag1_e9` | V12D1Auth | **有界**（未跑完，无违例） | 95005695 | 53(progress) | 1801 s/8 | npd=6 dev=25 |
| `D12n_1c_d1cap_lag3_e9_tight` | V12D1Auth | 违例 PEpLt | 14609 | 22 | 5 s/8 |  |
| `D12_1b_ns_lt_e79_t63` | V12D1Auth | **有界**（未跑完，无违例） | 104778015 | 56(progress) | 1801 s/8 | npd=4 dev=24 |
| `D12_1b_ns_lt_e789_t63` | V12D1Auth | **有界**（未跑完，无违例） | 35489834 | 43(progress) | 492 s/8 | npd=2 dev=22 |
| `D12_2_ep_strict_lt` | V12D1Auth | 成立（穷尽） | 10117780 | 98 | 158 s/8 | npd=4 dev=24 |
| `D12_2_ep_ns_lt` | V12D1Auth | 成立（穷尽） | 13022311 | 96 | 218 s/8 | npd=4 dev=24 |
| `D12_2_ep_ns_lt_p2` | V12D1Auth | 成立（穷尽） | 13022311 | 96 | 205 s/8 |  |
| `D12n_2_ep_strict_lt_tight` | V12D1Auth | 违例 PEp1 | 324 | 26 | 2 s/8 |  |
| `D12n_2_ep_ns_lt_tight` | V12D1Auth | 违例 PEp1 | 257 | 27 | 2 s/8 |  |
| `D12o_2_npd_ns_lt` | V12D1Auth | 违例 PNpdX | 1442828 | 55 | 27 s/8 |  |
| `D12n_3a_d2_nopgenrole_advclear` | V12D1Auth | 违例 InvNoAdvClear | 197 | 19 | 2 s/8 |  |
| `D12n_3a_d2_nopgenrole_devreach` | V12D1Auth | 违例 InvDevReach | 31759 | 44 | 5 s/8 |  |
| `D12_3a_d2_e7` | V12D1Auth | 成立（穷尽） | 54414 | 94 | 6 s/8 | npd=2 dev=24 |
| `D12_3a_d2_e9` | V12D1Auth | 成立（穷尽） | 62405 | 94 | 6 s/8 | npd=4 dev=24 |
| `D12_3a_d2_e79` | V12D1Auth | 成立（穷尽） | 2390386 | 95 | 53 s/8 | npd=4 dev=24 |
| `D12_3a_d2_e789` | V12D1Auth | 成立（穷尽） | 6306959 | 79 | 138 s/8 | npd=4 dev=24 |
| `D12n_3_pgen_all_advclear` | V12D1Auth | 违例 InvNoAdvClear | 872 | 28 | 2 s/8 |  |
| `D12n_3_pgen_all_devreach` | V12D1Auth | 违例 InvDevReach | 1697916 | 48 | 25 s/8 |  |
| `D12p_3b_land_reachable` | V12D1Auth | 违例 PNoLand | 4490 | 29 | 2 s/8 |  |
| `D12p_3b_redev_reachable` | V12D1Auth | 违例 PReDev | 48282 | 36 | 5 s/8 |  |
| `D12_3b_spring_cap_iso` | V12D1Auth | 成立（穷尽） | 46805312 | 98 | 636 s/8 | devtot=47 npd=2 dev=24 |
| `D12_3b_spring_capto28_iso` | V12D1Auth | 成立（穷尽） | 62603550 | 112 | 651 s/8 | devtot=47 npd=2 dev=24 |
| `D12_3b_spring_capto28` | V12D1Auth | 成立（穷尽） | 57190853 | 114 | 668 s/8 | devtot=47 npd=2 dev=24 |
| `D12_3b_spring_capto28_e79` | V12D1Auth | **有界**（未跑完，无违例） | 147771824 | 54(progress) | 1801 s/8 | devtot=42 npd=2 dev=24 |
| `D12o_3b_capto28_tot49` | V12D1Auth | 成立（穷尽） | 62603550 | 112 | 629 s/8 |  |
| `D12n_4a_noage_gap` | V12D1Auth | 违例 InvBrakeGapBounded | 305288 | 95 | 9 s/8 |  |
| `D12n_4a_v11hold_gap` | V12D1Auth | 违例 InvBrakeGapBounded | 311991 | 96 | 8 s/8 |  |
| `D12o_4a_noage_gap_t100` | V12D1Auth | 成立（穷尽） | 617632 | 111 | 15 s/8 | bgap=28 bgaph=28 |
| `D12n_4b_noauth_heldwitness` | V12D1Auth | 违例 InvHeldWitness12 | 350 | 26 | 2 s/8 |  |
| `D12n_4b_v11hold_heldwitness` | V12D1Auth | 违例 InvHeldWitness12 | 322 | 25 | 2 s/8 |  |
| `D12_4b_heldwitness_cap129` | V12D1Auth | 成立（穷尽） | 1204185 | 95 | 19 s/8 |  |
| `D12_4a_gap` | V12D1Auth | 违例 InvBrakeGapBounded | 344552 | 97 | 9 s/8 | bgap=19 bgaph=18 |
| `D12_4a_gap_smallcap` | V12D1Auth | 违例 InvBrakeGapBounded | 345790 | 99 | 8 s/8 | bgap=19 bgaph=18 |
| `D12_4a_gap_e79` | V12D1Auth | 违例 InvBrakeGapBounded | 30341035 | 96 | 341 s/8 | bgap=19 bgaph=18 |
| `D12o_4a_gap_total` | V12D1Auth | 违例 InvBrakeGapTotal | 335862 | 97 | 10 s/8 |  |
| `D12o_4a_gap_total_track` | V12D1Auth | 成立（穷尽） | 1429271 | 133 | 22 s/8 | bgap=36 bgaph=21 |
| `D12o_4a_gap_veto1` | V12D1Auth | 违例 InvBrakeGapBounded | 1152167 | 74 | 17 s/8 |  |
| `D12o_4a_gap_veto1_track` | V12D1Auth | 成立（穷尽） | 98246827 | 156 | 1184 s/8 | bgap=85 bgaph=52 |
| `D12c_4a_gap_nodisp` | V12D1Auth | 成立（穷尽） | 1536656 | 133 | 25 s/8 | bgap=18 |
| `D12_4_hold_forged_small_witok` | V12D1Auth | 违例 InvBrakeGapBounded | 49922 | 74 | 4 s/8 | bgap=20 held=2 bgaph=18 |
| `D12c_4a_gap_nodisp_smallcap` | V12D1Auth | 成立（穷尽） | 1536656 | 132 | 25 s/8 | bgap=18 |
| `D12_4_hold_forged_small` | V12D1Auth | 违例 InvBrakeGapBounded | 1678312 | 72 | 19 s/8 | bgap=20 held=2 bgaph=18 |
| `D12c_4a_gap_nodisp_e79` | V12D1Auth | 成立（穷尽） | 125712783 | 117 | 1469 s/8 | bgap=18 bgaph=18 |
| `D12_4_hold_cell_text_lit` | V12D1Auth | 违例 InvBrakeGapBounded | 1577484 | 72 | 19 s/8 | bgap=20 held=2 bgaph=18 |
| `D12c_4a_gap_nodisp_witbreak` | V12D1Auth | 违例 InvBrakeGapBounded | 2430318 | 73 | 29 s/8 | bgap=20 bgaph=18 |
| `D12_4_hold_stay_23d` | V12D1Auth | 违例 InvRecoverReachHeld | 3031670 | 79 | 32 s/8 | rec=23 held=3 |
| `D12c_4a_gap_nodisp_veto1` | V12D1Auth | 违例 InvBrakeGapBounded | 1016417 | 74 | 15 s/8 | bgap=18 bgaph=18 |
| `D12_4_hold_forged_small_ns` | V12D1Auth | 违例 InvBrakeGapBounded | 4121189 | 72 | 44 s/8 | bgap=20 held=3 bgaph=18 |
| `D12c_4_hold_stay_23d_nodisp` | V12D1Auth | 违例 InvRecoverReach | 557647 | 62 | 9 s/8 | rec=25 held=2 |
| `D12n_4_pi_disp_held` | V12D1Auth | 违例 InvRecoverReachHeld | 3725067 | 78 | 38 s/8 |  |
| `D12c_a6_cell_text_nodisp` | V12D1Auth | 违例 InvRecoverReach | 562057 | 62 | 10 s/8 | rec=25 |
| `D12n_4_nohold_witok` | V12D1Auth | 违例 InvRecoverReachHeld | 105786 | 81 | 4 s/8 |  |
| `D12c_a6_cell_mono_nodisp` | V12D1Auth | 违例 InvRecoverReach | 99299 | 62 | 5 s/8 | rec=25 |
| `D12n_4_nohold_lit` | V12D1Auth | 违例 InvRecoverReachHeld | 3130026 | 78 | 31 s/8 |  |
| `D12c_a6_cell_witok_nodisp` | V12D1Auth | 成立（穷尽） | 1233554 | 126 | 17 s/8 | rec=23 |
| `D12n_4_hold_void` | V12D1Auth | 违例 InvRecoverReachHeld | 45007 | 45 | 5 s/8 |  |
| `D12c_a13_text_nodisp` | V12D1Auth | 违例 InvRecoverReach | 571395 | 62 | 10 s/8 | rec=25 |
| `D12n_4_nohold_i64lit` | V12D1Auth | 违例 InvRecoverReach | 29715 | 43 | 5 s/8 |  |
| `D12c_4_hold_forged_small_nodisp` | V12D1Auth | 违例 InvRecoverReachHeld | 3292288 | 78 | 31 s/8 | held=3 |
| `D12o_4_hold_veto1` | V12D1Auth | 违例 InvRecoverReachHeld | 890455 | 79 | 14 s/8 | held=6 |
| `C12_cap6_all` | V12VetoCap | 成立（穷尽） | 291669810 | 103 | 1418 s/8 | cells=6 |
| `D12n_4c_nohold_witok` | V12D1Auth | 违例 PHeld12 | 125480 | 83 | 6 s/8 |  |
| `C12n_cap4_all` | V12VetoCap | 违例 InvCap | 800678 | 18 | 7 s/8 |  |
| `D12n_4c_nohold_lit` | V12D1Auth | 违例 PHeld12 | 4096218 | 80 | 38 s/8 |  |
| `D12n_5_reuse_pc1f` | V12D1Auth | 违例 PC1f | 2409 | 42 | 3 s/8 |  |
| `D12n_4c_hold_void` | V12D1Auth | 违例 PHeld12 | 45732 | 45 | 5 s/8 |  |
| `D12n_5_v13e3_bound23` | V12D1Auth | 违例 PB23 | 289553 | 50 | 7 s/8 |  |
| `D12n_4c_pi_disp_held` | V12D1Auth | 成立（穷尽） | 16113297 | 96 | 149 s/8 |  |
| `D12n_5_anysig_fallback` | V12D1Auth | 违例 PC1f | 2684 | 43 | 2 s/8 |  |
| `D12_4c_hold_forged_small_witok` | V12D1Auth | 违例 PHeld12 | 429996 | 104 | 9 s/8 | held=23 |
| `D12n_5_noxhead_pick_oldest` | V12D1Auth | 成立（穷尽） | 10257 | 91 | 4 s/8 |  |
| `D12_4c_hold_forged_small` | V12D1Auth | 成立（穷尽） | 13735917 | 95 | 127 s/8 | held=14 |
| `D12n_5_nod2x` | V12D1Auth | 违例 PD2 | 1524 | 51 | 3 s/8 |  |
| `D12_4c_hold_cell_text_lit` | V12D1Auth | 成立（穷尽） | 13735917 | 95 | 127 s/8 | held=14 |
| `D12_5_xhead_mono` | V12D1Auth | 成立（穷尽） | 10257 | 91 | 3 s/8 | rec=23 hage=2 |
| `D12_4c_hold_forged_small_ns` | V12D1Auth | 成立（穷尽） | 32313291 | 94 | 331 s/8 | held=14 |
| `D12_5_xhead_veto1_lat0_mono` | V12D1Auth | 成立（穷尽） | 6226757 | 108 | 76 s/8 | rec=26 hage=5 |
| `D12n_4d_nohold_witok` | V12D1Auth | 违例 InvRecoverReachHeld12 | 112367 | 82 | 5 s/8 |  |
| `D12_4c_hold_stay_23d` | V12D1Auth | 成立（穷尽） | 13097801 | 95 | 120 s/8 | rec=23 held=14 |
| `D12_5_xhead_veto1_lat1_mono` | V12D1Auth | 成立（穷尽） | 6281885 | 108 | 75 s/8 | rec=27 hage=6 |
| `D12n_4d_nohold_lit` | V12D1Auth | 违例 InvRecoverReachHeld12 | 3759723 | 80 | 34 s/8 |  |
| `D12o_4c_hold_veto1` | V12D1Auth | 违例 PHeld12 | 6275520 | 103 | 67 s/8 | held=30 |
| `D12_5_xhead_veto2_lat0_mono` | V12D1Auth | 成立（穷尽） | 15944251 | 110 | 175 s/8 | rec=29 hage=8 |
| `D12n_4d_hold_void` | V12D1Auth | 违例 InvRecoverReachHeld12 | 57350 | 46 | 5 s/8 |  |
| `D12c_a13_text_nodisp_track` | V12D1Auth | 成立（穷尽） | 13530216 | 95 | 121 s/8 | rec=44 |
| `D12_5_xhead_veto2_lat1_mono` | V12D1Auth | 成立（穷尽） | 19828257 | 110 | 228 s/8 | rec=31 hage=8 |
| `D12_4d_hold_forged_small_witok` | V12D1Auth | 成立（穷尽） | 1026919 | 126 | 17 s/8 | held=23 |
| `D12c_a6_cell_witok_nodisp_held` | V12D1Auth | 成立（穷尽） | 1236120 | 126 | 17 s/8 | rec=23 |
| `D12_5_xhead_veto3_lat0_mono` | V12D1Auth | 成立（穷尽） | 26311369 | 112 | 277 s/8 | rec=32 hage=8 |
| `D12_4d_hold_forged_small` | V12D1Auth | 成立（穷尽） | 13764626 | 95 | 124 s/8 | held=14 |
| `D12c_4a_gap_nodisp_veto1_track` | V12D1Auth | 成立（穷尽） | 108776635 | 155 | 1310 s/8 | bgap=46 bgaph=25 |
| `D12_5_xhead_veto3_lat1_mono` | V12D1Auth | 成立（穷尽） | 33860757 | 112 | 378 s/8 | rec=35 hage=8 |
| `D12_4d_hold_cell_text_lit` | V12D1Auth | 成立（穷尽） | 13764626 | 95 | 134 s/8 | held=14 |
| `D12o_5_xhead_veto3_lat1_mono_ns` | V12D1Auth | 成立（穷尽） | 88558915 | 112 | 1023 s/8 | rec=36 |
| `D12_4d_hold_forged_small_ns` | V12D1Auth | 成立（穷尽） | 32313291 | 94 | 337 s/8 | held=14 |
| `D12_5_xhead_fallback` | V12D1Auth | 成立（穷尽） | 189525 | 95 | 8 s/8 | rec=23 |
| `D12_4d_hold_stay_23d` | V12D1Auth | 成立（穷尽） | 13097801 | 95 | 119 s/8 | rec=23 held=14 |
| `D12_5_fallback_pc1f` | V12D1Auth | 成立（穷尽） | 197803 | 95 | 9 s/8 |  |
| `D12o_4d_hold_veto1` | V12D1Auth | 成立（穷尽） | 8804249 | 112 | 98 s/8 | held=30 |
| `D12_5_fallback_reach` | V12D1Auth | 违例 InvRecoverReachHeld | 100935 | 82 | 5 s/8 | rec=23 held=3 |
| `D12_4d_gap_held12` | V12D1Auth | 成立（穷尽） | 1433893 | 132 | 23 s/8 | held=24 |
| `D12_5_stay_e79` | V12D1Auth | 成立（穷尽） | 4052698 | 81 | 43 s/8 | rec=23 |
| `D12_5_stay_e7` | V12D1Auth | 成立（穷尽） | 13097801 | 95 | 122 s/8 | rec=23 |
| `D12n_5a_oldfinal_pc1` | V12D1Auth | 违例 PC1 | 31316 | 42 | 5 s/8 |  |
| `D12o_5a_oldfinal_nosigkeep` | V12D1Auth | 成立（穷尽） | 387802 | 95 | 12 s/8 |  |
| `D12_5a_latest_e5_1` | V12D1Auth | 成立（穷尽） | 20079103 | 98 | 238 s/8 |  |
| `D12_5a_latest_e5_26` | V12D1Auth | 成立（穷尽） | 22861223 | 99 | 266 s/8 |  |
| `D12o_5a_latest_e5_26_pc1f` | V12D1Auth | 违例 PC1f | 28063 | 41 | 4 s/8 |  |
| `D12_5b_plat1` | V12D1Auth | 成立（穷尽） | 30108957 | 94 | 297 s/8 | rec=24 |
| `D12o_5b_plat1_23` | V12D1Auth | 违例 PB23 | 42103 | 40 | 4 s/8 |  |
| `D12n_7_cos_noage` | V12D1Auth | 违例 InvPiiCosignAge | 7276 | 30 | 4 s/8 |  |
| `D12_7_cos` | V12D1Auth | 成立（穷尽） | 15658681 | 84 | 146 s/8 |  |
| `D12o_7_approve_old_reachable` | V12D1Auth | 违例 ProbeApproveOld | 5465 | 28 | 3 s/8 |  |
| `D12n_8_v11_heldwitness` | V12D1Auth | 违例 InvHeldWitness12 | 600 | 24 | 2 s/8 |  |
| `D12_8_pii_then_piii` | V12D1Auth | 违例 InvBrakeGapBounded | 29441010 | 72 | 400 s/8 | bgap=19 npd=2 dev=24 bgaph=18 |
| `D12n_8_d2_v11` | V12D1Auth | 违例 InvNoAdvClear | 244 | 21 | 3 s/16 |  |
| `D12_8_d2_pii_pi` | V12D1Auth | 成立（穷尽） | 41437 | 87 | 6 s/16 | npd=2 dev=24 |
| `D12_9_nostop_t63` | V12D1Auth | 成立（穷尽） | 9811679 | 75 | 91 s/16 | npd=2 dev=24 |
| `D12_9_stop_t63` | V12D1Auth | 成立（穷尽） | 55826587 | 76 | 795 s/8 | npd=2 dev=24 |
| `D12_9_stop_fn_t63` | V12D1Auth | **有界**（未跑完，无违例） | 144038478 | 71(progress) | 1801 s/8 | npd=2 dev=24 |
| `C12n_vo5_dev_noguard` | V12VetoCap | 违例 InvVoRot | 2192 | 8 | 2 s/8 |  |
| `C12n_vo5_reguard_devexec` | V12VetoCap | 违例 InvDevExec | 16236272 | 29 | 54 s/8 |  |
| `C12o_vo5_dev_invvo_all` | V12VetoCap | 违例 InvVo | 18354048 | 30 | 58 s/8 |  |
| `D12ban_11_nod2w_foundation` | V12D1Auth | 违例 InvRecoverNoFoundation | 537 | 19 | 3 s/8 |  |
| `D12ban_12_nodl` | V12D1Auth | 违例 InvAuthBound | 31 | 14 | 2 s/8 |  |
| `D12ban_12_nolatch` | V12D1Auth | 违例 InvNoReEnable | 13203 | 40 | 4 s/8 |  |
| `D12ban_13_rec_displace_inwindow` | V12D1Auth | 违例 InvRecoverNoDisplace | 2034 | 40 | 4 s/8 |  |
| `D12ban_13_rec_matured` | V12D1Auth | 违例 InvRecoverReach | 31450 | 41 | 4 s/8 |  |
| `D12ban_13_rec_nod2` | V12D1Auth | 违例 InvRecoverTwoDomain | 140890 | 38 | 5 s/8 |  |
| `D12ban_13_rec_noself` | V12D1Auth | 违例 InvRecoverTwoDomain | 62780 | 40 | 4 s/8 |  |
| `D12ban_13_rule4` | V12D1Auth | 违例 InvRecoverReach | 54829 | 42 | 5 s/8 |  |
| `D12ban_1_v9rotate_forged` | V12D1Auth | 违例 InvNoForgedRecord | 33 | 13 | 3 s/8 |  |
| `D12ban_1_v9rotate_witok` | V12D1Auth | 违例 InvRecoverReach | 21616 | 44 | 4 s/8 |  |
| `D12ban_2_v9rotate_sunset` | V12D1Auth | 违例 InvAuthHardCap | 12414 | 38 | 4 s/8 |  |
| `D12ban_3_v9rotate_forgedboot` | V12D1Auth | 违例 PB | 201 | 11 | 2 s/8 |  |
| `D12ban_6_nodisp_mono` | V12D1Auth | 违例 InvRecoverReach | 52560 | 56 | 6 s/8 |  |
| `D12ban_6_pi_displaces` | V12D1Auth | 违例 InvRecoverReach | 17485 | 45 | 4 s/8 |  |
| `D12bn_13_any_honest_d2_hardcap` | V12D1Auth | 违例 InvAuthHardCap | 181 | 20 | 2 s/8 |  |
| `D12bn_13_any_honest_d2_piii` | V12D1Auth | 违例 PX | 3089661 | 40 | 27 s/8 |  |
| `D12bn_13_any_honest_d2_rotate` | V12D1Auth | 违例 InvForgedNeedsD2 | 73 | 17 | 2 s/8 |  |
| `D12bn_13_d2cap_rotate_d2open` | V12D1Auth | 违例 PCF | 66 | 17 | 2 s/8 |  |
| `D12bn_1_noxchk_deadsafe` | V12D1Auth | 违例 InvDeadClearSafe | 829365 | 44 | 12 s/8 |  |
| `D12bn_1_pgen_all_advclear` | V12D1Auth | 违例 InvNoAdvClear | 1108 | 31 | 3 s/8 |  |
| `D12bn_1_pgen_all_devreach` | V12D1Auth | 违例 InvDevReach | 1631318 | 46 | 23 s/8 |  |
| `D12bn_1_recHash_advclear` | V12D1Auth | 违例 InvNoAdvClear | 794 | 26 | 2 s/8 |  |
| `D12bn_1_recHash_cancel_live` | V12D1Auth | 违例 InvDevReach | 8555469 | 47 | 103 s/8 |  |
| `D12bn_1_recHash_deadsafe` | V12D1Auth | 违例 InvDeadClearSafe | 1976126 | 43 | 25 s/8 |  |
| `D12bn_2b_ep_strict_le_tight` | V12D1Auth | 违例 PEp0 | 319 | 29 | 2 s/8 |  |
| `D12bn_2b_ep_strict_lt_tight` | V12D1Auth | 违例 PEp1 | 312 | 27 | 2 s/8 |  |
| `D12bn_2_nopii2_devreach` | V12D1Auth | 违例 InvDevReach | 1981256 | 65 | 33 s/8 |  |
| `D12bn_2_nopii2_never` | V12D1Auth | 违例 PNeverProp | 22558216 | 99 | 334 s/8 |  |
| `D12bn_2_notime_lead` | V12D1Auth | 违例 InvNoFalseDev | 259 | 21 | 2 s/8 |  |
| `D12bn_2_rev_lead` | V12D1Auth | 违例 InvNoFalseDev | 233 | 19 | 3 s/8 |  |
| `D12bn_3_anysig_fallback` | V12D1Auth | 违例 PC1f | 2961 | 44 | 3 s/8 |  |
| `D12bn_3_nod2x_not_the_signed_record` | V12D1Auth | 违例 PD2 | 1761 | 53 | 2 s/8 |  |
| `D12bn_3_noxhead_pick_oldest` | V12D1Auth | 违例 PM1 | 1497 | 50 | 4 s/8 |  |
| `D12bn_4_hold_void` | V12D1Auth | 违例 InvRecoverReachHeld | 54171 | 45 | 4 s/8 |  |
| `D12bn_4_nohold_i64lit` | V12D1Auth | 违例 InvRecoverReach | 32898 | 43 | 5 s/8 |  |
| `D12bn_4_nohold_lit` | V12D1Auth | 违例 InvRecoverReachHeld | 3691996 | 79 | 34 s/8 |  |
| `D12bn_4_nohold_witok` | V12D1Auth | 违例 InvRecoverReachHeld | 97248 | 80 | 5 s/8 |  |
| `D12bn_4_pi_disp_held` | V12D1Auth | 违例 InvRecoverReachHeld | 2597054 | 78 | 26 s/8 |  |
| `D12bn_6_alive_relaxed` | V12D1Auth | 违例 PA25 | 36286 | 42 | 5 s/8 |  |
| `D12bn_6_noapx_outage` | V12D1Auth | 违例 InvOutageWindow | 256 | 33 | 4 s/8 |  |
| `D12bn_6_ovh_bound49` | V12D1Auth | 违例 P49 | 585194 | 68 | 11 s/8 |  |
| `D12bn_6_varB_ovhF` | V12D1Auth | 违例 PF0 | 165 | 11 | 2 s/8 |  |
| `D12bn_7_v10text_devreach` | V12D1Auth | 违例 InvDevReach | 7937622 | 49 | 93 s/8 |  |
| `D12bn_7_v9order_e79_isolated` | V12D1Auth | 违例 InvReanchorNotBlockedByK | 2415826 | 45 | 33 s/8 |  |
| `D12bn_9_dead_now` | V12D1Auth | 违例 InvNoResurrect | 62501 | 48 | 5 s/8 |  |
| `D12bn_9_dead_now_safe` | V12D1Auth | 违例 InvDeadClearSafe | 63685 | 46 | 6 s/8 |  |
| `D12bn_9_nodead_fixedrec` | V12D1Auth | 违例 InvRecoverReach | 247872 | 57 | 6 s/8 |  |
| `D12bp_6_apx51_reachable` | V12D1Auth | 违例 ProbeNoApx51 | 12785 | 52 | 4 s/8 |  |
| `D12b_13_d212_d2closed_d2cap` | V12D1Auth | 成立（穷尽） | 10599 | 58 | 3 s/8 |  |
| `D12b_13_d212_d2open_d2cap` | V12D1Auth | 成立（穷尽） | 163780 | 75 | 7 s/8 |  |
| `D12b_13_d212_honest_d2` | V12D1Auth | 成立（穷尽） | 4422707 | 80 | 42 s/8 |  |
| `D12b_6_regout_window` | V12D1Auth | 成立（穷尽） | 244282 | 83 | 8 s/8 |  |
| `D12b_7_cap129_small_stay` | V12D1Auth | 成立（穷尽） | 628271 | 95 | 13 s/8 | rec=23 |
| `D12b_4_heldwitness_cap129` | V12D1Auth | 成立（穷尽） | 637541 | 95 | 11 s/8 |  |
| `D12b_6_ovh_cap` | V12D1Auth | 成立（穷尽） | 3511134 | 97 | 41 s/8 | ovhc=50 ovha=25 ovh=50 |
| `D12b_6_ovh_nocoop` | V12D1Auth | 成立（穷尽） | 3511134 | 96 | 40 s/8 | ovhc=50 ovha=25 ovh=50 |
| `D12b_6_ovh_coop` | V12D1Auth | 成立（穷尽） | 3531 | 98 | 3 s/8 | ovhc=8 |
| `D12b_9_cell_ownrec` | V12D1Auth | 成立（穷尽） | 15371137 | 96 | 132 s/8 |  |
| `D12b_9_cell_ownrec_cap` | V12D1Auth | 成立（穷尽） | 15371137 | 96 | 133 s/8 |  |
| `D12b_7b_dev_e7_isolated` | V12D1Auth | 成立（穷尽） | 18145687 | 98 | 259 s/8 | npd=1 dev=23 |
| `D12b_1_pgen_isolated` | V12D1Auth | 成立（穷尽） | 18145687 | 98 | 262 s/8 | npd=1 dev=23 |
| `D12b_6_ovh_grad_cap` | V12D1Auth | 成立（穷尽） | 42558832 | 97 | 413 s/8 | ovhc=50 ovha=25 ovh=50 |
| `D12b_7b_dev_e7` | V12D1Auth | 成立（穷尽） | 42226540 | 100 | 644 s/8 | npd=1 dev=23 |
| `B12x_ue35_d0_n7_i79` | V12BKey | 违例 InvI79 | 370115 | 51 | 6 s/8 |  |
| `D12b_1_pgen_isolated_fn` | V12D1Auth | 成立（穷尽） | 30644049 | 98 | 380 s/8 | npd=1 dev=23 |
| `B12_noapx_ue35_d0_n7` | V12BKey | 成立（穷尽） | 10644158 | 111 | 84 s/8 |  |
| `D12b_1_pgen_cancel_live` | V12D1Auth | 成立（穷尽） | 42226540 | 100 | 643 s/8 | npd=1 dev=23 |
| `D12b_7b_dev_e7_fn` | V12D1Auth | 成立（穷尽） | 77707274 | 100 | 1010 s/8 | npd=1 dev=23 |
| `B12_ue53_d1_n7` | V12BKey | 成立（穷尽） | 7036778 | 111 | 57 s/8 |  |
| `D12ba_11b_d2closed_d2cap` | V12D1Auth | 成立（穷尽） | 5411768 | 58 | 59 s/8 |  |
| `B12_ue53_d2_n7` | V12BKey | 违例 InvI79 | 671896 | 69 | 6 s/8 |  |
| `D12ba_11b_d2open_nofoundation` | V12D1Auth | 成立（穷尽） | 1887339 | 56 | 20 s/8 |  |
| `B12_ue52_d0_n7` | V12BKey | 成立（穷尽） | 7237188 | 111 | 57 s/8 |  |
| `D12ba_11_d2closed_twodomain` | V12D1Auth | 成立（穷尽） | 15371137 | 96 | 146 s/8 |  |
| `B12_ue52_d1_n7` | V12BKey | 违例 InvI79 | 647057 | 68 | 8 s/8 |  |
| `D12ba_12_h28_e35_a` | V12D1Auth | 成立（穷尽） | 2371753 | 82 | 25 s/8 |  |
| `B12_ue52_d2_n7` | V12BKey | 违例 InvI79 | 627489 | 68 | 7 s/8 |  |
| `D12ba_12_h28_e56_cap` | V12D1Auth | 成立（穷尽） | 652866 | 81 | 13 s/8 |  |
| `B12_ue51_d0_n7` | V12BKey | 违例 InvI79 | 634873 | 67 | 7 s/8 |  |
| `D12ba_12_h35_e35_b` | V12D1Auth | 成立（穷尽） | 167174 | 80 | 7 s/8 |  |
| `B12_ue51_d1_n7` | V12BKey | 违例 InvI79 | 629918 | 67 | 7 s/8 |  |
| `D12ba_12_h35_e35_grad_b` | V12D1Auth | 成立（穷尽） | 33983562 | 82 | 306 s/8 |  |
| `B12_ue51_d2_n7` | V12BKey | 违例 InvI79 | 646978 | 67 | 7 s/16 |  |
| `D12ba_12_h35_e35_grad_cap` | V12D1Auth | 成立（穷尽） | 8533181 | 82 | 53 s/16 |  |
| `B12_ue53_d0_n10` | V12BKey | 成立（穷尽） | 1196608 | 115 | 519 s/8 |  |
| `D12ba_12_h42_e35_a` | V12D1Auth | 成立（穷尽） | 399222 | 80 | 15 s/16 |  |
| `B12_ue53_d1_n10` | V12BKey | 成立（穷尽） | 1196608 | 115 | 266 s/16 |  |
| `D12ba_13_cap` | V12D1Auth | 成立（穷尽） | 15371137 | 96 | 133 s/8 | rec=23 |
| `B12_ue53_d2_n10` | V12BKey | 违例 InvI79 | 110415 | 71 | 16 s/16 |  |
| `D12ba_13_coop_fast` | V12D1Auth | 成立（穷尽） | 5298 | 98 | 3 s/16 |  |
| `B12_ue54_d2_n7` | V12BKey | 成立（穷尽） | 6836368 | 111 | 35 s/16 |  |
| `D12ba_13_exit` | V12D1Auth | 成立（穷尽） | 426205 | 95 | 11 s/8 | rec=23 |
| `B12n_req_nosel_off` | V12BKey | 违例 InvI15 | 1047850 | 79 | 8 s/16 |  |
| `D12ba_13_regbug_d2honest` | V12D1Auth | 成立（穷尽） | 15371137 | 96 | 86 s/16 |  |
| `B12_req_nosel_on` | V12BKey | 成立（穷尽） | 7036778 | 111 | 56 s/8 |  |
| `D12ba_13_text` | V12D1Auth | 成立（穷尽） | 15371137 | 96 | 85 s/16 | rec=23 |
| `B12_late_nosel_off` | V12BKey | 成立（穷尽） | 1290548 | 106 | 10 s/8 |  |
| `D12ba_1_stay` | V12D1Auth | 成立（穷尽） | 15371137 | 96 | 85 s/16 | rec=23 |
| `B12_pure_ue35_d0` | V12BKey | 成立（穷尽） | 10644158 | 111 | 83 s/8 |  |
| `D12ba_1_stay_witok` | V12D1Auth | 成立（穷尽） | 1020081 | 126 | 13 s/16 | rec=23 |
| `B12_pure_ue35_d2` | V12BKey | 成立（穷尽） | 10644158 | 111 | 85 s/8 |  |
| `D12ba_2_forged129_grad` | V12D1Auth | 成立（穷尽） | 44256364 | 97 | 255 s/16 |  |
| `B12n_pure_ue26_d0` | V12BKey | 违例 InvI16 | 595813 | 53 | 8 s/8 |  |
| `D12ba_2_forged129_sunset` | V12D1Auth | 成立（穷尽） | 101229 | 95 | 6 s/8 |  |
| `B12m_exit_after_swap` | V12BKey | 成立（穷尽） | 315504 | 103 | 7 s/8 | exitagemax=51 noexitage=41 exitageinv=70 |
| `D12ba_3_forgedboot` | V12D1Auth | 成立（穷尽） | 44256364 | 97 | 421 s/8 | ovhc=50 ovh=50 |
| `B12m_exit_reachable` | V12BKey | 违例 ProbeNoExitAtExec | 108316 | 62 | 4 s/16 |  |
| `D12ba_3_forgedboot_sunh` | V12D1Auth | 成立（穷尽） | 2150026 | 97 | 19 s/16 | ovhc=44 ovh=44 |
| `B12m_noexit_reachable` | V12BKey | 违例 ProbeExitAlways | 16287 | 34 | 2 s/8 |  |
| `D12ba_6_cell_mono` | V12D1Auth | 成立（穷尽） | 680304 | 91 | 13 s/8 | rec=23 |
| `B12m_exit_after_swap_noapx` | V12BKey | 成立（穷尽） | 175854 | 103 | 4 s/16 | noexitage=26 |
| `D12ba_6_cell_text` | V12D1Auth | 成立（穷尽） | 15371137 | 96 | 85 s/16 | rec=23 |
| `Pn12r_pin_base` | V12Pin | 成立（穷尽） | 3217 | 13 | 3 s/8 |  |
| `D12ba_6_cell_witok` | V12D1Auth | 成立（穷尽） | 1020081 | 126 | 15 s/8 | rec=23 |
| `L12r_latch_base` | V12Latch | 成立（穷尽） | 1502 | 11 | 3 s/8 |  |
| `D12b_6_ovh_cap_exit` | V12D1Auth | 成立（穷尽） | 160477487 | 84 | 1746 s/8 | ovhc=50 ovha=25 ovh=50 |
| `Gr12r_base` | V12Grad | 成立（穷尽） | 2999650 | 15 | 98 s/16 |  |
| `D12_1b_e79_p777` | V12D1Auth | **有界**（未跑完，无违例） | 109543065 | 70(progress) | 1801 s/8 | npd=4 dev=24 |
| `U12r_dual_off` | V11Dual | 成立（穷尽） | 339 | 11 | 3 s/8 |  |
| `D12_1b_e79_p779` | V12D1Auth | **有界**（未跑完，无违例） | 4509717 | 47(progress) | 121 s/8 | npd=4 dev=24 |
| `U12r_dual_advE` | V11Dual | 成立（穷尽） | 687 | 11 | 2 s/8 |  |
| `D12o_3a_d2_exec_after_return` | V12D1Auth | 违例 PNoExecCommitted | 5553 | 35 | 3 s/8 |  |
| `U12r_dual_advG` | V11Dual | 成立（穷尽） | 687 | 11 | 3 s/8 |  |
| `D12o_3b_d1_exec_after_return` | V12D1Auth | 违例 PNoExecCommitted | 835955 | 45 | 15 s/8 |  |
| `Pn12n_reader_v29_censored` | V12Pin | 违例 InvZeroWeightCensored | 598 | 6 | 3 s/8 |  |
| `D12v_1_pgen_isolated` | V11D1Auth | 成立（穷尽） | 18134266 | 98 | 221 s/8 | npd=1 dev=23 |
| `Pn12_reader_v210_censored` | V12Pin | 成立（穷尽） | 4097 | 13 | 5 s/8 |  |
| `Pn12_reader_v210_censored_both` | V12Pin | 成立（穷尽） | 3569 | 13 | 3 s/8 |  |
| `Pn12_reader_v210_censored_lost` | V12Pin | 成立（穷尽） | 1201 | 13 | 2 s/8 |  |
| `D12n_4b_noauth_forged_held` | V12D1Auth | 违例 PHeldCommitted | 400 | 27 | 3 s/8 |  |
| `Pn12o_reader_v210_censored_2w` | V12Pin | 违例 InvZeroWeightCensored | 151 | 7 | 2 s/8 |  |
| `D12_4b_forged_never_held` | V12D1Auth | 成立（穷尽） | 1205976 | 95 | 19 s/8 |  |
| `Pn12_pin_base` | V12Pin | 成立（穷尽） | 3217 | 13 | 3 s/8 |  |
| `D12_8b_pii_then_piii` | V12D1Auth | 成立（穷尽） | 94625846 | 91 | 1364 s/8 | npd=2 dev=24 |
| `Pn12_pin_lost` | V12Pin | 成立（穷尽） | 1201 | 13 | 3 s/8 |  |
| `D12c_8_pii_then_piii_gap` | V12D1Auth | 成立（穷尽） | 94043576 | 91 | 1328 s/8 | bgap=5 |
| `Pn12_pin_fin_early` | V12Pin | 成立（穷尽） | 3217 | 13 | 3 s/8 |  |
| `D12o_4a_noage_gap_t120` | V12D1Auth | 成立（穷尽） | 1396700 | 133 | 23 s/8 | bgap=48 bgaph=48 |
| `Pn12_pin_fin_just_after` | V12Pin | 成立（穷尽） | 3217 | 13 | 3 s/8 |  |
| `B12x_ue53_d2_n7_i15` | V12BKey | 违例 InvI15 | 973881 | 79 | 8 s/8 |  |
| `Pn12_R10L2_dealt_not_final` | V12Pin | 成立（穷尽） | 30433 | 13 | 8 s/8 |  |
| `B12x_ue52_d1_n7_i15` | V12BKey | 违例 InvI15 | 983464 | 78 | 9 s/8 |  |
| `Pn12_succ_fails_carry` | V12Pin | 成立（穷尽） | 30433 | 13 | 8 s/8 |  |
| `B12x_ue51_d0_n7_i15` | V12BKey | 违例 InvI15 | 950900 | 77 | 10 s/8 |  |
| `Pn12_deal_starts_at_abandon` | V12Pin | 成立（穷尽） | 30433 | 13 | 7 s/8 |  |
| `D12f_text_prem` | V12D1Auth | 成立（穷尽） | 1491869 | 93 | 15 s/8 |  |
| `Pn12_advmaj_successor` | V12Pin | 成立（穷尽） | 30433 | 13 | 7 s/8 |  |
| `D12f_13_text` | V12D1Auth | 成立（穷尽） | 2580887 | 95 | 28 s/8 | rec=23 |
| `Pn12o_advmaj_successor_pick` | V12Pin | 违例 ProbeNoSuccPick | 7673 | 9 | 3 s/8 |  |
| `D12f_14_ovh_cap` | V12D1Auth | 成立（穷尽） | 2692318 | 97 | 30 s/8 | ovhc=25 ovh=25 |
| `Pn12o_baseline_no_pick` | V12Pin | 成立（穷尽） | 3217 | 13 | 3 s/8 |  |
| `D12f_4_hold_forged_small` | V12D1Auth | 成立（穷尽） | 15679171 | 96 | 137 s/8 | held=2 |
| `Pn12n_v28_R10L2` | V12Pin | 违例 InvRerollUnknown | 3081 | 8 | 3 s/8 |  |
| `D12f_1_pgen_isolated` | V12D1Auth | 成立（穷尽） | 18134266 | 98 | 256 s/8 | npd=1 dev=23 |
| `Pn12n_v29carry` | V12Pin | 违例 InvRerollUnknown | 2425 | 8 | 3 s/8 |  |
| `D12f_3_xhead_veto3_lat1_mono` | V12D1Auth | 成立（穷尽） | 33483400 | 112 | 374 s/8 | rec=37 hage=6 |
| `Pn12n_v27_no_shelve` | V12Pin | 违例 InvShelveBounded | 1177 | 9 | 3 s/8 |  |
| `D12f_7b_dev_e7` | V12D1Auth | 成立（穷尽） | 42209876 | 100 | 637 s/8 | npd=1 dev=23 |
| `Pn12n_succ_final` | V12Pin | 违例 InvRerollUnknown | 1208 | 9 | 2 s/8 |  |
| `D12f_9_pii_then_piii` | V12D1Auth | 成立（穷尽） | 48068138 | 92 | 626 s/8 | npd=1 dev=23 |
| `Pn12n_slash` | V12Pin | 违例 InvWithholdNoSlash | 2 | 2 | 2 s/8 |  |
| `D12_1b_e79_mono_t63` | V12D1Auth | 成立（穷尽） | 41308352 | 75 | 763 s/8 | npd=4 dev=24 |
| `L12n_noexpel_restop` | V12Latch | 违例 InvConflictStopOnce | 1200 | 15 | 2 s/8 |  |
| `D12_1b_e789_mono_t63` | V12D1Auth | **有界**（未跑完，无违例） | 99222505 | 58(progress) | 1801 s/8 | npd=4 dev=24 |
| `L12_expel_once_ab9` | V12Latch | 成立（穷尽） | 7615 | 24 | 3 s/16 |  |
| `D12_1b_e79_mono` | V12D1Auth | 成立（穷尽） | 146155092 | 97 | 1393 s/16 | npd=4 dev=24 |
| `L12_expel_once_ab18` | V12Latch | 成立（穷尽） | 11880 | 25 | 4 s/8 |  |
| `D12_1b_e79_mono_noniso` | V12D1Auth | 成立（穷尽） | 62441246 | 75 | 1134 s/8 | npd=4 dev=24 |
| `L12o_expel_second_stop_fresh` | V12Latch | 违例 ProbeNoSecondStop | 6938 | 21 | 3 s/8 |  |
| `D12_1b_ns_lt_e79_t63x` | V12D1Auth | **有界**（未跑完，无违例） | 211509119 | 65(progress) | 3602 s/8 | npd=4 dev=24 |
| `L12x_prelatch_conflict_stop` | V12Latch | 违例 ProbeNoAdvStopPreLatch | 465 | 11 | 2 s/16 |  |
| `C12_vo5_dev` | V12VetoCap | 成立（穷尽） | 561407832 | 131 | 2090 s/16 | rotwait=7 rotage=30 leftdev=2 left=2 |
| `L12_latch_base` | V12Latch | 成立（穷尽） | 1502 | 11 | 3 s/8 |  |
| `D12b_a_1_stay_e79` | V12D1Auth | 成立（穷尽） | 4184840 | 80 | 45 s/8 | rec=25 |
| `L12_latch_shrink` | V12Latch | 成立（穷尽） | 3165 | 11 | 6 s/8 |  |
| `L12_latch_advE` | V12Latch | 成立（穷尽） | 4858 | 14 | 5 s/8 |  |
| `L12_latch_advE_shrink` | V12Latch | 成立（穷尽） | 12458 | 14 | 20 s/8 |  |
| `L12_latch_run3` | V12Latch | 成立（穷尽） | 1834 | 12 | 3 s/8 |  |
| `L12_24_fill_slow` | V12Latch | 成立（穷尽） | 1502 | 11 | 4 s/8 |  |
| `L12n_floor_postlatch` | V12Latch | 违例 InvPostLatchDual | 690 | 11 | 4 s/8 |  |
| `L12n_warn_forged` | V12Latch | 违例 InvForgedStops | 2 | 2 | 2 s/8 |  |
| `L12n_v9_from_genesis` | V12Latch | 违例 InvPreLatchNoBlock | 30 | 5 | 2 s/8 |  |
| `L12n_size_only` | V12Latch | 违例 InvLatchNeedsRun | 57 | 7 | 3 s/8 |  |
| `L12x_R10M5b_postlatch_small_block` | V12Latch | 违例 ProbeNoPostLatchBlockSmall | 232 | 9 | 3 s/8 |  |
| `Gr12n_vec_prev_window` | V12Grad | 违例 InvNoStuck | 1358 | 7 | 2 s/8 |  |
| `Gr12n_vec_prev_height` | V12Grad | 违例 InvNoStuck | 14300 | 9 | 5 s/8 |  |
| `Gr12n_vec_early_window` | V12Grad | 违例 InvNoStuck | 1309 | 7 | 3 s/8 |  |
| `Gr12_vec_last_height` | V12Grad | 成立（穷尽） | 6070693 | 12 | 249 s/8 |  |
| `Gr12_vec_early_height` | V12Grad | 成立（穷尽） | 6499903 | 12 | 548 s/8 |  |
| `Gr12p_grad_early` | V12Grad | 违例 ProbeNoGrad | 2114 | 8 | 3 s/8 |  |
| `Gr12_cross_segment_s` | V12Grad | 成立（穷尽） | 6070693 | 12 | 240 s/8 |  |
| `Gr12c_forged_t6` | V12Grad | 成立（穷尽） | 1123776 | 7 | 279 s/8 |  |
| `Gr12cn_no3_seg_t6` | V12Grad | 违例 InvForgedSegCovered | 425444 | 7 | 79 s/8 |  |
| `Gr12n_v9cross_laterbad` | V12Grad | 违例 InvFlipNotBlockedByLaterBad | 11638 | 9 | 5 s/8 |  |
| `Gr12c_newshard_t12` | V12Grad | 成立（穷尽） | 2290754 | 13 | 194 s/8 |  |
| `Gr12o_forged_cleanG_allbad_wglow` | V12Grad | 违例 InvForgedFlipCleanG | 110411 | 8 | 18 s/8 |  |
| `Gr12o_ghs_poison` | V12Grad | 违例 PPoison | 20407 | 7 | 6 s/8 |  |
| `Q12c_two_money` | V11Quota | 成立（穷尽） | 2893080 | 16 | 402 s/8 |  |
| `Q12c_two_exit` | V11Quota | 成立（穷尽） | 11841564 | 22 | 532 s/8 |  |
| `Q12b_two_tiers` | V11Quota | 成立（穷尽） | 682404 | 11 | 165 s/8 |  |
| `Q12_single` | V11Quota | 成立（穷尽） | 37313 | 14 | 7 s/8 |  |
| `Q12_single_reglie` | V11Quota | 成立（穷尽） | 37313 | 14 | 7 s/8 |  |
| `Q12_single_forgepv` | V11Quota | 成立（穷尽） | 28959 | 12 | 9 s/8 |  |
| `Q12n_lift_nocount` | V11Quota | 违例 InvLiftNeedsTwo | 48 | 8 | 2 s/8 |  |
| `Q12n_g2_self` | V11Quota | 违例 InvG2NeedsAll | 2790 | 10 | 4 s/8 |  |
| `Q12n_elig_always` | V11Quota | 违例 InvNoColdForNewShard | 154150 | 10 | 22 s/8 |  |
| `Q12n_tight_nof` | V11Quota | 违例 InvTightenF | 1668 | 11 | 4 s/8 |  |
| `Q12o_no_pershard` | V11Quota | 违例 InvShardWithinOwnQuota | 16427 | 9 | 5 s/8 |  |
| `U12_dual_off` | V11Dual | 成立（穷尽） | 921 | 11 | 5 s/8 |  |
| `U12_dual_advE` | V11Dual | 成立（穷尽） | 6379 | 11 | 13 s/8 |  |
| `U12_dual_advG` | V11Dual | 成立（穷尽） | 1530 | 11 | 5 s/8 |  |
| `U12n_single_custody` | V11Dual | 违例 InvSetCustodyG | 39 | 6 | 2 s/8 |  |
| `U12n_conf_no_ttl` | V11Dual | 违例 InvCrossConflictStopOnly | 31 | 6 | 3 s/8 |  |
| `U12n_flags_advG` | V11Dual | 违例 InvDualGate | 37 | 8 | 2 s/8 |  |
| `U12v_dual_off` | V12Dual | 成立（穷尽） | 921 | 11 | 5 s/8 |  |
| `U12v_dual_off_goff` | V12Dual | 成立（穷尽） | 1106 | 11 | 7 s/8 |  |
| `U12v_dual_advE` | V12Dual | 成立（穷尽） | 6379 | 11 | 15 s/8 |  |
| `U12v_dual_advG` | V12Dual | 成立（穷尽） | 1530 | 11 | 5 s/8 |  |
| `U12v_dual_advE_latched` | V12Dual | 成立（穷尽） | 1165 | 11 | 5 s/8 |  |
| `U12v_dual_advG_latched` | V12Dual | 成立（穷尽） | 1165 | 11 | 5 s/8 |  |
| `U12vn_single_advE` | V12Dual | 违例 InvDualGate | 30 | 6 | 2 s/8 |  |
| `U12vn_flags_advG` | V12Dual | 违例 InvDualGate | 38 | 9 | 2 s/8 |  |
| `U12vn_repin_Eonly_frozen` | V12Dual | 违例 InvNoFrozenDual | 98 | 11 | 3 s/8 |  |
| `U12vn_single_custody` | V12Dual | 违例 InvSetCustodyG | 33 | 5 | 2 s/8 |  |
| `U12vn_single_advE_latched` | V12Dual | 违例 InvDualGateLatched | 44 | 5 | 2 s/8 |  |
| `U12vn_conf_no_ttl` | V12Dual | 违例 InvCrossConflictStopOnly | 31 | 6 | 3 s/8 |  |
| `U12n_conflazy_advE` | V12Dual | 违例 InvForgedNeedsGAbsent | 35 | 6 | 3 s/8 |  |
| `U12_conflazy_advE_postlatch` | V12Dual | 成立（穷尽） | 9786 | 11 | 27 s/8 |  |
| `U12_conflazy_advG` | V12Dual | 成立（穷尽） | 1530 | 11 | 6 s/8 |  |
| `AD12_order` | V12Adv | 成立（穷尽） | 28 | 10 | 2 s/8 |  |
| `AD12_order_step` | V12Adv | 成立（穷尽） | 28 | 10 | 2 s/8 |  |
| `AD12n_latest` | V12Adv | 违例 InvAdvanceOrder | 23 | 8 | 2 s/8 |  |
| `AD12n_split` | V12Adv | 违例 InvAdvanceOrder | 13 | 8 | 2 s/8 |  |
| `AD12n_skip` | V12Adv | 违例 InvAdvanceOrder | 33 | 9 | 2 s/8 |  |
| `AD12n_skip_step` | V12Adv | 违例 PAdvStep | 31 | 9 | 2 s/8 |  |
| `AD12n_latest_step` | V12Adv | 违例 PAdvStep | 22 | 8 | 2 s/8 |  |
| `GS12_draw_base` | V12GrSet | 成立（穷尽） | 4765 | 6 | 7 s/8 |  |
| `GS12_draw_g3` | V12GrSet | 成立（穷尽） | 2792 | 5 | 8 s/8 |  |
| `GS12n_live` | V12GrSet | 违例 InvDrawFrozen | 11 | 6 | 3 s/8 |  |
| `GS12n_reuse` | V12GrSet | 违例 InvIndexAppendOnly | 145 | 6 | 2 s/8 |  |
| `GS12n_reuse_snapcells` | V12GrSet | 违例 InvSnapCells | 114 | 6 | 3 s/8 |  |
| `GS12n_stale` | V12GrSet | 违例 InvNoBlankMember | 24 | 5 | 2 s/8 |  |
| `GS12o_stale_frozen` | V12GrSet | 成立（穷尽） | 9307 | 6 | 13 s/8 |  |
| `GB12_unbond43_nofreeze` | V12GrBond | 成立（穷尽） | 25702311 | 75 | 32 s/8 |  |
| `GB12n_unbond35_nofreeze` | V12GrBond | 违例 InvUnbondG | 5495017 | 41 | 10 s/8 |  |
| `GB12n_sig_no_ttl` | V12GrBond | 违例 InvUnbondG | 9509838 | 49 | 14 s/8 |  |
| `GB12n_slash_first` | V12GrBond | 违例 InvExonerateG | 24459 | 15 | 2 s/8 |  |
| `GB12n_timeonly_nofreeze` | V12GrBond | 违例 InvUnbondG | 9796996 | 50 | 15 s/8 |  |
| `GB12o_unbond42_nofreeze` | V12GrBond | 成立（穷尽） | 25702311 | 75 | 32 s/8 |  |
| `GB12n_unbond41_nofreeze` | V12GrBond | 违例 InvUnbondG | 8769988 | 48 | 13 s/8 |  |
| `Q12_two_exit_step` | V12Quota | 成立（穷尽） | 11841564 | 22 | 541 s/8 |  |
| `Q12n_sum_exited` | V12Quota | 违例 InvCapBound | 261609 | 11 | 25 s/8 |  |
| `Q12n_sum_exited_step` | V12Quota | 违例 PDepStep | 254992 | 11 | 24 s/8 |  |
| `L12n_conf_one` | V12Latch | 违例 InvConflictStopNeedsQuorum | 21 | 5 | 2 s/8 |  |
| `L12o_conf_one_lever` | V12Latch | 违例 InvNoNewLeverG | 21 | 5 | 2 s/8 |  |
| `L12o_conf_one_forgedstops` | V12Latch | 成立（穷尽） | 6411 | 11 | 5 s/8 |  |

`results.log` 的 `NOTE` 行（放宽运行、清单、按 PID 停止的运行、脚本改动）：

- `01:23:31 NOTE round 10 (W-TLA10) started 2026-11-30; source machine only; one JVM at a time; see run12.sh for the limits`
- `01:45:05 NOTE rg12.sh was edited twice while lists/01 was running (MCADD / CFGEXTRA support added); the instance that had D12r_1_pgen_isolated in progress lost its log line (re-logged by hand from its tlc.log), the one with D12r_7b_dev_e7 may run that configuration twice. From here on no script in use is edited; changes go into new files.`
- `02:00:55 NOTE CoreV12D1Auth.tla regenerated: Mode d2_final now is GBC-29 v14 (e3) in full (fallback = newest FINAL 129 record); only the definition of D2Loc under that Mode changed (CoreV12D1Auth.before_e3.tla keeps the earlier text); runs before this line that do not use d2_final are unaffected, the regression pairs are repeated on the final module in lists/99`
- `02:58:39 NOTE lists/01_regress_d1.sh finished`
- `03:01:30 NOTE relaxed run D12_1c_d2tgt_lag2: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.29)`
- `03:32:35 NOTE gen12.sh / rg12.sh replaced atomically (new inode; instances in progress keep the old file) by versions that honour .skip: the long low-priority runs listed there are deferred to the end of the round (lists/90)`
- `04:52:50 NOTE deferred D12_1c_d1cap_lag3_e9 (.skip)`
- `05:09:30 NOTE CoreV12D1Auth.tla regenerated: ESEQ is now a fixed PREFIX of epoch lengths followed by a free choice (was: followed by 7-day epochs); no run so far used ESEQ # 0; nothing else changed (CoreV12D1Auth.before_eseq.tla keeps the earlier text)`
- `05:31:08 NOTE D12_1b_ns_lt_e789_t63 stopped by its recorded JVM pid 2985674 after about 3 min (D12_1b_ns_lt_e79_t63 had not finished in 1 800 s; both are replaced by the exhaustive-by-cases runs of lists/13); its line below is a bounded row`
- `05:31:10 NOTE deferred D12_1b_ns_lt_e79 (.skip)`
- `05:31:10 NOTE deferred D12_1b_ns_lt_e789 (.skip)`
- `05:31:10 NOTE lists/02_c1_1.sh finished`
- `05:34:41 NOTE correction: D12_1b_ns_lt_e789_t63 had run 492 s (not about 3 min) when it was stopped`
- `06:58:05 NOTE lists/03_c1_2_3.sh finished`
- `07:03:27 NOTE CoreV12D1Auth.tla regenerated with the constant NoDispPi (candidate node rule, default FALSE = no change); d1z.sh / rg12.sh replaced atomically to pass it`
- `07:07:20 NOTE lists/14 taken out of the list queue (waiting runlist pid 3777890 ended before it ran anything) and started directly: its runs take the JVM lock one by one between the runs of lists/M1 (still one JVM at a time)`
- `07:56:18 NOTE lists/14_c1_4_candidate.sh finished`
- `08:20:10 NOTE deferred C12o_cap5_all (.skip)`
- `08:20:24 NOTE lists/04_c1_4.sh finished`
- `08:28:10 NOTE CoreV12D1Auth.tla regenerated with the ghost agedR and InvRecoverReachHeld12 (I-64 v12 second half with the premise that the chain has not aged since the proposal became ripe); constant when V12 = {}; no rule changed`
- `09:18:02 NOTE lists/15_c1_4_held12.sh finished (run directly, interleaved under the JVM lock)`
- `09:53:36 NOTE lists/16_c1_4_held12b.sh finished (run directly, interleaved under the JVM lock)`
- `10:10:07 NOTE lists/05_c1_5.sh finished`
- `10:19:22 NOTE relaxed run D12n_8_d2_v11: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.21)`
- `10:19:25 NOTE relaxed run D12_8_d2_pii_pi: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.21)`
- `10:19:31 NOTE relaxed run D12_9_nostop_t63: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.08)`
- `11:06:13 NOTE deferred C12r_vo5_xsel (.skip)`
- `11:06:13 NOTE deferred C12_vo5_dev_lag6 (.skip)`
- `11:06:13 NOTE deferred C12_vo5_dev_lag20 (.skip)`
- `11:06:13 NOTE deferred C12_vo5_dev (.skip)`
- `11:06:13 NOTE lists/06_c1_7_8_9.sh finished`
- `11:37:39 NOTE lists/M2 taken out of the list queue (waiting runlist pid 1191594 ended before it ran anything); lists/09, 10, 11 started directly, interleaved with lists/M1 under the JVM lock (still one JVM at a time)`
- `12:43:01 NOTE relaxed run B12_ue51_d2_n7: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.23)`
- `12:43:08 NOTE relaxed run D12ba_12_h35_e35_grad_cap: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.85)`
- `12:52:40 NOTE relaxed run D12ba_12_h42_e35_a: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 9.78)`
- `12:52:55 NOTE relaxed run B12_ue53_d1_n10: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.16)`
- `12:59:34 NOTE relaxed run B12_ue53_d2_n10: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.48)`
- `12:59:50 NOTE relaxed run D12ba_13_coop_fast: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.71)`
- `12:59:53 NOTE relaxed run B12_ue54_d2_n7: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.71)`
- `13:00:39 NOTE relaxed run B12n_req_nosel_off: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.20)`
- `13:00:47 NOTE relaxed run D12ba_13_regbug_d2honest: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.82)`
- `13:03:09 NOTE relaxed run D12ba_13_text: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.08)`
- `13:04:44 NOTE relaxed run D12ba_1_stay: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.91)`
- `13:07:32 NOTE relaxed run D12ba_1_stay_witok: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.88)`
- `13:09:10 NOTE relaxed run D12ba_2_forged129_grad: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.12)`
- `13:20:47 NOTE relaxed run B12m_exit_reachable: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.99)`
- `13:20:51 NOTE relaxed run D12ba_3_forgedboot_sunh: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.63)`
- `13:21:25 NOTE relaxed run B12m_exit_after_swap_noapx: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.90)`
- `13:21:29 NOTE lists/09_c1_6_bkey.sh finished`
- `13:21:29 NOTE relaxed run D12ba_6_cell_text: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.90)`
- `13:52:21 NOTE relaxed run Gr12r_base: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.94)`
- `13:52:21 NOTE lists/07_c1_10b.sh finished`
- `13:52:21 NOTE deferred D12b_a_1_stay_e79 (.skip)`
- `13:52:21 NOTE deferred D12c_a13_text_e79 (.skip)`
- `13:52:21 NOTE deferred D12c_7b_dev_e79 (.skip)`
- `13:52:21 NOTE deferred D12c_7_dev_e789 (.skip)`
- `13:52:21 NOTE lists/08_c4_d1.sh finished`
- `13:52:21 NOTE lists/M1_c1.sh finished`
- `14:26:03 NOTE D12_1b_e79_p779 stopped by its recorded JVM pid 2858152; the remaining prefix cases of lists/13 are deferred for good (.skip): fixing the first three epoch lengths does not shrink the state space (p777 not finished at 1.10e8 states), see lists/17`
- `14:26:05 NOTE deferred D12_1b_e79_p797 (.skip)`
- `14:26:05 NOTE deferred D12_1b_e79_p799 (.skip)`
- `14:26:05 NOTE deferred D12_1b_e79_p977 (.skip)`
- `14:26:05 NOTE deferred D12_1b_e79_p979 (.skip)`
- `14:26:05 NOTE deferred D12_1b_e79_p997 (.skip)`
- `14:26:05 NOTE deferred D12_1b_e79_p999 (.skip)`
- `14:26:05 NOTE lists/13a.sh finished`
- `15:17:25 NOTE lists/12_addons.sh finished`
- `15:52:59 NOTE lists/99_final_regress.sh finished`
- `16:35:48 NOTE relaxed run L12_expel_once_ab9: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.63)`
- `16:35:52 NOTE relaxed run D12_1b_e79_mono: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.10)`
- `16:59:04 NOTE deferred D12_1b_e789_mono (.skip)`
- `18:18:13 NOTE relaxed run L12x_prelatch_conflict_stop: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 9.61)`
- `18:18:13 NOTE lists/13b.sh finished`
- `18:18:15 NOTE relaxed run C12_vo5_dev: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 9.61)`
- `18:53:05 NOTE lists/90a.sh finished`
- `18:53:53 NOTE lists/90c.sh finished`
- `18:53:53 NOTE lists/M3_tail.sh finished`
- `18:53:53 NOTE deferred D12_1b_e789_mono_t56 (.skip)`
- `18:53:53 NOTE lists/18_c1_1b_e789.sh finished`
- `19:05:53 NOTE to shorten the tail of the round twelve secondary replays of lists/10 and lists/11 are skipped for good (.skip): Gr12cn_noseen_seg_t6 Gr12c_base_t12 Gr12b_newshard Gr12c_forged_t6_wglow Gr12n_v10_forged_seg GB12_exonerate GB12o_timeonly_freeze GB12_unbond43 Q12v_two_money Q12c_two_reglie Q12c_two_forgepv Q12c_two_backstop; also D12_1b_e789_mono_t56 (lists/18) and D12_1b_e789_mono`
- `19:18:15 NOTE deferred Gr12cn_noseen_seg_t6 (.skip)`
- `19:18:15 NOTE deferred Gr12n_v10_forged_seg (.skip)`
- `19:21:34 NOTE deferred Gr12c_base_t12 (.skip)`
- `19:21:34 NOTE deferred Gr12b_newshard (.skip)`
- `19:21:58 NOTE deferred Gr12c_forged_t6_wglow (.skip)`
- `19:30:40 NOTE also skipped for good: Q12c_two_exit, Q12v_two_exit (each about 30 min; Q12_two_exit_step runs the same configuration on CoreV12Quota with the neutral switch and serves as the regression)`
- `19:36:32 NOTE correction: Q12c_two_exit had already started when it was put on .skip and runs to completion; only Q12v_two_exit is skipped`
- `19:37:32 NOTE deferred Q12c_two_reglie (.skip)`
- `19:37:32 NOTE deferred Q12c_two_forgepv (.skip)`
- `19:37:32 NOTE deferred Q12c_two_backstop (.skip)`
- `19:41:48 NOTE lists/10_c2_11_12_13_16.sh finished`
- `19:44:14 NOTE deferred GB12_unbond43 (.skip)`
- `19:44:46 NOTE deferred GB12_exonerate (.skip)`
- `19:45:27 NOTE deferred GB12o_timeonly_freeze (.skip)`
- `19:46:12 NOTE deferred Q12v_two_exit (.skip)`
- `19:56:03 NOTE deferred Q12v_two_money (.skip)`
- `19:56:12 NOTE lists/11_c2_14_review.sh finished`
- `19:58:14 NOTE round 10 runs finished: no list process of .pids alive, no runs/*/jvm.pid left; README section assembled by build_readme12.py`

附录 C.5 数值复算（`stats12.py` / `stats12.out`；第 52–57 项为 `../v10/stats10.py` 原样重跑）：

```
#58 storage packing: per chain gen u32 + retired bool(8) + authGen u32 + provGen u32 = 104 bits; chainOp first slot kind u8 + readyAt u64 + genSnap u32 + recSnap u64 = 168 bits; addOp first slot kind u8 + readyAt u64 + shard u16 = 88 bits (all < 256)
#59 U_E^boot = AGED_STOP_MAX + 2 d = 53 d; 53 x 14 400 blocks/d = 763200 blocks
#59 I-79 margin: a key is for sale when header time >= start + U; the contract age then is U - delta (delta = header time ahead of the Ethereum clock); approve is accepted while age <= 51:
     U = 35: never safe (age 35 <= 51 at delta = 0)
     U = 51: never safe (age 51 <= 51 at delta = 0)
     U = 52: safe iff delta < 1 d
     U = 53: safe iff delta < 2 d
     U = 54: safe iff delta < 3 d
#60 held D1 brake gap: P-iii proposed at p, rec_p snapshot r0 in [p - 3, p), the small record past it s >= r0 + 7 > p + 4; P-iii expires at p + 51 <= s + 47; P-i proposed at age 47 (+1), executed at 68 (+1); stop right of act[0] ends at 51: 17 d (+1 day step)
#60b not held (the P-iii displaced a P-i at chain age a <= 47 and could not be written at readyAt): P-i again at a + 52, executed a + 73: gap a + 22, up to 69 d
#61 R11-M4: both exit clocks full at T_s + (49..55); proposeHot without exit needs execution before that: T_s + (28..34); T_s at epoch age 2..9 => signing age 30..43
#62 recovery latency t0 + 23 + k (3 + void latency): [(0, 0, 23), (1, 0, 26), (1, 1, 27), (2, 0, 29), (2, 1, 31), (3, 0, 32), (3, 1, 35)]
#64 in-window small epoch: n = 7 -> T_act 5 keys, n = 10 -> T_act 7 keys; stake 0 (seat <= 10) or 2 000 nUSD: at most 10000 / 14000 nUSD

# C.5 #52-#57: ../v10/stats10.py as it is
#48 GR_LATCH_N = 563 (text 563); first n in 27..1024 with block <= 1e-6: 553 (text 553)
#48 n = 553..564: 553:1.000e-06 554:1.208e-06 555:9.584e-07 556:1.158e-06 557:9.185e-07 558:1.110e-06 559:8.803e-07 560:1.063e-06 561:8.437e-07 562:1.019e-06 563:8.086e-07 564:9.767e-07
#48 n = 600 / 700 / 1024: 4.55e-07 / 5.49e-08 / 6.15e-11   (text 4.55e-7 / 5.49e-8 / 6.15e-11)
#45 block, independent absence 35% / 40% / 1/3+10%: 5.73e-23 / 6.15e-11 / 1.04e-05  (text 5.73e-23 / 6.15e-11 / 1.04e-5)
#45 block, deterministic offline 30%+5% / 30%+10% / 1/3+10%: 6.13e-24 / 8.31e-12 / 5.61e-06  (text 6.13e-24 / 8.31e-12 / 5.61e-6)
#45 forge 30% / 1/3 / 40%: 3.16e-41 / 1.59e-28 / 4.06e-11  (text 3.16e-41 / 1.59e-28 / 4.06e-11)
#45 same criterion under the deterministic-offline convention: n0 = 523 (text 523)
#49 windows 24 -> 563 at max(1, ceil(N/16)) per window: 48 (CORE text "about 52", joint review v10 R10-L1: 48); + GR_KEY_MIN_AGE 7 = 55
R10-M5(a): smallest x with x >= T*(24 + x): 49 n = 73 T* = 49 ; windows 24 -> 73 : 16 (+ 7 key age = 23 )
R10-M5(b): honest universe 24: 12 abstaining identities block (n = 36, T* = 25)
R10-M5(b): honest universe 59: 30 abstaining identities block (n = 89, T* = 60)
R10-M5(b): honest universe 100: 72 abstaining identities block (n = 172, T* = 101)
#50 recovery: proposal at record age 2..3 d (final after T_PEND 2 d, RECOVER_PROPOSE_AGE_MAX 3 d) + 21 d = t0 + 23..24 d; Working stays 129: newest final 129 record has age <= 7 + 2 = 9 d (epoch 7 d; <= 11 d with 9-day epochs) << 25 d; expiry readyAt + 30 d => up to 10 voided vetoes of 72 h each fit before expiry
R10-M1: at readyAt rec_p has age 23..24 d; final 129 records not older than it: ages [24, 17, 10, 3] (the newest is final only if age >= 2) -> up to 4 candidates; remaining epoch age 26 - age: [2, 9, 16, 23]
R10-M1: adversary share 1/5: P[>= 31 of 129 seats] = 0.151, best of 4 independent epochs = 0.479
R10-M1: adversary share 3/10: P[>= 31 of 129 seats] = 0.945, best of 4 independent epochs = 1.000
#51 beacon: TB_PIN_SHARE_DUE 14400 blocks = 1 window, TB_PIN_SHELVE_MAX 100800 blocks = 7 windows; m re-rolls of one reader take >= 7 m windows; with TB_PIN_MAX_OUTSTANDING 8 the limit does not shorten it (an abandoned pin + its successor count as one)
```

---

## 第十一轮（v13）：ES-D11-CORE v13 的 TLA+ 复验

> 任务：T4 形式化验证第十一轮（V55 / W-TLA11）· 2026-11-30 – 12-01 · 只写 `〈模型目录〉/v13/**` 与本 README 末尾的本节（追加前 1 071 399 字节的 SHA-256 `aaa7779b…b498` 在追加前后核对相同，见 `v13/README_before_round11.sha / .size`）；未改设计稿、未改仓库、未派子代理、未用台架；未读联合复审 v13（复审独立）。
> 对象：`〈内部文稿 es-d11-core-v13〉`（附录 C、D；§4.11；§5.7 I-64 / I-74 / I-75 / I-79 / I-80 v13；§9.2 D2-5 v13、D2-14 v13、D2-15 v13、D2-16；§4.6.3 v13、§4.6.7.7 v13；§12.1 待-M），配套 `〈内部文稿 es-d3-v15〉`（GBC-28 v15、GBC-29 v15、GBC-31、§24）、`〈源机器数据盘〉/niumeta-seed-beacon-spec-v2.11.md`（本轮无对应运行）。
> 全部数字取自 `v13/results.log` 与 `v13/runs/<名称>/tlc.log`；反例在 `v13/traces/`；全部运行一览在 R11-7。前十轮各节原样保留。运行条件：**只在源机器、整轮一条串行队列、任一时刻一个 JVM**；常规 8 线程、堆 6 GiB + 堆外 6 GiB，源机器无重编译时放宽到 16 线程（逐次记 `NOTE`）；单次上限 120–3 600 s（一次放宽到 5 400 s，记 `NOTE`）；操作记录见 R11-6。

### R11-0 结论

**C.1 冻结前必须项（6 项，阻不可变 CRV 冻结）**

| # | 项 | 状态 | 说明 |
|---|---|---|---|
| 1 | TLA-10 C.1 第 1 项 (b) 的有界部分与 R10-6 清单；块头时间回退 | **(a)(b) 闭合（VIEW 约简下穷尽）；(c) `LagX = 1` 穷尽、`LagX = 3` 有界；(d) 负控查出，正控只对“执行”成立（N11-2）；(e) `stop_fn` 穷尽（VIEW）、小届跳板 {7, 9} 有界、`vetoTab` 5 格违例（观察）** | {7, 9} 不加前提全时域 84 天 4 758 万、{7, 8, 9} 不加前提 63 天 1.05 亿、**70 天 1.66 亿**、带前提 {7, 8, 9} 56 / 70 天 932 万 / 2 217 万，全部穷尽成立，背离至换回最大 24 天。约简 = 把只差在 41 个不被任何守卫读取的记录量上的状态并为一个；七组小规模配置与全状态图逐一比对相同（R11-4.0a）。全图“原样”运行仍有界（R11-4.1） |
| 2 | N10-1 节点规则为文稿（CRV-NODE-13 v13 (d)） | **(d) 有效；恒 7 天届长下 18 天成立；届长 {7, 9} 下不成立（21 天）；R12-L4 没有闭合（N11-1）** | 去 (d) ⇒ 36 天复现。I-64 v13 的 23 / 44 天成立（紧一天违例）；否决占格 46 天、执行联署迟到 ≥ 2 天同为 46 天。候选 `nodisp2` 下 18 天 / 48 天穷尽成立 |
| 3 | 回落支等 final（(ii′)） | **闭合，带两处残余** | 去 (ii′) ⇒ R12-L3 复现；开 ⇒ `PC1f` 与 `InvFbNotPastHead` 成立，最坏恢复时刻不变。残余：在途执行联署可绕过（O11-2，≤ `deadline″`）；final 读口停滞时回落支被整个关掉（N11-3） |
| 4 | (e5) 与 `E5 = 3` | **闭合** | `PC1 ∧ PC1f` 在 `E5 = 1 / 3 / 4` 下穷尽成立，`E5 = 7 / 26` 违例；提案联署当执行联署用不产生第二条可写记录 |
| 5 | D2-15 v13 / I-79 v13 的 B 模型 | **闭合** | 合取、按身份、自最后入届：`B_boot = 53`、`B_gen = 35` 在领先量 < 2 d 时成立；只按块数（快 10 %）、只按块头时间（领先 2 d）、`B_gen = 26`、按钥起算、EBMR 即放行五条负控查出；待-M 甲口径成立（乙式破的是见证证据受理期，不是 CRV 前提） |
| 6 | 全集回归 | **闭合** | (a) `V13 = {}` 与第十轮定稿模块 24 对逐值相同（不同状态数与生成状态数），小规模状态图逐边相同；(b) `V13` 全开重放 170 条：负控与探针 93 条（TLA-9 的 48 条 + TLA-10 的 45 条）结论与追踪量全部照旧；正控 77 条里 60 条相同，17 条不同——全部是见证链可断的配置在恢复时刻的界上违例，即 (d) 写明的代价（宽界 44 天成立；去掉 `WitBreak` 后 I-64 v13 的表 23 / 26 / 27 / 29 / 31 / 32 / 35 天逐值成立） |

**任务另列的三条规则**（CRV-NODE-14 v13、D2-5 v13 (a′)、D2-16）各有正控与变异负控（R11-4.6）：CRV-NODE-14 对诚实提交者成立、对第三方提交者无约束力（并入 N11-1）；(a′) 使诚实方在届龄 26–51 天的 `approve` 可达，不动合约侧的界；D2-16 使对诚实链的 P-ii 不能执行，但挡不住它被提出（N11-2）。

**C.2 其余必须项（4 项，阻相应部件上线，不阻 CRV 冻结）**

| # | 项 | 状态 |
|---|---|---|
| 7 | 移交 ES-D4 项的模型 | **未跑**（待 ES-D4 定稿，按任务） |
| 8 | B18 / B21 第二人复核的四处缺口 | **未做** |
| 9 | 除名的非恶意情形 | **闭合（缩小常量）**：钥失窃 / 版本分歧 / 盖章二义三类下每个身份至多参与一次成立的冲突停桥；PV 差分硬闸关 ⇒ 诚实批次整批除名并可单独停桥（负控），开 ⇒ 不可达；出罪可代交 ⇒ 二义不致除名，只许自交 ⇒ 除名（负控）（R11-4.8） |
| 10 | `CoreV12BKey` 第二人复核 | **已做**（R11-4.5a）：正控结论不变、原负控重现、新变异查出；四处缺口都已在 `CoreV13BKey` 补上 |

**即：C.1 的 6 项里，第 4、5、6 项闭合；第 1 项的 (a)(b)——TLA-10 留下的那块有界——在 VIEW 约简下穷尽，(c) 的 `LagX = 3` 仍有界；第 2、3 项与第 1 项 (d) 的“规则有效”一面成立，但各带出一条文稿口径问题（N11-1、N11-3、N11-2）。三条都不动 CRV 字节，都落在节点规则 / guest 约束 / 披露的数上；v13 不改合约判据，本轮也没有发现须改合约的地方。附录 D 第 1 项要“C.1 全部闭合（正控穷尽或写明有界且有穷尽的相邻配置，负控全部查出）”：按本轮结果，TLA 一侧对冻结 CRV 字节没有阻断项；N11-1 / N11-2 是 CRV 文本安全论证所引节点规则 / guest 前提的缺口，属附录 D 第 6、10 项（部署前须满足）的范围，须主会话定口径。**

**无盗取、多付、改去向类问题。新增：N11-1（中）、N11-2（中）、N11-3（低）与观察 O11-1…O11-6（R11-5）。**

### R11-1 文件清单（`v13/`）

| 文件 | 内容 |
|---|---|
| `CoreV13D1Auth.tla`（`mkd1v13.py` 由 `../v12/CoreV12D1Auth.tla` 逐处替换生成，每处断言恰好命中一次） | **CRV 链模型的 v13 版**（C.1 第 1–4、6 项）。v13 不改合约判据；节点规则 / guest 约束作开关集合 `V13`：`nodisp`（CRV-NODE-13 v13 (d) / GBC-29 v15 (d′)）、`fbfinal`（(ii′) / (e3′)）、`tsmono`（D2-16 / I-80）、`c14`（CRV-NODE-14 v13 的提交者一侧）、`a51`（D2-5 v13 (a′)）——附录写的是前三个，后两个是任务第 6 项要的正负控所加。本轮候选开关集合 `C13`（**不是文稿**）：`nodisp2`、`rotmono`、`fbwait`（R11-5 的三条发现各一）。场景常量（中性值下不改变状态图）：`TsBack`（出块方可把块头时间调回）、`D2NoX`（被俘获 D2 不给执行联署）、`XLAT`（诚实 D2 执行联署的时延）、`HeldSig`（提案签名先签出、其后提交：`hon` 诚实提交者 / `adv` 任何人）、`KeyDrop`（诚实小届成员届龄 26 天后弃 `approve` 钥）、`PSigX`（提案联署可作执行联署用）。`Mode` 新值：`trk13`、`nd_lit`（“成熟读口可用”的字面读法）。新幽灵量：`hE / bgapE`（格内 P-iii 曾保留 / 其间的刹车缺口）、`pidis / pidA`（未过期 P-i 被 P-iii 顶替的次数：成熟读口可用时 / 一切）、`pcut / kcut`（首个时间回退块的日 / 其后首条届记录的届号）、`ps`（已签出未提交的提案签名）、`fbOld`（诚实 D2 联署的回落支写入时另有更新的已提交 129 席头）、`apxLate`（诚实小届届龄 > 26 天的 `approve`）、`px / pxd` |
| `CoreV13BKey.tla`（按 D2-15 v13 重写，沿 `CoreV12BKey` 的骨架） | **I-15 / I-16 / I-79 v13 的 B 模型**（C.1 第 5 项）：绑定期自**最后一次入 D1 届**的届界块起算、按身份；块数与块头时间**合取**（`BindMode`：`and` / `time` / `blocks`）；窗内小届 `BB = 53`、一般支（纯签名轮换的链）`BG = 35`；退出请求另计 `U14`；见证集条款 `WU = 35`（待-M 甲：三条下限取最晚，`WMode`：`max` / `d1only` / `min`）。两只钟之外另分“快照时块头时间的领先量 `DELTA`”与“其后新增的领先量 `DRIFT`”；出块速率 `BRATE`（名义 10）。变异：`StartMode = req`、`KeyMode = key`（按钥起算，配换钥日 `RK`）、`EbmrMode = free`（EBMR 移出即放行，配 `ED`）。R11-M4 的量出原样带入 |
| `CoreV12BKeyR.tla`（`mkrevbk.py` 由 `../v12/CoreV12BKey.tla` 改出） | **第二人复核用**（C.2 第 10 项）：加一个复核人变异 `LiMode`（“最后入届”读成“首次入届”）与两条复核人另写的性质 `InvSoldOut`、`InvStartLate`；中性值 = 第十轮模块 |
| 沿用模块（`gen13.sh / rg13.sh` 按 `v13 → ../v12 → …` 查找并复制进运行目录）：`CoreV12D1Auth`（回归对照方）、`CoreV12VetoCap` | C.1 第 6 项 (a)、第 1 项 (e) 的 `C13o_cap5_all` |
| `run13.sh` / `gen13.sh` / `log13.sh` / `rg13.sh` / `d1w.sh` / `bk13.sh`；`q.sh` / `bg.sh` / `enq.sh`；`lists/*.sh`；`mk50.py` | 运行脚本：一把运行锁 `.lock`，任一时刻一个 JVM；整轮是**一条串行队列**（`q.sh` 按文件名次序取 `queue/*.sh`，运行中的清单在 `queue/running/`，完成的在 `queue/done/` 连同输出），`enq.sh` 以“写临时名 + `mv`”入队；JVM 的 PID 写入 `runs/<名称>/jvm.pid`、队列进程的 PID 写入 `.pids`，只对这些 PID 发信号；临时文件全在 `runs/<名称>/`（`/data` 下）。`rg13.sh` 把第九 / 十轮某次运行的 `MC_*.tla / .cfg` 原样搬到另一模块上重放（常量可覆盖 / 追加，`INV=` 换不变量，`MCADD / CFGEXTRA` 追加定义）；`mk50.py` 由 `../v12/results.log` 生成全集回归的重放清单与配对表 `pairs13.txt` |
| `CoreV13Latch.tla`（`mklatch13.py` 由 `../v12/CoreV12Latch.tla` 改出） | **除名的三类非恶意情形**（C.2 第 9 项）：每窗诚实社区身份里 `kt` 把钥被盗、`dv` 人跑分歧版本（`PVGate` 开则为 0）、`am2` 人因盖章二义被指（`Exon = any / self`）；幽灵量 `xkt / xdv / xam / hstop / ph`；三类都关 = 第十轮模块 |
| `vw.py`、`lists/11*`、`lists/88 / 89`、`lists/24b / 26 / 62 / 63 / 64` | VIEW 约简的校核（全状态图与 VIEW 运行的投影比对）与在 VIEW 下跑的各清单（R11-4.0a） |
| `killlist.sh / killlist2.sh` | 按 `runs/<名称>/jvm.pid` 停指定运行的小脚本（R11-6） |
| `cmp13.py`、`cmpres13.py`、`summ13.py`、`stats13.py / stats13.out`、`trc.py / mktrace.sh / traces/`、`parts/`、`build_readme13.py`、`results.log`、`README_before_round11.sha / .size`、`v12_final_module_runs.txt` | 逐值比对（不同状态数）、重放的结论比对（结果与追踪量）、结果转表、数值复算、反例压缩、本节各部分、每次运行一行的日志、追加前 README 的字节数与 SHA-256、第十轮里用定稿模块跑的运行名单（回归 (a) 只与这些比） |

### R11-2 规约与抽象（相对第十轮）

**(1) v13 规则怎么进 `CoreV13D1Auth`。** v13 不改合约判据，改的是节点规则与 guest 约束，所以 `V13` 里的开关都落在“诚实方何时签 / 锚登记证明什么”上，合约侧的动作前置一行未动。正控在 `V10 = ALL(P) ∧ V11 = ALL ∧ V12 = ALL ∧ V13 = ALL` 上跑（`d1w.sh` 的 `TEXT=1`），负控是“`V13` 去掉其中一条”或 `Mode` 里的变异；`V13 = {} ∧ C13 = {}` 且新常量取中性值时新变量全程不变，状态图 = `CoreV12D1Auth` 定稿模块（R11-4.0）。

**(2) `nodisp`：CRV-NODE-13 v13 (d) / GBC-29 v15 (d′) 按文稿写，不再是第十轮的候选式。** 候选 `NoDispPi` 是“格内有未过期 P-i ∧ `wit`”；文稿的“成熟读口可用”另带三条记录条件。模型式：`NDText := nodisp ∧ PiPend ∧ MatOK`，`PiPend := 格内为 P-i ∧ now ≤ readyAt + 30 d`，`MatOK := 可取得成熟证明 ∧ mh ≠ act[0] ∧ mh.snap > act[0].snap ∧ now − mh.snap ≤ 26 d`。“可取得成熟证明”有两种读法，本轮都跑：**默认** = 见证链完好、成熟状态在前进（第十轮候选的 `wit`，另加锚登记未停证 / 未冻结）；**`Mode ∋ nd_lit`** = 字面——锚登记答得出即算（它存着的成熟头可能已陈旧，这时只由三条记录条件裁决）。两种读法只在见证链可断的配置里有区别（R11-4.2）。提案用签名被挡 = `ProposeRec` 不可用（诚实的 129 席自证与诚实 D2 的联署同受此式）；伪造名册经诚实 D2 联署的 `ProposeRecCF` 同样受挡。候选常量 `NoDispPi` 留着（重放第十轮候选运行时取其原值作对照）。

**(3) 签名与提交分开（`HeldSig`）——本轮新增的建模点。** 第十轮把“签出提案用签名”与“提交提案”并成一步。文稿 (d) 管的是**签名时刻**，而签出的签名在记录龄 ≤ 3 天、记录仍是 final 头时合约一直肯收，提交又是无许可的。`HeldSig ≠ none` 时：`PreSign` = 此刻按节点规则可签（129 席成员只看 (d)，不看格内别的东西；诚实 D2 按 GBC-29 (d) 只在格空 / 已过期 / 已不可执行 / 格内为 P-i 时签，被俘获的 D2 随时可签）⇒ `ps := 该记录`；`SubmitHeld` = 其后合约仍肯收时提交——`hon`：诚实提交者，按 CRV-NODE-14（`c14` 开 = v13：成熟读口可用且格内有未过期 P-i 时不交；关 = v12：合约肯收就交），`adv`：任何人。`HeldSig = adv ∧ D2Cap` 时被俘获的 D2 自择提案时机（原子的 `ProposeRec` 不再“当天必提”）。幽灵量 `pidis` = “成熟读口可用时未过期的 P-i 被一份 P-iii 提案顶替”的次数。

**(4) R12-L4 场景（`D2NoX`）与“执行联署迟到”（`XLAT`）。** `D2Cap ∧ D2NoX` = 被俘获的 D2 肯为提案联署、**从不**给执行联署：P-iii 进格后执行不了，按保留 / 过期规则占格；过期当天 P-i 由 `PiUrg` 提出，D2 可再以新记录提 P-iii（需要新 129 席届的诚实自证）。`XLAT = x` = 诚实 D2 的执行联署在 `readyAt + x` 天才签得出（附录 C.6 第 3 条）。

**(5) `fbfinal`：(ii′)。** 诚实 D2 在执行时签哪条记录（`D2Loc`）：头为 129 席 ⇒ final 头；否则（v12）⇒ 已 final 的最新 129 席记录。v13：否则且“本机最新已提交头为 129 席、尚未 final”（`head.n = 129 ∧ head ≠ fh`）⇒ **不签**。幽灵量 `fbOld` = 诚实 D2 联署的一次回落支写入发生时，另有一条更新的已提交 129 席头（R12-L3 的字面）；`NEWFBAGE` 量出回落支写入的记录龄。候选 `fbwait`（不是文稿）：(ii′) 只在该头提交后 `T_PEND + 1` 天内适用。

**(6) `tsmono` 与块头时间回退（`TsBack`）。** 第十轮的 `LagX` 让出块方自定块头时间：不回退、不超前、至多落后 `LagX` 天。本轮 `TsBack = b` 再许它**回退**至多 b 天（仍在“至多落后 `LagX`”的带内，所以要 `LagX ≥ 2`）。`pcut` = 首个回退块所在的实际日，`kcut` = 届界块在其后（含当天）的第一条届记录的届号。`tsmono` 开 = D2-16：两套 guest 拒证含回退块的任何区间，于是**锚登记证不出 `pcut` 当天及其后的任何状态**——模型里成熟读口、final 读口与 `t_state` 自 `pcut` 起停在前一天的值上（不是只跳过那一块：其后每个区间都含它或以它为前段末块）。`tsmono` 关 = guest 照证。候选 `rotmono`（不是文稿）：诚实成员不签“轮换到届界块在回退块之后（含）的届记录”的 `rotate`。把时间取成单调包络（“回退块的有效时间 = 前一块的时间”）在模型里就是 `TsBack = 0`，即第十轮的 `LagX` 档。

**(7) `a51` 与 `KeyDrop`：D2-5 v13 (a′)。** `KeyDrop` = 诚实的小届成员照 D2-5 (a) 的字面在届龄 26 天后弃动作钥；`a51` 开时 `approve` 钥留到 51 天（`rotate / signAlive` 不变）。幽灵量 `apxLate` = 诚实小届在届龄 > 26 天签出过 `approve`。

**(8) `PSigX`：R12-L8。** 诚实 D2 为提案签出的联署（`rec_p`，签名日 + 3 天）在合约上也满足执行联署的条件：`px / pxd` 记这份签名，`D2Bound` 认它。与 `SigKeep / E5` 并用即“(e5) 的 1 天对提案时签出的那份实为 3 天”。

**(9) `CoreV13BKey`。** 骨架同 `CoreV12BKey`（一条 D1 链、每 7 天一个届界、停证日 `cut`、对手买已放行的钥并凑 `T_act` 把签 `approve` / 轮换）。放行（= 登记可注销、钥可被 L0′ 买走）须三条同时成立：(i) 退出请求入链满 `U14`；(ii) CRV 绑定期——从未入 D1 届，或自最后入届的届界块起**块数 ∧ 块头时间**都满 `B_bind`（`Pure` 的链 35、窗内小届 53）；(iii) 见证集条款（入过见证集者自退出请求起 `WU`）。时钟：记录写入时块头时间 = 实际时间 + `DELTA`，判绑定期时 = 实际时间 + `DELTA + DRIFT`——`DELTA` 让合约把 `act[0]` 看年轻（N10-2 的那个量），`DRIFT` 让块头时间一支提前走完；块数一支按 `BRATE / 10 ×` 实际天数。第十轮模型只有 `DELTA` 与块头时间一支。“按身份”= 判据不看钥；变异 `KeyMode = key` 下，最后入届之后换过钥的席位在新钥上没有绑定期，而旧钥仍在 `act[0]` 的名册里。EBMR 移出 = 不再入选、不构成放行（变异 `free` = 构成）。见证集一侧只建“证据在退出请求后 `EVH = 33` 天内可受理 ⇒ 其间不得放行”（`InvWitEv`），用来给待-M 甲的“取最晚”一个有判别力的对照；它不是见证闸本身（那是 `CoreV11Dual / GrBond` 的事）。`U14 = BB = 53`、只留块头时间一支时放行条件 = D2-15 v12 的“取晚者 + 53 天”，状态图与 `CoreV12BKey` 相同（R11-4.0）。

**(10) 模型没有的。** 同 R10-2 (10)。另：`HeldSig` 只留一份待提交的签名（最新 final 头的那一份）；`TsBack` 的回退幅度以天计（一个粒度放大成一天，同 `LagX`）；`tsmono` 没有建“换一份不带 D2-16 的锚登记”；`CoreV13BKey` 一次只建一种链（窗内小届或纯签名链），“先入小届、后入 129 席届的席位整段按 53 天”没有单独的配置（它只比各支更长）；绑定期内“不入选 Working”只体现在名册的选取上，押金与罚没不在模型内。C.2 第 7、8、9 项与 C.3 全部未做（R11-6）。

**(11) VIEW 约简（只用于名字以 `V13_` 起头的运行）。** `CoreV13D1Auth` 的 87 个变量里有 41 个是只写不读的记录量（前几轮为各自的性质加的幽灵量）。它们不进任何守卫，却按路径各自取值，把状态数撑大一个量级（{7, 9}、63 天、带前提：4 131 万对 191 万）。TLC 的 `VIEW` 让指纹只算其余 46 个变量；被查的性质只读这 46 个。成立的理由是结构性的——对模块逐变量扫描，被隐去的变量除初值外只出现在自己的更新式或另一个被隐去变量的更新式里——另加三重核对：小规模上全状态图投影与 VIEW 运行逐一相同、已穷尽配置上结论与量出值相同、负控照旧查出（R11-4.0a）。读 `bgap / pidis` 一类幽灵量的性质用加宽的视图 `VWG`（把它们放回），读 `fx` 的用 `VWF`，读 `lcs` 的用 `VWL`。

### R11-3 性质（前十轮之外新增或改写的）

| 性质 | 模块 | 含义 |
|---|---|---|
| `InvBrakeGapHeld`、`TrackBrakeGap13`（`NEWBGAPE`） | `D1Auth` | I-75 v13 的限定式：“`act[0]` 届龄 > 51 天 ∧ 格内是一份**曾进入保留**的 P-iii”的连续天数 ≤ 17 + 1；量出最大值。第十轮的 `InvBrakeGapBounded`（不限定）与 `InvBrakeGapTotal`（不论格内是什么）照旧并列 |
| `InvPiNotDisplaced`、`TrackPid`（`NEWPIDIS / NEWPIDA`） | `D1Auth` | CRV-NODE-13 v13 (d) / CRV-NODE-14 v13 的结果式：成熟读口可用时，未过期的 P-i 从不被一份 P-iii 提案顶替（`pidis = 0`）；量出被顶替次数（成熟读口可用时 / 一切） |
| `PPiOnTime`、`PGap48`、`PGap18 / PGap17` | `D1Auth`（MC） | R12-L4 场景：见证链完好时待生效的 P-i 不拖过 `readyAt`；无刹车连续天数 ≤ 48（= a + 22，a ≤ 26）；≤ 18 / 紧一天 ≤ 17（预期违例） |
| `PB44 / PB43`、`PB25` | `D1Auth`（MC） | I-64 v13 宽界：恢复时刻 ≤ t₀ + 44 d，紧一天违例；(ii′) 下回落支配置的恢复时刻 ≤ t₀ + 25 d（= 23 + `T_PEND`） |
| `InvFbNotPastHead`（`NEWFBAGE`） | `D1Auth` | (ii′) 的结果式：诚实 D2 联署的回落支写入，从不发生在“另有一条更新的已提交 129 席头”时；量出回落支写入的记录龄 |
| `PNoExecOut`（探针，预期违例 = 可达） | `D1Auth`（MC） | 锚登记停证之后、final 头为小届而本机头为 129 席时，P-iii 仍经回落支执行 |
| `ProbeNoHonApxLate`（探针） | `D1Auth` | 诚实小届在届龄 > 26 天签出 `approve`：(a′) 开时可达（违例），只有 (a) 且成员照字面弃钥时不可达 |
| `InvNoFalseDev / InvNoFalseProp / InvNoFalseExec` 在 `TsBack > 0` 下 | `D1Auth` | 第十轮的三条（I-74）原式；本轮在“块头时间可回退”的出块方下分别看 `tsmono` 关 / 开 / 加候选 `rotmono` |
| `InvI15`、`InvI16`、`InvI79`（v13 式）、`InvPendingNotSelected`、`TrackMargin`（`NEWRELAGEINV`） | `BKey` | 同第十轮，放行条件换成 D2-15 v13 的三条合取；退出待决的席位不入新届名册；量出“名册成员的钥被放行时合约看到的 `act[0]` 届龄”的最小值（100 − 追踪值） |
| `InvWitEv` | `BKey` | 见证成员的证据仍可受理（退出请求后 ≤ 33 天）时该席未放行（待-M 甲的对照） |
| `InvSoldOut`、`InvStartLate` | `BKeyR` | 第二人复核另写的两条：合约肯收 `act[0]` 的授权类签名时名册里没有已被买走的钥（不经 `Unbonded / Start`）；已放行 ⇒ 距退出请求与最后入届都满了解绑期 |

### R11-4 逐项结果

状态数取自 `v13/results.log`（“不同状态数 / 深度 / 用时 / 线程”见 R11-7）。“成立”一律指该配置内**穷尽**无违例；未跑完的写“有界”。D1 侧正控除另注外都在 v13 文稿档上跑：`V10 = ALL(P) ∧ V11 = ALL ∧ V12 = ALL ∧ V13 = ALL`、`CMP = lt`、`TS = nonstrict`、`D2Reuse = FALSE`、`Mode ∋ d2_final`（`TEXT=1`）；由第十轮运行重放的（`rg13.sh`）沿用该次运行的常量、只覆盖写明的那几个。

#### R11-4.0　回归：`V13 = {} ∧ C13 = {}` = 第十轮定稿模块 —— **逐值相同（不同状态数与生成状态数都相同）；小规模上状态图逐边相同**

- **成对重放 24 条**（只取第十轮里用定稿 `CoreV12D1Auth.tla` 跑的运行，名单 `v12_final_module_runs.txt`，271 条里 160 条）：
  - `V12 = {}` 的 `D12f_*` 八条（R10-4.0 的那一组）：`D13f_text_prem` 1 491 869、`D13f_13_text` 2 580 887、`D13f_14_ovh_cap` 2 692 318、`D13f_4_hold_forged_small` 15 679 171、`D13f_1_pgen_isolated` **18 134 266**、`D13f_3_xhead_veto3_lat1_mono` 33 483 400、`D13f_7b_dev_e7` 42 209 876、`D13f_9_pii_then_piii` 48 068 138。
  - v12 文稿档（`V12 = ALL`，各带第十轮的一种新常量）十六条：`D13g_5_xhead_fallback` 189 525、`_5_fallback_pc1f` 197 803、`_5_stay_e79` 4 052 698、`_5_stay_e7` 13 097 801、`_5a_latest_e5_1` 20 079 103、`_5_xhead_veto2_lat1_mono` 19 828 257、`_4d_hold_forged_small` 13 764 626、`_4d_hold_stay_23d` 13 097 801、`_4d_gap_held12` 1 433 893、`D13go_4d_hold_veto1` 8 804 249、`D13g_9_nostop_t63` 9 811 679、`D13gb_6_ovh_cap` 3 511 134、`_6_regout_window` 244 282、`_6_ovh_grad_cap` 42 558 832、`D13gc_a13_text_nodisp_track`（候选 `NoDispPi = TRUE` 原值）13 530 216、`D13g_1b_e79_mono_t63` **41 308 352**。
  - `cmp13.py`：24 对不同状态数、结果、追踪量全部相同；在定稿的 `CoreV13D1Auth.tla` 上跑的各条（含重跑的前六条，见下）**生成状态数也逐对相同**（例：`D13f_7b_dev_e7` 316 450 161、`D13f_1_pgen_isolated` 118 722 549）。
- **状态图逐边比对**（小规模，`runs/Xdot12 / Xdot13`，30 天时域、v12 文稿档）：两模块各导出状态图，去掉第十一轮变量后 1 570 个节点的标签集合相同、4 013 条不同的边相同、自环 667 条相同。
- **本轮中途两次重生成 `CoreV13D1Auth.tla`**（都只动本轮新增的部分，旧文本留作 `CoreV13D1Auth.before_*.tla`）：(i) 加 `Mode` 值 `nd_lit`；(ii) 把五处新增守卫写成布尔**值**（`(…) = TRUE`）——TLC 在动作里把析取的每个为真的分支各算一条后继，初版的 `KeyOK`（四项析取）使 `Approve` 的重复后继成倍增加（`D13f_1_pgen_isolated` 生成 3.36 亿对 1.19 亿，不同状态数不变、用时 2.1 倍）；改写后生成状态数与第十轮逐值相同。`lists/10` 里在 (ii) 之前跑的六条在 `lists/12` 用定稿模块重跑，上面列的是重跑值。
- **`CoreV13BKey` 对 `CoreV12BKey`**：取 `U14 = BB = 53`、只留块头时间一支（= D2-15 v12 的“取晚者 + 53 天”）时不同状态数与第十轮相同——见 R11-4.5。`CoreV13Latch`（C.2 第 9 项）、`CoreV12BKeyR`（C.2 第 10 项）的中性值回归见各节。

#### R11-4.0a　VIEW 约简（为 C.1 第 1 项 (b) 所加）—— **在七个小规模配置上与全状态图逐一比对相同；已穷尽配置上结论与量出值相同；负控照旧查出**

第十轮在 C.1 第 1 项 (b) 上只拿到有界结果，原因是状态数（{7, 9} 不加前提 63 天 > 2.12 亿）。本轮先核一种**不改变可达行为**的约简，再用它重跑。

- **约简是什么**：TLC 的 `VIEW`——把“只差在若干幽灵量上”的状态当成同一个。隐去的 41 个变量（共 87 个，留 46 个）是只被自己的更新式（或另一个被隐去的幽灵量）读到的记录量：`smallDl, t0, ovh, ovhF, badAuth, reen, lateForged, gBad, everEnd, rej, noform, transEnd, pure129, displaced, recForged, recNoSelf, recNoD2, recOpen, regress, staleW, minLeft, xOther, fSmall, blkA, blkR, blkK, xblk, npd, ovhA, minLeftH, bgap, bgapH, agedR, lcs, fx, hE, bgapE, pidis, pidA, fbOld, apxLate`。它们不出现在任何动作的守卫里，也不进任何留在视图里的变量的更新式（对模块全文逐变量机械扫描：除 `Init` 外的读取处只有 `t0` 自己的更新、`everEnd → badAuth′ / reen′`、`hE → bgapE′`，都在隐去集合内）。所以隐去它们不改变其余变量的可达取值；被查的性质只许读视图内的变量（`InvDevReach`、`InvNoFalseDev`、`InvNoAdvClear`、`InvDeadClearSafe`、`InvNoResurrect`、`PEp2 / PEpL`；量出用只读 `devT0` 的 `TrackDevV`；查 `InvDevTotal` 的那一条把 `lcs` 放回视图）。`TypeOK`、`TrackDev`（读 `npd`）不在 VIEW 运行里用。
- **V1　小规模逐一比对**（`vw.py`：全状态图与 VIEW 运行各导出全部状态，投影到视图变量后比较两个集合）：

| 配置 | 全状态图 | 投影数 | VIEW 运行 | 两集合 |
|---|---|---|---|---|
| `V13_v1a`：{7, 9}、隔离、至第 28 天 | 383 937 | 44 768 | 44 768 | 相同 |
| `V13_v1d`：恒 7 天、伪造 10 / 129 席、`CapTo = 20`、P-iii 可介入、至第 30 天 | 204 766 | 23 267 | 23 267 | 相同 |
| `V13_v1f`：时间锁与过期缩到 5 天（P-ii 在时域内**执行**）、至第 27 天 | 10 181 | 1 825 | 1 825 | 相同 |
| `V13_v1g`：同上、非隔离、`TP = 1`、至第 25 天 | 8 420 | 1 720 | 1 720 | 相同 |
| `V13_v1j`：`LagX = 1`、至第 24 天 | 58 855 | 9 575 | 9 575 | 相同 |
| `V13_v1k`：`LagX = 2`、至第 22 天 | 31 096 | 7 288 | 7 288 | 相同 |
| `V13_v1l`：`LagX = 1`、时间锁 5 天、至第 26 天 | 52 775 | 9 831 | 9 831 | 相同 |

  （`V13_v1e` 误带了不含 `LagX` 的 `PEp2`，两次运行都停在这条预期的违例上，比的是两张残图，**不作数**；`V13_v1b / v1c` 全图 188 万 / 873 万、`V13_v1h` 4 855 万未完，按规模不导出。）
- **V2　第十轮已穷尽的配置**：`D12_1b_e79_mono_t63`（41 308 352）在 VIEW 下 `V13_v2_e79_mono_t63` **1 913 490 个状态**（27 s）穷尽成立，背离至换回最大 24 天，与全图相同——约简 21.6 倍。
- **V3　负控在 VIEW 下照旧查出**：`DEVB = 23`（紧一天）⇒ `InvDevReach`（`V13n_v3_devb23`）；`PEp1`（`V13n_v3_pep1`）；`CMP = le` ⇒ `InvNoFalseDev`（`V13n_v3_le`）；`pgen_all` ⇒ `InvNoAdvClear` 与 `InvDevReach`（`V13n_v3_pgen_all / _devreach`）。
- **用法与口径**：下文凡名字以 `V13_` 起头的 D1 运行都是“同一配置 + VIEW”，写“穷尽（VIEW）”。它们与全图运行的差别只在被隐去的记录量，不在规则；附录要的“原样”全图运行另跑（R11-4.1），两者并列给出。

#### R11-4.1　C.1 第 1 项：TLA-10 C.1 第 1 项 (b) 的有界部分与 R10-6 清单；块头时间回退 —— **(a)(b) 在 VIEW 约简下全部穷尽成立（{7, 9} 84 天、{7, 8, 9} 63 天与 70 天；带前提 {7, 8, 9} 56 / 70 天）；(c) `LagX = 1` 穷尽、`LagX = 3` 有界；(d) 负控查出，但 `tsmono` 开时 `InvNoFalseDev` 仍违例（N11-2）；(e) `stop_fn` 穷尽（VIEW）、小届跳板 {7, 9} 有界、`vetoTab` 5 格违例（观察）**

`CoreV13D1Auth`、v13 文稿档；伪造届号可领先（`Cap129`、`FN = {129}`）、隔离（`D2Closed = FALSE`）、窗第 14 天结束、`DEVB = 29`。VIEW 的含义与校核见 R11-4.0a。

- **(a) 不加前提的全时域**（第十轮：{7, 9} 至第 63 天 2.12 亿未完；{7, 8, 9} 3 549 万即停）：

| 运行 | 届长 | 时域 | 结果 | 不同状态数（VIEW） | 背离至换回最大 |
|---|---|---|---|---|---|
| `V13_1b_ns_lt_e79_t63` | {7, 9} | 63 天 | **穷尽成立** | 15 074 751 | 24 天 |
| `V13_1b_ns_lt_e79` | {7, 9} | **84 天** | **穷尽成立** | **47 575 232** | 24 天 |
| `V13_1b_ns_lt_e789_t63` | {7, 8, 9} | 63 天 | **穷尽成立** | **105 474 082** | 24 天 |
| `V13_1b_ns_lt_e789` | {7, 8, 9} | **70 天** | **穷尽成立** | **165 761 270** | 24 天 |

  性质：`InvDevReach`（每次背离 29 天界）、`InvNoFalseDev`、`InvNoAdvClear`、`InvDeadClearSafe`、`InvNoResurrect`、`PEp2`。全图“原样”运行（不带 VIEW，各一次、900 s）：`D13_1b_ns_lt_e79`（84 天）4 839 万、`D13_1b_ns_lt_e789`（70 天）5 226 万未完，无违例，**有界**——全图的状态数比 VIEW 大一个量级以上，与第十轮所见相同。
- **(b) 带“Working 单调”前提的 {7, 8, 9}**（第十轮：63 天 9 922 万未完，56 / 70 天未跑）：`V13_1b_e789_mono_t56` **9 316 785**、`V13_1b_e789_mono`（70 天）**22 168 999**，都穷尽成立，背离至换回最大 24 天。不加前提的 63 天已穷尽（上表），这两条是它的子情形在更长时域上的延伸。
- **(c) 被俘获的 D1 自己背离、同时自定块头时间**（I-74 v13 的“一个粒度 = 块头时间可落后的量”）：`LagX = 1`（第十轮 9 500 万未完）`V13_1c_d1cap_lag1_e9` **18 520 583** 穷尽成立——`InvDevReach`（30 天界，量出 **25 天**）、`InvNoFalseDev`、`InvNoAdvClear`、`InvDeadClearSafe`、`PEpL`（两支同假 ≤ `TP + 1 + LagX`）。`LagX = 3`：`V13_1c_d1cap_lag3_e9`（VIEW，至第 70 天）900 s 未完——3 118 万个状态、无违例，**有界**（时域内量出背离至换回 24 天，界 32）。原因：每天的块头时间在 4 个值里任取，成熟时延内的历史各不相同，状态数随 `LagX` 近似按幂次涨（全图到第 30 天已 4 855 万）；相邻配置是 `LagX = 1` 的穷尽结果与 `LagX = 3` 的紧一天负控（`D13bn_1c_d1cap_lag3_e9_tight`，照旧查出）。
- **(d) 块头时间回退**（`TsBack = 1`、`LagX = 2`；目标为诚实 D2 链 n = 24，被俘获的 D1 出块并联署一切合约肯收的 P-ii）：见 R11-4.6（与 D2-16 的正负控并在一处）。结论先写在这里：`tsmono` 关 ⇒ `InvNoFalseDev` 违例且那份 P-ii **到期执行**（R12-L1 复现）；`tsmono` 开 ⇒ `InvNoFalseExec` 成立，**但 `InvNoFalseDev / InvNoFalseProp` 仍违例**（N11-2）；`CMP = le` 照旧查出（R11-4.7）。
- **(e) R10-6 的其余有界项**：`D12_9_stop_fn_t63`（叫停过近似、伪造 10 / 129 席记录、非隔离；第十轮 1.44 亿未完）：VIEW 下 `V13_9_stop_fn_t63` **4 560 967** 穷尽成立（`InvDevReach`、`InvNoAdvClear`、`InvDeadClearSafe`、`InvNoFalseDev`，背离至换回 24 天）。`D12_3b_spring_capto28_e79`（小届跳板、落点届诚实、届长 {7, 9}；第十轮 1.48 亿未完）：VIEW（`lcs` 留在视图内）下 `V13_3b_spring_capto28_e79` 900 s 未完——5 684 万个状态、无违例，**有界**（`InvDevTotal` 的 50 天界在时域内已取到等号）；相邻的穷尽配置是恒 7 天的 `D12_3b_spring_capto28_iso`（TLA-10，6 260 万）。`C12o_cap5_all`（`vetoTab` 取 5 格的观察）：`C13o_cap5_all` 在 4 846 万个状态处 `InvCap` 违例——5 格不够，与 TLA-10 `C12_cap6_all`“最大恰为 6”一致。
- **结论**：TLA-10 C.1 第 1 项 (b) 的“{7, 9} 只在前提下穷尽、{7, 8, 9} 只有界”在本轮变为：{7, 9} 不加前提 **全时域 84 天穷尽**、{7, 8, 9} 不加前提 **63 天与全时域 70 天穷尽**，带前提 56 / 70 天穷尽——都在 VIEW 约简下；VIEW 不动规则，只把记录量不同的状态并在一起，校核见 R11-4.0a。

#### R11-4.2　C.1 第 2 项：N10-1 节点规则为文稿（CRV-NODE-13 v13 (d)；说明 25 v13；I-64 v13；I-75 v13）—— **(d) 本身有效（去掉即 36 天复现）；恒 7 天届长下 18 天成立；但届长 {7, 9} 下 v13 文稿量出 21 天（(ii′) 所致），R12-L4 场景下无上界（N11-1）；I-64 v13 的 23 / 44 天成立；否决占格 46 天**

- **负控**（全部查出）：v13 文稿去掉 (d)（`V13 = {fbfinal, tsmono, c14, a51}`）⇒ `InvBrakeGapBounded` 违例（`D13n_2_gap_nodisp_off`，N10-1 复现），无刹车连续最长 **36 天**（`D13n_2_gap_total_track_nodisp_off`，2 809 082），未过期的 P-i 在成熟读口可用时被顶替（`D13n_2_pidis_nodisp_off`，`InvPiNotDisplaced`）；恢复时刻回到 23 天（`D13n_2_a13_text_track_nodisp_off`，16 531 568）——即 (d) 的效果与代价都由它而来。
- **正控，恒 7 天届长**（第十轮候选运行的常量，`NoDispPi` 关、`V13` 全开）：`InvBrakeGapBounded ∧ InvBrakeGapHeld ∧ InvBrakeGapTotal ∧ InvPiNotDisplaced ∧ InvHeldWitness12 ∧ InvNoResurrect ∧ InvDeadClearSafe` 穷尽成立，量出缺口 **18 天**——`D13_2_gap`（1 879 293）、被俘获小届 `D13_2_gap_smallcap`（1 879 293）；紧一天（≤ 17）违例（`D13n_2_gap_tight17`）。文稿式（带三条记录条件）与第十轮候选式在这些配置里的不同状态数不同（187.9 万对 154.2 万：(ii′) 与本轮幽灵量所致），量出值相同。
- **“限定曾保留”的 `InvBrakeGapHeld` 是空的**（观察 O11-1）：曾进入保留的 P-iii 至迟在 `act[0]` 届龄 47 天过期，所以“届龄 > 51 天 ∧ 格内是曾保留的 P-iii”的天数恒为 0（各运行都没有打印 `NEWBGAPE`），(d) 开不开它都成立；有判别力的是不限定的两条。18 天缺口发生时格内是 P-i。
- **届长 {7, 9}：v13 文稿下不是 18 天，是 21 天**（N11-1 的诚实一支；VIEW `VWG`，G4 常量、至第 105 天，无被俘获域、签名与提交同步）：
  - `InvBrakeGapTotal`（≤ 18）**违例**——`V13x_2_gap_e79_text`（689 万个状态处；`traces/N11-1c_…txt`）。迹：第 17 天提 P-iii（第 2 届），第 25 天小届越过它（保留），第 48 天链超龄、保留止，第 68 天过期；第 69 天格空出来的当天第 9 届记录（快照 67）恰好 final——诚实方照 CRV-NODE-13 为它提 P-iii（此刻格内没有 P-i，(d) 不适用），`readyAt` 90；`act[0]` 自第 73 天起届龄 > 51 天。第 74 天 Working 回落、第 88 天复回 129：第 90 天 final 头是小届、本机头是未 final 的 129 席届，**(ii′) 让 D2 等它 final**，第 91 天才执行——缺口 19 天。
  - 量出（`V13o_2_gap_e79_text_track`，16 624 486，穷尽）：无刹车连续最长 **21 天**（= 18 + `T_PEND` + 1 个粒度），其间格内一直是 P-iii；`InvPiNotDisplaced` 成立（没有顶替，是“抢在 P-i 之前”）。
  - 归因：文稿去掉 (ii′) ⇒ 18 天成立（`V13o_2_gap_e79_nofbfinal`，16 596 788）——与第十轮候选的 `D12c_4a_gap_nodisp_e79` 一致；候选 `fbwait` 不改变它（21 天，`V13c_2_gap_e79_fbwait`）。**候选 `nodisp2` ⇒ 18 天穷尽成立**（`V13c_2_gap_e79_nd2`，16 371 711）：超龄链不再为 P-iii 签名，第 69 天提的是 P-i，第 90 天写入成熟头。
  - 全图“原样”运行 `D13_2_gap_e79`（第十轮 `D12c_4a_gap_nodisp_e79` 的重放）：`InvBrakeGapBounded` 违例（3 328 万个状态处），与 VIEW 结果一致。
- **先签出、后提交**（`HeldSig = adv`，无被俘获域）：恒 7 天 `D13_2_gap_adv`（1 970 644）成立、18 天；届长 {7, 9} ⇒ `InvPiNotDisplaced` **违例**（`D13_2_gap_adv_e79`，6 881 个状态处）——成熟读口可用时未过期的 P-i 被第三方拿着此前签出的签名顶替，时域内可达 3 次（`V13o_2_gap_adv_e79_track`，20 306 681，缺口仍 21 天：诚实 D2 到期照常执行）。候选 `nodisp2` ⇒ `InvPiNotDisplaced ∧ InvBrakeGapTotal` 穷尽成立、18 天（`V13c_2_gap_adv_e79_nd2`，16 997 451）。
- **R12-L4 场景**（`D2Cap ∧ D2NoX`：被俘获的 D2 提 P-iii 后不给执行联署）：
  - 负控（去 (d)）：P-i 被反复顶替——`D13n_2_l4_off`（`InvPiNotDisplaced`），无刹车 89 天（至第 140 天，`_track_t140`，1 697 830）、≥ 90 天（计数上限；至第 200 天，`_track_t200`，10 007 394），随时域增长。
  - v13 文稿、恒 7 天届长：`InvPiNotDisplaced ∧ PPiOnTime ∧ PGap48` 成立，缺口 **46 天**（= a + 22，a = 24）——`D13_2_l4_on`（1 520 576）、至第 200 天 `_t200`（6 674 744）、带“先签后交”的 `D13_2_l4_on_adv`（2 762 311）。成熟读口可用时 P-i 按期执行（`PPiOnTime`）。
  - **v13 文稿、届长 {7, 9}：`PGap48` 违例**（`D13_2_l4_on_e79`，4 946 万个状态处；VIEW 下 `V13x_2_l4_on_e79` 2 152 万处同样）——D2 在自己那份 P-iii 过期的当天抢提下一份（N11-1，迹见 R11-5）；至第 140 天量出 ≥ **85 天**（`V13o_2_l4_on_e79_track`，1.20 亿未完，有界，仍在涨）。带“先签后交”时另有 `InvPiNotDisplaced` 违例（`D13_2_l4_on_adv_e79`；诚实 D2、执行联署永不到的 `D13_2_nox_adv_e79` 同样）。
  - 成熟读口不可用档（`WitBreak`）：`D13_2_l4_on_witbreak` 1.17 亿未完（有界），`InvPiNotDisplaced` 无违例（成熟读口不可用时的顶替是文稿允许的，时域内 2 次），缺口 ≥ 80 天——这一档 P-i 本就执行不了，如文稿所述。
  - **候选 `nodisp2`**：`InvPiNotDisplaced ∧ PPiOnTime ∧ PGap48` 在届长 {7, 9}、至第 126 天**穷尽成立**，缺口 **48 天**（= a + 22，a = 26；紧一天违例 `V13cn_2_l4_nd2_tight47`）——`V13c_2_l4_nd2_e79`（80 071 695）、带“先签后交” `V13c_2_l4_nd2_adv_e79`（85 551 747）、诚实 D2 而执行联署永不到 `V13c_2_nox_nd2_adv_e79`（81 538 715）；恒 7 天至第 200 天 `D13c_2_l4_nd2_t200`（6 674 744，46 天）。全图 `D13c_2_l4_nd2_e79` 1.34 亿未完、无违例。
- **恢复时刻（I-64 v13）**：见证链完好 **23 天**（`D13_2_a6_cell_witok / _held`，1 432 483，`PB23` 成立）；成熟读口可在 P-i 待生效期间失效：**44 天**成立、43 天违例（`D13_2_a13_text_track` 15 998 844；`D13n_2_a13_text_43`），原 25 天界相应违例（`D13o_2_a13_text_25 / _a6_cell_text_25 / _a6_cell_mono_25 / _hold_stay_23d`，知-94 的代价）。“成熟读口可用”取字面读法（`nd_lit`）时这些量出值不变（44 天；`D13l_2_*`，16 881 625），带 `WitBreak` 的缺口两种读法都是 ≥ 67 天（1.2 亿未完，有界）。带前提的 `InvRecoverReachHeld12` 在 v13 文稿下成立（`D13_2_hold_forged_small_held12`，17 043 448）；不带前提的第九轮式照旧违例（`D13_2_hold_forged_small`，O10-4）。候选 `nodisp2` 下：23 天（`D13c_2_a6_cell_witok_nd2`、`_xhead_mono_nd2`、`_xhead_fallback_nd2`、`_stay_e79_nd2`，`PB23` 成立），成熟读口可失效档量出 38 天（`D13c_2_a13_text_nd2_track`，8 044 563；该条另带 `PiUrg`，文稿加 `PiUrg` 而不带候选时同为 38 天，`D13o_2_a13_text_piurg_track`——候选在这一档不添代价）。
- **代价支**：被作废否决致“写不进去却占格”——v13 文稿下缺口 **46 天**（`D13_2_gap_veto1_track`，至第 140 天，148 096 074，穷尽；`InvPiNotDisplaced`、`InvBrakeGapHeld` 成立），与第十轮候选量出值相同，如文稿所述 (d) 管不到这一支；执行时 D2 的联署迟到（附录 C.6 第 3 条，`XLAT`）：晚 1 天缺口仍 18 天（`D13o_2_xlat1`，3 884 602），晚 2 / 3 天 **46 天**（`D13o_2_xlat2 / 3`，3 911 138 / 3 440 309）——与被作废否决一支同效，机检如文稿所推。
- **合跑配置**（TLA-9 `D11_9_pii_then_piii` 的常量 + `PiUrg`）：`InvBrakeGapBounded ∧ InvBrakeGapHeld ∧ InvDevReach ∧ InvHeldWitness12 ∧ InvPiNotDisplaced` 穷尽成立（`D13_2_pii_then_piii_gap`，90 297 468；77 天时域内缺口最多 5 天）。

#### R11-4.3　C.1 第 3 项：回落支等 final（CRV-NODE-13 v13 (ii′) / GBC-29 v15 (e3′)；R12-L3）—— **规则有效（负控复现、`PC1f` 成立、恢复时刻不变）；两处残余：在途的执行联署可绕过它（观察 O11-2）、final 读口停滞时回落支被整个关掉（N11-3）；“回落支不写入龄 > 9 d 的旧名册”按字面不是性质（O11-3）**

“已 final 的头为小届 k、已提交未 final 的头为 129 席届 k + 1”在可回落的配置里自己出现，不必另造。**先说明一处配置事实**：第十轮的 `D12_5_xhead_fallback / _stay_e79` 是第九轮配置的重放，块头时间是**严格**档（`TS = strict`）；严格档 + 恒 7 天届长下，`readyAt` 前两天提交的 129 席头恰在 `readyAt` 当天 final，R12-L3 的情形碰不上（`D13n_3_fb_off` 成立，275 155）。所以正负控另在文稿的非严格档（`TS = nonstrict`、`CMP = lt`）上跑（`lists/32`）。

- **负控**（v13 文稿去掉 (ii′)）：诚实 D2 为一条旧 129 席记录签回落支、写入时另有更新的已提交 129 席头——`D13n_3_fb_off_ns`（`InvFbNotPastHead`，4 500 个状态处；`traces/C1-3_neg_…txt`）、届长 {7, 9} `D13n_3_fb_off_stay_e79_ns`、带在途签名 `D13n_3_fb_off_sigkeep`；被写入的记录龄 23–24 天（R12-L3 所说“龄二十余天的旧名册”）。
- **正控**（`V13` 全开）：`InvFbNotPastHead ∧ PC1 ∧ PC1f ∧ PD2 ∧ InvWriteFresh ∧ InvNoRegress` 成立——非严格档 `D13_3_fb_on_ns`（474 537）、届长 {7, 9} `D13_3_fb_on_stay_e79_ns`（8 372 112）、带在途签名（`SigKeep`、`E5 = 1`）`D13_3_fb_on_sigkeep`（22 805 431）；严格档 `D13_3_fb_on`（275 155）、`_pc1f`（292 483）、`_stay_e79`（4 949 453）。
- **恢复时刻**：(ii′) 开与关量出相同——非严格档 **24 天**（= 23 + 1 个粒度；`D13_3_fb_on_ns` 对 `D13o_3_fb_off_ns_track`，届长 {7, 9} 同），严格档 23 天；`t₀ + 25 d`、`t₀ + 26 d` 的界都成立（`D13o_3_fb_on_ns_pb25`）。即这些配置里“多等 ≤ `T_PEND`”没有把最坏恢复时刻推后（被 (ii′) 推后的那几条路径本来就不是最慢的）；**它推后的是刹车缺口**（18 → 21 天，R11-4.2）。见证链可断的 A 组配置（`D13_3_fb_on_a13_text / _a6_cell_text / _stay_e7`）里 25 天界违例，成因是 (d)（R11-4.2），与 (ii′) 无关。
- **残余一（O11-2）：在途的执行联署**。(ii′) 在签名时刻判断；D2 在“本机头还是小届”时签出的回落支联署，在 `deadline″` 内仍可用——其间新 129 席头一提交，执行者照样拿它写旧名册。`E5 = 3` ⇒ `InvFbNotPastHead` 违例（`D13_4_e5_3`）；**`E5 = 1` 在届长 {7, 9} 下也违例**（`D13o_4_e5_1_e79_fb`，412 831 个状态处；`traces/O11-2_…txt`：第 36 天签出、`deadline″` = 第 37 天；第 37 天既是 `readyAt` 又是届界，第 5 届 129 席记录当天提交，执行者用前一天的签名写入龄 23 天的第 2 届记录）；恒 7 天届长下 `E5 = 1` 成立（`readyAt` 落不到届界上）、`E5 = 2` 的结果见 R11-7。R12-L3 的窗由“约 `T_PEND`”缩到“≤ `deadline″` 且须恰逢新头提交”，没有归零。写入的仍是一条已 final、龄 ≤ 25 天、带自证与 D2 联署的 129 席记录（`InvWriteFresh` 成立）。
- **残余二（N11-3）：final 读口停滞**。锚登记自第 30 / 37 天起不再给证明、final 头停在小届、Working 其后复回 129：v12 文稿下待生效的 P-iii 仍可经回落支执行（`D13p_3_regout30_fb_off / 37`，探针 `PNoExecOut` 违例 = 可达）；**v13 文稿下不可达**（`D13o_3_regout30_fb_on / 37`，359 517 / 381 150 穷尽）——本机头是“未 final 的 129 席”，而它永远 final 不了，(ii′) 就一直不签。候选 `fbwait`（只等 `T_PEND + 1` 天）下恢复可达（`D13c_3_regout30_fbwait / 37`），且正控不变（`D13c_3_fbwait` 275 155、`_sigkeep` 22 805 431，`InvFbNotPastHead` 仍成立：这些配置里 final 读口不停滞）。
- **O11-3**：附录正控栏的“回落支不写入龄 > 9 d 的旧名册”不成立也不该成立——回落支写的是“已 final 的最新 129 席记录”，final 头为小届时它至少已 9 天（7 天届长 + `T_PEND`），量出 23–25 天（各运行的 `NEWFBAGE`）。(ii′) 管的是“不越过更新的已提交 129 席头”，本轮按这个意思立 `InvFbNotPastHead`。

#### R11-4.4　C.1 第 4 项：(e5) 与 `E5 = 3`（说明 24 v13；R12-L8；O10-2）—— **闭合：`PC1 ∧ PC1f` 在 `E5 = 3` 下成立；提案联署当执行联署用不产生第二条可写记录**

TLA-10 `D12_5a_latest_e5_1` 的常量（`SigKeep`：诚实 D2 在 (e1)–(e5) 成立时随时签，签名在 `deadline″ = 签名日 + E5` 内可用；`XSelf = any`），`V13` 全开。

- **负控**：`E5 = 26`（不设 (e5)）⇒ `PC1f` 违例（`D13n_4_e5_26_pc1f`，O10-2 复现）；`E5 = 7` 同（`D13o_4_e5_7`）。
- **正控**：`PC1 ∧ PC1f ∧ InvWriteFresh ∧ InvNoRegress` 穷尽成立——`E5 = 1` `D13_4_e5_1`（22 805 431）、**`E5 = 3` `D13_4_e5_3_pc`（25 430 928）**、`E5 = 4` `D13o_4_e5_4`（25 599 682）；v12 文稿下 `E5 = 3` 同样成立（`D13o_4_e5_3_v12text`，20 079 103）。届长 {7, 9}、`E5 = 3`：`D13_4_e5_3_e79` 1 200 s 未完（9 857 万，无违例，**有界**）。即回落支“只有一条可写”在 `deadline″` ≤ 4 天内成立，3 天不破；(e5) 的 1 天不必为 R12-L8 再收紧，门禁 71 不必改。
- **提案联署可作执行联署用（`PSigX`）**：诚实 D2 为提案签出的那份（`rec_p`，签名日 + 3 天）记入可用签名后，`PC1 ∧ PC1f ∧ InvWriteFresh ∧ InvNoRegress` 成立——与 `E5 = 1` 的在途签名并用 `D13_4_e5_1_psigx`（22 995 183）、无在途签名 `D13_4_psigx_nosigkeep`（517 105）、提案签名被他人压后提交 `D13_4_psigx_held`（29 926 429）。文稿的推断（诚实 D2 只在格内没有可执行 P-iii 时签提案联署，由它进格的提案 21 天后才可执行）在模型内成立。
- `E5 = 3` 的副作用不在 `PC1f`，在 (ii′)：见 R11-4.3 残余一。

#### R11-4.5　C.1 第 5 项：D2-15 v13 / I-79 v13 的 B 模型（`CoreV13BKey`）—— **闭合：合取式下 `InvI15 ∧ InvI16 ∧ InvI79` 成立（`B_boot = 53`、`B_gen = 35`、时钟领先量 < 2 d）；四条负控与三条变异全部查出；待-M 甲口径成立**

对手 = 被俘获的 D2 + 买来的、已放行的 D1 钥；n = 7（`T_act` = 5 把）与 n = 10（7 把）；退出请求在停证前最后两个届界前后提出，停证日取 4 个值。时钟领先量拆成 `DELTA`（快照时）与 `DRIFT`（其后新增）；`BRATE` = 出块速率（10 为名义值）。

- **回归**：`U14 = BB = 53`、只留块头时间一支（= D2-15 v12 的“退出请求与最后入小届取晚者 + 53 天”）⇒ `B13r_eq12_ue53_d0_n7` **7 036 778**，与 TLA-10 `B12_ue53_d0_n7` 相同；`DELTA = 2` 同样在届龄恰 51 天处违例（`B13r_eq12_ue53_d2_n7`，N10-2 复现）。
- **负控**（全部查出）：
  - **只按块数、出块快 10 %** ⇒ `InvI79`、`InvI15` 违例（`B13n_blocks_fast / _i15`）：763 200 块在约 48.2 个实际日走完，其时合约看到的届龄 ≤ 51 天。
  - **只按块头时间、块头时间领先** ⇒ 违例：其后新增领先 2 天（`B13n_time_lead2`），或快照时 1 天 + 其后 1 天（`B13n_time_lead11`）。
  - **合取、快照时领先恰 2 天整** ⇒ `InvI79` 违例（`B13n_and_d2`）——严格不等式 `AGED_STOP_MAX + δ_max < 53 d` 的端点；这一支块数救不了（名义速率下块数与实际时间同步，合约把 `act[0]` 看年轻了 2 天）。
  - `B_boot = 51`、`B_boot = 52 ∧ DELTA = 1` ⇒ 违例（`B13n_bb51`、`B13n_bb52_d1`）。
  - **按钥起算** ⇒ 换钥后违例（`B13n_bykey`、`_i15`、缩小配置 `B13n_bykey_rk22 / _rk15`）：最后入届之后换过钥的席位在新钥上没有绑定期，14 天后放行，旧钥仍在 `act[0]` 名册里。
  - **EBMR 移出即放行** ⇒ 违例（`B13n_ebmr_free`）；**只按退出请求起算且解绑中仍入选** ⇒ 违例（`B13n_req_nosel_off`，TLA-10 同名负控的 v13 版）。
  - **一般支 `B_gen = 26`** ⇒ `InvI79`、`InvI16` 违例（`B13n_gen_bg26 / _i16`）；一般支只按块数、出块快 40 % ⇒ 违例（`B13n_gen_blocks_fast`）。
- **正控**（D2-15 v13 文稿：合取、按身份、自最后入届、退出待决不入选；`InvI15 ∧ InvI79`，另 `InvPendingNotSelected`）：

| 运行 | `DELTA` | `DRIFT` | `BRATE` | 结果 | 不同状态数 | 名册成员被放行时合约所见届龄的最小值 |
|---|---|---|---|---|---|---|
| `B13_text_d0` | 0 | 0 | 10 | 成立 | 1 057 859 | 53 天 |
| `B13_text_d1` / `_drift1` | 1 / 0 | 0 / 1 | 10 | 成立 | 1 057 859 | — |
| `B13_text_d1_drift1` | 1 | 1 | 10 | **成立**（只按块头时间时违例） | 1 057 859 | 52 天 |
| `B13_text_drift2` | 0 | 2 | 10 | **成立**（只按块头时间时违例） | 1 057 859 | — |
| `B13_text_fast` | 0 | 0 | 11 | **成立**（只按块数时违例） | 1 057 859 | 53 天 |
| `B13_text_slow` | 0 | 0 | 9 | 成立 | 886 079 | — |
| `B13_text_n10` / `_n10_d1` | 0 / 1 | 0 | 10 | 成立（n = 10，7 把钥） | 172 330 | — |

  “合取下单支被破不放行”即表中三行：块头时间一支被领先量吃掉时块数一支顶住，块数一支被快出块吃掉时块头时间一支顶住。**两支同时被破**（出块快 10 % 且其后领先 2 天）⇒ 违例（`B13o_and_fast_lead2`，观察，文稿“合取时须同时被破”）。结论与 C.5 第 59 v13 项一致：成立条件是**快照时**的领先量 `DELTA < 2 d`（块数在名义速率下把其后的领先量挡掉了）；两支都计时为 `DELTA + DRIFT < 2 d` ——文稿把 `δ_max` 取成总领先量并要求严格小于 2 d，是保守的一侧。
- **按身份 / EBMR / 起算口径**：换钥不缩短——`B13_text_bykey_id_rk22`（561 235）、`_rk15`（1 020 562）成立（四个换钥日的 `B13_text_bykey_id` 900 s 未完，1.53 亿，无违例，**有界**）；EBMR 移出不解绑——`B13_text_ebmr`（54 832 489）成立；自最后入届起算时“解绑中仍入选”也不破（`B13_text_nosel_off`，184 364）——v12 的两句（取晚者 / 不入选）在 v13 里由“最后入届”一句承担，“退出待决不入选”是纵深。放行确可达（`B13p_release_reachable`），不是空性质。
- **一般支**（纯签名轮换的链：129 席届；被俘获 D2 + 买已出绑定期的 D1 钥）：`B_gen = 35` ⇒ `InvI15 ∧ InvI16 ∧ InvI79` 成立——`B13_gen_bg35`（1 573 199，放行时届龄最小 35 天 > 26）、领先 1 + 1 天 `_d1_drift1`、出块快 10 % `_fast`；27 天也成立（`B13o_gen_bg27`，1 802 239：一般支的余量是 9 天，C.5 第 59 项的 `26 d + δ_max < 35 d`）。
- **待-M 甲口径（三条下限取最晚）**：六席配置（s1–s4 只入 D1 届、s5 既入 D1 届又入见证集、s6 **从未入 D1 届、只入见证集**）。甲（`WMode = max`）⇒ `InvI15 ∧ InvI79 ∧ InvWitEv` 成立（`B13_m_max`，50 043 217；领先 1 + 1 天的 `B13_m_max_d1_drift1` 见 R11-7）。乙式（从未入 D1 届的席只按约 14 天，`d1only`）⇒ CRV 一侧不受影响（`B13_m_d1only_crv`，50 969 317，`InvI15 ∧ InvI79` 成立），但 `InvWitEv` 违例（`B13n_m_d1only`：s6 在针对它的见证证据仍可受理时已放行）——乙不动 CRV 的前提，动的是见证闸的证据受理期，与文稿对待-M 的说明一致。取较小者（`min`）⇒ `InvI79` 违例（`B13n_m_min`：s5 的 35 天先满）；见证集条款取 32 天 ⇒ `InvWitEv` 违例（`B13n_m_wu32`，33 天受理期的端点）。`InvWitEv` 只是“受理期内不放行”的算术对照，不是见证闸模型
- **R11-M4 量出（原样带入）**：`B13m_exit_after_swap`（315 504）——`executeHot` 当刻两只退出时钟已满的最小签名届龄 30 天（100 − 70）、未满的最大 41 天，与 TLA-10 相同。

#### R11-4.5a　C.2 第 10 项：`CoreV12BKey` 的第二人复核 —— **做了：重读模块、对照 D2-15 v12 / I-79 重推、原负控重跑、一条新变异查出、两条另写的性质给出相同结论；记四处缺口（都已在 `CoreV13BKey` 补上）**

复核人 = 本轮代理（未参与第十轮建模）。`CoreV12BKeyR` = 第十轮模块 + 变异开关 `LiMode` + 两条性质（`mkrevbk.py`）。

- **中性值回归**：`B13v_ue53_d0_n7` 7 036 778（= `B12_ue53_d0_n7`），`InvI15 ∧ InvI79` 与复核人另写的 `InvSoldOut`（不经 `Unbonded / Start`：合约肯收 `act[0]` 的授权类签名时名册里没有被买走的钥）、`InvStartLate` 同时成立；`B13v_noapx_ue35_d0_n7` 10 644 158 同第十轮。
- **原负控重跑**：`UE = 35` ⇒ I-15（`B13vn_ue35_d0_n7`）；`UE = 53 ∧ DELTA = 2` ⇒ I-79（`B13vn_ue53_d2_n7`）；只按退出请求起算且解绑中仍入选 ⇒ I-15（`B13vn_req_nosel_off`）；纯签名链 `UE = 26` ⇒ I-16（`B13vn_pure_ue26_d0`）。`InvSoldOut` 在前两条上同样违例（`B13vn_ue35_soldout`、`_ue53_d2_soldout`）——它与 `InvI79` 写法无共用，结论一致。
- **新变异**：“最后入届”读成“首次入届”（`LiMode = first`）+ 解绑中仍入选 ⇒ `InvI79` 违例（`B13vn_first_nosel_off`）；“不入选”开着时被掩住（`B13vo_first_nosel_on` 成立）——与第十轮“两句任一成立即够”的结论相符，也说明 v13 把起算统一为“最后入届”后这一句不能再读错。
- **退出请求日的限制不掩盖什么**：把请求日放开到第 6–23 天的每一天（停证日各取一个值）：`B13v_xd_all_cut17`（1.41 亿）、`_cut23`（1.38 亿）900 s 未完，无违例，**有界**。另有论证：放行最早在“`act[0]` 的届界 + UE”，与请求日无关——起算取 max(请求日, 最后入届)，而 `act[0]` 名册成员的最后入届不早于 `act[0]` 的届界
- **对照文稿重推**：`Unbonded := 起算点 + UE ≤ 块头时间`、起算点 = max(退出请求, 最后入小届) 与 D2-15 v12 逐字相符；`InvI79` 对 `act[0]` 的名册（不是最新已提交名册）量化，与 I-79 相符；`InvI15` 在批准当刻即判违例，比文稿“装入”更早，偏严。
- **缺口**（模型比文稿弱处；结论不受影响）：(1) 时钟差是常量，只体现“快照时领先”，没有“其后新增的领先”——关系式 `U − δ > 51` 里的 δ 应读总领先量；(2) 只有块头时间一支；(3) 没有换钥，分不出“按身份”与“按钥”；(4) EBMR / 罚没墓碑等离场路径不在模型内。前三处由 `CoreV13BKey` 的 `DRIFT`、`BindMode / BRATE`、`KeyMode / RK` 补上并各有负控（R11-4.5），第四处补了 EBMR 一支。

#### R11-4.6　CRV-NODE-14 v13、D2-5 v13 (a′)、D2-16（块头时间不回退）：各自的正控与变异负控 —— **三条规则都有判别力；CRV-NODE-14 只对诚实提交者成立；D2-16 挡住执行、挡不住提案（N11-2）**

**(1) CRV-NODE-14 v13（提交者）。** `HeldSig = hon`：提案用签名先签出，由诚实提交者其后提交；D2 诚实但执行联署永不到（`D2NoX`），使 P-iii 走到过期、P-i 被提出；届长 {7, 9}。

- 负控（v12 提交者：合约肯收就交）⇒ 成熟读口可用时未过期的 P-i 被顶替——`D13n_6_c14_off`（`InvPiNotDisplaced`，7 419 个状态处）；量出 至第 126 天顶替 2 次以上、缺口 ≥ 32 天（`V13n_6_c14_off_track`，396 万个状态处按 PID 停止，有界）。
- 正控（v13 提交者）：`InvPiNotDisplaced` 成立——届长 {7, 9}、至第 126 天 `V13_6_c14_on`（95 903 798，VIEW，穷尽；缺口量出 75 天——这是 N11-1 (i)(iii) 的抢位，不是顶替）；恒 7 天 `D13_6_c14_on_e7`（1 544 825，缺口 46 天）；诚实 D2 照常执行的 G4 配置 `D13_6_c14_on_g4`（22 981 071，`InvBrakeGapTotal` 同时成立，84 天时域内缺口 ≤ 12 天）。
- 边界：提交是无许可的，CRV-NODE-14 约束不了第三方——`HeldSig = adv` 下 `InvPiNotDisplaced` 违例（R11-4.2 / N11-1 违例二）。

**(2) D2-5 v13 (a′)。** 窗内有授权小届、锚登记自第 10 天停证、诚实成员照 (a) 的字面在届龄 26 天后弃动作钥（`KeyDrop`）。

- 负控（只有 (a)）⇒ 诚实小届在届龄 > 26 天的 `approve` **不可达**（`D13n_6_a51_off`，`ProbeNoHonApxLate` 成立，175 161 穷尽）——(A′) 留给诚实方的 25 天落空，R12-L6 复现。
- 正控（(a′) 开）⇒ 可达（`D13p_6_a51_on`，探针违例）；同时 `InvGradHardAuth ∧ InvNoForgedBySmall ∧ InvOutageWindow ∧ InvAuthBound` 成立（`D13_6_a51_on_safe`，287 331）；TLA-10 的 (A′) 回归在 `KeyDrop` 下不变——`D13_6_a51_regout_window`（244 282）、`D13_6_a51_ovh_cap`（5 113 069，`approve` 悬垂 50、`signAlive` 25）。(a′) 只恢复诚实方的可用性，合约侧的界不动（`D13o_6_a51_off_ovh_cap` 量出同值）。它所依赖的 53 天绑定期见 R11-4.5。

**(3) D2-16 / I-80（`tsmono`）。** 目标为诚实 D2 链（n = 24）；被俘获的 D1 出块、可把块头时间调回 1 天（`TsBack = 1`、`LagX = 2`），并联署一切合约肯收的 P-ii。**届长须含 9 天**：真实届长恰为 `CRV_EPOCH_MIN` 时届界块的块头时间既不得早于上一快照 + 7 天、又不得晚于实际时间，没有回退的余地——`lists/60` 里不带 {7, 9} 的几条是空跑，在 `lists/61 / 63` 重做（R11-6）。

- 负控（guest 不核，`tsmono` 关）⇒ 第二支对诚实链为真（`D13n_6_ts_off_dev`，`InvNoFalseDev`，3 179 个状态处），且那份 P-ii **到期执行**（`D13n_6_ts_off_exec`，`InvNoFalseExec`，383 万个状态处；VIEW 下 `V13n_6_ts_off_exec` 同样查出）——R12-L1 复现。
- 正控（`tsmono` 开）：`InvNoFalseExec` 成立——届长 9 天、至第 63 天 `V13_6_ts_on_exec_e9_t63`（62 401 422，VIEW，穷尽）；至第 45 天全图 `D13_6_ts_on_exec_e9_t45`（12 076 455，穷尽）；届长 {7, 9}、至第 49 天全图 `D13_6_ts_on_exec_e79_t49` 1 200 s 未完（6 871 万，无违例，有界）。成因是算术而不是比较符：锚登记停在回退块之前，P-ii 到期时成熟头已超 26 天。
- **`tsmono` 开时 `InvNoFalseDev`、`InvNoFalseProp` 仍违例**（`D13x_6_ts_on_dev`，3 163 个状态处；`D13x_6_ts_on_prop`，4 269 处；N11-2）。目标为诚实 D1 链（窗后 129 席届、纯签名轮换；D2 被俘获；回退块在 D1 诚实时被提交——文稿所说冷恢复跳过检查的情形）：`D13x_6_d1tgt_ts_on_dev`（`InvNoFalseDev`，43 232 个状态处；`traces/N11-2c_…txt`）同样违例；该配置的执行检查在 5 460 万（全图）/ 4 418 万（VIEW）个状态处按 PID 停止（有界，无违例），候选 `rotmono` 在这一配置上没有跑（R11-6）。
- 候选 `rotmono`（不是文稿）：`InvNoFalseDev ∧ InvNoFalseProp ∧ InvNoFalseExec` 穷尽成立——届长 9 天至第 63 天 `V13c_6_ts_on_rotmono_e9_t63`（46 313 757，VIEW）、至第 45 天全图 `D13c_6_ts_on_rotmono_e9_t45`（9 714 015）；届长 {7, 9} 至第 49 天全图 7 116 万未完（有界）；guest 不核而只有候选时（`D13c_6_rotmono_tsoff`）6 957 万未完、无违例（有界）。同一时域文稿下 `D13x_6_ts_on_dev_e9_t45` 违例。
- 块头时间根本不能回退（`TsBack = 0`，即把时间取成单调包络的候选 (B)）：三条性质穷尽成立（`D13_6_ts_back0_lag2`，6 845 400；TLA-10 `D12_1c_d2tgt_lag2 / lag3` 是它的全时域版本）。

#### R11-4.7　C.1 第 6 项：全集回归 —— (a) 见 R11-4.0；(b) 见下

**(b) `V13` 全开重放第十轮的运行**（`mk50.py` 由 `../v12/results.log` 生成；只把 `V13` 换成全开，其余常量、不变量、MC 追加定义原样；配对表 `pairs13.txt`，结论比对 `cmpres13.py`——比结果与追踪量，不比状态数，因为 `V13 ≠ {}` 时本轮幽灵量开启）：

- **负控与探针 93 条**（TLA-9 的 48 条：`D12bn_*` 33、`D12ban_*` 14、`D12bp_*` 1；TLA-10 自己的 45 条：`D12n_*` 35、`D12x_*` 8、`D12p_*` 2）：**93 条结论全部与第十轮相同**——违例的仍是同一条性质，追踪量逐值相同（`D13bn_* / D13bx_* / D13bban_* / D13bbn_* / D13bbp_* / D13bp_*`，R11-7）。即 v13 的五条节点规则 / guest 约束没有掩住任何一条历史负控。
- **正控 77 条**（TLA-10 C.1 第 1 项 (a)(c) 的代表、第 2、3、4、5、6（(A′)）、7、8、9 项与 A 组 20 条）：60 条结论与追踪量相同；**17 条不同，全部是“见证链可断”（`WitBreak = TRUE`）的配置，违例的全部是恢复时刻的界**（`InvRecoverReach` 25 天、`PB23`、`PB24`）：`D13b_5_xhead_veto{1,2,3}_lat{0,1}_mono`（6 条）、`D13b_5_stay_e7`、`D13b_5b_plat1`、`D13b_4d_hold_stay_23d`、`D13bb_9_cell_ownrec(_cap)`、`D13bba_13_text / _13_cap / _13_regbug_d2honest / _1_stay / _6_cell_text / _6_cell_mono`。成因同一：待生效的 P-i 先进了格、成熟读口随后失效，(d) 让 P-iii 晚一步——文稿写明的代价（宽界 44 天，R11-4.2 的 `PB44` 成立）。这些配置在第十轮没有 (d)，所以当时成立。
- **I-64 v13 的表在见证链完好时逐值成立**（上面 7 条恢复时刻配置去掉 `WitBreak` 重放，`lists/53`）：`PM1h ∧ PC1 ∧ PD2 ∧ PB23 ∧ InvRecoverReachVeto ∧ InvWriteFresh ∧ InvNoRegress` 全部穷尽成立，量出的恢复时刻 **23 / 26 / 27 / 29 / 31 / 32 / 35 天**（k = 0…3，作废当天 / 晚 1 天；`D13w_5_xhead_mono`、`D13w_5_xhead_veto{1,2,3}_lat{0,1}_mono`，1.7 万–62.8 万个状态），与 I-64 v13 逐值相同；提案联署晚 1 天 **24 天**（`D13w_5b_plat1`，`PB24` 成立）；恒 7 天 23 天（`D13w_5_stay_e7`、`D13w_4d_hold_stay_23d`）。即 I-64 v13 的表须读作“见证链完好”档的结论，见证链可断时是 44 天的宽界——文稿正是这样写的，只是所引的第十轮运行本身带着 `WitBreak`。
- **两条大的重放**（C.1 第 8、9 项）：`D13b_8b_pii_then_piii`（`<`、保留、跳板合跑；**91 021 163**，穷尽）与 `D13b_9_stop_t63`（D1 侧叫停的过近似；**55 826 587**，穷尽）成立，背离至换回最大 24 天，与第十轮相同。
- 其余代表（各节已列）：C.1 第 2 项 `D13b_2_ep_*`、第 3 项 `D13b_3a_d2_*`、第 4 项 `D13b_4b_* / _4d_*`、第 5 项 `D13b_5_xhead_fallback / _fallback_pc1f / _stay_e79 / _5a_latest_e5_1 / _26`、第 6 项 `D13bb_6_ovh_cap / _nocoop / _coop / _regout_window / _ovh_grad_cap`（`approve` 悬垂 50、`signAlive` 25 不变）、第 7 项 `D13b_7_cos`、第 9 项 `D13b_9_nostop_t63`、D2-12 的 `D13bb_13_d212_*`——结论与追踪量都与第十轮相同（R11-7）。

#### R11-4.8　C.2 第 9 项：除名的非恶意情形（R12-M3；§4.6.7.7 v13；D3 v15 GBC-31）—— **闭合（缩小常量；三类各有正负控）**

`CoreV13Latch`（基金会 4 席、`LN` = 8；诚实社区身份里每窗另取：`kt` 把钥被盗并随对手签假、`dv` 人跑一个 PV 复算分歧的认可版本而同签一个错值、`am2` 人因盖章二义被指）。回归：三类都关时 `L13r_latch_base` 1 502、`L13r_expel_once_ab9` 7 615、`L13r_expel_once_ab18` 11 880，与 `CoreV12Latch` 逐值相同（生成状态数亦同）；`L13rn_noexpel_restop` 照旧违例。

- **(1) 复核钥失窃**：被盗钥的身份被除名可达（`L13p_theft_expel_reachable`）；7 个对手身份 + 2 把被盗钥凑够门限 T(13) = 9 停桥一次可达（`L13p_theft_stop_reachable`），对手单独 7 个不可达（`L13o_theft_nostop_without_keys`）。除名开：`InvConflictStopOnce ∧ InvExpelBudget ∧ InvConflictStopNeedsQuorum ∧ InvNoNewLeverG` 成立（`L13_theft_stop`，88 178；不达门限的配置 `L13_theft`，58 711）——被盗钥的身份与对手身份一并除名，同一批不能再停第二次；除名关 ⇒ `InvConflictStopOnce` 违例（`L13n_theft_stop_noexpel`）。（`lists/65` 里的 `L13n_theft_noexpel` 人数不够门限、没有停桥，属空跑，以 `lists/65b` 为准。）
- **(2) 认可版本分歧**：PV 差分硬闸关 ⇒ 分歧批次整批除名（`L13n_div_nogate`，`InvNoDivergenceExpel` 违例），够门限时**只凭诚实身份**停桥一次可达（`L13p_div_nogate_honest_stop`；`traces/C2-9_…txt`）——“能触发分歧的输入可由外部构造就成了定向清人的手段”的机检形态；即便如此每个身份至多参与一次（`L13_div_nogate_once`，29 253）。硬闸开 ⇒ 分歧版本不入列，`InvNoDivergenceExpel` 与其余性质成立（`L13_div_gate`，1 696）。这条正控是规则的转写（闸开即 `dv = 0`），判别力在负控。
- **(3) 盖章二义**：出罪任何人可代交（v13）⇒ 无诚实身份因二义被除名（`L13_ambig_any`，4 930，`InvAmbigExonerated`）；只许被告自交且被告应诉窗内离线 ⇒ 被除名（`L13n_ambig_self`）。模型把“代交者手里有那份证书”当前提（盖章证书是公共 / 系统记录，GRZ-7）。
- 三类并存、闸开、可代交：全部性质成立（`L13_all`，58 711）；闸关的并存配置 600 s 未完（`L13_all_nogate`，16 万个状态，无违例，**有界**——这个小模型每步的分支数很大）。
- **未建**：`ForceQueue` 判据 Q 本身（“拒投即停桥”）沿用第七、八轮的结论，没有接进这个模型；“分歧输入可由外部构造”的概率 / 成本不在模型内。

#### R11-4.9　其余 C.2 / C.3

- **C.2 第 7 项**（移交 ES-D4 项）：待 ES-D4 定稿，按任务本轮不跑。
- **C.2 第 8 项**（B18 / B21 第二人复核的四处缺口）：未做（R11-6）。
- **C.2 第 10 项**（`CoreV12BKey` 第二人复核）：做了，见 R11-4.5a。
- **C.3 全部**：未做。
- **C.5 数值复核**：第 59 v13、60 v13、62 v13、65 项见 `stats13.out`（R11-7 之后）；量出值与之相符处：18 / 48 d（R11-4.2，48 d 须在候选 `nodisp2` 下才是上界）、23 / 24 d 与 44 d（R11-4.2、4.3）、46 d（否决占格 / 联署迟到 ≥ 2 天）、53 / 35 d 的严格不等式（R11-4.5）。**不相符处**：第 60 v13 项“保留中 D1 刹车缺口 ≤ 18 d”在届长 {7, 9} 下 v13 文稿量出 21 d（R11-4.2）；“未保留一般式 a + 22 d”在 R12-L4 下不是上界（N11-1）。
- **C.6 观察项**：第 1 条（块头时间压后时两支同假的时长，`tsmono` 开时的上界）= `LagX = 1` 穷尽 25 天（R11-4.1 (c)）；第 3 条（执行时 D2 联署迟到与被作废否决同效）= R11-4.2 的 `XLAT`；第 4 条（回落支出现频率与 (ii′) 下的额外等待）= R11-4.3（最坏恢复时刻不变、刹车缺口 + 3 天）；其余不在模型内。

### R11-5 发现与建议

本轮没有发现盗取、多付、改去向类问题。v13 不改合约判据；五条节点规则 / guest 约束（(d)、(ii′)、CRV-NODE-14、D2-5 (a′)、D2-16）在模型内都起作用——各自的负控（去掉该条）全部查出、正控在其写明的前提下成立。新增三条须主会话定口径的（N11-1、N11-2、N11-3），都**不改 CRV 字节**，都落在节点规则 / guest 约束上；每条的候选已机检。模型里的候选开关三个（`C13`：`nodisp2`、`rotmono`、`fbwait`），都不是文稿。

#### N11-1（中；CRV-NODE-13 v13 (d) / GBC-29 v15 (d′) / CRV-NODE-14 v13 / §4.11 说明 25 v13 第 2、4 条 / I-75 v13 / §11.12 第 10 条 / 知-94 / C.5 第 60 v13 项；节点规则与披露的数，不改 CRV 字节）(d) 只在“格内此刻已有 P-i”时收手：挡不住抢在 P-i 之前提 P-iii，也挡不住先签出、后提交——“≤ 18 d”在届长可变时是 21 d，R12-L4 没有闭合，“a + 22 d”不是上界

(d) 本身有效（去掉即回到 36 天，R11-4.2）。问题在它的条件看的是“格内此刻是什么”，而这个量对手能控制、诚实方自己也会抢。三个面，由轻到重：

- **(i) 无被俘获域、签名与提交同步——刹车缺口 21 天，不是 18 天**：`V13x_2_gap_e79_text`（`InvBrakeGapTotal` 违例，689 万个状态处；`traces/N11-1c_…txt`；全图 `D13_2_gap_e79` 在 3 328 万处同样违例）。保留过的 P-iii 因链超龄而止、第 68 天过期；第 69 天格空出来的当天，新一届 129 席记录恰好 final——诚实方照 CRV-NODE-13 为它提 P-iii（格内还没有 P-i，(d) 不适用），而不是让无许可的 P-i 先进格。这份 P-iii 第 90 天到期时 final 头是小届、本机头是未 final 的 129 席届，(ii′) 让 D2 等它 final，第 91–93 天才执行。量出 **21 天**（= 18 + `T_PEND` + 1 个粒度；`V13o_2_gap_e79_text_track`，16 624 486，穷尽）。恒 7 天届长时相位对不上（过期日永远没有龄 2–3 天的 final 129 席头），所以第十轮候选与本轮 `D13_2_gap` 都量出 18 天；v13 文稿去掉 (ii′) 也是 18 天（`V13o_2_gap_e79_nofbfinal`）。即 I-75 v13 / C.5 第 60 v13 项的“≤ 18 d”是 (d) 与 (ii′) 合在一起之前的数。
- **(ii) 先签出、后提交——成熟读口可用时未过期的 P-i 被顶替**：`D13_2_gap_adv_e79`（无被俘获域）、`D13_2_l4_on_adv_e79`（D2 被俘获）；`InvPiNotDisplaced` 违例，约 7 千个状态处；`traces/N11-1b_…txt`。第 27 天链当天超龄、第 3 届记录当天 final：成员先签出提案用签名（格空，(d) 不拦），随后 P-i 被提出，再有人把那份签名交上去。(d) 管的是签名时刻；签名在记录龄 ≤ 3 天内合约一直肯收，提交无许可；CRV-NODE-14 v13 只约束诚实提交者（R11-4.6：`c14` 开时诚实提交者不顶替，9 590 万穷尽；关时顶替）。无被俘获域时时域内可达 3 次，缺口仍 21 天（诚实 D2 到期照常执行）。
- **(iii) D2 被俘获（R12-L4）——无上界**：`D13_2_l4_on_e79`（`PGap48` 违例，4 946 万个状态处；`traces/N11-1a_…txt`）。被俘获的 D2 只给提案联署、从不给执行联署。第 25 天它以第 3 届记录提 P-iii（链届龄 25），占格到第 76 天；`act[0]` 自第 52 天起无刹车。第 77 天格空出来的同一天，第 10 届记录（快照 74）恰是龄 3 天的 final 129 席头：其成员照规则签提案用自证（格内是一份过期的 P-iii，不是 P-i），D2 立刻提第二份，P-i 进不了格；第 128 天如法再来。至第 140 天量出 ≥ **85 天**且随时域增长（`V13o_2_l4_on_e79_track`，1.20 亿，有界）。不需要顶替 P-i（`InvPiNotDisplaced` 在这条迹上成立）。恒 7 天届长时 46 天不变（51 天不是 7 的倍数）；真实届长不恒定，对手另有提案时刻 1 天的余量调相位。v13 说明 25 第 2 条称 R12-L4“在成熟读口可用时被同一条挡住”、第 4 条把未保留一支写成约 `a + 22 d`——都不成立。
- **后果**：与 N10-1 同类——D1 在以太坊侧无刹车的时段；小届本无授权，不动资金去向。(iii) 里 D2 被俘获时 P-iii 本来就执行不了，丢的是**无许可的 P-i 这条兜底路**。
- **候选（已机检，`nodisp2`）**：把 (d) 的条件由“格内有未过期 P-i”换成“**链已超龄，或将在该记录的可提案龄窗内超龄**（`rec_p.snapshotTime + RECOVER_PROPOSE_AGE_MAX − act[0].snapshotTime > CRV_MAX_AGE`），且成熟读口可用”⇒ 不签提案用签名（129 席自证与 D2 联署同式）——不看格内是什么。即：成熟读口可用时，超龄链只走 P-i；P-iii 留给未超龄的无授权链与成熟读口不可用的情形。其下：(i) **18 天**穷尽成立（`V13c_2_gap_e79_nd2`，16 371 711）；(ii) `InvPiNotDisplaced ∧ InvBrakeGapTotal` 穷尽成立（`V13c_2_gap_adv_e79_nd2`，16 997 451）；(iii) `InvPiNotDisplaced ∧ PPiOnTime ∧ PGap48` 在届长 {7, 9}、至第 126 天穷尽成立，缺口 **48 天** = a + 22（`V13c_2_l4_nd2_e79` 80 071 695、带“先签后交” 85 551 747、诚实 D2 而执行联署永不到 81 538 715；紧一天违例）。代价：诚实配置的恢复时刻不变（23 天；成熟读口可失效档 38 天，与文稿加“P-i 当天提”时相同，R11-4.2）——超龄且成熟读口可用时 P-i 与 P-iii 本来同为 21 天，P-i 写入的就是成熟头。候选单独（去掉文稿 (d)）是否足够没有跑完（按预算跳过）；建议两句并存或以候选取代 (d)，由 T3 定稿时再核。
- **建议（主会话定）**：取候选，落在 CRV-NODE-13 (d) 与 GBC-29 (d′) 的同一句上（改条件）；I-75 v13 / 说明 25 第 4 条 / 知-94 / C.5 第 60 项的“≤ 18 d”与“a ≤ 26 ⇒ 48 d”以它为前提重写，“a ≤ 47 ⇒ 69 d”一支随之消失。**三原则**：① 刹车属安全，候选只收紧“何时为 P-iii 签名”，不放宽任何授权；② 无新角色、无开关，判据是链上可读的 `act[0].snapshotTime` 与记录快照；③ 治本——(d) 的漏处在它看“格内此刻是什么”；改看“链此刻该走哪条路”，抢位与先签后交两条路一并关上。若主会话取“不改规则、只改披露”：18 d 改 21 d，并写明“D2 被俘获时未保留一支无上界（每约 51 天可续一次）”，撤回“R12-L4 由 (d) 闭合”。

#### N11-2（中；D2-16 / I-80 / I-74 v13 / §4.11 说明 23 v13 第 1 条；guest 约束与节点规则，不改 CRV 字节）“回退块进不了被证区间”不足以使第二支对诚实链恒假：诚实链按本机已提交记录轮换到回退块之后的届记录，锚登记却永远停在回退块之前——第二支为真

- **违例**：`D13x_6_ts_on_dev`（`InvNoFalseDev`）、`D13x_6_ts_on_prop`（`InvNoFalseProp`）；`traces/N11-2_…txt`。目标为诚实 D2 链（n = 24），被俘获的 D1 出块。第 8 天块头时间 8；第 9 天是届界，届界块的块头时间写成 7（回退），第 1 届记录快照 = 7。`tsmono` 开：guest 拒证含第 9 天那块的任何区间，锚登记的成熟状态停在第 8 天（头为第 0 届、`t_state` = 8）。诚实 D2 成员照 CRV-NODE-1…4 按本机已提交记录把自己的链纯签名轮换到第 1 届（快照 7）。此刻 `k_h = 0 < act[0].k = 1 ∧ act[0].snapshotTime = 7 < t_state = 8`：第二支对一条已提交的 `act[0]` 为真，被俘获的 D1 联署，合约接受这份 P-ii 提案。
- **执行不了，但不是因为 D2-16**：`InvNoFalseExec` 在 `tsmono` 开时穷尽成立（届长 9 天至第 63 天 `V13_6_ts_on_exec_e9_t63` 62 401 422（VIEW）、至第 45 天全图 `D13_6_ts_on_exec_e9_t45` 12 076 455；届长 {7, 9} 至第 49 天 6 871 万未完，有界）——锚登记不再前进，P-ii 到期时成熟头已超 26 天写不进去（7 d + 21 d > 26 d）。`tsmono` 关时这份 P-ii 到期执行（负控，R12-L1 复现）。也就是说 D2-16 把“诚实链被一次多余重锚”降成了“诚实链的格被一份执行不了的 P-ii 占住至多 51 天”，但 I-74 v13 所写的“第二支对诚实链恒假以 I-80 为前提”按字面不成立：I-80 只管**被证区间**，而说明 23 的推理步“状态块头时间 > `ts(H_k)` ⇒ 状态高度 > `H_k`”要的是所证状态块到 `H_k` 之间不回退，`H_k` 恰在被证区间之外。
- **同一事实的另一面（如实，交主会话）**：按 D2-16 的字面，一个回退块一旦被提交，其后**每个**区间都含它或以它为前段末块，锚登记从此证不出任何新状态——只有换锚登记或退出。被俘获的 D1 本来就能停链，这不新增它的能力；但 §4.11 说明 23 写明“共识跟随者在父 ts 未知（冷恢复）时跳过不回退检查”——若全网冷恢复后的头一块由一名拜占庭出块者把时间戳写小、跟随者都跳过检查而提交，结果是锚登记永久停证（本模型未建共识层，这一句是按文稿推的）。
- **候选**：(A)（已机检，`rotmono`）节点规则——成员签 `rotate` 前另核“目标记录的届界块 `H_k′` 之前（自本机已核的上一检查点起）块头时间不回退”，否则拒签（CRV-NODE-3 增补，D1 / D2 同）。其下 `InvNoFalseDev ∧ InvNoFalseProp ∧ InvNoFalseExec` 穷尽成立——届长 9 天至第 63 天 `V13c_6_ts_on_rotmono_e9_t63`（46 313 757，VIEW）、至第 45 天全图 `D13c_6_ts_on_rotmono_e9_t45`（9 714 015）；届长 {7, 9} 至第 49 天 7 116 万未完（有界，无违例）。诚实链不越过回退块，链随后超龄，锚登记本就停证——与 D2-16 的后果一致，不另添停摆。 (B) 把 guest / L3 用的时间换成单调包络 `ts_eff(h) = max(ts(h), ts_eff(h − 1))`（届记录快照与 `t_state` 都取它）：回退块不再使锚登记停证，`<` 的推理步对 `ts_eff` 无条件成立；模型里即 `TsBack = 0` 的 `LagX` 档（`D13_6_ts_back0_lag2` 6 845 400 穷尽成立；全时域版本即 TLA-10 `D12_1c_d2tgt_lag2 / lag3`）。(C) 共识侧：父 ts 未知时不投票（不在本模型内）。
- **建议（主会话定）**：(A) 立即可取（一句节点规则，闭合 I-74 的前提缺口；与 D2-16 同一判据，守卫者签前复算已有现成实现位）；“回退块 ⇒ 锚登记永久停证”是否可接受须单独裁——可接受则在 D2-16 / I-80 / §6.3 写明并披露，不可接受则取 (B) 或 (C)。**三原则**：① (A) 只让诚实方少签，不放宽；② 无新角色；③ (A) 治的是“合约读的两个量来自两条不同步的通道”这个成因——让 `act[0]` 不越过锚登记证得出的范围。I-74 v13 / I-80 的行文应改成“第二支对诚实链恒假，前提是 `act[0]` 的届界块与所证状态块之间块头时间不回退”，并点名由谁保证。

#### N11-3（低；CRV-NODE-13 v13 (ii′) / GBC-29 v15 (e3′) / §4.11 说明 24 v13 第 3 条；节点规则）(ii′) 的代价不止“≤ `T_PEND`”：final 读口停滞时回落支被整个关掉

- **事实**：(ii′) 的条件是“本机最新已提交头为 129 席而尚未 final”。final 读口正常时它至多等 `T_PEND`（文稿所写）；final 读口停滞时（锚登记停证 / 见证链断 / D2-16 触发）那条头永远 final 不了，D2 就一直不签回落支——v12 下此时待生效的 P-iii 仍可经回落支写入“已 final 的最新 129 席记录”（龄 ≤ 25 天），v13 下不可达：`D13p_3_regout30_fb_off / 37`（v12，探针可达）对 `D13o_3_regout30_fb_on / 37`（v13，359 517 / 381 150 穷尽，不可达）。
- **定性**：低。只影响“锚登记停证期间 D1 授权的恢复”这一条本来就窄的路（停证时主支与新提案都已不可用）；不涉及资金去向。但文稿把代价写成“≤ `T_PEND`”，漏了这一档。
- **候选（已机检，`fbwait`）**：(ii′) 加时限——该 129 席头提交后 `T_PEND + 1` 个粒度内不签回落支，过后仍未 final 则按 v12 回落支签。其下停证后的回落支执行可达（`D13c_3_regout30_fbwait / 37`），正控不变（`D13c_3_fbwait`、`_sigkeep`：`PC1f`、`InvFbNotPastHead` 成立）。
- **建议（主会话定）**：取候选，或在说明 24 v13 第 3 条 / 知-94 写明“final 读口停滞时回落支不可用，直至其恢复”。**三原则**：① 候选写入的仍是已 final、带自证与 D2 联署、龄 ≤ 25 天的 129 席记录（v12 既有行为），不放宽；② 无新角色；③ 把“等 final”写成有界等待，而不是无条件。

#### 观察项

- **O11-1（`InvBrakeGapBounded` 的“限定曾保留”是空的）**：曾进入保留的 P-iii 至迟在 `act[0]` 届龄 47 天过期，所以“届龄 > 51 天 ∧ 格内是曾保留的 P-iii”恒不出现（各运行 `bgapE = 0`）；附录 C.1 第 2 项与 I-75 v13 的前提 (i) 不构成限制。有判别力的是 `InvBrakeGapTotal`（不论格内是什么）。
- **O11-2（(ii′) 的残余：在途的执行联署）**：见 R11-4.3。(ii′) 在签名时刻判断，`deadline″` 内新 129 席头一提交，先前签出的回落支联署照样可用；`E5 = 1` 在届长 {7, 9} 下可达（`D13o_4_e5_1_e79_fb`）。R12-L3 的窗缩到“≤ `deadline″` 且须恰逢新头提交”，没有归零；被写入的仍是合规记录。建议说明 24 v13 第 3 条如实写一句；若要归零，只能让执行联署在 `readyAt` 之后才签且提交者当场用掉（节点规则，无法由签名人单方保证）。
- **O11-3（附录 C.1 第 3 项的“回落支不写入龄 > 9 d 的旧名册”不是性质）**：回落支写的记录量出龄 23–25 天；(ii′) 管的是“不越过更新的已提交 129 席头”（`InvFbNotPastHead`）。附录性质栏应改。
- **O11-4（第十轮回落支配置是严格块头时间）**：`D12_5_xhead_fallback / _stay_e79 / _stay_e7` 是第九轮配置的重放，`TS = strict`、`CMP = le`；R12-L3 的情形在其中碰不上。I-64 v13 所引“{7, 9} 届长 23 d”出自这一档；文稿的非严格档量出 **24 天**（另加一个粒度，文稿已写“非严格块头时间下另加一个粒度”，不矛盾，只是出处须注明）。
- **O11-5（“成熟读口可用”的两种读法）**：按“见证链完好”与按字面“锚登记答得出”两种读法，本轮各配置量出值相同（44 天；R11-4.2）。文稿不必为此改，但门禁 73 的故障注入向量应两种都覆盖。
- **O11-6（恰为 `CRV_EPOCH_MIN` 的届长下届界块无从压后或回退）**：届界块的块头时间须 ≥ 上一快照 + 7 天且 ≤ 实际时间；真实届长恰 7 天时二者相等。块头时间的操纵空间只在届长长于最小值时存在——测试向量（门禁 75）须取这样的届长，否则是空测（本轮 `lists/60` 即因此空跑过一次）。

### R11-6 局限、未做与操作记录

**仅有界（不得当闭合结论引用）**：全图“原样”的 `D13_1b_ns_lt_e79`（4 839 万）、`D13_1b_ns_lt_e789`（5 226 万）——同配置的 VIEW 运行穷尽；`V13_1c_d1cap_lag3_e9`（`LagX = 3`，3 118 万，VIEW）；`V13_3b_spring_capto28_e79`（5 684 万，VIEW）；`D13_4_e5_3_e79`（9 857 万）；R12-L4 场景的见证链可断档 `D13_2_l4_on_witbreak`（1.17 亿）与两条带 `WitBreak` 的缺口量出 `D13o_2_gap_witbreak / D13l_2_gap_witbreak`（1.2 亿）；量出用的 `V13o_2_l4_on_e79_track`（1.20 亿）、`D13o_2_l4_on_adv_e79_track`（1.06 亿）；候选的全图 `D13c_2_l4_nd2_e79`（1.34 亿；同配置 VIEW 穷尽）；D2-16 届长 {7, 9} 的 `D13_6_ts_on_exec_e79_t49`（6 871 万）、`D13c_6_ts_on_rotmono_e79_t49`（7 116 万）、`D13c_6_rotmono_tsoff`（6 957 万）与目标为诚实 D1 链的执行检查（5 460 万 / 4 418 万，按 PID 停止）；`B13_text_bykey_id`（1.53 亿；单个换钥日的两条穷尽）、`B13v_xd_all_cut17 / _cut23`（1.4 亿）；`L13_all_nogate`（16 万）。全部无违例；量出的最大值在有界行里只是下界。

**局限**

- `CoreV13D1Auth` 仍是一片一条链、天步长；块头时间的“一个粒度”是一天，`LagX / TsBack` 的幅度同此。届长只取 {7}、{9}、{7, 9}、{7, 8, 9}。
- **VIEW 约简**（R11-4.0a）是本轮为拿到穷尽结果所加的手段：隐去的变量只被自己的更新式读到（机械扫描 + 七组小规模逐一比对 + 已穷尽配置对照 + 负控）；它不是规则上的前提，但凡写“穷尽（VIEW）”的结论都依赖这一校核。带 VIEW 的运行给出的反例迹不保证逐步可重放（代表状态的被隐变量取值不定），本轮的反例迹都取自全图运行，只有 `N11-1c`（`V13x_2_gap_e79_text`） 取自 VIEW 运行并另以全图运行复现。
- `HeldSig` 只留一份待提交的提案签名；`D2NoX` 是“执行联署永不到”的极端（`XLAT` 给了 1–3 天的档）；R12-L4 场景的被俘获 D2 没有同时伪造名册。
- `tsmono` 把“回退块之后锚登记不再证得出任何状态”建成永久停滞，没有建换锚登记，也没有建共识层（“冷恢复时跟随者跳过不回退检查”是按文稿引用的事实，未核仓库）。
- `CoreV13BKey` 一次只建一种链；时钟领先量是两个常量（快照时 / 其后新增）而不是逐日变化的量；出块速率是常量；见证集一侧只有“受理期内不放行”的算术对照；罚没墓碑、Extinction 减片没有建。
- `CoreV13Latch` 的三类非恶意情形是计数抽象（同第九、十轮）；`InvNoDivergenceExpel`、`InvAmbigExonerated` 近于规则转写，靠负控说明判别力。
- 候选开关 `nodisp2 / rotmono / fbwait` 都**不是文稿**；它们下面的结果只说明候选的效果与代价。

**未做**

- 附录 C.2 第 7 项（移交 ES-D4 项，待 ES-D4 定稿，按任务不跑）、第 8 项（B18 / B21 第二人复核的四处缺口）；C.3 全部（第 11–15 项）；C.6 里不在模型内的观察项。
- 本轮自己列而没有跑完 / 没有跑的：候选 `nodisp2` 单独（去掉文稿 (d)）是否足够（`V13c_2_l4_nd2only_e79`）；候选在见证链可断档（`V13c_2_l4_nd2_witbreak`）；候选 `rotmono` 在目标为诚实 D1 链的配置上（`V13c_6_d1tgt_rotmono`）；届长 {7, 9} 的 D2-16 正控与候选在 VIEW 下的两条（`V13_6_ts_on_exec_e79_t56`、`V13c_6_ts_on_rotmono_e79_t56`）；`V13c_2_l4_nd2_e79_t140`、`V13o_2_gap_adv_e79_track` 之外的若干量出运行（`.skip` 与 `NOTE deferred` 有逐条记录）；V13 全关的两条大回归对（`D12_8b_pii_then_piii`、`D12b_6_ovh_cap_exit`）与两条大的 V13 全开重放（`D12_3b_spring_capto28_iso`、`D12o_5_xhead_veto3_lat1_mono_ns`）。
- 复审 v13 的产物未读（按任务要求保持独立）；未用台架。

**操作记录**

- 全程只在源机器；**任一时刻一个 JVM**（`.lock`），整轮一条串行队列（`q.sh`）；常规 8 线程、堆 6 GiB + 堆外 6 GiB；`〈源机器数据盘〉/niumeta-heavy-build.lock.owner` 为空且 1 分钟负载 < 12 时放宽到 16 线程（内存不变），每次放宽在 `results.log` 记 `NOTE relaxed run …`（见 R11-7 后的 `NOTE` 列表）。单次上限 120–3 600 s。没有用 `pgrep -f / pkill -f`；只对 `.pids`（队列进程与两个按名单停运行的小脚本）与 `runs/<名称>/jvm.pid`（JVM）里记录的 PID 发过信号。
- **按 PID 停止的运行**：`V13_v1h_count`（校核用的计数运行，规模远超预期）；`D13_6_ts_on_exec_e9_t63 / _e79_t56`、`D13c_6_ts_on_rotmono_e9_t63 / _e79_t56`、`D13_6_d1tgt_ts_on_exec`、`D13c_6_d1tgt_rotmono`（全图过大，其中四条改在 VIEW 下重跑）；`V13_6_d1tgt_ts_on_exec`、`V13n_6_c14_off_track`（预算）；`V13_1b_ns_lt_e789` 的第一次尝试（6 分钟处停止，随即以放宽到 5 400 s 的上限重跑并穷尽）。逐条有 `NOTE … stopped by PID`。
- **在用脚本只做原子替换**（写临时名 + `mv`）：`rg13.sh / gen13.sh / run13.sh / d1w.sh` 自队列启动后未动；`bk13.sh` 在没有清单用它的时候替换过一次（对称集改经常量 `SymS`）；`lists/70 / 88` 在未运行时改过上限；运行中的清单不改，改用 `.skip`（未开跑的运行名记入即跳过，逐条有 `NOTE deferred`）与新清单。
- **`CoreV13D1Auth.tla` 重生成两次**（R11-4.0）：其前跑的六条回归在定稿模块上重跑；冒烟运行（`S13_*`、`SB13_*`、`D13r_* / D13v_* / D13cov* / Xdot* / Xsplit*`）出自初版模块，只作工具链核对，不进结论。
- **清单订正**：(1) `lists/40` 的五条待-M 运行因清单里变量未加引号而配置出错（无结果），在 `lists/42` 重跑；(2) `lists/60` 的 D2-16 各条漏了届长 {7, 9}，恒 7 天下届界块无从回退，属空跑（R11-4.6），在 `lists/61 / 63 / 64` 重做，同名运行以后一次为准；(3) `lists/11` 的 `V13_v1e` 带错了性质（R11-4.0a），在 `lists/11c` 重做；(4) `lists/30` 的回落支正负控沿用了第十轮的严格块头时间配置，R12-L3 的情形在其中碰不上，在 `lists/32` 用非严格档重做；(5) 第十轮运行的重放里凡已带 `PB23 / PB24` 定义的，追加定义时改用新名（`PX25`）。
- **队列裁剪**（都在开跑前，`NOTE` 有记）：V13 全关的两条大回归对、两条大的 V13 全开重放；全图“原样”长时运行只留 {7, 9} / {7, 8, 9} 各一次（900 s），其余由同配置的 VIEW 运行取代；若干届长 {7, 9} 的全图候选运行改到 VIEW 下。
- 轮末核对：队列 12-01 17:06 以 `queue/STOP` 停止；`.pids` 里的三个进程（`q.sh`、两个按名单停运行的小脚本）全部已退出；`runs/*/jvm.pid` 无残留、无 `tla2tools` 进程；`runs/*/states`、`runs/*/jtmp` 全部清空；校核用的状态图导出（`g.dot`）除最早两份小的（`runs/Xdot12 / Xdot13`，各 4 MB，留作 R11-4.0 的凭据）外已删；`/data` 之外没有留下文件。

### R11-7 全部运行一览（由 `v13/results.log` 生成；同名运行取最后一次）

| 运行 | 模块 | 结果 | 不同状态数 | 深度 | 用时 / 线程 | 追踪量 |
|---|---|---|---|---|---|---|
| `S13_parse` | V13D1Auth | 成立（穷尽） | 168 | 23 | 2 s/8 |  |
| `D13r_c_4a_gap_nodisp` | V13D1Auth | 成立（穷尽） | 1541745 | 132 | 28 s/8 | bgap=18 |
| `D13r__5_xhead_fallback` | V13D1Auth | 成立（穷尽） | 189525 | 96 | 8 s/8 | rec=23 |
| `D13r_f_text_prem` | V13D1Auth | 成立（穷尽） | 1491869 | 94 | 16 s/8 |  |
| `D13r__1c_d2tgt_lag1` | V13D1Auth | 成立（穷尽） | 9411150 | 90 | 143 s/8 |  |
| `D13r__4a_gap` | V13D1Auth | 违例 InvBrakeGapBounded | 329256 | 96 | 9 s/8 | bgap=19 bgaph=18 |
| `D13v__5_xhead_fallback` | V12D1Auth | 成立（穷尽） | 189525 | 96 | 8 s/8 | rec=23 |
| `D13v2__5_xhead_fallback` | V12D1Auth | 成立（穷尽） | 189525 | 95 | 7 s/8 | rec=23 |
| `D13v_c_4a_gap_nodisp` | V12D1Auth | 成立（穷尽） | 1541745 | 133 | 24 s/8 | bgap=18 |
| `D13cov13` | V13D1Auth | 成立（穷尽） | 189525 | 95 | 11 s/8 | rec=23 |
| `D13cov12` | V12D1Auth | 成立（穷尽） | 189525 | 95 | 10 s/8 | rec=23 |
| `SB13_eq12` | V13BKey | 成立（穷尽） | 7036778 | 111 | 96 s/8 |  |
| `SB13_text` | V13BKey | 成立（穷尽） | 1057859 | 111 | 20 s/8 |  |
| `SB13n_blocks` | V13BKey | 违例 InvI79 | 74295 | 59 | 4 s/8 |  |
| `S13n_ts_off` | V13D1Auth | 违例 InvNoFalseDev | 2999 | 12 | 2 s/8 |  |
| `S13n_ts_off_exec` | V13D1Auth | 违例 InvNoFalseExec | 3084487 | 35 | 68 s/8 |  |
| `S13_ts_on_exec` | V13D1Auth | **有界**（未跑完，无违例） | 8702322 | 37(progress) | 201 s/8 |  |
| `S13_ts_on_dev` | V13D1Auth | 违例 InvNoFalseDev | 3287 | 12 | 3 s/8 |  |
| `S13c_ts_on_rotmono` | V13D1Auth | **有界**（未跑完，无违例） | 10394978 | 39(progress) | 201 s/8 |  |
| `S13_ts_on_exec_t42` | V13D1Auth | 成立（穷尽） | 341532 | 46 | 14 s/8 |  |
| `S13c_ts_on_rotmono_t42` | V13D1Auth | 成立（穷尽） | 300129 | 46 | 12 s/8 |  |
| `S13n_fb_off` | V13D1Auth | 违例 InvFbNotPastHead | 4546 | 43 | 3 s/8 | fbage=23 |
| `S13_fb_on` | V13D1Auth | 违例 InvRecoverReach | 6838 | 46 | 4 s/8 | fbage=24 rec=25 |
| `S13n_l4_off` | V13D1Auth | 成立（穷尽） | 1697830 | 151 | 29 s/8 | bgap=89 pidis=2 bgaph=52 pida=2 |
| `S13_l4_on` | V13D1Auth | 成立（穷尽） | 1520576 | 151 | 29 s/8 | bgap=46 bgaph=25 |
| `S13_l4_on_adv` | V13D1Auth | 成立（穷尽） | 2762311 | 151 | 46 s/8 | bgap=46 bgaph=25 |
| `S13c_l4_on_adv_nd2` | V13D1Auth | 成立（穷尽） | 2694967 | 151 | 44 s/8 | bgap=46 bgaph=25 |
| `S13p_a51_on` | V13D1Auth | 违例 ProbeNoHonApxLate | 363 | 30 | 3 s/8 |  |
| `S13n_a51_off` | V13D1Auth | 成立（穷尽） | 175161 | 76 | 8 s/8 |  |
| `D13f_text_prem` | V13D1Auth | 成立（穷尽） | 1491869 | 93 | 16 s/8 |  |
| `D13f_13_text` | V13D1Auth | 成立（穷尽） | 2580887 | 95 | 30 s/8 | rec=23 |
| `D13f_14_ovh_cap` | V13D1Auth | 成立（穷尽） | 2692318 | 97 | 32 s/8 | ovhc=25 ovh=25 |
| `D13f_4_hold_forged_small` | V13D1Auth | 成立（穷尽） | 15679171 | 96 | 150 s/8 | held=2 |
| `D13f_1_pgen_isolated` | V13D1Auth | 成立（穷尽） | 18134266 | 98 | 278 s/8 | npd=1 dev=23 |
| `D13f_3_xhead_veto3_lat1_mono` | V13D1Auth | 成立（穷尽） | 33483400 | 112 | 410 s/8 | rec=37 hage=6 |
| `D13f_7b_dev_e7` | V13D1Auth | 成立（穷尽） | 42209876 | 100 | 697 s/8 | npd=1 dev=23 |
| `D13f_9_pii_then_piii` | V13D1Auth | 成立（穷尽） | 48068138 | 92 | 699 s/8 | npd=1 dev=23 |
| `D13g_5_xhead_fallback` | V13D1Auth | 成立（穷尽） | 189525 | 95 | 7 s/8 | rec=23 |
| `D13g_5_fallback_pc1f` | V13D1Auth | 成立（穷尽） | 197803 | 95 | 8 s/8 |  |
| `D13g_5_stay_e79` | V13D1Auth | 成立（穷尽） | 4052698 | 81 | 51 s/8 | rec=23 |
| `D13g_5_stay_e7` | V13D1Auth | 成立（穷尽） | 13097801 | 95 | 130 s/8 | rec=23 |
| `D13g_5a_latest_e5_1` | V13D1Auth | 成立（穷尽） | 20079103 | 98 | 260 s/8 |  |
| `D13g_5_xhead_veto2_lat1_mono` | V13D1Auth | 成立（穷尽） | 19828257 | 110 | 253 s/8 | rec=31 hage=8 |
| `D13g_4d_hold_forged_small` | V13D1Auth | 成立（穷尽） | 13764626 | 95 | 140 s/8 | held=14 |
| `D13g_4d_hold_stay_23d` | V13D1Auth | 成立（穷尽） | 13097801 | 95 | 138 s/8 | rec=23 held=14 |
| `D13g_4d_gap_held12` | V13D1Auth | 成立（穷尽） | 1433893 | 133 | 24 s/8 | held=24 |
| `D13go_4d_hold_veto1` | V13D1Auth | 成立（穷尽） | 8804249 | 112 | 108 s/8 | held=30 |
| `D13g_9_nostop_t63` | V13D1Auth | 成立（穷尽） | 9811679 | 76 | 181 s/8 | npd=2 dev=24 |
| `D13gb_6_ovh_cap` | V13D1Auth | 成立（穷尽） | 3511134 | 96 | 44 s/8 | ovhc=50 ovha=25 ovh=50 |
| `D13gb_6_regout_window` | V13D1Auth | 成立（穷尽） | 244282 | 83 | 8 s/8 |  |
| `D13gb_6_ovh_grad_cap` | V13D1Auth | 成立（穷尽） | 42558832 | 97 | 459 s/8 | ovhc=50 ovha=25 ovh=50 |
| `D13gc_a13_text_nodisp_track` | V13D1Auth | 成立（穷尽） | 13530216 | 95 | 136 s/8 | rec=44 |
| `D13g_1b_e79_mono_t63` | V13D1Auth | 成立（穷尽） | 41308352 | 75 | 839 s/8 | npd=4 dev=24 |
| `V13_v1a_count` | V13D1Auth | 成立（穷尽） | 383937 | 35 | 10 s/16 | dev=14 |
| `V13_v1a_full` | V13D1Auth | 成立（穷尽） | 383937 | 35 | 659 s/16 | dev=14 |
| `V13_v1a_view` | V13D1Auth | 成立（穷尽） | 44768 | 34 | 84 s/16 | dev=14 |
| `V13_v1b_count` | V13D1Auth | 成立（穷尽） | 1877373 | 52 | 25 s/16 | dev=24 |
| `V13_v1c_count` | V13D1Auth | 成立（穷尽） | 8727914 | 45 | 93 s/16 | dev=22 |
| `V13_v1d_count` | V13D1Auth | 成立（穷尽） | 204766 | 38 | 8 s/8 | dev=16 |
| `V13_v1d_full` | V13D1Auth | 成立（穷尽） | 204766 | 38 | 322 s/8 | dev=16 |
| `V13_v1d_view` | V13D1Auth | 成立（穷尽） | 23267 | 36 | 40 s/16 | dev=16 |
| `V13_v1e_count` | V13D1Auth | 违例 PEp2 | 5255 | 20 | 4 s/16 | dev=3 |
| `V13_v1e_full` | V13D1Auth | 违例 PEp2 | 4810 | 20 | 10 s/16 | dev=2 |
| `V13_v1e_view` | V13D1Auth | 违例 PEp2 | 4735 | 20 | 9 s/16 | dev=2 |
| `V13_v2_e79_mono_t63` | V13D1Auth | 成立（穷尽） | 1913490 | 72 | 27 s/16 | dev=24 |
| `V13n_v3_devb23` | V13D1Auth | 违例 InvDevReach | 147066 | 45 | 7 s/16 |  |
| `V13n_v3_pep1` | V13D1Auth | 违例 PEp1 | 687 | 25 | 2 s/16 |  |
| `V13n_v3_le` | V13D1Auth | 违例 InvNoFalseDev | 670 | 23 | 2 s/16 |  |
| `V13n_v3_pgen_all` | V13D1Auth | 违例 InvNoAdvClear | 3022 | 28 | 3 s/16 |  |
| `V13n_v3_pgen_all_devreach` | V13D1Auth | 违例 InvDevReach | 7364535 | 52 | 75 s/16 |  |
| `V13_v1f_count` | V13D1Auth | 成立（穷尽） | 10181 | 35 | 3 s/8 | dev=8 |
| `V13_v1f_full` | V13D1Auth | 成立（穷尽） | 10181 | 35 | 18 s/8 | dev=8 |
| `V13_v1f_view` | V13D1Auth | 成立（穷尽） | 1825 | 32 | 5 s/16 | dev=8 |
| `V13_v1g_count` | V13D1Auth | 成立（穷尽） | 8420 | 33 | 4 s/16 | dev=7 |
| `V13_v1g_full` | V13D1Auth | 成立（穷尽） | 8420 | 33 | 18 s/16 | dev=7 |
| `V13_v1g_view` | V13D1Auth | 成立（穷尽） | 1720 | 30 | 6 s/16 | dev=7 |
| `V13_v1h_count` | V13D1Auth | **有界**（按 PID 停止，无违例） | 48553048 | 37(progress) | 486 s/16 | dev=16 |
| `V13_v1j_count` | V13D1Auth | 成立（穷尽） | 58855 | 30 | 7 s/8 | dev=10 |
| `V13_v1j_full` | V13D1Auth | 成立（穷尽） | 58855 | 30 | 104 s/8 | dev=10 |
| `V13_v1j_view` | V13D1Auth | 成立（穷尽） | 9575 | 29 | 14 s/16 | dev=10 |
| `V13_v1k_count` | V13D1Auth | 成立（穷尽） | 31096 | 28 | 7 s/16 | dev=8 |
| `V13_v1k_full` | V13D1Auth | 成立（穷尽） | 31096 | 28 | 43 s/16 | dev=8 |
| `V13_v1k_view` | V13D1Auth | 成立（穷尽） | 7288 | 27 | 14 s/16 | dev=8 |
| `V13_v1l_count` | V13D1Auth | 成立（穷尽） | 52775 | 34 | 7 s/16 | dev=8 |
| `V13_v1l_full` | V13D1Auth | 成立（穷尽） | 52775 | 34 | 70 s/16 | dev=8 |
| `V13_v1l_view` | V13D1Auth | 成立（穷尽） | 9831 | 31 | 18 s/16 | dev=8 |
| `V13_1b_ns_lt_e79_t63` | V13D1Auth | 成立（穷尽） | 15074751 | 72 | 172 s/16 | dev=24 |
| `V13_1b_ns_lt_e789_t63` | V13D1Auth | 成立（穷尽） | 105474082 | 72 | 2223 s/8 | dev=24 |
| `V13_1b_e789_mono_t56` | V13D1Auth | 成立（穷尽） | 9316785 | 64 | 117 s/16 | dev=24 |
| `V13_1b_ns_lt_e79` | V13D1Auth | 成立（穷尽） | 47575232 | 95 | 867 s/8 | dev=24 |
| `V13_1b_e789_mono` | V13D1Auth | 成立（穷尽） | 22168999 | 80 | 454 s/8 | dev=24 |
| `V13_1c_d1cap_lag1_e9` | V13D1Auth | 成立（穷尽） | 18520583 | 79 | 463 s/8 | dev=25 |
| `D13n_2_gap_nodisp_off` | V13D1Auth | 违例 InvBrakeGapBounded | 485835 | 98 | 11 s/8 | bgap=19 fbage=24 bgaph=18 |
| `D13n_2_gap_total_track_nodisp_off` | V13D1Auth | 成立（穷尽） | 2809082 | 134 | 46 s/8 | bgap=36 fbage=24 pidis=3 bgaph=22 pida=3 |
| `D13n_2_pidis_nodisp_off` | V13D1Auth | 违例 InvPiNotDisplaced | 2180 | 38 | 2 s/8 |  |
| `D13_2_gap` | V13D1Auth | 成立（穷尽） | 1879293 | 133 | 32 s/8 | bgap=18 fbage=24 |
| `D13_2_gap_smallcap` | V13D1Auth | 成立（穷尽） | 1879293 | 133 | 33 s/8 | bgap=18 fbage=24 |
| `D13n_2_gap_tight17` | V13D1Auth | 违例 PGap17 | 360749 | 96 | 11 s/8 | fbage=24 |
| `D13_2_a6_cell_witok` | V13D1Auth | 成立（穷尽） | 1432483 | 126 | 23 s/8 | fbage=24 rec=23 |
| `D13_2_a6_cell_witok_held` | V13D1Auth | 成立（穷尽） | 1432483 | 126 | 22 s/8 | fbage=24 rec=23 |
| `D13_2_a13_text_track` | V13D1Auth | 成立（穷尽） | 15998844 | 96 | 166 s/8 | fbage=24 rec=44 pida=2 |
| `D13n_2_a13_text_43` | V13D1Auth | 违例 PB43 | 4078833 | 82 | 41 s/8 | fbage=24 |
| `D13o_2_a13_text_25` | V13D1Auth | 违例 InvRecoverReach | 605181 | 62 | 11 s/8 | fbage=24 rec=25 |
| `D13o_2_a6_cell_text_25` | V13D1Auth | 违例 InvRecoverReach | 619294 | 63 | 11 s/8 | fbage=24 rec=25 |
| `D13o_2_a6_cell_mono_25` | V13D1Auth | 违例 InvRecoverReach | 105969 | 63 | 5 s/8 | rec=25 |
| `D13o_2_hold_stay_23d` | V13D1Auth | 违例 InvRecoverReach | 605591 | 63 | 11 s/8 | fbage=24 rec=25 held=2 |
| `D13_2_hold_forged_small` | V13D1Auth | 违例 InvRecoverReachHeld | 3716866 | 78 | 41 s/8 | fbage=24 held=3 |
| `D13n_2_a13_text_track_nodisp_off` | V13D1Auth | 成立（穷尽） | 16531568 | 96 | 171 s/8 | fbage=24 rec=23 |
| `D13n_2_l4_off` | V13D1Auth | 违例 InvPiNotDisplaced | 1393 | 35 | 3 s/8 |  |
| `D13n_2_l4_off_track_t140` | V13D1Auth | 成立（穷尽） | 1697830 | 151 | 30 s/8 | bgap=89 pidis=2 bgaph=52 pida=2 |
| `D13n_2_l4_off_track_t200` | V13D1Auth | 成立（穷尽） | 10007394 | 214 | 144 s/8 | bgap=90 pidis=3 bgaph=52 pida=3 |
| `D13_2_l4_on` | V13D1Auth | 成立（穷尽） | 1520576 | 151 | 27 s/8 | bgap=46 bgaph=25 |
| `D13_2_l4_on_t200` | V13D1Auth | 成立（穷尽） | 6674744 | 214 | 104 s/8 | bgap=46 bgaph=25 |
| `D13_2_l4_on_e79` | V13D1Auth | 违例 PGap48 | 49463491 | 103 | 656 s/8 | bgap=49 bgaph=49 |
| `D13_2_l4_on_witbreak` | V13D1Auth | **有界**（未跑完，无违例） | 116948177 | 133(progress) | 1502 s/8 | bgap=80 bgaph=52 pida=2 |
| `D13_2_l4_on_adv` | V13D1Auth | 成立（穷尽） | 2762311 | 152 | 30 s/16 | bgap=46 bgaph=25 |
| `D13_2_l4_on_adv_e79` | V13D1Auth | 违例 InvPiNotDisplaced | 7228 | 31 | 3 s/8 | pidis=1 pida=1 |
| `D13o_2_l4_on_adv_e79_track` | V13D1Auth | **有界**（未跑完，无违例） | 106411221 | 103(progress) | 1501 s/8 | bgap=49 pidis=2 bgaph=49 pida=2 |
| `D13_2_gap_adv` | V13D1Auth | 成立（穷尽） | 1970644 | 133 | 34 s/8 | bgap=18 fbage=24 |
| `D13_2_gap_adv_e79` | V13D1Auth | 违例 InvPiNotDisplaced | 6881 | 32 | 3 s/8 | pidis=1 pida=1 |
| `D13_2_nox_adv_e79` | V13D1Auth | 违例 InvPiNotDisplaced | 6301 | 31 | 4 s/8 | pidis=1 pida=1 |
| `D13o_2_xlat1` | V13D1Auth | 成立（穷尽） | 3884602 | 154 | 61 s/8 | bgap=18 fbage=25 |
| `D13o_2_xlat2` | V13D1Auth | 成立（穷尽） | 3911138 | 154 | 62 s/8 | bgap=46 fbage=25 bgaph=25 |
| `D13o_2_xlat3` | V13D1Auth | 成立（穷尽） | 3440309 | 154 | 54 s/8 | bgap=46 fbage=20 bgaph=25 |
| `D13l_2_a13_text_track` | V13D1Auth | 成立（穷尽） | 16881625 | 96 | 188 s/8 | fbage=24 rec=44 pida=2 |
| `D13l_2_a13_text_44` | V13D1Auth | 成立（穷尽） | 16881625 | 96 | 170 s/8 | fbage=24 |
| `D13l_2_a6_cell_text_track` | V13D1Auth | 成立（穷尽） | 16881625 | 96 | 177 s/8 | fbage=24 rec=44 pida=2 |
| `D13l_2_a6_cell_mono_track` | V13D1Auth | 成立（穷尽） | 897064 | 91 | 15 s/8 | rec=44 pida=2 |
| `D13l_2_hold_stay_23d_track` | V13D1Auth | 成立（穷尽） | 16881625 | 96 | 172 s/8 | fbage=24 rec=44 held=14 |
| `D13o_2_gap_witbreak` | V13D1Auth | **有界**（未跑完，无违例） | 124127932 | 121(progress) | 1501 s/8 | bgap=67 fbage=24 bgaph=22 pida=3 |
| `D13l_2_gap_witbreak` | V13D1Auth | **有界**（未跑完，无违例） | 118042845 | 121(progress) | 1501 s/8 | bgap=67 fbage=24 bgaph=22 pida=3 |
| `D13c_2_l4_nd2_e79` | V13D1Auth | **有界**（未跑完，无违例） | 134450251 | 117(progress) | 1802 s/8 | bgap=48 bgaph=27 |
| `D13c_2_l4_nd2_t200` | V13D1Auth | 成立（穷尽） | 6674744 | 214 | 108 s/8 | bgap=46 bgaph=25 |
| `D13c_2_gap_nd2` | V13D1Auth | 成立（穷尽） | 1879293 | 134 | 34 s/8 | bgap=18 fbage=24 |
| `D13c_2_a6_cell_witok_nd2` | V13D1Auth | 成立（穷尽） | 585915 | 126 | 14 s/8 | fbage=24 rec=23 |
| `D13co_2_a6_cell_witok_nd2_pb23` | V13D1Auth | 成立（穷尽） | 585915 | 126 | 14 s/8 | fbage=24 |
| `D13c_2_a13_text_nd2_track` | V13D1Auth | 成立（穷尽） | 8044563 | 96 | 93 s/8 | fbage=24 rec=38 pida=2 |
| `D13c_2_xhead_mono_nd2` | V13D1Auth | 成立（穷尽） | 3529 | 92 | 3 s/8 | rec=23 |
| `D13co_2_xhead_mono_nd2_pb23` | V13D1Auth | 成立（穷尽） | 3529 | 91 | 3 s/8 |  |
| `D13c_2_xhead_fallback_nd2` | V13D1Auth | 成立（穷尽） | 131701 | 96 | 6 s/8 | fbage=24 rec=23 |
| `D13c_2_stay_e79_nd2` | V13D1Auth | 成立（穷尽） | 2388150 | 81 | 35 s/8 | fbage=24 rec=23 |
| `D13o_2_xhead_mono_piurg` | V13D1Auth | 成立（穷尽） | 3529 | 91 | 3 s/8 | rec=23 |
| `D13o_2_a6_cell_witok_piurg` | V13D1Auth | 成立（穷尽） | 585915 | 126 | 15 s/8 | fbage=24 rec=23 |
| `D13_2_hold_forged_small_held12` | V13D1Auth | 成立（穷尽） | 17043448 | 96 | 177 s/8 | fbage=24 held=14 |
| `D13_2_hold_stay_23d_held12` | V13D1Auth | 违例 InvRecoverReach | 598958 | 62 | 11 s/8 | fbage=24 rec=25 held=2 |
| `V13_2_l4_on_t200` | V13D1Auth | 成立（穷尽） | 1235096 | 214 | 27 s/8 | bgap=46 bgaph=25 |
| `V13x_2_l4_on_e79` | V13D1Auth | 违例 PGap48 | 21515378 | 103 | 309 s/8 | bgap=48 bgaph=48 |
| `V13o_2_l4_on_e79_track` | V13D1Auth | **有界**（未跑完，无违例） | 119699598 | 139(progress) | 1802 s/8 | bgap=85 bgaph=85 |
| `V13c_2_l4_nd2_e79` | V13D1Auth | 成立（穷尽） | 80071695 | 137 | 1212 s/8 | bgap=48 bgaph=27 |
| `V13c_2_l4_nd2_adv_e79` | V13D1Auth | 成立（穷尽） | 85551747 | 137 | 1349 s/8 | bgap=48 bgaph=27 |
| `V13cn_2_l4_nd2_tight47` | V13D1Auth | 违例 PGap47 | 19821656 | 103 | 292 s/8 |  |
| `V13c_2_nox_nd2_adv_e79` | V13D1Auth | 成立（穷尽） | 81538715 | 137 | 694 s/16 | bgap=48 bgaph=27 |
| `V13x_2_gap_adv_e79_total` | V13D1Auth | 违例 InvBrakeGapTotal | 7415080 | 95 | 116 s/8 | bgap=18 fbage=24 bgaph=18 |
| `V13c_2_gap_adv_e79_nd2` | V13D1Auth | 成立（穷尽） | 16997451 | 115 | 273 s/8 | bgap=18 fbage=24 |
| `V13x_2_gap_e79_text` | V13D1Auth | 违例 InvBrakeGapTotal | 6891982 | 96 | 61 s/16 | fbage=24 |
| `V13o_2_gap_e79_text_track` | V13D1Auth | 成立（穷尽） | 16624486 | 115 | 264 s/8 | bgap=21 fbage=24 bgaph=21 |
| `V13o_2_gap_e79_nofbfinal` | V13D1Auth | 成立（穷尽） | 16596788 | 115 | 147 s/16 | bgap=18 fbage=24 bgaph=18 |
| `V13c_2_gap_e79_nd2` | V13D1Auth | 成立（穷尽） | 16371711 | 115 | 263 s/8 | bgap=18 fbage=24 |
| `V13c_2_gap_e79_fbwait` | V13D1Auth | 成立（穷尽） | 16624486 | 115 | 262 s/8 | bgap=21 fbage=24 bgaph=21 |
| `V13o_2_gap_adv_e79_track` | V13D1Auth | 成立（穷尽） | 20306681 | 122 | 328 s/8 | bgap=21 fbage=24 pidis=3 bgaph=21 pida=3 |
| `D13_2_gap_veto1_track` | V13D1Auth | 成立（穷尽） | 148096074 | 157 | 2029 s/8 | bgap=46 fbage=25 bgaph=25 |
| `D13_2_gap_e79` | V13D1Auth | 违例 InvBrakeGapBounded | 33276092 | 96 | 436 s/8 | bgap=18 fbage=24 bgaph=18 |
| `D13_2_pii_then_piii_gap` | V13D1Auth | 成立（穷尽） | 90297468 | 91 | 795 s/16 | bgap=5 fbage=24 |
| `D13o_2_a13_text_piurg_track` | V13D1Auth | 成立（穷尽） | 8044563 | 96 | 93 s/8 | fbage=24 rec=38 pida=2 |
| `D13n_3_fb_off` | V13D1Auth | 成立（穷尽） | 275155 | 96 | 9 s/8 | fbage=24 |
| `D13o_3_fb_off_track` | V13D1Auth | 成立（穷尽） | 275155 | 96 | 9 s/8 | fbage=24 rec=23 |
| `D13n_3_fb_off_sigkeep` | V13D1Auth | 违例 InvFbNotPastHead | 32781 | 42 | 5 s/8 | fbage=23 |
| `D13_3_fb_on` | V13D1Auth | 成立（穷尽） | 275155 | 96 | 9 s/8 | fbage=24 rec=23 |
| `D13o_3_fb_on_pb23` | V13D1Auth | 成立（穷尽） | 275155 | 96 | 10 s/8 | fbage=24 |
| `D13_3_fb_on_pc1f` | V13D1Auth | 成立（穷尽） | 292483 | 96 | 16 s/16 | fbage=24 |
| `D13_3_fb_on_reach` | V13D1Auth | 违例 InvRecoverReachHeld | 131330 | 82 | 6 s/8 | fbage=24 rec=23 held=3 |
| `D13_3_fb_on_stay_e79` | V13D1Auth | 成立（穷尽） | 4949453 | 81 | 60 s/8 | fbage=24 rec=23 |
| `D13_3_fb_on_stay_e7` | V13D1Auth | 违例 InvRecoverReach | 634196 | 66 | 9 s/16 | fbage=24 rec=25 |
| `D13_3_fb_on_sigkeep` | V13D1Auth | 成立（穷尽） | 22805431 | 98 | 300 s/8 | fbage=24 |
| `D13_3_fb_on_a13_text` | V13D1Auth | 违例 InvRecoverReach | 669005 | 63 | 12 s/8 | fbage=24 rec=25 |
| `D13_3_fb_on_a6_cell_text` | V13D1Auth | 违例 InvRecoverReach | 685869 | 62 | 11 s/8 | fbage=24 rec=25 |
| `D13p_3_regout30_fb_off` | V13D1Auth | 违例 PNoExecOut | 3498 | 42 | 4 s/8 |  |
| `D13o_3_regout30_fb_on` | V13D1Auth | 成立（穷尽） | 359517 | 85 | 9 s/8 | fbage=24 |
| `D13c_3_regout30_fbwait` | V13D1Auth | 违例 PNoExecOut | 4331 | 44 | 3 s/8 | fbage=25 |
| `D13p_3_regout37_fb_off` | V13D1Auth | 违例 PNoExecOut | 3901 | 43 | 4 s/8 |  |
| `D13o_3_regout37_fb_on` | V13D1Auth | 成立（穷尽） | 381150 | 85 | 11 s/8 | fbage=24 |
| `D13c_3_regout37_fbwait` | V13D1Auth | 违例 PNoExecOut | 5218 | 44 | 3 s/8 | fbage=25 |
| `D13c_3_fbwait` | V13D1Auth | 成立（穷尽） | 275155 | 96 | 9 s/8 | fbage=24 rec=23 |
| `D13c_3_fbwait_sigkeep` | V13D1Auth | 成立（穷尽） | 22805431 | 98 | 293 s/8 | fbage=24 |
| `D13n_3_fb_off_ns` | V13D1Auth | 违例 InvFbNotPastHead | 4500 | 42 | 3 s/8 | fbage=24 |
| `D13o_3_fb_off_ns_track` | V13D1Auth | 成立（穷尽） | 582813 | 97 | 14 s/8 | fbage=24 rec=24 |
| `D13_3_fb_on_ns` | V13D1Auth | 成立（穷尽） | 474537 | 96 | 12 s/8 | fbage=24 rec=24 |
| `D13o_3_fb_on_ns_pb23` | V13D1Auth | 违例 PB23 | 5602 | 45 | 3 s/8 | fbage=24 |
| `D13o_3_fb_on_ns_pb25` | V13D1Auth | 成立（穷尽） | 474537 | 95 | 12 s/8 | fbage=24 |
| `D13n_3_fb_off_stay_e79_ns` | V13D1Auth | 违例 InvFbNotPastHead | 44174 | 42 | 5 s/8 | fbage=23 |
| `D13_3_fb_on_stay_e79_ns` | V13D1Auth | 成立（穷尽） | 8372112 | 79 | 103 s/8 | fbage=24 rec=24 |
| `D13o_3_fb_off_stay_e79_ns_track` | V13D1Auth | 成立（穷尽） | 10250885 | 80 | 122 s/8 | fbage=24 rec=24 |
| `D13n_4_e5_26_pc1f` | V13D1Auth | 违例 PC1f | 29921 | 42 | 4 s/8 | fbage=23 |
| `D13_4_e5_1` | V13D1Auth | 成立（穷尽） | 22805431 | 98 | 304 s/8 | fbage=24 |
| `D13_4_e5_3` | V13D1Auth | 违例 InvFbNotPastHead | 35693 | 42 | 5 s/8 | fbage=24 |
| `D13o_4_e5_4` | V13D1Auth | 成立（穷尽） | 25599682 | 100 | 339 s/8 | fbage=24 |
| `D13o_4_e5_7` | V13D1Auth | 违例 PC1f | 34390 | 43 | 4 s/8 | fbage=23 |
| `D13o_4_e5_3_v12text` | V13D1Auth | 成立（穷尽） | 20079103 | 98 | 158 s/16 |  |
| `D13_4_e5_1_psigx` | V13D1Auth | 成立（穷尽） | 22995183 | 98 | 308 s/8 | fbage=24 |
| `D13_4_psigx_nosigkeep` | V13D1Auth | 成立（穷尽） | 517105 | 94 | 12 s/8 | fbage=24 |
| `D13_4_psigx_held` | V13D1Auth | 成立（穷尽） | 29926429 | 98 | 398 s/8 | fbage=24 |
| `D13_4_e5_3_e79` | V13D1Auth | **有界**（未跑完，无违例） | 98566939 | 70(progress) | 1202 s/8 | fbage=24 |
| `D13_4_e5_3_pc` | V13D1Auth | 成立（穷尽） | 25430928 | 99 | 349 s/8 | fbage=24 |
| `D13o_4_e5_1_e79_fb` | V13D1Auth | 违例 InvFbNotPastHead | 412831 | 42 | 11 s/8 | fbage=23 |
| `D13o_4_e5_2_fb` | V13D1Auth | 成立（穷尽） | 22805431 | 98 | 313 s/8 | fbage=24 |
| `B13r_eq12_ue53_d0_n7` | V13BKey | 成立（穷尽） | 7036778 | 111 | 99 s/8 |  |
| `B13r_eq12_ue53_d2_n7` | V13BKey | 违例 InvI79 | 684013 | 70 | 8 s/16 |  |
| `B13n_blocks_fast` | V13BKey | 违例 InvI79 | 76878 | 60 | 4 s/16 |  |
| `B13n_blocks_fast_i15` | V13BKey | 违例 InvI15 | 119689 | 72 | 4 s/16 |  |
| `B13n_time_lead2` | V13BKey | 违例 InvI79 | 80741 | 62 | 5 s/8 |  |
| `B13n_time_lead11` | V13BKey | 违例 InvI79 | 84478 | 63 | 4 s/16 |  |
| `B13n_and_d2` | V13BKey | 违例 InvI79 | 85390 | 64 | 5 s/16 |  |
| `B13o_and_fast_lead2` | V13BKey | 违例 InvI79 | 79432 | 62 | 4 s/16 |  |
| `B13n_bykey` | V13BKey | 违例 InvI79 | 516998 | 31 | 6 s/16 |  |
| `B13n_bykey_i15` | V13BKey | 违例 InvI15 | 77401477 | 45 | 256 s/16 |  |
| `B13n_ebmr_free` | V13BKey | 违例 InvI79 | 94842 | 31 | 4 s/8 |  |
| `B13n_req_nosel_off` | V13BKey | 违例 InvI79 | 98142 | 69 | 5 s/8 |  |
| `B13n_bb51` | V13BKey | 违例 InvI79 | 81378 | 62 | 5 s/8 |  |
| `B13n_bb52_d1` | V13BKey | 违例 InvI79 | 85395 | 65 | 4 s/8 |  |
| `B13_text_d0` | V13BKey | 成立（穷尽） | 1057859 | 111 | 21 s/8 | relageinv=47 |
| `B13_text_d1` | V13BKey | 成立（穷尽） | 1057859 | 111 | 20 s/8 |  |
| `B13_text_drift1` | V13BKey | 成立（穷尽） | 1057859 | 111 | 20 s/8 |  |
| `B13_text_d1_drift1` | V13BKey | 成立（穷尽） | 1057859 | 111 | 21 s/8 | relageinv=48 |
| `B13_text_drift2` | V13BKey | 成立（穷尽） | 1057859 | 111 | 21 s/8 |  |
| `B13_text_fast` | V13BKey | 成立（穷尽） | 1057859 | 111 | 21 s/8 | relageinv=47 |
| `B13_text_slow` | V13BKey | 成立（穷尽） | 886079 | 111 | 18 s/8 |  |
| `B13_text_bykey_id` | V13BKey | **有界**（未跑完，无违例） | 153204871 | 78(progress) | 901 s/8 |  |
| `B13_text_ebmr` | V13BKey | 成立（穷尽） | 54832489 | 116 | 693 s/8 |  |
| `B13_text_nosel_off` | V13BKey | 成立（穷尽） | 184364 | 106 | 5 s/8 |  |
| `B13_text_n10` | V13BKey | 成立（穷尽） | 172330 | 115 | 169 s/8 |  |
| `B13_text_n10_d1` | V13BKey | 成立（穷尽） | 172330 | 115 | 164 s/8 |  |
| `B13p_release_reachable` | V13BKey | 违例 ProbeNoRelease | 84074 | 63 | 5 s/8 |  |
| `B13_gen_bg35` | V13BKey | 成立（穷尽） | 1573199 | 111 | 28 s/8 | relageinv=65 |
| `B13_gen_bg35_d1_drift1` | V13BKey | 成立（穷尽） | 1573199 | 111 | 28 s/8 |  |
| `B13_gen_bg35_fast` | V13BKey | 成立（穷尽） | 1573199 | 111 | 27 s/8 |  |
| `B13n_gen_bg26` | V13BKey | 违例 InvI79 | 37391 | 42 | 4 s/8 |  |
| `B13n_gen_bg26_i16` | V13BKey | 违例 InvI16 | 120247 | 52 | 5 s/8 |  |
| `B13o_gen_bg27` | V13BKey | 成立（穷尽） | 1802239 | 111 | 30 s/8 |  |
| `B13n_gen_blocks_fast` | V13BKey | 违例 InvI79 | 37320 | 41 | 4 s/8 |  |
| `B13_m_max` | V13BKey | 成立（穷尽） | 50043217 | 113 | 365 s/8 |  |
| `B13n_m_d1only` | V13BKey | 违例 InvWitEv | 104832 | 31 | 3 s/8 |  |
| `B13_m_d1only_crv` | V13BKey | 成立（穷尽） | 50969317 | 113 | 231 s/16 |  |
| `B13n_m_min` | V13BKey | 违例 InvI79 | 1146935 | 51 | 9 s/8 |  |
| `B13n_m_wu32` | V13BKey | 违例 InvWitEv | 1027650 | 48 | 8 s/8 |  |
| `B13m_exit_after_swap` | V13BKey | 成立（穷尽） | 315504 | 103 | 8 s/8 | exitagemax=51 noexitage=41 exitageinv=70 |
| `B13_text_bykey_id_rk22` | V13BKey | 成立（穷尽） | 561235 | 116 | 15 s/8 |  |
| `B13n_bykey_rk22` | V13BKey | 违例 InvI79 | 14347 | 39 | 3 s/8 |  |
| `B13_text_bykey_id_rk15` | V13BKey | 成立（穷尽） | 1020562 | 116 | 22 s/8 |  |
| `B13n_bykey_rk15` | V13BKey | 违例 InvI79 | 18643 | 32 | 3 s/8 |  |
| `B13v_ue53_d0_n7` | V12BKeyR | 成立（穷尽） | 7036778 | 111 | 61 s/8 |  |
| `B13vn_ue35_d0_n7` | V12BKeyR | 违例 InvI15 | 653963 | 61 | 8 s/8 |  |
| `B13vn_ue53_d2_n7` | V12BKeyR | 违例 InvI79 | 675315 | 69 | 7 s/8 |  |
| `B13vn_req_nosel_off` | V12BKeyR | 违例 InvI15 | 953402 | 79 | 8 s/8 |  |
| `B13vn_pure_ue26_d0` | V12BKeyR | 违例 InvI16 | 534639 | 52 | 6 s/8 |  |
| `B13v_noapx_ue35_d0_n7` | V12BKeyR | 成立（穷尽） | 10644158 | 111 | 86 s/8 |  |
| `B13vn_ue35_soldout` | V12BKeyR | 违例 InvSoldOut | 378839 | 51 | 6 s/8 |  |
| `B13vn_ue53_d2_soldout` | V12BKeyR | 违例 InvSoldOut | 687406 | 70 | 7 s/8 |  |
| `B13vn_first_nosel_off` | V12BKeyR | 违例 InvI79 | 655619 | 68 | 8 s/8 |  |
| `B13vo_first_nosel_on` | V12BKeyR | 成立（穷尽） | 7036778 | 111 | 56 s/8 |  |
| `B13v_late_nosel_off` | V12BKeyR | 成立（穷尽） | 1290548 | 106 | 11 s/8 |  |
| `B13v_xd_all_cut17` | V12BKeyR | **有界**（未跑完，无违例） | 141098535 | 92(progress) | 901 s/8 |  |
| `B13v_xd_all_cut23` | V12BKeyR | **有界**（未跑完，无违例） | 138459595 | 90(progress) | 901 s/8 |  |
| `B13_m_max_d1_drift1` | V13BKey | 成立（穷尽） | 50087317 | 113 | 379 s/8 |  |
| `D13n_6_ts_off_dev` | V13D1Auth | 违例 InvNoFalseDev | 3179 | 12 | 3 s/8 |  |
| `D13n_6_ts_off_exec` | V13D1Auth | 违例 InvNoFalseExec | 3832405 | 35 | 70 s/8 |  |
| `D13_6_ts_on_exec_t49` | V13D1Auth | 成立（穷尽） | 876435 | 54 | 21 s/8 |  |
| `D13_6_ts_on_exec_e79_t49` | V13D1Auth | **有界**（未跑完，无违例） | 68705525 | 46(progress) | 1201 s/8 |  |
| `D13c_6_ts_on_rotmono_e79_t49` | V13D1Auth | **有界**（未跑完，无违例） | 71161440 | 47(progress) | 1201 s/8 |  |
| `D13_6_ts_back0_lag2` | V13D1Auth | 成立（穷尽） | 6845400 | 61 | 131 s/8 |  |
| `D13n_6_c14_off` | V13D1Auth | 违例 InvPiNotDisplaced | 7419 | 32 | 3 s/8 |  |
| `D13_6_c14_on_e7` | V13D1Auth | 成立（穷尽） | 1544825 | 151 | 28 s/8 | bgap=46 bgaph=25 |
| `D13_6_c14_on_g4` | V13D1Auth | 成立（穷尽） | 22981071 | 96 | 320 s/8 | bgap=12 fbage=24 bgaph=12 |
| `D13p_6_a51_on` | V13D1Auth | 违例 ProbeNoHonApxLate | 370 | 30 | 2 s/8 |  |
| `D13n_6_a51_off` | V13D1Auth | 成立（穷尽） | 175161 | 76 | 9 s/8 |  |
| `D13_6_a51_on_safe` | V13D1Auth | 成立（穷尽） | 287331 | 76 | 9 s/8 |  |
| `D13_6_a51_regout_window` | V13D1Auth | 成立（穷尽） | 244282 | 83 | 7 s/8 |  |
| `D13_6_a51_ovh_cap` | V13D1Auth | 成立（穷尽） | 5113069 | 96 | 62 s/8 | ovhc=50 fbage=24 ovha=25 ovh=50 |
| `D13o_6_a51_off_ovh_cap` | V13D1Auth | 成立（穷尽） | 5113069 | 97 | 61 s/8 | ovhc=50 fbage=24 ovha=25 ovh=50 |
| `D13_6_ts_on_exec_e9_t63` | V13D1Auth | **有界**（按 PID 停止，无违例） | 69046872 | 62(progress) | 1138 s/8 |  |
| `D13_6_ts_on_exec_e79_t56` | V13D1Auth | 未跑（开跑即按 PID 停止） | - | (progress) | 4 s/8 |  |
| `D13x_6_ts_on_dev` | V13D1Auth | 违例 InvNoFalseDev | 3163 | 12 | 3 s/8 |  |
| `D13x_6_ts_on_prop` | V13D1Auth | 违例 InvNoFalseProp | 4269 | 13 | 3 s/8 |  |
| `D13c_6_ts_on_rotmono_e9_t63` | V13D1Auth | 未跑（开跑即按 PID 停止） | - | (progress) | 4 s/8 |  |
| `D13c_6_ts_on_rotmono_e79_t56` | V13D1Auth | 未跑（开跑即按 PID 停止） | - | (progress) | 5 s/8 |  |
| `D13c_6_rotmono_tsoff` | V13D1Auth | **有界**（未跑完，无违例） | 69573370 | 49(progress) | 1201 s/8 |  |
| `D13x_6_d1tgt_ts_on_dev` | V13D1Auth | 违例 InvNoFalseDev | 43232 | 22 | 6 s/16 |  |
| `D13_6_d1tgt_ts_on_exec` | V13D1Auth | **有界**（按 PID 停止，无违例） | 54601569 | 44(progress) | 475 s/16 | fbage=24 |
| `D13c_6_d1tgt_rotmono` | V13D1Auth | 未跑（开跑即按 PID 停止） | - | (progress) | 3 s/8 |  |
| `V13_6_c14_on` | V13D1Auth | 成立（穷尽） | 95903798 | 137 | 1440 s/8 | bgap=75 bgaph=75 |
| `V13n_6_c14_off_track` | V13D1Auth | **有界**（按 PID 停止，无违例） | 3955830 | 79(progress) | 121 s/8 | bgap=32 pidis=2 bgaph=32 pida=2 |
| `V13n_6_ts_off_exec` | V13D1Auth | 违例 InvNoFalseExec | 3084418 | 35 | 64 s/8 |  |
| `V13x_6_ts_on_dev` | V13D1Auth | 违例 InvNoFalseDev | 3522 | 12 | 4 s/8 |  |
| `V13_6_ts_on_exec_e9_t63` | V13D1Auth | 成立（穷尽） | 62401422 | 69 | 1187 s/8 |  |
| `V13c_6_ts_on_rotmono_e9_t63` | V13D1Auth | 成立（穷尽） | 46313757 | 67 | 452 s/16 |  |
| `D13_6_ts_on_exec_e9_t45` | V13D1Auth | 成立（穷尽） | 12076455 | 50 | 220 s/8 |  |
| `D13c_6_ts_on_rotmono_e9_t45` | V13D1Auth | 成立（穷尽） | 9714015 | 49 | 170 s/8 |  |
| `D13x_6_ts_on_dev_e9_t45` | V13D1Auth | 违例 InvNoFalseDev | 1285 | 12 | 3 s/16 |  |
| `V13_6_d1tgt_ts_on_exec` | V13D1Auth | **有界**（按 PID 停止，无违例） | 44180154 | 44(progress) | 418 s/16 | fbage=24 |
| `L13r_latch_base` | V13Latch | 成立（穷尽） | 1502 | 11 | 4 s/8 |  |
| `L13r_expel_once_ab9` | V13Latch | 成立（穷尽） | 7615 | 24 | 3 s/8 |  |
| `L13r_expel_once_ab18` | V13Latch | 成立（穷尽） | 11880 | 25 | 4 s/8 |  |
| `L13rn_noexpel_restop` | V13Latch | 违例 InvConflictStopOnce | 1035 | 14 | 2 s/8 |  |
| `L13p_theft_expel_reachable` | V13Latch | 违例 ProbeNoTheftExpel | 27 | 5 | 2 s/8 |  |
| `L13_theft` | V13Latch | 成立（穷尽） | 58711 | 15 | 41 s/8 |  |
| `L13n_theft_noexpel` | V13Latch | 成立（穷尽） | 4930 | 15 | 7 s/8 |  |
| `L13n_div_nogate` | V13Latch | 违例 InvNoDivergenceExpel | 21 | 5 | 3 s/8 |  |
| `L13p_div_nogate_honest_stop` | V13Latch | 违例 ProbeNoHonestStop | 3368 | 12 | 5 s/8 |  |
| `L13_div_nogate_once` | V13Latch | 成立（穷尽） | 29253 | 16 | 43 s/8 |  |
| `L13_div_gate` | V13Latch | 成立（穷尽） | 1696 | 15 | 4 s/8 |  |
| `L13_ambig_any` | V13Latch | 成立（穷尽） | 4930 | 15 | 11 s/8 |  |
| `L13n_ambig_self` | V13Latch | 违例 InvAmbigExonerated | 27 | 5 | 3 s/8 |  |
| `L13_all` | V13Latch | 成立（穷尽） | 58711 | 15 | 144 s/8 |  |
| `L13_all_nogate` | V13Latch | **有界**（未跑完，无违例） | 159727 | 14(progress) | 602 s/8 |  |
| `L13p_theft_stop_reachable` | V13Latch | 违例 PNoStop | 3972 | 12 | 3 s/16 |  |
| `L13o_theft_nostop_without_keys` | V13Latch | 成立（穷尽） | 8153 | 19 | 4 s/16 |  |
| `L13_theft_stop` | V13Latch | 成立（穷尽） | 88178 | 20 | 21 s/16 |  |
| `L13n_theft_stop_noexpel` | V13Latch | 违例 InvConflictStopOnce | 2233 | 13 | 4 s/8 |  |
| `V13_1b_ns_lt_e789` | V13D1Auth | 成立（穷尽） | 165761270 | 80 | 1790 s/16 | dev=24 |
| `D13bx_1_lead_ns_le_tp1` | V13D1Auth | 违例 InvNoFalseDev | 434 | 21 | 3 s/8 |  |
| `D13bx_1_lead_ns_le_tp2` | V13D1Auth | 违例 InvNoFalseDev | 435 | 22 | 2 s/8 |  |
| `D13bx_1_lead_ns_le_tp3` | V13D1Auth | 违例 InvNoFalseDev | 534 | 23 | 3 s/8 |  |
| `D13bn_1_notime_lead` | V13D1Auth | 违例 InvNoFalseDev | 297 | 21 | 3 s/8 |  |
| `D13bn_1_rev_lead` | V13D1Auth | 违例 InvNoFalseDev | 267 | 20 | 2 s/8 |  |
| `D13bx_1c_d2tgt_le_lag0` | V13D1Auth | 违例 InvNoFalseDev | 148 | 20 | 3 s/8 |  |
| `D13bx_1c_d2tgt_le_lag1` | V13D1Auth | 违例 InvNoFalseDev | 218 | 11 | 3 s/8 |  |
| `D13bx_1c_d2tgt_le_lag3_exec` | V13D1Auth | 违例 InvNoFalseExec | 410985 | 34 | 12 s/8 |  |
| `D13bx_1c_d2tgt_le_lag0_exec` | V13D1Auth | 违例 InvNoFalseExec | 569 | 43 | 4 s/8 |  |
| `D13bx_1c_d1tgt_d2cap_le` | V13D1Auth | 违例 InvNoFalseDev | 503 | 22 | 3 s/8 |  |
| `D13bn_1c_d1cap_lag3_e9_tight` | V13D1Auth | 违例 PEpLt | 14567 | 22 | 4 s/8 |  |
| `D13bn_2_ep_strict_lt_tight` | V13D1Auth | 违例 PEp1 | 303 | 26 | 3 s/8 |  |
| `D13bn_2_ep_ns_lt_tight` | V13D1Auth | 违例 PEp1 | 212 | 25 | 2 s/8 |  |
| `D13bn_3a_d2_nopgenrole_advclear` | V13D1Auth | 违例 InvNoAdvClear | 202 | 19 | 2 s/8 |  |
| `D13bn_3a_d2_nopgenrole_devreach` | V13D1Auth | 违例 InvDevReach | 33546 | 44 | 5 s/8 |  |
| `D13bn_3_pgen_all_advclear` | V13D1Auth | 违例 InvNoAdvClear | 902 | 28 | 3 s/8 |  |
| `D13bn_3_pgen_all_devreach` | V13D1Auth | 违例 InvDevReach | 1888035 | 47 | 30 s/8 |  |
| `D13bp_3b_land_reachable` | V13D1Auth | 违例 PNoLand | 3408 | 28 | 3 s/8 |  |
| `D13bp_3b_redev_reachable` | V13D1Auth | 违例 PReDev | 41874 | 34 | 4 s/8 |  |
| `D13bn_4a_noage_gap` | V13D1Auth | 违例 InvBrakeGapBounded | 341013 | 95 | 11 s/8 | fbage=24 |
| `D13bn_4a_v11hold_gap` | V13D1Auth | 违例 InvBrakeGapBounded | 342069 | 94 | 9 s/8 | fbage=24 |
| `D13bn_4b_noauth_heldwitness` | V13D1Auth | 违例 InvHeldWitness12 | 354 | 25 | 3 s/8 |  |
| `D13bn_4b_v11hold_heldwitness` | V13D1Auth | 违例 InvHeldWitness12 | 503 | 28 | 2 s/8 |  |
| `D13bn_4_pi_disp_held` | V13D1Auth | 违例 InvRecoverReachHeld | 4427493 | 78 | 46 s/8 | fbage=24 |
| `D13bn_4_nohold_witok` | V13D1Auth | 违例 InvRecoverReachHeld | 129086 | 80 | 5 s/8 | fbage=24 |
| `D13bn_4_nohold_lit` | V13D1Auth | 违例 InvRecoverReachHeld | 3791705 | 79 | 40 s/8 | fbage=24 |
| `D13bn_4_hold_void` | V13D1Auth | 违例 InvRecoverReachHeld | 53279 | 45 | 5 s/8 | fbage=23 |
| `D13bn_4_nohold_i64lit` | V13D1Auth | 违例 InvRecoverReach | 31559 | 43 | 5 s/8 | fbage=23 |
| `D13bn_4c_nohold_witok` | V13D1Auth | 违例 PHeld12 | 132956 | 81 | 5 s/8 | fbage=24 |
| `D13bn_4c_nohold_lit` | V13D1Auth | 违例 PHeld12 | 4755598 | 80 | 47 s/8 | fbage=24 |
| `D13bn_5_reuse_pc1f` | V13D1Auth | 违例 PC1f | 2779 | 42 | 2 s/8 | fbage=23 |
| `D13bn_4c_hold_void` | V13D1Auth | 违例 PHeld12 | 53483 | 45 | 5 s/8 | fbage=23 |
| `D13bn_5_v13e3_bound23` | V13D1Auth | 违例 PB23 | 264255 | 50 | 7 s/8 |  |
| `D13bn_4c_pi_disp_held` | V13D1Auth | 成立（穷尽） | 19924855 | 96 | 202 s/8 | fbage=24 |
| `D13bn_5_anysig_fallback` | V13D1Auth | 违例 PC1f | 2476 | 42 | 2 s/8 | fbage=23 |
| `D13bn_5_noxhead_pick_oldest` | V13D1Auth | 成立（穷尽） | 16579 | 91 | 3 s/8 |  |
| `D13bn_5_nod2x` | V13D1Auth | 违例 PD2 | 2742 | 55 | 4 s/8 |  |
| `D13bn_4d_nohold_witok` | V13D1Auth | 违例 InvRecoverReachHeld12 | 158694 | 83 | 7 s/8 | fbage=24 |
| `D13bn_4d_nohold_lit` | V13D1Auth | 违例 InvRecoverReachHeld12 | 4942707 | 80 | 49 s/8 | fbage=24 |
| `D13bn_4d_hold_void` | V13D1Auth | 违例 InvRecoverReachHeld12 | 53864 | 45 | 5 s/8 | fbage=23 |
| `D13bn_5a_oldfinal_pc1` | V13D1Auth | 违例 PC1 | 31180 | 42 | 4 s/8 | fbage=23 |
| `D13bn_7_cos_noage` | V13D1Auth | 违例 InvPiiCosignAge | 6779 | 30 | 4 s/8 |  |
| `D13bn_8_v11_heldwitness` | V13D1Auth | 违例 InvHeldWitness12 | 840 | 27 | 4 s/8 |  |
| `D13bn_8_d2_v11` | V13D1Auth | 违例 InvNoAdvClear | 182 | 19 | 2 s/8 |  |
| `D13bban_11_nod2w_foundation` | V13D1Auth | 违例 InvRecoverNoFoundation | 462 | 19 | 3 s/8 |  |
| `D13bban_12_nodl` | V13D1Auth | 违例 InvAuthBound | 33 | 14 | 3 s/8 |  |
| `D13bban_12_nolatch` | V13D1Auth | 违例 InvNoReEnable | 12817 | 40 | 3 s/8 |  |
| `D13bban_13_rec_displace_inwindow` | V13D1Auth | 违例 InvRecoverNoDisplace | 2246 | 39 | 4 s/8 | fbage=23 |
| `D13bban_13_rec_matured` | V13D1Auth | 违例 InvRecoverReach | 30657 | 41 | 4 s/8 |  |
| `D13bban_13_rec_nod2` | V13D1Auth | 违例 InvRecoverTwoDomain | 156748 | 39 | 5 s/8 | fbage=14 |
| `D13bban_13_rec_noself` | V13D1Auth | 违例 InvRecoverTwoDomain | 57871 | 40 | 5 s/8 | fbage=23 |
| `D13bban_13_rule4` | V13D1Auth | 违例 InvRecoverReach | 54970 | 41 | 5 s/8 |  |
| `D13bban_1_v9rotate_forged` | V13D1Auth | 违例 InvNoForgedRecord | 33 | 13 | 3 s/8 |  |
| `D13bban_1_v9rotate_witok` | V13D1Auth | 违例 InvRecoverReach | 24601 | 44 | 4 s/8 | fbage=23 |
| `D13bban_2_v9rotate_sunset` | V13D1Auth | 违例 InvAuthHardCap | 12516 | 38 | 5 s/8 |  |
| `D13bban_3_v9rotate_forgedboot` | V13D1Auth | 违例 PB | 197 | 11 | 3 s/8 |  |
| `D13bban_6_nodisp_mono` | V13D1Auth | 违例 InvRecoverReach | 73389 | 58 | 5 s/16 |  |
| `D13bban_6_pi_displaces` | V13D1Auth | 违例 InvRecoverReach | 18173 | 45 | 4 s/8 |  |
| `D13bbn_13_any_honest_d2_hardcap` | V13D1Auth | 违例 InvAuthHardCap | 186 | 21 | 2 s/8 |  |
| `D13bbn_13_any_honest_d2_piii` | V13D1Auth | 违例 PX | 2721924 | 40 | 29 s/8 | fbage=23 |
| `D13bbn_13_any_honest_d2_rotate` | V13D1Auth | 违例 InvForgedNeedsD2 | 72 | 17 | 2 s/8 |  |
| `D13bbn_13_d2cap_rotate_d2open` | V13D1Auth | 违例 PCF | 116 | 19 | 3 s/16 |  |
| `D13bbn_1_noxchk_deadsafe` | V13D1Auth | 违例 InvDeadClearSafe | 634581 | 43 | 9 s/16 |  |
| `D13bbn_1_pgen_all_advclear` | V13D1Auth | 违例 InvNoAdvClear | 1005 | 29 | 3 s/8 |  |
| `D13bbn_1_pgen_all_devreach` | V13D1Auth | 违例 InvDevReach | 1812836 | 48 | 29 s/8 |  |
| `D13bbn_1_recHash_advclear` | V13D1Auth | 违例 InvNoAdvClear | 927 | 28 | 2 s/8 |  |
| `D13bbn_1_recHash_cancel_live` | V13D1Auth | 违例 InvDevReach | 7506791 | 47 | 103 s/8 | fbage=23 |
| `D13bbn_1_recHash_deadsafe` | V13D1Auth | 违例 InvDeadClearSafe | 1891616 | 45 | 29 s/8 | fbage=23 |
| `D13bbn_2b_ep_strict_le_tight` | V13D1Auth | 违例 PEp0 | 325 | 29 | 3 s/8 |  |
| `D13bbn_2b_ep_strict_lt_tight` | V13D1Auth | 违例 PEp1 | 305 | 26 | 2 s/8 |  |
| `D13bbn_2_nopii2_devreach` | V13D1Auth | 违例 InvDevReach | 1781356 | 62 | 36 s/8 |  |
| `D13bbn_2_nopii2_never` | V13D1Auth | 违例 PNeverProp | 22677886 | 98 | 386 s/8 |  |
| `D13bbn_2_notime_lead` | V13D1Auth | 违例 InvNoFalseDev | 251 | 21 | 3 s/8 |  |
| `D13bbn_2_rev_lead` | V13D1Auth | 违例 InvNoFalseDev | 233 | 20 | 2 s/8 |  |
| `D13bbn_3_anysig_fallback` | V13D1Auth | 违例 PC1f | 2833 | 43 | 3 s/8 | fbage=23 |
| `D13bbn_3_nod2x_not_the_signed_record` | V13D1Auth | 违例 PD2 | 1897 | 50 | 4 s/8 |  |
| `D13bbn_3_noxhead_pick_oldest` | V13D1Auth | 违例 PM1 | 1810 | 49 | 3 s/8 |  |
| `D13bbn_4_hold_void` | V13D1Auth | 违例 InvRecoverReachHeld | 55943 | 45 | 5 s/8 | fbage=23 |
| `D13bbn_4_nohold_i64lit` | V13D1Auth | 违例 InvRecoverReach | 35361 | 43 | 4 s/8 | fbage=23 |
| `D13bbn_4_nohold_lit` | V13D1Auth | 违例 InvRecoverReachHeld | 3783239 | 78 | 39 s/8 | fbage=24 |
| `D13bbn_4_nohold_witok` | V13D1Auth | 违例 InvRecoverReachHeld | 127164 | 80 | 7 s/8 | fbage=24 |
| `D13bbn_4_pi_disp_held` | V13D1Auth | 违例 InvRecoverReachHeld | 3823411 | 78 | 40 s/8 | fbage=24 |
| `D13bbn_6_alive_relaxed` | V13D1Auth | 违例 PA25 | 40156 | 42 | 6 s/8 |  |
| `D13bbn_6_noapx_outage` | V13D1Auth | 违例 InvOutageWindow | 272 | 32 | 2 s/8 |  |
| `D13bbn_6_ovh_bound49` | V13D1Auth | 违例 P49 | 868583 | 67 | 16 s/8 | fbage=24 |
| `D13bbn_6_varB_ovhF` | V13D1Auth | 违例 PF0 | 180 | 11 | 3 s/8 |  |
| `D13bbn_7_v10text_devreach` | V13D1Auth | 违例 InvDevReach | 9105909 | 48 | 123 s/8 |  |
| `D13bbn_7_v9order_e79_isolated` | V13D1Auth | 违例 InvReanchorNotBlockedByK | 2140029 | 45 | 33 s/8 |  |
| `D13bbn_9_dead_now` | V13D1Auth | 违例 InvNoResurrect | 62166 | 46 | 5 s/8 | fbage=23 |
| `D13bbn_9_dead_now_safe` | V13D1Auth | 违例 InvDeadClearSafe | 64453 | 47 | 6 s/8 | fbage=23 |
| `D13bbn_9_nodead_fixedrec` | V13D1Auth | 违例 InvRecoverReach | 196790 | 57 | 6 s/8 | fbage=24 |
| `D13bbp_6_apx51_reachable` | V13D1Auth | 违例 ProbeNoApx51 | 22768 | 52 | 4 s/8 |  |
| `D13bn_4b_noauth_forged_held` | V13D1Auth | 违例 PHeldCommitted | 363 | 26 | 3 s/8 |  |
| `D13b_1a_lead_ns_lt_tp1` | V13D1Auth | 成立（穷尽） | 1132413 | 66 | 19 s/8 | fbage=24 |
| `D13b_1a_lead_ns_lt_tp2` | V13D1Auth | 成立（穷尽） | 974760 | 64 | 18 s/8 | fbage=24 |
| `D13b_1a_lead_ns_lt_tp3` | V13D1Auth | 成立（穷尽） | 1782313 | 64 | 25 s/8 | fbage=24 |
| `D13b_1c_d2tgt_lag0` | V13D1Auth | 成立（穷尽） | 599044 | 91 | 12 s/8 |  |
| `D13b_1c_d2tgt_lag1` | V13D1Auth | 成立（穷尽） | 18756134 | 91 | 281 s/8 |  |
| `D13b_1c_d1tgt_d2cap` | V13D1Auth | 成立（穷尽） | 982758 | 63 | 18 s/8 | fbage=24 |
| `D13b_2_ep_strict_lt` | V13D1Auth | 成立（穷尽） | 10117780 | 98 | 183 s/8 | npd=4 dev=24 |
| `D13b_2_ep_ns_lt` | V13D1Auth | 成立（穷尽） | 13022311 | 96 | 140 s/16 | npd=4 dev=24 |
| `D13b_2_ep_ns_lt_p2` | V13D1Auth | 成立（穷尽） | 13022311 | 96 | 236 s/8 |  |
| `D13b_3a_d2_e7` | V13D1Auth | 成立（穷尽） | 54414 | 94 | 6 s/16 | npd=2 dev=24 |
| `D13b_3a_d2_e9` | V13D1Auth | 成立（穷尽） | 62405 | 94 | 6 s/16 | npd=4 dev=24 |
| `D13b_3a_d2_e79` | V13D1Auth | 成立（穷尽） | 2390386 | 95 | 61 s/8 | npd=4 dev=24 |
| `D13b_3a_d2_e789` | V13D1Auth | 成立（穷尽） | 6306959 | 79 | 94 s/16 | npd=4 dev=24 |
| `D13b_4b_heldwitness_cap129` | V13D1Auth | 成立（穷尽） | 1494159 | 94 | 25 s/8 | fbage=24 |
| `D13b_4b_forged_never_held` | V13D1Auth | 成立（穷尽） | 1494159 | 95 | 24 s/8 | fbage=24 |
| `D13b_4d_hold_forged_small_witok` | V13D1Auth | 成立（穷尽） | 1692549 | 126 | 26 s/8 | fbage=24 held=23 |
| `D13b_4d_hold_forged_small` | V13D1Auth | 成立（穷尽） | 17043448 | 96 | 176 s/8 | fbage=24 held=14 |
| `D13b_4d_hold_cell_text_lit` | V13D1Auth | 成立（穷尽） | 17043448 | 96 | 176 s/8 | fbage=24 held=14 |
| `D13b_4d_hold_stay_23d` | V13D1Auth | 违例 InvRecoverReach | 635758 | 62 | 11 s/8 | fbage=24 rec=25 held=2 |
| `D13b_4d_gap_held12` | V13D1Auth | 成立（穷尽） | 1879293 | 133 | 31 s/8 | fbage=24 held=24 |
| `D13bo_4d_hold_veto1` | V13D1Auth | 成立（穷尽） | 12683067 | 112 | 156 s/8 | fbage=25 held=30 |
| `D13b_5_xhead_mono` | V13D1Auth | 成立（穷尽） | 16579 | 91 | 4 s/16 | rec=23 hage=2 |
| `D13b_5_xhead_veto1_lat0_mono` | V13D1Auth | 违例 PB23 | 384212 | 64 | 8 s/16 | rec=26 hage=5 |
| `D13b_5_xhead_veto1_lat1_mono` | V13D1Auth | 违例 PB23 | 396671 | 67 | 9 s/16 | rec=27 hage=6 |
| `D13b_5_xhead_veto2_lat0_mono` | V13D1Auth | 违例 PB23 | 824935 | 62 | 13 s/8 | rec=29 hage=8 |
| `D13b_5_xhead_veto2_lat1_mono` | V13D1Auth | 违例 PB23 | 1017824 | 62 | 15 s/8 | rec=31 hage=8 |
| `D13b_5_xhead_veto3_lat0_mono` | V13D1Auth | 违例 PB23 | 1235212 | 62 | 12 s/16 | rec=32 hage=8 |
| `D13b_5_xhead_veto3_lat1_mono` | V13D1Auth | 违例 PB23 | 1466825 | 61 | 20 s/8 | rec=35 hage=8 |
| `D13b_5_xhead_fallback` | V13D1Auth | 成立（穷尽） | 275155 | 96 | 9 s/16 | fbage=24 rec=23 |
| `D13b_5_fallback_pc1f` | V13D1Auth | 成立（穷尽） | 292483 | 96 | 12 s/8 | fbage=24 |
| `D13b_5_fallback_reach` | V13D1Auth | 违例 InvRecoverReachHeld | 136741 | 82 | 6 s/8 | fbage=24 rec=23 held=3 |
| `D13b_5_stay_e79` | V13D1Auth | 成立（穷尽） | 4949453 | 81 | 60 s/8 | fbage=24 rec=23 |
| `D13b_5_stay_e7` | V13D1Auth | 违例 PB23 | 512313 | 62 | 9 s/16 | fbage=24 rec=23 |
| `D13b_5a_latest_e5_1` | V13D1Auth | 成立（穷尽） | 22805431 | 98 | 302 s/8 | fbage=24 |
| `D13b_5a_latest_e5_26` | V13D1Auth | 成立（穷尽） | 31379984 | 100 | 239 s/16 | fbage=24 |
| `D13b_5b_plat1` | V13D1Auth | 违例 PB24 | 1062527 | 61 | 15 s/8 | fbage=24 rec=24 |
| `D13bo_5a_oldfinal_nosigkeep` | V13D1Auth | 成立（穷尽） | 514115 | 95 | 13 s/8 | fbage=24 |
| `D13bo_5b_plat1_23` | V13D1Auth | 违例 PB23 | 44486 | 40 | 5 s/8 |  |
| `D13bb_6_ovh_cap` | V13D1Auth | 成立（穷尽） | 5113069 | 97 | 61 s/8 | ovhc=50 fbage=24 ovha=25 ovh=50 |
| `D13bb_6_ovh_nocoop` | V13D1Auth | 成立（穷尽） | 5517732 | 97 | 66 s/8 | ovhc=50 fbage=24 ovha=25 ovh=50 |
| `D13bb_6_ovh_coop` | V13D1Auth | 成立（穷尽） | 3531 | 98 | 2 s/8 | ovhc=8 |
| `D13bb_6_regout_window` | V13D1Auth | 成立（穷尽） | 244282 | 83 | 9 s/16 |  |
| `D13bb_6_ovh_grad_cap` | V13D1Auth | 成立（穷尽） | 62275043 | 97 | 413 s/16 | ovhc=50 fbage=24 ovha=25 ovh=50 |
| `D13b_7_cos` | V13D1Auth | 成立（穷尽） | 15658681 | 84 | 168 s/8 |  |
| `D13bo_7_approve_old_reachable` | V13D1Auth | 违例 ProbeApproveOld | 5101 | 28 | 4 s/16 |  |
| `D13b_8_d2_pii_pi` | V13D1Auth | 成立（穷尽） | 41437 | 87 | 6 s/16 | npd=2 dev=24 |
| `D13b_9_nostop_t63` | V13D1Auth | 成立（穷尽） | 9811679 | 75 | 189 s/8 | npd=2 dev=24 |
| `D13bb_13_d212_d2closed_d2cap` | V13D1Auth | 成立（穷尽） | 12880 | 57 | 4 s/16 | fbage=24 |
| `D13bb_13_d212_d2open_d2cap` | V13D1Auth | 成立（穷尽） | 163780 | 75 | 8 s/16 |  |
| `D13bb_13_d212_honest_d2` | V13D1Auth | 成立（穷尽） | 5233428 | 81 | 36 s/16 | fbage=24 |
| `D13bb_7_cap129_small_stay` | V13D1Auth | 成立（穷尽） | 847677 | 95 | 15 s/8 | fbage=24 rec=23 |
| `D13bb_4_heldwitness_cap129` | V13D1Auth | 成立（穷尽） | 866101 | 95 | 16 s/8 | fbage=24 |
| `D13bb_9_cell_ownrec` | V13D1Auth | 违例 InvRecoverReach | 663465 | 62 | 11 s/8 | fbage=24 |
| `D13bb_9_cell_ownrec_cap` | V13D1Auth | 违例 InvRecoverReach | 685433 | 61 | 11 s/8 | fbage=24 |
| `D13bb_a_1_stay_e79` | V13D1Auth | 成立（穷尽） | 5657057 | 81 | 65 s/8 | fbage=24 rec=25 |
| `D13bba_11b_d2closed_d2cap` | V13D1Auth | 成立（穷尽） | 5763255 | 58 | 69 s/8 | fbage=25 |
| `D13bba_11b_d2open_nofoundation` | V13D1Auth | 成立（穷尽） | 1887339 | 56 | 17 s/16 |  |
| `D13bba_11_d2closed_twodomain` | V13D1Auth | 成立（穷尽） | 18730064 | 96 | 193 s/8 | fbage=24 |
| `D13bba_12_h28_e35_a` | V13D1Auth | 成立（穷尽） | 3026144 | 82 | 25 s/16 | fbage=24 |
| `D13bba_12_h28_e56_cap` | V13D1Auth | 成立（穷尽） | 939063 | 82 | 14 s/16 | fbage=24 |
| `D13bba_12_h35_e35_b` | V13D1Auth | 成立（穷尽） | 303977 | 80 | 9 s/16 | fbage=24 |
| `D13bba_12_h35_e35_grad_cap` | V13D1Auth | 成立（穷尽） | 11762455 | 82 | 79 s/16 | fbage=24 |
| `D13bba_12_h42_e35_a` | V13D1Auth | 成立（穷尽） | 672940 | 80 | 13 s/8 | fbage=24 |
| `D13bba_13_cap` | V13D1Auth | 违例 InvRecoverReach | 663342 | 62 | 11 s/8 | fbage=24 rec=25 |
| `D13bba_13_coop_fast` | V13D1Auth | 成立（穷尽） | 5298 | 98 | 3 s/8 |  |
| `D13bba_13_exit` | V13D1Auth | 成立（穷尽） | 606051 | 95 | 14 s/8 | fbage=24 rec=23 |
| `D13bba_13_regbug_d2honest` | V13D1Auth | 违例 InvRecoverReach | 658101 | 63 | 11 s/8 | fbage=24 |
| `D13bba_13_text` | V13D1Auth | 违例 InvRecoverReach | 665590 | 64 | 12 s/8 | fbage=24 rec=25 |
| `D13bba_1_stay` | V13D1Auth | 违例 InvRecoverReach | 677274 | 64 | 9 s/16 | fbage=24 rec=25 |
| `D13bba_1_stay_witok` | V13D1Auth | 成立（穷尽） | 1530962 | 126 | 18 s/16 | fbage=24 rec=23 |
| `D13bba_2_forged129_sunset` | V13D1Auth | 成立（穷尽） | 145405 | 95 | 8 s/8 | fbage=24 |
| `D13bba_3_forgedboot_sunh` | V13D1Auth | 成立（穷尽） | 3135477 | 96 | 40 s/8 | ovhc=44 fbage=24 ovh=44 |
| `D13bba_6_cell_mono` | V13D1Auth | 违例 InvRecoverReach | 107599 | 64 | 5 s/16 | rec=25 |
| `D13bba_6_cell_text` | V13D1Auth | 违例 InvRecoverReach | 677162 | 64 | 9 s/16 | fbage=24 rec=25 |
| `D13bba_6_cell_witok` | V13D1Auth | 成立（穷尽） | 1530962 | 126 | 17 s/16 | fbage=24 rec=23 |
| `D13w_5_xhead_mono` | V13D1Auth | 成立（穷尽） | 16579 | 91 | 5 s/16 | rec=23 hage=2 |
| `D13w_5_xhead_veto1_lat0_mono` | V13D1Auth | 成立（穷尽） | 120437 | 107 | 7 s/8 | rec=26 hage=5 |
| `D13w_5_xhead_veto1_lat1_mono` | V13D1Auth | 成立（穷尽） | 121325 | 108 | 7 s/8 | rec=27 hage=6 |
| `D13w_5_xhead_veto2_lat0_mono` | V13D1Auth | 成立（穷尽） | 302655 | 109 | 11 s/8 | rec=29 hage=8 |
| `D13w_5_xhead_veto2_lat1_mono` | V13D1Auth | 成立（穷尽） | 374344 | 110 | 11 s/8 | rec=31 hage=8 |
| `D13w_5_xhead_veto3_lat0_mono` | V13D1Auth | 成立（穷尽） | 491635 | 111 | 12 s/8 | rec=32 hage=8 |
| `D13w_5_xhead_veto3_lat1_mono` | V13D1Auth | 成立（穷尽） | 627718 | 112 | 15 s/8 | rec=35 hage=8 |
| `D13w_5b_plat1` | V13D1Auth | 成立（穷尽） | 474537 | 94 | 13 s/8 | fbage=24 rec=24 |
| `D13w_4d_hold_stay_23d` | V13D1Auth | 成立（穷尽） | 275155 | 96 | 9 s/8 | fbage=24 rec=23 held=14 |
| `D13w_5_stay_e7` | V13D1Auth | 成立（穷尽） | 275155 | 96 | 11 s/8 | fbage=24 rec=23 |
| `D13b_8b_pii_then_piii` | V13D1Auth | 成立（穷尽） | 91021163 | 91 | 1424 s/8 | fbage=24 npd=2 dev=24 |
| `D13b_9_stop_t63` | V13D1Auth | 成立（穷尽） | 55826587 | 76 | 912 s/8 | npd=2 dev=24 |
| `D13_1b_ns_lt_e79` | V13D1Auth | **有界**（未跑完，无违例） | 48389054 | 51(progress) | 902 s/8 | npd=4 dev=24 |
| `D13_1b_ns_lt_e789` | V13D1Auth | **有界**（未跑完，无违例） | 52258229 | 44(progress) | 902 s/8 | npd=2 dev=24 |
| `C13o_cap5_all` | V12VetoCap | 违例 InvCap | 48463069 | 34 | 205 s/8 | cells=5 |
| `V13_3b_spring_capto28_e79` | V13D1Auth | **有界**（未跑完，无违例） | 56842007 | 72(progress) | 901 s/8 | devtot=50 |
| `V13_9_stop_fn_t63` | V13D1Auth | 成立（穷尽） | 4560967 | 73 | 75 s/8 | fbage=24 dev=24 |
| `V13_1c_d1cap_lag3_e9` | V13D1Auth | **有界**（未跑完，无违例） | 31175000 | 43(progress) | 901 s/8 | dev=24 |

`results.log` 的 `NOTE` 行（放宽运行、清单起止、脚本改动）：

- `21:31:28 NOTE list 01_smoke.sh started`
- `21:36:27 NOTE list 01_smoke.sh finished`
- `21:37:27 NOTE list 10_regress_a.sh started`
- `21:40:59 NOTE CoreV13D1Auth.tla regenerated (Mode nd_lit added: second reading of matured-read-usable; neutral unless Mode has nd_lit); runs before this line used CoreV13D1Auth.before_ndlit.tla`
- `21:58:11 NOTE CoreV13D1Auth.tla regenerated (five new guards written as boolean values, (...) = TRUE: TLC explored every true disjunct of a guard as its own branch - 2.8 x generated states in D13f_1_pgen_isolated; no change of the transition relation); runs before this line used CoreV13D1Auth.before_guardvalue.tla / before_ndlit.tla`
- `22:11:17 NOTE queue trimmed before they ran: 86_11_regress_a_big (two large V13 = {} pairs; the D12f_* set and 16 further pairs stay in lists 10 / 12) and two of the four large V13 = ALL replays (D12_3b_spring_capto28_iso, D12o_5_xhead_veto3_lat1_mono_ns) - wall-clock budget of the round`
- `23:08:37 NOTE list 10_regress_a.sh finished`
- `23:08:37 NOTE list 11_view_validate.sh started`
- `23:08:37 NOTE relaxed run V13_v1a_count: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 9.91)`
- `23:08:47 NOTE relaxed run V13_v1a_full: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.26)`
- `23:19:47 NOTE relaxed run V13_v1a_view: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 3.90)`
- `23:21:10 NOTE vw.py V13_v1a_full V13_v1a_view: full run: 383937 states, 44768 projections; view run: 44768 states, 44768 projections; projections equal: True; only in full 0, only in view 0`
- `23:22:01 NOTE relaxed run V13_v1b_count: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 3.61)`
- `23:22:26 NOTE V13_v1b: full graph has 1877373 states, no dump comparison`
- `23:22:26 NOTE relaxed run V13_v1c_count: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 8.12)`
- `23:23:59 NOTE V13_v1c: full graph has 8727914 states, no dump comparison`
- `23:29:29 NOTE relaxed run V13_v1d_view: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 5.53)`
- `23:30:09 NOTE vw.py V13_v1d_full V13_v1d_view: full run: 204766 states, 23267 projections; view run: 23267 states, 23267 projections; projections equal: True; only in full 0, only in view 0`
- `23:30:36 NOTE relaxed run V13_v1e_count: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 4.46)`
- `23:30:40 NOTE relaxed run V13_v1e_full: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 4.46)`
- `23:30:50 NOTE relaxed run V13_v1e_view: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 4.61)`
- `23:30:59 NOTE vw.py V13_v1e_full V13_v1e_view: full run: 4810 states, 4532 projections; view run: 4735 states, 4735 projections; projections equal: False; only in full 7, only in view 210`
- `23:31:00 NOTE relaxed run V13_v2_e79_mono_t63: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 4.66)`
- `23:31:27 NOTE relaxed run V13n_v3_devb23: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 9.48)`
- `23:31:34 NOTE relaxed run V13n_v3_pep1: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.24)`
- `23:31:36 NOTE relaxed run V13n_v3_le: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.24)`
- `23:31:38 NOTE relaxed run V13n_v3_pgen_all: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 9.74)`
- `23:31:41 NOTE relaxed run V13n_v3_pgen_all_devreach: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 9.74)`
- `23:32:56 NOTE list 11_view_validate.sh finished`
- `23:32:56 NOTE list 11b_view_validate2.sh started`
- `23:33:17 NOTE relaxed run V13_v1f_view: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.31)`
- `23:33:23 NOTE vw.py V13_v1f_full V13_v1f_view: full run: 10181 states, 1825 projections; view run: 1825 states, 1825 projections; projections equal: True; only in full 0, only in view 0`
- `23:33:24 NOTE relaxed run V13_v1g_count: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.81)`
- `23:33:28 NOTE relaxed run V13_v1g_full: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.55)`
- `23:33:46 NOTE relaxed run V13_v1g_view: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 9.56)`
- `23:33:52 NOTE vw.py V13_v1g_full V13_v1g_view: full run: 8420 states, 1720 projections; view run: 1720 states, 1720 projections; projections equal: True; only in full 0, only in view 0`
- `23:33:53 NOTE relaxed run V13_v1h_count: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 8.95)`
- `23:41:58 NOTE V13_v1h_count stopped by PID (LagX = 3 at 30 days is 4.6e7+ states, far too large for a dump comparison); V13_v1h / v1i dump runs put on .skip; the LagX validation is redone at a smaller size in list 11c`
- `23:42:00 NOTE deferred V13_v1h_full (.skip)`
- `23:42:00 NOTE deferred V13_v1h_view (.skip)`
- `23:42:00 NOTE vw.py V13_v1h_full V13_v1h_view:`
- `23:42:00 NOTE deferred V13_v1i_count (.skip)`
- `23:42:00 NOTE V13_v1i: full graph has ? states, no dump comparison`
- `23:42:00 NOTE list 11b_view_validate2.sh finished`
- `23:42:00 NOTE list 12_regress_a_redo.sh started`
- `23:57:16 NOTE list 12_regress_a_redo.sh finished`
- `23:57:16 NOTE list 12z_11c_view_validate3.sh started`
- `23:59:07 NOTE relaxed run V13_v1j_view: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 5.92)`
- `23:59:21 NOTE vw.py V13_v1j_full V13_v1j_view: full run: 58855 states, 9575 projections; view run: 9575 states, 9575 projections; projections equal: True; only in full 0, only in view 0`
- `23:59:30 NOTE relaxed run V13_v1k_count: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 7.40)`
- `23:59:37 NOTE relaxed run V13_v1k_full: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 9.10)`
- `00:00:20 NOTE relaxed run V13_v1k_view: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 7.75)`
- `00:00:34 NOTE vw.py V13_v1k_full V13_v1k_view: full run: 31096 states, 7288 projections; view run: 7288 states, 7288 projections; projections equal: True; only in full 0, only in view 0`
- `00:00:39 NOTE relaxed run V13_v1l_count: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 7.02)`
- `00:00:46 NOTE relaxed run V13_v1l_full: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 8.62)`
- `00:01:57 NOTE relaxed run V13_v1l_view: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 6.86)`
- `00:02:15 NOTE vw.py V13_v1l_full V13_v1l_view: full run: 52775 states, 9831 projections; view run: 9831 states, 9831 projections; projections equal: True; only in full 0, only in view 0`
- `00:02:22 NOTE list 12z_11c_view_validate3.sh finished`
- `00:02:22 NOTE list 13a_8v_a79t63.sh started`
- `00:02:22 NOTE relaxed run V13_1b_ns_lt_e79_t63: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 6.40)`
- `00:05:14 NOTE list 13a_8v_a79t63.sh finished`
- `00:05:14 NOTE list 13b_8v_a789t63.sh started`
- `00:42:17 NOTE list 13b_8v_a789t63.sh finished`
- `00:42:17 NOTE list 13c_8v_b56.sh started`
- `00:42:18 NOTE relaxed run V13_1b_e789_mono_t56: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.47)`
- `00:44:15 NOTE list 13c_8v_b56.sh finished`
- `00:44:15 NOTE list 13d_8v_a79.sh started`
- `00:45:17 NOTE raw (no VIEW) long runs cut back before they ran: D13_1b_ns_lt_e79 / _e789 keep one attempt of 1 800 s each (the VIEW runs of the same configurations are the exhaustive ones); raw b56, c3, b49, a79t49 dropped (VIEW counterparts run instead)`
- `00:58:42 NOTE list 13d_8v_a79.sh finished`
- `00:58:42 NOTE list 13f_8v_b70.sh started`
- `01:06:16 NOTE list 13f_8v_b70.sh finished`
- `01:06:16 NOTE list 13g_8v_c1.sh started`
- `01:13:59 NOTE list 13g_8v_c1.sh finished`
- `01:13:59 NOTE list 20_c1_2_nodisp.sh started`
- `01:24:37 NOTE list 20_c1_2_nodisp.sh finished`
- `01:24:37 NOTE list 22_c1_2_r12l4.sh started`
- `02:05:44 NOTE relaxed run D13_2_l4_on_adv: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.99)`
- `02:32:01 NOTE deferred D13o_2_nox_adv_e79_track (.skip)`
- `02:32:01 NOTE deferred D13o_2_nox_atomic_e79_track (.skip)`
- `02:34:58 NOTE list 22_c1_2_r12l4.sh finished`
- `02:34:58 NOTE list 23_c1_2_ndlit.sh started`
- `02:54:33 NOTE raw long runs b70 / e3b / e9 dropped before they ran (VIEW runs of the same configurations: 13f done, 66b / 66c queued); VIEW lag3 run limited to 2 400 s`
- `03:37:04 NOTE list 23_c1_2_ndlit.sh finished`
- `03:37:04 NOTE list 24_c1_2_cand_nodisp2.sh started`
- `03:57:10 NOTE list 24: seven full-graph runs with届长 {7, 9} put on .skip (1e8+ states each); they run under the VIEW VWG in list 24b instead`
- `04:07:07 NOTE deferred D13c_2_l4_nd2_adv_e79 (.skip)`
- `04:08:55 NOTE deferred D13cn_2_l4_nd2_tight47 (.skip)`
- `04:08:55 NOTE deferred D13c_2_nox_nd2_adv_e79 (.skip)`
- `04:08:55 NOTE deferred D13c_2_l4_nd2_witbreak (.skip)`
- `04:08:55 NOTE deferred D13c_2_l4_nd2only_e79 (.skip)`
- `04:15:44 NOTE deferred D13x_2_gap_adv_e79_total (.skip)`
- `04:15:44 NOTE deferred D13c_2_gap_adv_e79_nd2 (.skip)`
- `04:15:44 NOTE list 24_c1_2_cand_nodisp2.sh finished`
- `04:15:44 NOTE list 24b_c1_2_cand_view.sh started`
- `04:43:39 NOTE list 24b: four runs put on .skip before they ran (budget): V13c_2_l4_nd2_e79_t140, V13c_2_l4_nd2only_e79, V13o_2_gap_adv_e79_track, V13c_2_l4_nd2_witbreak`
- `05:11:34 NOTE deferred V13c_2_l4_nd2_e79_t140 (.skip)`
- `05:38:55 NOTE deferred V13c_2_l4_nd2only_e79 (.skip)`
- `05:38:55 NOTE relaxed run V13c_2_nox_nd2_adv_e79: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.77)`
- `05:52:25 NOTE deferred V13o_2_gap_adv_e79_track (.skip)`
- `05:56:58 NOTE deferred V13c_2_l4_nd2_witbreak (.skip)`
- `05:56:58 NOTE list 24b_c1_2_cand_view.sh finished`
- `05:56:58 NOTE list 24c_26_gap_e79_dissect.sh started`
- `05:56:58 NOTE relaxed run V13x_2_gap_e79_text: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.08)`
- `06:02:23 NOTE relaxed run V13o_2_gap_e79_nofbfinal: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.88)`
- `06:19:03 NOTE list 24c_26_gap_e79_dissect.sh finished`
- `06:19:03 NOTE list 25_21_c1_2_nodisp_big.sh started`
- `07:00:08 NOTE relaxed run D13_2_pii_then_piii_gap: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.42)`
- `07:13:23 NOTE list 25_21_c1_2_nodisp_big.sh finished`
- `07:13:23 NOTE list 27_misc.sh started`
- `07:14:56 NOTE list 27_misc.sh finished`
- `07:14:56 NOTE list 30_c1_3_fbfinal.sh started`
- `07:15:38 NOTE relaxed run D13_3_fb_on_pc1f: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.79)`
- `07:17:00 NOTE relaxed run D13_3_fb_on_stay_e7: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.62)`
- `07:28:08 NOTE list 30_c1_3_fbfinal.sh finished`
- `07:28:08 NOTE list 30b_32_c1_3_fbfinal_ns.sh started`
- `07:32:42 NOTE list 30b_32_c1_3_fbfinal_ns.sh finished`
- `07:32:42 NOTE list 31_c1_4_e5.sh started`
- `07:43:38 NOTE relaxed run D13o_4_e5_3_v12text: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.79)`
- `08:08:52 NOTE raw D13_1b_ns_lt_e79 / _e789 attempts limited to 900 s each (budget; the VIEW runs are the exhaustive ones)`
- `08:18:17 NOTE list 31_c1_4_e5.sh finished`
- `08:18:17 NOTE list 31b_33_c1_4_e5_more.sh started`
- `08:29:30 NOTE list 31b_33_c1_4_e5_more.sh finished`
- `08:29:30 NOTE list 40_c1_5_bkey.sh started`
- `08:31:09 NOTE relaxed run B13r_eq12_ue53_d2_n7: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.00)`
- `08:31:17 NOTE relaxed run B13n_blocks_fast: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.51)`
- `08:31:21 NOTE relaxed run B13n_blocks_fast_i15: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.27)`
- `08:31:30 NOTE relaxed run B13n_time_lead11: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.41)`
- `08:31:34 NOTE relaxed run B13n_and_d2: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.97)`
- `08:31:39 NOTE relaxed run B13o_and_fast_lead2: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.50)`
- `08:31:43 NOTE relaxed run B13n_bykey: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.50)`
- `08:31:49 NOTE relaxed run B13n_bykey_i15: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.86)`
- `09:13:21 NOTE list 40_c1_5_bkey.sh finished`
- `09:13:21 NOTE list 41_c1_5_bkey_more.sh started`
- `09:14:04 NOTE list 41_c1_5_bkey_more.sh finished`
- `09:14:04 NOTE list 45_c2_10_bkey_review.sh started`
- `09:16:07 NOTE bk13.sh replaced (atomic; not in use at that moment): symmetry over a subset of the seats via a constant SymS; the five B13_m_* runs of list 40 failed on a quoting error of the list (ConfigFileException, no result) and are redone in list 42`
- `09:48:33 NOTE list 45_c2_10_bkey_review.sh finished`
- `09:48:33 NOTE list 45b_42_c1_5_bkey_m.sh started`
- `09:54:41 NOTE relaxed run B13_m_d1only_crv: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.89)`
- `10:05:08 NOTE list 45b_42_c1_5_bkey_m.sh finished`
- `10:05:08 NOTE list 60_item6_controls.sh started`
- `10:07:01 NOTE list 60: the D2-16 runs without ELEN = {7, 9} are vacuous (a boundary block cannot lag when the real epoch is exactly CRV_EPOCH_MIN); the ones not yet run are put on .skip; redone in list 61 (which removes its own names from .skip first)`
- `10:26:11 NOTE deferred D13_6_ts_on_exec_t63 (.skip)`
- `10:26:11 NOTE deferred D13x_6_ts_on_dev (.skip)`
- `10:26:11 NOTE deferred D13x_6_ts_on_prop (.skip)`
- `10:26:11 NOTE deferred D13c_6_ts_on_rotmono_t49 (.skip)`
- `10:26:47 NOTE list 60: three full-graph c14 runs put on .skip before they ran (届长 {7, 9}, horizon 126); two of them run under the VIEW VWG in list 62`
- `10:46:13 NOTE deferred D13c_6_ts_on_rotmono_t63 (.skip)`
- `10:46:13 NOTE deferred D13c_6_rotmono_tsoff (.skip)`
- `10:48:24 NOTE deferred D13x_6_d1tgt_ts_on_dev (.skip)`
- `10:48:24 NOTE deferred D13_6_d1tgt_ts_on_exec (.skip)`
- `10:48:24 NOTE deferred D13c_6_d1tgt_rotmono (.skip)`
- `10:48:27 NOTE deferred D13n_6_c14_off_track (.skip)`
- `10:48:27 NOTE deferred D13_6_c14_on (.skip)`
- `10:48:55 NOTE deferred D13_6_c14_on_witbreak (.skip)`
- `10:56:47 NOTE list 60_item6_controls.sh finished`
- `10:56:47 NOTE list 60b_61_d216_redo.sh started`
- `11:05:34 NOTE VIEW long runs: limits set to 1 800 s (e3b, e9) and 1 200 s (lag3) before they ran (budget)`
- `11:16:58 NOTE D13_6_ts_on_exec_e9_t63 stopped by PID (full graph too large; VIEW run in list 63 instead)`
- `11:17:03 NOTE D13_6_ts_on_exec_e79_t56 stopped by PID (full graph too large; VIEW run in list 63 instead)`
- `11:17:13 NOTE D13c_6_ts_on_rotmono_e9_t63 stopped by PID (full graph too large; VIEW run in list 63 instead)`
- `11:17:18 NOTE D13c_6_ts_on_rotmono_e79_t56 stopped by PID (full graph too large; VIEW run in list 63 instead)`
- `11:37:21 NOTE relaxed run D13x_6_d1tgt_ts_on_dev: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.39)`
- `11:37:27 NOTE relaxed run D13_6_d1tgt_ts_on_exec: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 9.87)`
- `11:45:20 NOTE D13_6_d1tgt_ts_on_exec stopped by PID (full graph too large for the remaining budget)`
- `11:45:25 NOTE D13c_6_d1tgt_rotmono stopped by PID (full graph too large for the remaining budget)`
- `11:45:27 NOTE list 60b_61_d216_redo.sh finished`
- `11:45:27 NOTE list 60c_62_c14_view.sh started`
- `12:11:28 NOTE V13n_6_c14_off_track stopped by PID (measurement of the c14-off mutation only; budget)`
- `12:11:30 NOTE list 60c_62_c14_view.sh finished`
- `12:11:30 NOTE list 60d_63_d216_view.sh started`
- `12:14:32 NOTE list 63: the two届长 {7, 9} VIEW runs put on .skip (the VIEW gains only 1.2 x in the D2-role configurations); exhaustive horizon-45 runs added as list 63b`
- `12:32:25 NOTE deferred V13_6_ts_on_exec_e79_t56 (.skip)`
- `12:32:25 NOTE relaxed run V13c_6_ts_on_rotmono_e9_t63: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.33)`
- `12:39:57 NOTE deferred V13c_6_ts_on_rotmono_e79_t56 (.skip)`
- `12:39:57 NOTE list 60d_63_d216_view.sh finished`
- `12:39:57 NOTE list 60d2_63b_d216_t45.sh started`
- `12:46:27 NOTE relaxed run D13x_6_ts_on_dev_e9_t45: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.93)`
- `12:46:30 NOTE list 60d2_63b_d216_t45.sh finished`
- `12:46:30 NOTE list 60e_64_d216_d1tgt_view.sh started`
- `12:46:30 NOTE relaxed run V13_6_d1tgt_ts_on_exec: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.93)`
- `12:53:27 NOTE V13_6_d1tgt_ts_on_exec stopped by PID and V13c_6_d1tgt_rotmono put on .skip (D1-target graphs are 1e8+ states even under the VIEW; budget). The D1-target result that stands: D13x_6_d1tgt_ts_on_dev`
- `12:53:29 NOTE deferred V13c_6_d1tgt_rotmono (.skip)`
- `12:53:29 NOTE list 60e_64_d216_d1tgt_view.sh finished`
- `12:53:29 NOTE list 65_c2_9_latch.sh started`
- `13:08:09 NOTE list 65_c2_9_latch.sh finished`
- `13:08:09 NOTE list 65b_c2_9_latch_theft.sh started`
- `13:08:09 NOTE relaxed run L13p_theft_stop_reachable: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.60)`
- `13:08:12 NOTE relaxed run L13o_theft_nostop_without_keys: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.07)`
- `13:08:16 NOTE relaxed run L13_theft_stop: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.07)`
- `13:08:41 NOTE list 65b_c2_9_latch_theft.sh finished`
- `13:08:41 NOTE list 66a_8v_a789.sh started`
- `13:14:50 NOTE V13_1b_ns_lt_e789 (limit 3 600 s, 8 workers) stopped by PID after 6 min and restarted at once as list 89 with a single-run limit of 5 400 s; run13.sh replaced atomically (TMOCAP)`
- `13:14:52 NOTE list 66a_8v_a789.sh finished`
- `13:14:52 NOTE list 66a2_89_view_a789_long.sh started`
- `13:14:52 NOTE relaxed limit for run V13_1b_ns_lt_e789: single-run limit 5400 s (above the 3 600 s of the appendix; asked for explicitly by the list)`
- `13:14:52 NOTE relaxed run V13_1b_ns_lt_e789: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 9.95)`
- `13:44:42 NOTE list 66a2_89_view_a789_long.sh finished`
- `13:44:42 NOTE list 70_50_neg_01.sh started`
- `13:48:38 NOTE VIEW runs e3b / e9 / lag3: limit 900 s each (budget)`
- `13:49:29 NOTE list 70_50_neg_01.sh finished`
- `13:49:29 NOTE list 71_50_neg_02.sh started`
- `13:55:05 NOTE relaxed run D13bban_6_nodisp_mono: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.86)`
- `13:55:48 NOTE relaxed run D13bbn_13_d2cap_rotate_d2open: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.45)`
- `13:55:51 NOTE relaxed run D13bbn_1_noxchk_deadsafe: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.45)`
- `13:56:34 NOTE list 71_50_neg_02.sh finished`
- `13:56:34 NOTE list 72_50_neg_03.sh started`
- `14:06:08 NOTE list 72_50_neg_03.sh finished`
- `14:06:08 NOTE list 73_50_neg_04.sh started`
- `14:11:11 NOTE list 73_50_neg_04.sh finished`
- `14:11:11 NOTE list 74_52_pos_01.sh started`
- `14:20:27 NOTE relaxed run D13b_2_ep_ns_lt: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.80)`
- `14:26:43 NOTE relaxed run D13b_3a_d2_e7: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.33)`
- `14:26:49 NOTE relaxed run D13b_3a_d2_e9: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.58)`
- `14:26:55 NOTE list 74_52_pos_01.sh finished`
- `14:26:55 NOTE list 75_52_pos_02.sh started`
- `14:27:56 NOTE relaxed run D13b_3a_d2_e789: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.66)`
- `14:39:55 NOTE relaxed run D13b_5_xhead_mono: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.52)`
- `14:39:59 NOTE list 75_52_pos_02.sh finished`
- `14:39:59 NOTE list 76_52_pos_03.sh started`
- `14:39:59 NOTE relaxed run D13b_5_xhead_veto1_lat0_mono: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 9.84)`
- `14:40:07 NOTE relaxed run D13b_5_xhead_veto1_lat1_mono: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.57)`
- `14:40:44 NOTE relaxed run D13b_5_xhead_veto3_lat0_mono: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.01)`
- `14:40:56 NOTE list 76_52_pos_03.sh finished`
- `14:40:56 NOTE list 77_52_pos_04.sh started`
- `14:41:16 NOTE relaxed run D13b_5_xhead_fallback: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.96)`
- `14:42:43 NOTE relaxed run D13b_5_stay_e7: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.55)`
- `14:47:54 NOTE list 77_52_pos_04.sh finished`
- `14:47:54 NOTE list 78_52_pos_05.sh started`
- `14:47:54 NOTE relaxed run D13b_5a_latest_e5_26: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.15)`
- `14:54:35 NOTE relaxed run D13bb_6_regout_window: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.72)`
- `14:54:44 NOTE list 78_52_pos_05.sh finished`
- `14:54:44 NOTE list 79_52_pos_06.sh started`
- `14:54:44 NOTE relaxed run D13bb_6_ovh_grad_cap: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.56)`
- `15:04:25 NOTE relaxed run D13bo_7_approve_old_reachable: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.41)`
- `15:04:29 NOTE relaxed run D13b_8_d2_pii_pi: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.89)`
- `15:07:44 NOTE relaxed run D13bb_13_d212_d2closed_d2cap: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.46)`
- `15:07:48 NOTE relaxed run D13bb_13_d212_d2open_d2cap: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 9.86)`
- `15:07:56 NOTE relaxed run D13bb_13_d212_honest_d2: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.88)`
- `15:09:03 NOTE list 79_52_pos_06.sh finished`
- `15:09:03 NOTE list 80_52_pos_07.sh started`
- `15:11:39 NOTE relaxed run D13bba_11b_d2open_nofoundation: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.16)`
- `15:15:09 NOTE relaxed run D13bba_12_h28_e35_a: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.01)`
- `15:15:34 NOTE relaxed run D13bba_12_h28_e56_cap: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.02)`
- `15:15:48 NOTE relaxed run D13bba_12_h35_e35_b: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.05)`
- `15:15:57 NOTE relaxed run D13bba_12_h35_e35_grad_cap: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.04)`
- `15:17:57 NOTE list 80_52_pos_07.sh finished`
- `15:17:57 NOTE list 81_52_pos_08.sh started`
- `15:18:20 NOTE relaxed run D13bba_1_stay: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.07)`
- `15:18:29 NOTE relaxed run D13bba_1_stay_witok: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.23)`
- `15:19:35 NOTE relaxed run D13bba_6_cell_mono: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.68)`
- `15:19:40 NOTE relaxed run D13bba_6_cell_text: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.15)`
- `15:19:50 NOTE relaxed run D13bba_6_cell_witok: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.07)`
- `15:20:07 NOTE list 81_52_pos_08.sh finished`
- `15:20:07 NOTE list 82_53_i64_table_witok.sh started`
- `15:20:07 NOTE relaxed run D13w_5_xhead_mono: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.55)`
- `15:21:48 NOTE list 82_53_i64_table_witok.sh finished`
- `15:21:48 NOTE list 87_58_posbig.sh started`
- `16:00:44 NOTE list 87_58_posbig.sh finished`
- `16:00:44 NOTE list 90_7x_a79.sh started`
- `16:15:46 NOTE list 90_7x_a79.sh finished`
- `16:15:46 NOTE list 91_7x_a789.sh started`
- `16:30:49 NOTE list 91_7x_a789.sh finished`
- `16:30:49 NOTE list 95_7x_ecap5.sh started`
- `16:34:14 NOTE list 95_7x_ecap5.sh finished`
- `16:34:14 NOTE list 96b_8v_e3b.sh started`
- `16:34:15 NOTE list 96b_8v_e3b.sh finished`
- `16:34:15 NOTE list 96c_8v_e9.sh started`
- `16:34:43 NOTE V13_3b_spring_capto28_e79 (list 88 e3b) failed to parse (quoting error of the list); redone as list 88b`
- `16:35:30 NOTE list 96c_8v_e9.sh finished`
- `16:35:30 NOTE list 96d_8v_c3.sh started`
- `16:50:32 NOTE list 96d_8v_c3.sh finished`
- `16:50:32 NOTE list 97_88b_view_e3b.sh started`
- `17:05:34 NOTE list 97_88b_view_e3b.sh finished`
- `17:06:34 NOTE queue stopped (queue/STOP)`

附录 C.5 数值复算（`stats13.py` / `stats13.out`）：

```
#59 v13 CRV_BIND_BOOT = 53 d = 763200 blocks; CRV_BIND_GEN = 35 d = 504000 blocks (x 14 400 blocks / d); U_G 43 d = 619200 blocks
#59 v13 strict inequalities, delta_max = total lead of the committed header time over the Ethereum clock:
     in-window small epoch (approve up to AGED_STOP_MAX)  51 d + delta_max < 53 d  <=>  delta_max < 2 d
     other D1 epochs (CRV_MAX_AGE)                        26 d + delta_max < 35 d  <=>  delta_max < 9 d
     D2 epochs (CRV_MAX_AGE)                              26 d + delta_max < 43 d  <=>  delta_max < 17 d
#59 v13 conjunction of block count and header time: released at real elapsed time T with BRATE x T >= 10 x B (blocks) and
     T + DRIFT >= B (header time; DRIFT = lead gained since the last roster); the contract then sees the age T - DELTA (DELTA = lead of the
     snapshot).  Blocks at nominal rate: T >= B, age >= B - DELTA: safe iff DELTA < B - limit, whatever DRIFT.  Header time only:
     T >= B - DRIFT: safe iff DELTA + DRIFT < B - limit.  Block count only at rate r: T >= B / r:
       rate x1.00: 53 d of blocks after 53.0 real days (limit 51: safe); 35 d of blocks after 35.0 real days (limit 26: safe)
       rate x1.05: 53 d of blocks after 50.5 real days (limit 51: NOT safe); 35 d of blocks after 33.3 real days (limit 26: safe)
       rate x1.10: 53 d of blocks after 48.2 real days (limit 51: NOT safe); 35 d of blocks after 31.8 real days (limit 26: safe)
       rate x1.40: 53 d of blocks after 37.9 real days (limit 51: NOT safe); 35 d of blocks after 25.0 real days (limit 26: NOT safe)
     block count alone fails for the 53 d branch as soon as blocks are more than 3.9 % fast (53 / 51), for the 35 d branch 34.6 % (35 / 26)
#60 v13 held D1 brake gap: P-iii expires <= s + 47 d, P-i proposed at age 47 (+1 granule), executes at 68 (+1); right to stop ends at 51: 17 d + 1 granule = 18 d
#60b v13 not held, P-iii proposed at chain age a and never written: expiry a + 51, P-i the next day (a + 52), executes a + 73; gap = a + 73 - 51 = a + 22: a <= 26 -> 48 d; a <= 47 -> 69 d
#62 v13 recovery t0 + 23 + k (3 + void latency): [(0, 0, 23), (1, 0, 26), (1, 1, 27), (2, 0, 29), (2, 1, 31), (3, 0, 32), (3, 1, 35)] (+1 granule under non-strict header time)
#65 N10-1 price: matured read failing while a P-i is pending: P-i proposed at chain age 27 (+1), lost at its readyAt (+21) at the latest, P-iii then + 21 (+ final 2): measured, see R11-4.2;
     one voided veto at ripeness (P-iii unwritable but in the cell until readyAt + 30): measured, see R11-4.2
```

---

## 第十二轮（v16）：ES-D11-CORE v16 的 TLA+ 复验

> 任务：T4 形式化验证第十二轮（V111 / TLA-12）· 2026-12-02 · 只写 `〈模型目录〉/v16/**` 与本 README 末尾的本节（追加前 1 237 773 字节的 SHA-256 `0d262752…4115` 在追加前后核对相同，见 `v16/README_before_round12.sha / .size`）；未改设计稿、未改仓库、未派子代理、未用台架。
> 对象：`〈内部文稿 es-d11-core-v16〉`（附录 C、D；§4.5.7 (c)；§4.11 说明 23 / 24 / 25 订正；§9.2 D2-5 v14、D2-14 v14 / v16、D2-15 v14、D2-16 v14；§10.4 v16；§5.7 I-64 / I-74 / I-75 / I-79 / I-80 v14），变更表 `…-v16-changelog.md`，交接 `docs/交接班/2026-11-29-续作交接.md` §1.99、§1.114、§1.116（含知-105 (a)(b) 主会话代定）；特性 253 取 `.claude/features/f-253.md`。
> 全部数字取自 `v16/results.log` 与 `v16/runs/<名称>/tlc.log`；反例在 `v16/traces/`；全部运行一览在 R12-7。前十一轮各节原样保留。运行条件：**只在源机器、整轮一条串行队列、任一时刻一个 TLC JVM**；常规 8 线程、堆 6 GiB + 堆外 6 GiB，源机器无重编译时放宽到 16 线程（逐次记 `NOTE`）；单次上限 120–2 400 s；操作记录与偏离见 R12-6。

### R12-0 结论

**C.1 冻结前必须项（8 项，阻“CRV 文本安全论证所引节点规则前提已机检”）**

| # | 项 | 状态 | 说明 |
|---|---|---|---|
| 1 | v14 节点规则合跑 | **闭合（前提：P-i 当日有人提，N12-3）** | `V13 ∧ V14` 全开：无被俘获域时刹车缺口 **18 天**（恒 7 天全图、{7, 9} 至第 105 天穷尽，先签后交两档同）；R12-L4 **48 天**（{7, 9} 至第 126 天穷尽，四档）；`InvFbNotPastHead ∧ PC1 ∧ PC1f`、I-64 v14 表（23 / 26 / 27 / 29 / 31 / 32 / 35 天）成立。负控：去 `nodisp2` ⇒ 21 天 / `PGap48` 违例；去 `fbwait` ⇒ 停证后回落支不可达；去 `tseff` 与 `rotmono` **两条** ⇒ `InvNoFalseDev` 违例（单去一条不违例，O12-1）。合跑的状态数与第十一轮候选单跑逐值相同（O12-2）。执行联署迟到 ≥ 2 天一支在 {7, 9} 下是 **48 天**，不是 46 天（O12-3） |
| 2 | `nodisp2` 单独是否足够 | **闭合：足够** | 去原 (d) 后十条全部成立，状态数与两条并存时逐值相同（含 TLA-11 未跑的 `…_l4_nd2only_e79`：8 007 万，48 天）。(d) 可删可留，由主会话定（O12-4） |
| 3 | `nodisp2` 在见证链可断档 | **闭合（量出）：宽界 ≤ 44 天成立——恒 7 天届长下 P-i 当天提时 38 天，届长 {7, 9} 下 44 天** | {7, 9}：至第 70 天穷尽（1.28 亿，`PB44` 成立、量出 44 天），至第 84 天有界（1.50 亿，同为 44 天）——“38 天”只是恒 7 天届长的数（O12-9）。R12-L4 + 见证链断：恒 7 天至第 126 天穷尽（6 193 万），`InvPiNotDisplaced` 成立；{7, 9} 有界。P-i 不保证有人提时恢复无界（前提，不是规则的界） |
| 4 | R13-L3 第三支 | **闭合（量出）** | 自 Working 再次到 129 起 **24 天**（非严格块头时间；严格档 23 天），与不经这一支的恢复相同；{7, 9} 至第 140 天穷尽（5 297 万）；≤ 23 天违例。披露值以此为准 |
| 5 | `rotmono`（v16 起点）与包络在诚实 D1 / D2 目标链 | **闭合，带一处有界** | 三条 `InvNoFalse*`：目标 D1 链届长 9 至第 42 天穷尽（5 097 万——TLA-11 未跑的那条）；目标 D2 链届长 9 至第 63 天穷尽（2 498 万）、全图 45 天穷尽；**届长 {7, 9} 至第 56 天有界**（1.48 亿未完，无违例；相邻：{7, 9} 至第 42 天穷尽 1 902 万；{7, 9} 至第 56 天、至多一个回退块 有界；目标 D1 链 {7, 9} 至多一个回退块 有界）。相等时间戳不被拒（`InvRmIdle` 成立）；严格写法的负控查出 |
| 5a | `rotmono` × 单调包络合跑 | **闭合；带出 N12-1** | 安全面成立。活性正控：锚登记照常时回退块后的那次轮换推迟**恰 `SPLAG` 天**（起点检查点的登记时延），不超龄；负控（起点永不前移）查出（连续被拒 18 天后超龄、此后永久受阻）。锚登记同时停证：停证期间不轮换；停证长于离超龄的余量则超龄，恢复 = 超龄日 + 21 天且须锚登记已恢复。**只留 `tseff` 时三条 `InvNoFalse*` 同样穷尽成立**；`rotmono` 给纯签名轮换新添了对锚登记的依赖（N12-1） |
| 6 | D2-15 v14 两片 B 模型 | **闭合；带出 N12-2** | 两片口径下 `InvI15 ∧ InvI16 ∧ InvI79` 成立（承重的是处理片的两只钟）；负控“单片式直接跨片相减”“停机剔除即放行”与“`H_last` 取首次入届”“无粘性”全部查出。量出：已解绑席不计时作废不可达的届龄——一般支非最新届 35–37 天、窗内小届 53–58 天、**一般支最新届且链超龄 35–58 天**（文稿只写了 35–37，N12-2） |
| 7 | ν（S10；v15 P-i 抢提与预置否决；v16 CRV-NODE-17 / 18） | **闭合** | `InvNoStaleApproval`、`InvPiBumpOnce`、`InvPiNotVetoable`、`InvNearNotExec` 成立；P-i 抢提每段多出的时延 = 一次重收集；预置否决不比事后否决强。五条负控（无 ν、P-i 不加 ν、执行联署取 `opNonce`、否决也拒签、不重读）全部查出 |

**C.2（阻相应部件上线，不阻 CRV 冻结）与 C.5**

| # | 项 | 状态 |
|---|---|---|
| 8 | 移交 ES-D4 项 | **未跑**（待 ES-D4 定稿） |
| 9 | B18 / B21 第二人复核的四处缺口 | **未做** |
| 10 | 入金待审查（含伪造来源负控、知-105 (a)(b)） | **闭合（小模型）**：v16 规则 + (a)(b) 下七条不变量穷尽成立；他址合约事件、被换下的前任事件都被拒（去掉来源核对 ⇒ 违例）；v16 字面不带 (a) ⇒ 伪造铸造经强制扣减外溢到收方（违例）、不带 (b) ⇒ 换锚登记后仍被旧的偏大事实解锁（违例）——(a)(b) 代定各自关掉对应反例；十条变异全部查出（R12-4.8） |
| 11 | TLA-11 有界项扩大 | **未跑**（预算；清单已备，R12-6） |
| 12 | 两条大回归对与两条大的全开重放 | **跑了**：两条回归对（`V13 = V14 = {}`）与第十轮逐值相同（9 463 万、1.60 亿）；全开重放 `…spring_capto28_iso` 成立（6 329 万）；`…xhead_veto3_lat1_mono_ns` **违例**——该配置里没有人提 P-i，`nodisp2` 下恢复因此停住（**N12-3**）；补上“P-i 当天提”后成立（R12-4.10） |
| C.5 | 观察项 | 特性 253：建了抽象——253 开时回退块不可定块、停摆轮数 = 取回时延，无来源则不出块；与 `rotmono` 的叠加为零（R12-4.9）。频率 / 平均值类各项 N/A |

**即：C.1 八项里，第 1、2、3、4、5a、6、7 项闭合；第 5 项闭合而届长 {7, 9} 的长时域几条有界（有穷尽的相邻配置：届长 9 至第 42 / 63 天、{7, 9} 至第 42 天）；第 3 项的 {7, 9} 档穷尽到第 70 天，更长时域与 R12-L4 的 {7, 9} 档有界。按附录 D 第 1 项的口径（“正控穷尽或写明有界且有穷尽的相邻配置，负控全部查出”），TLA 一侧对冻结 CRV 字节没有阻断项；本轮没有发现须改合约字节之处。但 **N12-3** 是 CRV 文本安全 / 活性论证所引节点规则的一处缺口——第 1–4 项的数（18 / 23–24 / 38–44 / 48 天）都以“链超龄且成熟读口可用时 P-i 当日有人提”为前提（模型开关 `PiUrg`），而文稿没有一条规则规定由谁提；属附录 D 第 6、10 项（部署前须满足）的范围，须主会话定口径后补进 CRV-NODE-13 / GBC-29（一句节点规则，不动字节）。N12-1、N12-2 在节点规则 / 披露上；另有九条观察。**

**无盗取、多付、改去向类问题。新增：N12-3（中）、N12-1（低–中）、N12-2（低）与观察 O12-1…O12-9（R12-5）。**

### R12-1 文件清单（`v16/`）

| 文件 | 内容 |
|---|---|
| `CoreV16D1Auth.tla`（`mkd1v16.py` 由 `../v13/CoreV13D1Auth.tla` 逐处替换生成，每处断言恰好命中一次） | **CRV 链模型的 v16 版**（C.1 第 1–5、5a 项）。v14–v16 不改本模块所建的合约判据；节点规则 / guest 约束作开关集合 **`V14`**：`nodisp2`（CRV-NODE-13 v14 (d2)）、`fbwait`（(ii′) 有界等待）、`tseff`（D2-16 v14 单调包络，**取代** `V13` 的 `tsmono`——`tseff` 开时模块内覆盖 `tsmono`，锚登记照常前进）、`rotmono`（CRV-NODE-3 **v16**：起点 = 本机已核且已在锚登记登记的最近检查点）。`C13` 的三个候选开关原样留着：`C13 ∋ rotmono` 即 **TLA-11 的读法（起点永不前移）**，本轮用作第 5a 项的负控。新变量：`sp`（起点检查点的状态块所在日）、`backs`（起点之后的原始块头时间回退，记〈日, 届界块在其后（含）的第一条届记录的届号〉；只留最早与最新两条——别的不可能起作用）、`nbk`（回退计数，配 `NBK`）；幽灵量 `rmb`（“别的规则都许、只被 `rotmono` 拒”的连续天数）、`rmT`（这样一段的起点：自首次被拒起，至链不超龄且无可轮换目标止）、`rmAged`（被拒期间链曾超龄）、`pis`（P-i 曾把**小届**记录写入：R13-L3 第三支）。新常量：`SPLAG`（检查点状态块到“本机见到它已被锚登记接受”的天数）、`RegBack`（锚登记自该日起恢复给证明：停证区间 `RegOut … RegBack − 1`）、`NBK`（一次运行里回退次数的上限，0 = 不限）。`Mode` 新值 `rm_strict`（`rotmono` 写成严格：相等时间戳也拒）。追踪量 `NEWRMB / NEWRMGAP / NEWREC3 / NEWFBWAIT` |
| `CoreV16Nu.tla`（本轮新写） | **ν（S10）与 CRV-NODE-17 / 18 v16**（C.1 第 7 项）：一条目标链、一格、`opNonce`；诚实方（要做一笔 P-ii 或 P-iii）、对手（抢提 P-i、手里有一份旧批准的自有提案、被俘获第三链的 `VK` 个否决——可打在未来 ν 上、近似 `MAGIC` 的一般类动作）。变异：`nonu`、`pi_nobump`、`xs_lit`、`veto_refuse`、`noreread` |
| `CoreV16BKey.tla`（`mkbk16.py` 由 `../v13/CoreV13BKey.tla` 改出） | **D2-15 v14 的 B 模型**（C.1 第 6 项）：两片（`MultiMode`：`single` / `first` = 文稿 / `direct` = 单片式直接跨片相减）、停机剔除（`EVD / EvMode`）、退出可撤回与 `H_last` 更新（`CX / LiMode`）、窗内小届粘性（`WEND / Sticky`）、D2-5 v14 的“已解绑席不计入作废”量出（`BrakeOn / TSTOP / TVOID / STOPMAX / STTL / Oblige / CAPN`）。中性值 = `CoreV13BKey` |
| `CoreV16Hold.tla`（本轮新写） | **入金待审查后可用**（C.2 第 10 项；§10.4 v16 + 交接 §1.116 知-105 (a)(b) 代定）：铸造（含伪造铸造）、检查点见证 / 登记 / 导入、解锁、用户扣减、强制扣减、退出钉住；对手：他址合约发同签名事件、被换下的前任锚登记、换下前就导出偏大事实的当前锚登记（`ADef`，§10.4 前提之外，只用于 (b)）。变异 10 个 |
| `CoreV16Abst.tla`（本轮新写） | **特性 253**（C.5 观察）：冷重启后“父头未知 ⇒ 弃权 + 主动取回”对出块的代价与所防之事；是对 f-253 / 《共识定块活性与拒签续拍综合规范》§8 第 9 条的抽象，**不是**共识协议模型 |
| `run16.sh / gen16.sh / log16.sh / rg16.sh / d1x.sh / bk16.sh / nu16.sh / hold16.sh / defs16.sh`；`q.sh / bg.sh / enq.sh`；`lists/*.sh` | 运行脚本（由第十一轮的同名脚本改出，限制相同）：一把运行锁 `.lock`、任一时刻一个 JVM；整轮一条串行队列；JVM 的 PID 写入 `runs/<名称>/jvm.pid`、队列进程的 PID 写入 `.pids`，只对这些 PID（及队列进程自己的进程组）发信号；临时文件全在 `runs/<名称>/`。`rg16.sh` 把第九–十一轮某次运行的 `MC_*.tla / .cfg` 原样搬到本轮模块上重放；`d1x.sh` 的 `TEXT=1` = v16 文稿档（`V11–V14` 全开、`CMP = lt`、`TS = nonstrict`、`D2Reuse = FALSE`、`Mode ∋ d2_final`），`TEXT=13` = v13 文稿档 |
| `vw16.py`、`lists/12_view_validate.sh` | VIEW 约简的小规模逐一比对（全状态图与 VIEW 运行的投影）——R12-4.0a |
| `cmp16.py / cmp_regress.out / cmp_bkey.out`、`summ16.py`、`trc.py / mktrace.sh / mktr16.sh / traces/`、`parts/`、`build_readme16.py`、`results.log`、`README_before_round12.sha / .size` | 逐值比对（不同状态数、生成状态数、结论、追踪量）、结果转表、反例压缩、本节各部分、每次运行一行的日志、追加前 README 的字节数与 SHA-256 |

### R12-2 规约与抽象（相对第十一轮）

**(1) v14 / v16 规则怎么进 `CoreV16D1Auth`。** v14–v16 不改本模块所建的合约判据（S10 的 ν 另建 `CoreV16Nu`），改的仍是“诚实方何时签 / 锚登记与届记录取哪个时间”。第十一轮的三个候选在 v14 成为文稿，加上单调包络，合成开关集合 `V14 = {nodisp2, fbwait, rotmono, tseff}`；正控在 `V10 = ALL(P) ∧ V11 = V12 = V13 = V14 = ALL` 上跑（`d1x.sh` 的 `TEXT=1`）。`nodisp2`、`fbwait` 的式子与第十一轮候选逐字相同（`ND2on := C13 ∋ nodisp2 ∨ V14 ∋ nodisp2`，`fbwait` 同），R12-4.0 另核“候选开关 = 文稿开关”逐值相同。`V14 = {}` 且新常量取中性值时新变量全程不变，状态图 = `CoreV13D1Auth` 定稿模块（R12-4.0）。

**(2) `tseff`：D2-16 v14 的单调包络。** `tseff` 开时：`hts`（近几日的块头时间）存的是 `ts_eff`，逐日**不减**；届记录快照、`t_state`、成熟 / final 读口所带时间都取它；guest 不再拒证含回退块的区间，`V13` 的 `tsmono` 被覆盖（锚登记照常前进）。**原始**块头时间的回退另记为事件 `bk`：某日可回退，当且仅当该日 `ts_eff` 停在前一日的值上、且带内容得下一个更小的原始值（`hts[1] − 1 ≥ t − LagX`）。对 `LagX = 2`（附录所定）这一条件与“另记原始时间序列”逐日等价（原始值 ≤ 包络值；回退日原始值须 ≥ `t − LagX` 且 < 前一日原始值 ≤ 前一日包络值；`LagX = 2` 时连着两天回退无从发生，两种写法都排除）；`LagX = 3` 时本写法多放一种（连着两天回退），属对手一侧的高估。`tseff` 关（第十一轮）时回退直接体现在 `hts` 上。

**(3) `rotmono`：CRV-NODE-3 v16 的起点。** 起点检查点 = 本机已核且已在锚登记登记的最近检查点；模型里 `sp` = 其状态块所在日：锚登记接受检查点的日子（与成熟读口前进同一条件：见证链完好 ∧ 未冻结 ∧ 未停证）`sp := t − SPLAG`，否则不动。`backs` 只留 `sp` 之后的回退；诚实成员不签“届号 ≥ 某条留存回退所对应届号”的 `rotate`（即届界块在该回退块之后（含））。`SPLAG = 0` 等于“检查点当天登记并被本机见到”，此时 `rotmono` 对任何回退都不起作用（区间恒空）——现实里有检查点间隔、见证、登记与以太坊终局的时延，默认取 `SPLAG = 1`，另跑 0 与 2。**TLA-11 的读法**（`C13 ∋ rotmono`：回退之后的届记录永远不签）留作负控。`rm_strict`：把“相等”也当回退（每天都可能有一对相邻块时间相等）。

**(4) 第 5a 项的“活性”怎么查。** TLC 这里只查不变量，活性写成有界量：`Coop = TRUE`（诚实链当天能轮换就轮换）下，`rmb` = “别的规则都许、只被 `rotmono` 拒”的连续天数，`rmT` = 这样一段自首次被拒至“链不超龄且已无可轮换目标”的天数（含其间超龄、经 P-i 重锚的时间），`rmAged` = 被拒期间链曾超龄。正控 = `InvRmNoAge`（从不因 `rotmono` 超龄）∧ `rmT` 的界；负控 = `C13` 读法下同一性质违例。“锚登记同时停证”用 `RegOut … RegBack − 1` 的停证区间（`RegBack` 是本轮加的常量）与 `NBK = 1`（一次回退）量出 `rmT`。

**(5) 第三支（R13-L3）。** 不必另造动作：`PiUrg`（P-i 一可提就提——对手抢提与任何人照规则提是同一个动作）+ `T0Stay`（Working 回落即重计 `t0`）的 A 组配置里，“P-i 时间锁内 Working 回落 ⇒ P-i 到期把小届写入”自己出现。幽灵量 `pis` 记“P-i 写入过小届、其后 `act[0]` 仍是小届”；`TrackRec3` 只在这些路径上量 `now − t0`（`t0` = Working 复回 129 的届界日），`TrackRec` 量全部路径。

**(6) `CoreV16Nu`（ν）。** 合约侧按字节：任一类 `proposeChainOp` 写格成功 ⇒ `opNonce += 1`；提案所附批准 / 联署按写格**前**的 ν 核；执行、`vetoed`、`vetoCancelable`、`cancelChainOp` 与 P-iii 执行联署（`_p3D2`）按格内提案的 ν = `opNonce − 1`；P-i 无许可、不可批准、不可否决、不能顶替有效提案，P-ii / P-iii 可顶替有效 P-i；否决表按 `h` = ⟨类别, ν⟩ 分格。节点侧按 CRV-NODE-18 v16：(i) 提案用对象按**已终局** `opNonce` 签（`FL` = 已终局视图落后的天数，0 / 1；`RS` = 重新收集的天数）；(ii) 执行联署先核已终局格内 `kind == 3`、ν = 已终局 `opNonce − 1`；(iii) 提交前重读最新 `opNonce`，不符不提交。诚实方当天能签 / 能提 / 能执行就做（`Urgent`），所以量出的时延是对手造成的。对手四样：链超龄时抢提 P-i；一份为 ν = 0 签的、26 天期的旧批准（诚实第三域当天否决它）；被俘获第三链的 `VK` 个否决，可打在格内提案或**未来 ν**（`PRE` = 往前几个）上，各在发出 `VLAT` 天后被作废、作废后 72 h 方可执行；一笔近似 `MAGIC` 的一般类动作（被俘获多数已批准）。ADD（`addNonce`）是同一自动机去掉 P-i（`HK = 2`、`Aged = FALSE`）。**模型没有的**：`gen`（一次执行后运行结束）、超龄判据本身（链一直超龄）、nodisp2 对“超龄链不签 P-iii”的限制（本模块只看 ν；P-iii 一支因此读作“成熟读口不可用时”的情形）。

**(7) `CoreV16BKey`（两片与 D2-15 v14 的其余几条）。** 片 S 承载 D1 链 c（届界块、名册、快照：块头时间 `t + DELTA`、块高 `BRATE × t`）；片 P 是处理退出的账本（退出请求入链时间 `t + DELTAP`，判绑定期时 `t + DELTAP + DRIFTP`，块高 `HOFF + BRATEP × t`）。文稿（`first`）：时间一支 `ts_P(h) − ts_S(H_last) ≥ B_bind`；块数一支在 P 上自“首个 `ts_P ≥ ts_S(H_last)` 的块”（实际日 `H_last + DELTA − DELTAP`）起计 `N_bind`。变异 `direct`：把单片式 `h − H_last` 直接用在两条链上（P 的块高减 S 的块高）。其余：`EVD / EvMode`——停机剔除（无退出请求、不再入选；文稿：三条下限自剔除起照算；变异 `free`：剔除即放行）；`CX / LiMode`——退出可撤回，其后再入届则 `H_last` 更新（变异 `first`：`H_last` 取首次入届）；`WEND / Sticky`——第 `WEND` 天前的届界出窗内小届、其后出 129 席届，入过窗内小届的席整段按 `BB`（变异：只看最后一届的种类）；**D2-5 v14 的量出**——`act[0]` 那一届的一次叫停由对手发出（`TSTOP` 把钥：买来的已放行钥 + 自始握有的 `CAPN` 把），存续 `STTL = 7` 天，届龄 ≤ `STOPMAX` 才发得出（最新届且链超龄：51；非最新届：30），作废须同届 `TVOID` 人——`Oblige = FALSE` 即证明步口径“已完成解绑的席不计”，`TRUE` 即节点规则口径“未被买走的席都签”。中性值下状态图 = `CoreV13BKey`。**模型没有的**：仍是一次只建一条 D1 链；跨片状态证明本身（成员事实如实送达）与其时延；多片时哪张账本持有登记（余-81）。

**(8) `CoreV16Hold`（入金待审查）。** 一片、两个 Principal（p1 收铸造、p2 是对手方）、块高逐块前进。铸造在“正在构造的块”里（`h_mint = h + 1`）；**伪造铸造** = 没有入金的铸出，诚实的见证层不为含它的状态签检查点。检查点：当前锚登记为块 `h` 之后的状态导出覆盖事实，当且仅当放款谓词成立（锁存前专家见证；锁存后另合取守卫者复核；`ExpCap / GuaCap` = 该层被俘获、什么都签）。导入：事实发出 `DLY` 块后方可导入，v16：发出地址须等于**导入时** `Vault.currentReg()`；他址事件忽略。`bal_cov_v1` 只前进，按键存放（默认按锚登记地址 = 知-105 (b) 代定；`cov_by_shard` = v16 字面按片）。块末：游标处记录满足 `i ≤ ic ∧ h_mint ≤ H` 就解锁（每块一条，`K_UNLOCK = 1`），本块有无新事实都做。用户扣减只动可用额；强制扣减先扣可用、再扣待审查（自最大入金号起），被扣走的待审查部分在收方仍为待审查记录（默认 = 知-105 (a) 代定；`no_travel` = v16 字面“不带锁”）。退出：钉最近一个已见证检查点的状态，各 Principal 的权益 = 该状态里的全部余额（含待审查）。幽灵量 `trueCov` = “经 v16 规则导入的最新**真实**覆盖”，`badUnlock` = 解锁时 `trueCov` 不覆盖该记录。**抽象**：同一发出者的待导入事实只留最新一条（旧的被它支配——`bal_cov` 只前进）；用户操作与强制扣减各有次数预算（`OPS / FDEB`）；金额是小整数；多片、换归属片、`K_UNLOCK > 1` 没有建。

**(9) `CoreV16Abst`（特性 253，观察）。** N 席、T 席定块、`BYZ` 席拜占庭；冷重启后每席或有“已终局父块的块头时间记录”或没有；一步 = 一轮（6 s），轮值提议；提案的块头时间或早于父块（回退）或不早。有记录的诚实提议者不出回退块，没有记录的可能出（时钟偏慢），拜占庭随意。旧规则：无记录的席跳过检查照签；253：无记录的席弃权且不提议，并取回链头块头（有来源时 `FMIN … FMAX` 轮后到，无来源则永不到）。拜占庭席对回退块签、对好块不签（两条性质各取最坏）。运行到第一块定块为止。**不是**共识协议模型——只量“弃权的轮数”与“回退块能否定块”。

**(10) VIEW 约简。** 沿第十一轮：`CoreV16D1Auth` 的视图 = 第十一轮视图 + 三个被守卫读取的新变量（`sp, backs, nbk`）；被隐去的是第十一轮的 41 个幽灵量与本轮的 `rmb, rmT, rmAged, pis`（除初值外只出现在自己的更新式或另一个被隐去变量的更新式里——`rmb′` 读 `rmb`，`rmT′` 读 `rmT`，`rmAged′` 读 `rmAged`，`pis′` 读 `pis`；其余读的都是视图内变量）。读某个被隐幽灵量的性质用把它放回的加宽视图（`VWG / VWJ`：刹车缺口与顶替计数、`fbOld`；`VWF`：`fx`；`VWR`：`fx, rmb, rmT, rmAged`；`VWT`：`t0, pis, pidis, pidA`；`VWL`：`lcs`；`VWE`：`staleW, regress, fbOld`）。三重校核见 R12-4.0a。带 VIEW 的运行名字以 `V16` 起头，写“穷尽（VIEW）”；`D16` 起头的是全状态图。

### R12-3 性质（前十一轮之外新增或改写的）

| 性质 | 模块 | 含义 |
|---|---|---|
| `InvRmIdle` | `D1Auth` | CRV-NODE-3 v16“相等合法、只拒 `<`”的结果式：没有原始块头时间回退（`pcut = −1`）时，`rotmono` 从不拒任何 `rotate`（`rmT = −1 ∧ rmb = 0`）。`rm_strict` 下预期违例 |
| `InvRmNoAge`、`PRm1 / PRm2 / PRm3`、`TrackRm`（`NEWRMB / NEWRMGAP`） | `D1Auth`（后三条在 MC） | 第 5a 项的活性正控（写成界）：`Coop` 下诚实链从不在被 `rotmono` 拒的期间超龄；一段受阻自起至“链不超龄且无可轮换目标”≤ 1 / 2 / 3 天；量出最长连续被拒天数与最长受阻段 |
| `TrackRec3`（`NEWREC3`）、`P3B23 / P3B24`、`PNoPiSmall`（探针） | `D1Auth` | R13-L3 第三支：P-i 写入过小届（`pis`）的路径上，自 Working 复回 129 至 129 席记录成为 `act[0]` 的天数及其界；探针 = 这一支可达 |
| `NEWFBWAIT`（动作里的追踪量） | `D1Auth` | C.5：P-iii 经回落支执行时距 `readyAt` 的天数（回落支的额外等待） |
| `InvNoStaleApproval`、`InvNoBadExec` | `Nu` | S10：一份批准只够一次提案（对手手里那份旧批准的使用次数 ≤ 1）；诚实第三域否决的那笔提案从不执行 |
| `InvPiBumpOnce`（`NEWBUMPEP / NEWBUMPTOT`）、`InvPiNotVetoable`、`InvNoRevert`、`PDone`、`TrackNu`（`NEWDONEAT / NEWNU`） | `Nu` | v15：相邻两次“格被清空 / 过期覆写”之间，P-i 抢提使诚实方已收批准作废至多一次；格内的 P-i 从不被否决；按 CRV-NODE-18 (iii) 重读后没有一笔过期签名的提交到达合约；诚实方那笔操作至迟第 n 天执行；量出执行日、ν 的最大值 |
| `InvNearNotExec` | `Nu` | v16 M-1：被俘获多数批准的近似 `MAGIC` 一般类动作从不执行（诚实第三域的否决签得出） |
| `ProbeNoHExec`（探针） | `Nu` | 诚实方那笔操作可执行（文稿下违例 = 可达；`xs_lit` 下成立 = 不可达） |
| `InvI15 / InvI16 / InvI79` 在两片下 | `BKey` | 原式；放行条件换成 D2-15 v14 的多片口径 |
| `InvEvictBound` | `BKey` | 停机剔除的席在绑定期两支走完之前不放行 |
| `InvVoidReach`、`TrackVoid`（`NEWVGAGEMAX / NEWVGAGEMININV / NEWVGAP`） | `BKey` | D2-5 v14：`act[0]` 那一届的叫停存续期间，计入口径的同届成员 ≥ `TVOID`；量出不满足时合约所见届龄的最大值、最小值（100 − 值）与连续天数 |
| `InvHeldNotSpent` | `Hold` | §10.4 (2)(4)：可用额恒 ≥ 0；用户发起的扣减从不动用待审查额 |
| `InvUnlockNeedsCover` | `Hold` | §10.4 (3)(5)(6)：记录只在“经 v16 规则导入的、当时当前锚登记的真实覆盖事实”覆盖它时解锁——无论停滞、他址事件、被换下的前任（前提：当前锚登记无缺陷） |
| `InvUnlockAfterSwap` | `Hold` | 知-105 (b)：换锚登记之后铸出的入金只在真实覆盖下解锁（当前锚登记在被换下前有缺陷也如此） |
| `InvForgedContained` | `Hold` | 伪造铸造的金额在任何账户都不成为可用额（知-105 (a)：强制扣减把它带到哪里，锁跟到哪里） |
| `InvExitIncludesHeld`、`InvExitNoForged` | `Hold` | §10.4 (7)：退出权益 = 钉住状态里的全部余额（含待审查）；钉住的状态不含伪造铸造（见证层诚实时） |
| `InvUnlockContinues` | `Hold` | §10.4 (5) v16：游标处已被覆盖的记录在下一个块末解锁，本块有无新事实都如此 |
| `InvNoBackFinal`、`PLive`、`TrackAbst`（`NEWEMPTY`） | `Abst` | 回退块从不定块；第 n 轮前已有一块定块；量出没有定块的轮数 |

### R12-4 逐项结果

状态数取自 `v16/results.log`（“不同状态数 / 深度 / 用时 / 线程”见 R12-7）。“成立”一律指该配置内**穷尽**无违例；未跑完的写“有界”。D1 侧正控除另注外都在 **v16 文稿档**上跑：`V10 = ALL(P) ∧ V11 = V12 = V13 = V14 = ALL`、`CMP = lt`、`TS = nonstrict`、`D2Reuse = FALSE`、`Mode ∋ d2_final`（`TEXT=1`），`SPLAG = 1`；由前几轮运行重放的（`rg16.sh`）沿用该次运行的常量、只覆盖写明的那几个。名字以 `V16` 起头 = VIEW 约简下的运行，`D16` = 全状态图。

#### R12-4.0　回归：`V14 = {}` = 第十一轮定稿模块 —— **逐值相同（不同状态数与生成状态数都相同）；“候选开关 = 文稿开关”逐值相同**

- **成对重放 20 条**（第十一轮里用定稿 `CoreV13D1Auth.tla` 跑的运行，`lists/10_regress.sh`；`cmp_regress.out`）：穷尽的 17 条不同状态数、生成状态数、结论、追踪量**全部相同**——`R16_D13_3_fb_on_ns` 474 537、`_D13o_3_regout30_fb_on` 359 517、`_D13_6_a51_on_safe` 287 331、`_D13_2_gap` 1 879 293、`_D13_2_l4_on` 1 520 576、`_D13_2_gap_adv` 1 970 644、`_D13_6_c14_on_e7` 1 544 825、`_D13_6_a51_ovh_cap` 5 113 069、`_D13c_2_l4_nd2_t200` 6 674 744、`_D13_6_ts_back0_lag2` 6 845 400、`_D13c_6_ts_on_rotmono_e9_t45` 9 714 015、`_D13_6_ts_on_exec_e9_t45` 12 076 455、`_D13_2_a13_text_track` 15 998 844、`_V13_1b_ns_lt_e79_t63`（VIEW）15 074 751、`_V13c_2_gap_e79_nd2`（VIEW）16 371 711、`_D13_3_fb_on_sigkeep` 22 805 431、`_D13f_7b_dev_e7` **42 209 876**（生成 316 450 161）；预期违例的 3 条（`_D13c_3_regout30_fbwait`、`_D13x_6_ts_on_dev`、`_D13n_6_ts_off_exec`）违例的性质相同（多线程下停在略不同的状态数上，只比结论）。即第十一轮的规则、候选与负控在本轮模块上原样重现。
- **第十一轮候选 = 本轮文稿开关**：`C13 = {nodisp2}` 的 `V13c_2_gap_e79_nd2` 换成 `V14 = {nodisp2}` ⇒ 16 371 711（`R16e_gap_e79_nd2_as_v14`，相同）；`C13 = {fbwait}` 的 `D13c_3_fbwait` 换成 `V14 = {fbwait}` ⇒ 全图 280 152 对 275 155——多出的是本轮幽灵量 `pis`（`V14 ≠ {}` 时才活动）：同一运行在“只隐去 `pis`”的视图下 **275 155、生成 627 323，与第十一轮逐值相同**（`R16e_fbwait_as_v14_nopis`）；`D13c_3_regout30_fbwait` 同样复现（探针违例）。
- **`CoreV16BKey` 对 `CoreV13BKey`**：见 R12-4.6（4 + 2 对相同）。`CoreV16Nu / CoreV16Hold / CoreV16Abst` 是新模块，无回归对象；各有正负控与探针（R12-4.7 / 4.8 / 4.9）。
- **冒烟运行**（`S16_*`）出自定稿前的模块或只作工具链核对，不进结论；中途两次改动的影响范围见 R12-6。

#### R12-4.0a　VIEW 约简的三重校核 —— **八个小规模配置上与全状态图逐一比对相同；同配置的全图运行结论与量出值相同；负控在 VIEW 下照旧查出**

- **机械扫描**（`hidscan.py`）：45 个被隐幽灵量在模块（`Init` 之外）共被读 66 处，62 处在某个被隐幽灵量自己的更新式行内；余下 4 处是 `t0′`、`agedR′`、`rmT′` 更新式的续行（逐行读过），没有一处在守卫或视图内变量的更新式里。
- **V1　小规模逐一比对**（`vw16.py`：全状态图与 VIEW 运行各导出全部状态，投影到视图变量后比较两个集合；`lists/12_view_validate.sh`）：

| 配置（v16 文稿档） | 视图 | 全状态图 | 投影数 | VIEW 运行 | 两集合 |
|---|---|---|---|---|---|
| `V16_v1a`：目标诚实 D2 链、`TsBack = 1`、`LagX = 2`、届长 9、至第 24 天 | `VW` | 89 825 | 68 171 | 68 171 | 相同 |
| `V16_v1b`：同上 + `Coop`、至第 22 天 | `VWR` | 18 245 | 18 245 | 18 245 | 相同 |
| `V16_v1c`：同上 + 锚登记第 10–15 天停证、一次回退、至第 30 天 | `VWR` | 46 887 | 46 887 | 46 887 | 相同 |
| `V16_v1d`：目标诚实 D1 链（D2 被俘获）、`TsBack = 1`、至第 22 天 | `VWF` | 293 343 | 256 716 | 256 716 | 相同 |
| `V16_v1e`：G4（无被俘获域）、届长 {7, 9}、至第 40 天 | `VWJ` | 69 492 | 62 184 | 62 184 | 相同 |
| `V16_v1f`：R12-L4（D2 被俘获、不给执行联署）、先签后交、{7, 9}、至第 44 天 | `VWJ` | 198 414 | 159 926 | 159 926 | 相同 |
| `V16_v1g`：A 组（`T0Stay`）、至第 50 天 | `VWT` | 13 920 | 10 373 | 10 373 | 相同 |
| `V16_v1h`：`rm_strict`、`Coop`、至第 22 天 | `VWR` | 2 791 | 2 791 | 2 791 | 相同 |

  （`VWR` 的三条里全图与投影同数——这些配置中被隐去的量恒为初值，比对成立但无约简；有约简的是另外五条。）
- **V2　同配置的全图运行**：`D16_1_gap_e7`（1 957 134）对 `V16_1_gap_e7`（204 256）——结论相同、缺口同为 18 天；`D16_1_l4_e7_t200`（7 082 567）对 `V16_1_l4_e7_t200`（1 235 096）——结论相同、缺口同为 46 天；`D16_5_d2tgt_e9_t45`（12 459 320）对 `V16_5_d2tgt_e9_t45`（3 276 431）；`D16_4_third_e7`（1 089 649）对 `V16_4_third_e7`（130 825）——量出值相同。另：回归里的两条 VIEW 重放与第十一轮逐值相同（R12-4.0）。
- **V3　负控在 VIEW 下照旧查出**：去 `nodisp2` ⇒ `InvBrakeGapTotal`（`V16n_1_gap_e79_no_nd2`）、`PGap48`（`V16n_1_l4_e79_no_nd2`）；紧一天 `PGap17 / PGap47`；去 `tseff` 与 `rotmono` ⇒ `InvNoFalseDev`（`V16n_5_neither_dev`）；`C13` 读法 ⇒ `InvRmNoAge`（`V16n_5a_c13_noage`）；`rm_strict` ⇒ `InvRmIdle`（`V16n_5_strict_idle`）。
- **口径**同第十一轮：带 VIEW 的运行给出的反例迹不保证逐步可重放（代表状态的被隐变量取值不定）；本轮 `traces/` 里取自 VIEW 运行的各份在文件头注明。

#### R12-4.1　C.1 第 1 项：v14 节点规则合跑（`V13 = ALL ∧ V14 = ALL`）—— **闭合：18 天（无被俘获域）/ 48 天（R12-L4）在届长 {7, 9} 下穷尽成立；`InvFbNotPastHead ∧ PC1 ∧ PC1f` 与 I-64 v14 表成立；去 `nodisp2`、去 `fbwait` 的负控复现；合跑的状态数与第十一轮候选单跑逐值相同**

`CoreV16D1Auth`、v16 文稿档；窗第 14 天结束；G4 = 无被俘获域、P-i 当天提（`PiUrg`）；L4 = D2 被俘获、肯提案联署、从不给执行联署（R12-L4）。`TsBack = 1` 的部分与三条 `InvNoFalse*` 在 R12-4.5。

- **负控：逐条去掉 `V14` 的一项**
  - 去 `nodisp2` ⇒ `InvBrakeGapTotal` 违例（`V16n_1_gap_e79_no_nd2`，`traces/C1-1_neg_without_nodisp2_…`），量出 **21 天**（`V16o_1_gap_e79_no_nd2_track`，16 624 486——与第十一轮 v13 文稿的 `V13o_2_gap_e79_text_track` 同数：另三条开关不改这一支）；R12-L4 场景 `PGap48` 违例（`V16n_1_l4_e79_no_nd2`，违例 `PGap48`）。
  - 去 `fbwait` ⇒ 停证后的回落支执行**不可达**（`D16n_1_regout30_no_fbwait` 359 517、`_regout37_` 400 950，`PNoExecOut` 穷尽成立）；`fbwait` 开 ⇒ 可达（`D16p_1_regout30 / 37`，探针违例；`traces/C1-1_fbwait_fallback_execution_…`）。
  - 去 `tseff` 或去 `rotmono`：**单去一条不复现 `InvNoFalseDev` 违例，两条都去才复现**（R12-4.5；O12-1）。
- **正控，无被俘获域（G4）**：`InvBrakeGapTotal ∧ InvPiNotDisplaced ∧ InvFbNotPastHead` 穷尽成立，缺口 **18 天**——

| 运行 | 届长 | 时域 | 先签后交 | 不同状态数 | 缺口 |
|---|---|---|---|---|---|
| `D16_1_gap_e7`（全图；另带 `InvBrakeGapBounded / Held`、`InvHeldWitness12`、`InvNoResurrect`、`InvDeadClearSafe`） | 7 | 120 天 | — | 1 957 134 | 18 天 |
| `D16_1_gap_adv_e7`（全图） | 7 | 120 天 | 任何人 | 2 049 720 | 18 天 |
| `V16_1_gap_e79` | {7, 9} | 105 天 | — | 16 371 711 | 18 天 |
| `V16_1_gap_e79_adv` | {7, 9} | 105 天 | 任何人（`HeldSig = adv`） | 16 997 451 | 18 天 |
| `V16_1_gap_e79_hon` | {7, 9} | 105 天 | 诚实提交者（`hon`） | 16 997 451 | 18 天 |

  紧一天（≤ 17）违例（`V16n_1_gap_e79_tight17`）。{7, 9} 两条的状态数与第十一轮候选单跑（`V13c_2_gap_e79_nd2` 16 371 711、`V13c_2_gap_adv_e79_nd2` 16 997 451）逐值相同——`fbwait`、`rotmono`、`tseff` 在不回退、不停证的配置里不改变可达状态，合跑没有带出候选单跑时没有的行为。
- **执行联署迟到（`XLAT`）**：晚 1 天缺口仍 18 天（`V16o_1_xlat1_e79` 16 557 731、恒 7 天 `D16o_1_xlat1_e7` 4 085 006）；晚 2 / 3 天：恒 7 天届长 **46 天**（`D16o_1_xlat2_e7 / 3_e7`，4 104 773 / 3 605 905），**届长 {7, 9} 48 天**（`V16o_1_xlat2_e79 / 3_e79`，17 131 121 / 17 697 386）——文稿（说明 25 订正第 4 条、C.4 第 60 v14 项）写“执行联署迟到 ≥ 2 天一支 46 d”，那是恒 7 天届长的数；届长可变时是 a + 22 = 48 天（O12-3）。`InvPiNotDisplaced ∧ InvFbNotPastHead` 各条成立。被作废否决致占格一支：本轮未重跑（清单 `lists/21_c1_1_veto.sh` 已备、按预算撤出队列，R12-6）；第十一轮在恒 7 天届长下量出 46 天（`D13_2_gap_veto1_track`，穷尽），按上面执行联署迟到一支的结果，届长 {7, 9} 下应同为 48 天——未机检，如实。
- **(ii′) 带 `fbwait`（回落支配置，非严格块头时间）**：`InvFbNotPastHead ∧ PC1 ∧ PC1f ∧ PD2 ∧ InvWriteFresh ∧ InvNoRegress` 成立——`D16_1_fb_ns`（241 215，恢复 24 天，`PB24` 成立）、届长 {7, 9} `D16_1_fb_stay_e79_ns`（4 217 988，24 天）、带在途签名 `D16_1_fb_sigkeep`（`E5 = 1`，15 023 846）；`E5 = 3` 下 `PC1 ∧ PC1f ∧ InvWriteFresh ∧ InvNoRegress` 成立（`D16_1_fb_sigkeep_e5_3`，16 986 389）。
- **I-64 v14 表（见证链完好；TLA-9 的七个配置 + 三条）**：v16 文稿下逐值成立——无否决 **23 天**（`D16w_5_xhead_mono`）；k 个被作废的否决、作废时延 0 / 1 天：k = 1 **26 / 27**、k = 2 **29 / 31**、k = 3 **32 / 35** 天（`D16w_5_xhead_veto{1,2,3}_lat{0,1}_mono`，各带 `PB23` 的一般式 `23 + k(3 + 时延)`）；提案联署收集晚 1 天 24 天（`D16w_5b_plat1`）；`D16w_4d_hold_stay_23d`、`D16w_5_stay_e7` 23 天。与 I-64 v13 表相同。
- **R12-L4 场景（D2 被俘获）**：`InvPiNotDisplaced ∧ PPiOnTime ∧ PGap48 ∧ InvFbNotPastHead`——恒 7 天至第 200 天全图 `D16_1_l4_e7_t200`（7 082 567）成立、缺口 **46 天**；届长 {7, 9}、至第 126 天：

| 运行 | 先签后交 | 结果 | 不同状态数 | 缺口 |
|---|---|---|---|---|
| `V16_1_l4_e79` | — | 成立 | 80 071 695 | 48 天 |
| `V16_1_l4_adv_e79` | 任何人 | 成立 | 85 551 747 | 48 天 |
| `V16_1_l4_hon_e79` | 诚实提交者 | 成立 | 82 267 159 | 48 天 |
| `V16_1_nox_adv_e79`（D2 诚实而执行联署永不到） | 任何人 | 成立 | 81 538 715 | 48 天 |

  紧一天（≤ 47）：`V16n_1_l4_e79_tight47` 违例 `PGap47`。
- **观察量**：回落支执行距 `readyAt` 的额外等待（`NEWFBWAIT`）在无迟到的配置里为 0，`XLAT = x` 时即 x 天，停证配置里量出 2 天（`D16p_1_regout30`）；回落支写入的记录龄 24–25 天（`NEWFBAGE`），与第十一轮同。

#### R12-4.2　C.1 第 2 项：`nodisp2` 单独是否足够（去原 (d)、留 `nodisp2`）—— **足够：去掉原 (d) 后全部性质照旧成立，且各配置的不同状态数与两条并存时逐值相同——在这些配置里 (d) 没有挡下任何 `nodisp2` 没挡的签名**

v16 文稿档去掉 `V13` 的 `nodisp`（原 (d)），其余不动；性质与 R12-4.1 相同。

| 运行 | 配置 | 结果 | 不同状态数 | 缺口 / 恢复 |
|---|---|---|---|---|
| `D16_2_gap_e7_nd2only`（全图） | G4、恒 7 天、120 天 | 成立 | 1 957 134 | 18 天 |
| `D16_2_l4_e7_t200_nd2only`（全图） | L4、恒 7 天、200 天 | 成立 | 7 082 567 | 46 天 |
| `V16_2_gap_e79_nd2only` | G4、{7, 9}、105 天 | 成立 | 16 371 711 | 18 天 |
| `V16_2_gap_e79_adv_nd2only` | 同上、先签后交（任何人） | 成立 | 16 997 451 | 18 天 |
| `V16_2_gap_e79_hon_nd2only` | 同上、诚实提交者 | 成立 | 16 997 451 | 18 天 |
| `V16_2_a6_witok_nd2only` | A 组、见证链完好、112 天 | 成立 | 130 825 | 恢复 24 天 |
| `V16_2_a13_witbreak_nd2only` | A 组、见证链可断、84 天 | 成立 | 4 682 992 | 恢复 38 天 |
| `V16_2_l4_e79_nd2only` | L4、{7, 9}、126 天 | 成立 | 80 071 695 | 48 天 |
| `V16_2_l4_adv_e79_nd2only` | 同上、先签后交 | 成立 | 85 551 747 | 48 天 |
| `V16_2_nox_adv_e79_nd2only` | D2 诚实而执行联署永不到、先签后交 | 成立 | 81 538 715 | 48 天 |

- **读法**：十条全部成立，缺口 18 / 46 / 48 天、恢复 24 / 38 天，与 R12-4.1 / 4.3 两条并存时相同；不止结论相同，**状态数也逐值相同**（195.7 万、708.3 万、1 637.2 万、1 699.7 万……）。原因是包含关系：(d) 的条件是“格内有未过期的 P-i ∧ 成熟读口可用”，而 P-i 只在链超龄时进得了格——格内有未过期 P-i 时链或者仍超龄（`nodisp2` 同样不签），或者已不超龄（那份 P-i 已死，可被清掉 / 覆写）。两条唯一的差别在后一种：(d) 对着一份**已死**的 P-i 仍不签，`nodisp2` 许签；上述配置里这一差别没有产生不同的可达状态。
- **结论**：`nodisp2` 单独足够（本轮所跑配置内穷尽）；(d) 可删可留——留着无害（它只在“格内是已死 P-i 而链未超龄”时多拦一次，那一次拦不拦都不影响性质），删掉少一条规则。**是否删由主会话定**；v16 两条并存的现状机检成立，不构成冻结阻断。

#### R12-4.3　C.1 第 3 项：`nodisp2` 在见证链可断档（`WitBreak`）—— **恒 7 天届长：宽界 ≤ 44 天成立，P-i 当天提时量出 38 天；届长 {7, 9}：量出 44 天（至第 70 天穷尽 1.28 亿，`PB44` 成立；至第 84 天有界、同为 44）——“≤ 44 天”成立，“38 天”只是恒 7 天届长的数（O12-9）。R12-L4 + 见证链断：恒 7 天穷尽，`InvPiNotDisplaced` 成立**

`WitBreak` = 见证链可在任一天断掉且不再恢复（成熟读口自此停在旧值）。`InvPiNotDisplaced` 只在成熟读口可用时要求（`pidis` 只在那时计数；`NEWPIDA` = 不论读口的顶替次数）。

- **A 组（恢复时刻；`T0Stay`、`PiUrg`）**：`PB44`（恢复 ≤ t₀ + 44 d）∧ `InvPiNotDisplaced` 成立，量出 **38 天**（`V16_3_a13_witbreak`，4 682 992；`≤ 38 d` 的界同样成立 `V16n_3_a13_witbreak_pb37`——该运行名里的 “n” 是误标，它查的是 `PB38`，成立）；第三支上 24 天；成熟读口不可用时的顶替 2 次（`NEWPIDA`，文稿允许）。**届长 {7, 9}**：至第 84 天 `V16_3_a13_witbreak_e79` 2 400 s 未完（149 804 541，无违例，**有界**），已量出 **44 天**；用只含性质所需变量的视图（`VW + t0`）、至第 70 天 **`V16_3_a13_witbreak_e79_t70_v0` 穷尽成立（127 536 406）：`PB44` 成立、量出 44 天**；至第 56 天 `_t56` 穷尽（26 851 007，时域所限量出 31 天）、至第 66 天 `_t66` 有界（72 939 239，41 天）。即届长可变时，“P-i 待生效期间成熟读口失效”一支在 P-i 当天提的前提下也到 44 天，不是 38 天（成正控，没有反例迹；成因未逐步取证，按 38 → 44 的差推测是届长 9 天使“P-i 白等之后等到下一条可提案的 final 129 席记录”的相位更差）。TLA-10 配置的重放（`D12c_a13_text_nodisp_track`，严格块头时间）`D16_3_a13_text_replay`：成立，38 天（8 216 966）。**不带 `PiUrg`**（P-i 不保证当天提）：`V16o_3_a13_witbreak_nopiurg` 量出 56 天、重放 `D16o_3_a13_text_replay_nopiurg` 56 天——`nodisp2` 下超龄链在成熟读口可用时只走 P-i，P-i 没人提就没有恢复，量出值随时域增长；这不是规则的界，是“P-i 须有人提”这一前提（CRV-NODE / 监护进程当天提）。即附录的预期成立：**宽界 ≤ 44 天，P-i 当天提时 38 天**。
- **刹车缺口，无被俘获域**（G4、{7, 9}）：至第 77 天 `V16o_3_gap_e79_witbreak_t77` 1 200 s 未完（73 557 817，无违例，**有界**），`InvPiNotDisplaced ∧ InvFbNotPastHead`，已量出缺口 **19 天**——见证链断后 P-i 执行不了，缺口超过 18 天，不在“见证链完好 ⇒ ≤ 18 d”的前提内（I-75 v14 的行文即带此前提）。至第 105 天的 `V16o_3_gap_e79_witbreak` 只跑了 300 s（按 PID 停止，14 602 085，无违例）。
- **R12-L4 场景（D2 被俘获）**：恒 7 天、至第 126 天 `V16_3_l4_witbreak_e7`：成立（61 928 906），缺口 75 天、成熟读口不可用时的顶替 2 次；届长 {7, 9}：至第 84 天 `V16_3_l4_witbreak_e79_t84` 1 200 s 未完（67 783 474，**有界**），至第 126 天的 `V16_3_l4_witbreak_e79` 只跑了 300 s（按 PID 停止，19 579 840）。`InvPiNotDisplaced`（只在成熟读口可用时要求）各条无违例。这一档 D2 被俘获**且**见证链断：P-i 写不进（成熟读口不可用）、P-iii 执行不了（D2 不给执行联署），本来就没有恢复路，缺口随时域增长是文稿已写明的情形（v13 文稿下同配置 ≥ 80 天）；`nodisp2` 没有使它更坏（成熟读口不可用时它不拦）。

#### R12-4.4　C.1 第 4 项：R13-L3 第三支（对手抢提 P-i + Working 在其时间锁内回落，其后复回 129）—— **量出：自 Working 第二次到 129 起 24 天（非严格块头时间；严格档 23 天）——与不经这一支的恢复时刻相同；届长 {7, 9} 至第 140 天穷尽**

A 组配置（窗第 14 天结束、Working 可回落并复回、`T0Stay`：`t0` = Working 最近一次到 129 的届界日、`PiUrg`）；这一支自己出现：链超龄 ⇒ P-i 当天被提出（对手抢提与任何人照规则提是同一动作）⇒ 其 21 天时间锁内 Working 回落 ⇒ 到期把**小届**成熟头写入（`pis`）——授权未恢复而链变新鲜，P-i 不可再提（`D16p_4_third_reach`，探针可达，`traces/C1-4_third_branch_…`）。

| 运行 | 届长 / 时域 | 结果 | 不同状态数 | 第三支上的恢复（`NEWREC3`） | 全部路径（`NEWREC`） |
|---|---|---|---|---|---|
| `D16_4_third_e7`（全图）/ `V16_4_third_e7` | 7 / 112 天 | 成立 | 1 089 649 / 130 825 | 24 天 | 24 天 |
| `V16_4_third_e79` | {7, 9} / 112 天 | 成立 | 16 903 561 | 24 天 | 24 天 |
| `V16_4_third_e79_t140` | {7, 9} / 140 天 | 成立 | 52 971 510 | 24 天 | 24 天 |
| `V16_4_third_e789` | {7, 8, 9} / 112 天 | **有界**（1 800 s，无违例） | 90 538 584 | ≥ 24 天 | ≥ 24 天 |
| `V16o_4_third_e79_strict`（严格块头时间、`CMP = le`） | {7, 9} / 112 天 | 成立 | 12 590 643 | 23 天 | 23 天 |
| `V16o_4_third_e79_v13text`（v13 文稿，对照） | {7, 9} / 112 天 | 成立 | 17 238 507 | 24 天 | 24 天 |
| `V16o_4_third_e79_xlat2`（执行联署晚 2 天） | {7, 9} / 112 天 | 成立 | 18 226 366 | 26 天 | 26 天 |
| `V16o_4_third_e79_veto1`（其后的 P-iii 遇一个被作废的否决，作废时延 1 天） | {7, 9} / 112 天 | 有界 | 95 660 555 | 28 天 | 28 天 |

- 界：恒 7 天届长下“第三支 ≤ 24 天 ∧ 全部路径 ≤ 24 天”成立（`V16_4_third_e7_p24`）、“第三支 ≤ 23 天”违例（`V16n_4_third_e7_p23`，`traces/C1-4_third_branch_recovery_…`）。`InvPiNotDisplaced` 各条成立。全图与 VIEW 运行量出值相同（V2）。
- **读法**：知-94 第 (iii) 支预计“第二次到 129 之后再约 23 天”——机检为 **t₀′ + 24 天**（t₀′ = Working 复回 129 的届界日；24 = 23 + 1 个块头时间粒度，严格块头时间下 23），**不比不经这一支的恢复慢**：小届记录写入后链是新鲜的，Working 复回 129 时或者新记录还在可提案龄窗内不致超龄（照常提 P-iii，2 + 21 天），或者 `nodisp2` 让位给 P-i（链在 `act[0].snapshot + 26 d` 超龄的当天提、21 天后写入成熟头），两种都在 24 天内。这一支真正的代价是“第一次到 129”那一回白等——对手提的 P-i 把那 21 天的时间锁用在了写小届上；从第一次到 129 算起的时长取决于 Working 何时复回，无界（与对手无关的 Working 回落本来如此）。执行联署晚 2 天 ⇒ 26 天。披露值建议写“自 Working 再次到 129 起 ≤ 24 d（与一般恢复同）”。

#### R12-4.5　C.1 第 5、5a 项：`rotmono`（CRV-NODE-3 v16 起点）× 单调包络（D2-16 v14）—— **安全面：三条 `InvNoFalse*` 在目标 D1 链（届长 9、至第 42 天，5 097 万）与目标 D2 链（届长 9、至第 63 天，2 498 万）穷尽成立，届长 {7, 9} 至第 56 天有界；相等时间戳不被拒、严格写法的负控查出。活性（5a）：锚登记照常 ⇒ 推迟恰 `SPLAG` 天、不超龄；“起点永不前移”的负控查出；锚登记停证 ⇒ 停证期间不轮换（N12-1）。只留 `tseff` 时安全面同样穷尽成立（O12-1）**

出块方可把**原始**块头时间调回 1 天（`TsBack = 1`、`LagX = 2`），届长含 9 天（O11-6）；目标链两种：诚实 D2 链（n = 24；被俘获的 D1 出块并联署一切合约肯收的 P-ii——“回退块在 D2 诚实时被提交”）与诚实 D1 链（窗后 129 席届、纯签名轮换；D2 被俘获——“回退块在 D1 诚实时被提交”）。`SPLAG = 1`（另注者除外）。活性各条带 `Coop`（诚实链当天能轮换就轮换）。

- **负控与对照**（全部如预期）：
  - 两条都不开（= v13 文稿 + `nodisp2` + `fbwait`）⇒ `InvNoFalseDev` 违例（`V16n_5_neither_dev`，N11-2 复现）。
  - **只开 `tseff`**（去 `rotmono`）⇒ 三条 `InvNoFalse*` 成立（`V16o_5a_tseff_only_e9`，21 929 998）；**只开 `rotmono`**（去 `tseff`，`tsmono` 生效、锚登记停在回退块前）⇒ 有界（`V16o_5a_rotmono_only_e9`，145 323 684）。即附录 C.1 第 1 项负控栏“逐条去掉 `V14` 中一项 ⇒ `InvNoFalseDev` 违例”对这两条**不成立**：两条各自都足以使第二支对诚实链恒假，去掉一条不违例，两条都去才违例（O12-1）。
  - **起点永不前移（`C13` 的 `rotmono` = TLA-11 的读法）+ 包络、锚登记照常** ⇒ 活性正控违例：`InvRmNoAge`（`V16n_5a_c13_noage`，`traces/C1-5a_neg_start_point_never_moves_…`）、`PRm3`（`V16n_5a_c13_prm3`）；量出连续被拒 18 天后超龄、受阻段一直延到时域末（`V16o_5a_c13_track`：`NEWRMGAP = 45` = 63 − 18，493 008；其间三条 `InvNoFalse*` 成立）——链经 P-i 重锚越过回退块之后，其后每一届的轮换仍被拒，每 26 天超龄一次。
  - **`rotmono` 写成严格（拒 `==`）**：没有任何回退时诚实 `rotate` 即被拒（`V16n_5_strict_idle`，`InvRmIdle` 违例）；锚登记照常时每次只推迟 `SPLAG` 天（`V16o_5_strict_track`：`NEWRMB = 1`、不超龄）；**锚登记停证时诚实链超龄**（`V16n_5_strict_regout_noage`，`InvRmNoAge` 违例，连续被拒 16 天）——而按文稿（只拒 `<`）同一配置下 `InvRmIdle ∧ InvRmNoAge` 成立（`V16_5_eq_ok_regout`，37 139；锚登记照常 `V16_5_eq_ok` 7 852）。即“相等时间戳不被 `rotmono` 拒”的正控成立、“写成严格 ⇒ 轮换受阻”的负控查出；严格写法的代价在 v16 起点下是“每届推迟一个登记时延、锚登记一停证即超龄”，不是 TLA-11 读法下的永久停摆。
- **第 5a 项活性正控（锚登记照常）**——回退块提交后诚实链恢复轮换的天数（`InvNoFalseDev ∧ InvNoFalseProp ∧ InvNoFalseExec ∧ InvRmNoAge` 同时成立）：

| 运行 | 目标链 | 届长 | `SPLAG` | 不同状态数 | 最长连续被拒 / 最长受阻段 | 超龄 |
|---|---|---|---|---|---|---|
| `V16_5a_live_d2tgt_e9_lag0` | D2 | 9 | 0 | 268 539 | 0 / 0（`rotmono` 从不拒：检查点当天登记，区间恒空） | 否 |
| `V16_5a_live_d2tgt_e9`（另 `_prm1`：受阻段 ≤ 1 天成立） | D2 | 9 | 1 | 306 422 | 1 / 1 天 | 否 |
| `V16_5a_live_d2tgt_e9_lag2` | D2 | 9 | 2 | 364 724 | 2 / 2 天 | 否 |
| `V16_5a_live_d2tgt_e79` | D2 | {7, 9} | 1 | 1 617 920 | 1 / 1 天 | 否 |
| `V16_5a_live_d1tgt_e9` | D1 | 9 | 1 | 5 085 594 | 1 / 1 天 | 否 |

  **读法**：单调包络下锚登记照常前进，起点检查点在回退块之后 `SPLAG` 天越过它；跨过回退块的那一次 `rotate` 推迟 **恰 `SPLAG` 天**（检查点状态块到“本机见到它已被锚登记接受”的时延——检查点间隔 + 见证 + 登记 + 以太坊终局，量级 1–2 天），**不越过 26 天超龄线**。CRV-NODE-3 v16 代价句里“这一等待的长短未实测”可据此填：= 起点检查点的登记时延。
- **第 5a 项，锚登记同时停证**（停证自第 12 天；一次回退 `NBK = 1`；目标 D2 链、届长 9：届界在第 9、18、27 … 天，`act[0]` 的快照是第 9 天、第 36 天起超龄；`PiUrg`）：

| 运行 | 恢复给证日 | 不同状态数 | 最长连续被拒 | 最长受阻段（至链重新不超龄且追平） | 说明 |
|---|---|---|---|---|---|
| `V16o_5a_out12_20_d2tgt` | 20 | 497 991 | 2 天 | 2 天 | 第 18 天届记录被拒到锚登记恢复 + `SPLAG` |
| `V16o_5a_out12_30_d2tgt` | 30 | 544 335 | 12 天 | 12 天 | 未超龄，恢复后当天轮换 |
| `V16o_5a_out12_45_d2tgt` | 45 | 1 150 369 | 18 天（其后超龄） | 39 天 | 第 36 天超龄、P-i 当天提，第 57 天（= 超龄日 + 21）写入成熟头 |
| `V16o_5a_out12_never_d2tgt` | 永不 | 2 917 509 | 18 天 | ≥ 52 天（至时域末） | 锚登记不回来就没有恢复路（P-i 也要成熟读口） |
| `V16o_5a_out12_30_d2tgt_norm`（对照：去 `rotmono`） | 30 | 545 186 | 0 | 0 | 不带 `rotmono` 时纯签名轮换不看锚登记，停证期间链照常轮换 |
| `V16o_5a_out12_30_d1tgt`（目标 D1 链） | 30 | 66 329 419 | 12 天 | 12 天 | 成立 |

  三条 `InvNoFalse*` 各条成立。**读法**：停证期间跨过回退块的 `rotate` 一直不签；停证短于“离超龄的余量”时恢复后当天轮换，长于它时链超龄、经 P-i 在**超龄日 + 21 天**（且须锚登记已恢复）写入成熟头——与 CRV-NODE-3 v16 的代价句一致（“诚实链可停在回退块之前并超龄，活性落到既有刹车 / 恢复路”）。但对照行表明这**是 `rotmono` 新带来的耦合**：没有 `rotmono` 时，纯签名轮换的链（一切 D2 链、窗后的 D1 链）在锚登记停证期间照常轮换、不超龄；有了它，“一个已被认证的回退块 + 其后锚登记停证”就让诚实链停在回退块前，停证够长即超龄并失去以太坊侧的刹车资格（N12-1，R12-5）。
- **第 5 项安全面，穷尽**（不带 `Coop`：诚实链也可以不急着轮换）：

| 运行 | 目标链 | 届长 / 时域 | `TsBack` | 结果 | 不同状态数 |
|---|---|---|---|---|---|
| `V16_5_d1tgt_e9`（TLA-11 `V13c_6_d1tgt_rotmono` 未跑的那条） | D1 | 9 / 42 天 | 1 | 成立 | 50 973 297 |
| `V16_5_d1tgt_e9_t30` | D1 | 9 / 30 天 | 1 | 成立 | 2 707 284 |
| `V16_5_d1tgt_e9_nbk1`（一次运行至多一个回退块） | D1 | 9 / 42 天 | 1 | 成立 | 44 844 492 |
| `V16_5_d1tgt_e79_nbk1`（至多一个回退块） | D1 | {7, 9} / 42 天 | 1 | 有界 | 47 908 410 |
| `V16_5_d2tgt_e9_t63` | D2 | 9 / 63 天 | 1 | 成立 | 24 977 660 |
| `V16_5_d2tgt_e79_t56`（TLA-11 `V13c_6_ts_on_rotmono_e79_t56` 未跑的那条） | D2 | {7, 9} / 56 天 | 1 | 有界 | 148 005 625 |
| `V16_5_d2tgt_e79_t42` | D2 | {7, 9} / 42 天 | 1 | 成立 | 19 021 530 |
| `V16_5_d2tgt_e79_t56_nbk1`（至多一个回退块） | D2 | {7, 9} / 56 天 | 1 | 有界 | 92 685 330 |
| `V16_5_d2tgt_e79_t56_ts0` | D2 | {7, 9} / 56 天 | 0 | 成立 | 3 522 958 |
| `D16_5_d2tgt_e9_t45`（全图）/ `V16_5_d2tgt_e9_t45` | D2 | 9 / 45 天 | 1 | 成立 / 成立 | 12 459 320 / 3 276 431 |

  性质：`InvNoFalseDev ∧ InvNoFalseProp ∧ InvNoFalseExec`。
  “有界”的两条（`V16_5_d2tgt_e79_t56`；`V16_5_d1tgt_e79_nbk1` 若未完）无违例；目标 D1 链届长 9、至第 56 天与届长 {7, 9} 不限回退次数的两条（`V16_5_d1tgt_e9_t56`、`V16_5_d1tgt_e79`）没有跑（R12-6）。全图与 VIEW 的 45 天两条结论相同（V2）。`TsBack = 0`（块头时间只可停滞、不可回退）的 {7, 9} 至第 56 天穷尽成立——回退块是状态数的主要来源。

#### R12-4.6　C.1 第 6 项：D2-15 v14 的 B 模型（两片、停机剔除、`H_last` 更新、窗内小届粘性；D2-5 v14 的量出）—— **闭合：两片口径（处理片自首个 `ts ≥ ts_s(H_last)` 的块起计块数）下 `InvI15 ∧ InvI16 ∧ InvI79` 成立；“单片式直接跨片相减”“停机剔除即放行”两条负控与另三条变异全部查出。量出：证明步不计已解绑席时，作废可达性在届龄 35–37 天（一般、非最新届）/ 53–58 天（窗内小届）有缺口——**且一般支的最新届在链超龄时缺口是 35–58 天，不是 35–37 天（N12-2）**

模块 `CoreV16BKey`（抽象见 R12-2 (7)）；n = 5（`T_act` = 5 把，同第十一轮）；退出请求在停证前最后两个届界前后提出，停证日取 4 个值。

- **回归**：单片、中性值 ⇒ 与 `CoreV13BKey` 逐值相同（不同状态数与生成状态数）：`B16r_text_d0` 1 057 859、`B16r_gen_bg35` 1 573 199、`B16r_text_d1_drift1` 1 057 859，`B16r_and_d2` 照旧在届龄恰 51 天处违例（N10-2）；`cmp_bkey.out` 4 对相同。模块中途为量出部分重生成过一次（只动叫停 / 作废的定义），其后再核两对相同（`cmp_bkey2.out`）。
- **(1) 两片，文稿口径（`first`）**——片 S 记录时刻领先 `DELTA`、出块速率 `BRATE`；片 P 领先 `DELTAP`（判定时再加 `DRIFTP`）、出块速率 `BRATEP`：

| 运行 | S：`DELTA / BRATE` | P：`DELTAP / DRIFTP / BRATEP` | 结果 | 不同状态数 | 名册成员被放行时合约所见届龄的最小值 |
|---|---|---|---|---|---|
| `B16_2s_d0` | 0 / 10 | 0 / 0 / 10 | 成立 | 1 057 859 | 53 天 |
| `B16_2s_dp1` | 0 / 10 | 1 / 0 / 10 | 成立 | 1 086 489 | 52 天 |
| `B16_2s_dp1_ds1` | 1 / 10 | 1 / 0 / 10 | 成立 | 1 057 859 | 52 天 |
| `B16_2s_ds1` | 1 / 10 | 0 / 0 / 10 | 成立 | 1 029 229 | 53 天 |
| `B16_2s_dp0_drift1` | 0 / 10 | 0 / 1 / 10 | 成立 | 1 057 859 | 53 天 |
| `B16_2s_drift2_blocks_hold` | 0 / 10 | 0 / **2** / 10 | **成立**（块数一支兜住） | 1 057 859 | 53 天 |
| `B16_2s_fastP` / `_fastP_slowS` | 0 / 10、9 | 0 / 0 / **11** | **成立**（时间一支兜住） | 1 057 859 | 53 天 |
| `B16_2s_fastP_dp1` | 0 / 10 | 1 / 0 / 11 | 成立 | 1 086 489 | 52 天 |
| `B16_2s_gen` / `_gen_dp1_fastS` / `_gen_drift2`（一般支 35 天） | — | — | 成立（`InvI16` 同） | 1 573 199 / 1 601 829 / 1 573 199 | 35 / 34 / 35 天 |

  前提之外照旧违例（与单片同）：P 的领先量恰 2 天（`B16n_2s_dp2`）、P 的两只钟同坏（出块快 10 % 且领先量再涨 2 天，`B16n_2s_fastP_drift2`）。**读法**：两片下承重的是**处理片 P** 的两只钟（`δ_max` 约束的是 P 的块头时间相对以太坊时钟的领先量；S 的领先量 `DELTA` 在“P 自首个 `ts_P ≥ ts_S(H_last)` 的块起计”里两边抵消——合约把 `act[0]` 看年轻多少，P 就晚多少开始计）。即 D2-15 v14 (a″) 的“`δ_max` 照算”成立，对象是处理片。
- **负控：单片式直接跨片相减（`direct`）**——P 的块高远在 S 之前（`HOFF = 5 000`，即两片高度无关）时块数一支恒真，合取式退化成只按时间：P 的领先量再涨 2 天 ⇒ `InvI79`、`InvI15` 违例（`B16n_2s_direct_ahead_drift2 / _i15`，`traces/C1-6_neg_one-shard_formula_across_two_shards.txt`）；同一时钟下文稿口径成立（上表 `B16_2s_drift2_blocks_hold`）。P 的块高在 S 之后时相反——块数一支永不满足，谁也放行不了（`B16p_2s_direct_behind`，`ProbeNoRelease` 穷尽成立 = 不可达；文稿口径下放行可达 `B16p_2s_first_release`）。一般支因 35 天对 26 天有 9 天余量，领先 2 天时退化后仍成立（`B16n_2s_gen_direct_ahead_drift2`，1 630 459，**不构成负控**，如实）；领先 9 天才违例（`B16n_2s_gen_direct_ahead_drift9`），其时文稿口径仍成立（`B16o_2s_gen_first_drift9`）。
- **(2) 停机剔除（(c′)）**：剔除后仍绑定 ⇒ `InvI15 ∧ InvI79 ∧ InvEvictBound` 成立——`B16_evict_bound`（5 801 032）、两片 `B16_evict_bound_2s`（5 959 267）、一般支 `B16_evict_bound_gen`（8 649 262）；**负控（剔除即放行）** ⇒ 违例（`B16n_evict_free / _i15 / _gen`：被剔除席的钥当天可买，而它还在 `act[0]` 的名册里）。
- **(3) 退出可撤回、`H_last` 随后续入届更新（(f′)(i)）**：成立（`B16_cancel` 5 050 575、一般支 `B16_cancel_gen` 7 573 725）；**变异（`H_last` 取首次入届）** ⇒ 违例（`B16n_cancel_first / _gen`：撤回后再入届、再退出，按首次入届算的绑定期早已走完）。
- **(4) 窗内小届粘性（(f′)(ii)）**：窗在第 8 / 15 天前结束（其后是 129 席届）。粘性（入过窗内小届者整段按 53 天）⇒ `InvI15 ∧ InvI16 ∧ InvI79` 成立（`B16_sticky`、两片 `B16_sticky_2s`、`B16_sticky_wend15`）；**变异（只看最后一届的种类）** ⇒ 违例（`B16n_nosticky / _i15 / _wend15`：第 7 天小届的成员最后入的是第 14 天的 129 席届，其后 35 天放行，而合约上 `act[0]` 仍是那一届小届、届龄 ≤ 51 天，`approve` 仍被接受；`traces/C1-6_neg_in-window_small_epoch_not_sticky.txt`）。（三条正控的不同状态数与全小届配置相同——`act[0]` 的种类由其届号唯一确定，不添状态；`a0s = FALSE` 可达已另核。）
- **(5) D2-5 v14：已解绑席不计入作废（量出）**。n = 5、`T_stop` = 2、`T_void` = 3、对手自始握 2 把届钥（恰为可容忍的少数：其余 3 人缺一不可）；`act[0]` 那一届的叫停存续 7 天；名册本身够大（`VoidAll`）时才计。**证明步口径**（已放行的席不计）下，“叫停存续而可计成员不足 `T_void`”的届龄区间：

| 情形 | 发得出叫停的届龄上限 | 绑定期 | 量出的缺口（合约所见届龄） | 连续天数 | 运行 |
|---|---|---|---|---|---|
| 一般支、**非最新届**（叫停至 `snapshot + 30 d`） | 30 | 35 | **35–37 天** | 3 | `B16o_void5_gen_nonlatest_track`（1 172 049） |
| 一般支、**最新届且链超龄**（叫停至届龄 51 d） | 51 | 35 | **35–58 天** | 7（一次叫停的存续期；可接着再发） | `B16o_void5_gen_latest_track`（1 330 865）；`B16n_void5_gen_latest` 违例 |
| 窗内小届（最新届） | 51 | 53 | **53–58 天** | 6 | `B16o_void5_small_latest_track`（664 555）；`B16n_void5_small_latest` 违例 |

  其间 `InvI15 / InvI16 / InvI79` 照旧成立（缺口只在作废一侧，不在授权一侧）。把绑定期取到 (c) 终点之后即无缺口：一般支非最新届 38 天成立、37 天违例（`B16o_void5_gen_nonlatest_bg38 / B16n_void5_gen_nonlatest_bg37`）；一般支最新届 59 天成立（`B16o_void5_gen_latest_bg59`）；窗内小届 59 天成立、58 天违例（`B16o_void5_small_latest_bb59 / B16n_void5_small_latest_bb58`）——即 D2-5 v14 末句所说“若改取 ≥ 37 d + `δ_max` / ≥ 58 d + `δ_max`”的那组数（文稿不取）。**节点规则口径**（`Oblige`：已解绑而未卖钥的席照签作废）：无人卖钥时作废全程可达（`B16_void5_gen_latest_oblige`，`sold = {}` 的状态上 `InvVoidReach` 成立）；卖钥者照旧不计，缺口区间不变（`B16o_void5_gen_latest_oblige_sold_track`，35–58 天）；同一条件下按证明步口径则违例（`B16n_void5_gen_latest_nooblige_nosale`）。**如实**：(i) 缺口要成立须同届至少 `n − T_void − (对手已握的把数) + 1` 个诚实席在该届之后不再入届并走完解绑（本配置 = 1 人）；(ii) 一般支“35–37 天”只对**非最新届**成立，最新届在链超龄时 (c) 的终点是届龄 58 天（D2-5 (b)(c) 原文），缺口是 **35–58 天**——附录 C.1 第 6 项与 D2-5 v14 只写了 35–37 天（N12-2，R12-5）。早先 n = 7 的几条因对 7 席取对称（5 040 个置换 / 状态）过慢，按 PID 停止 / 跳过，结果不用（R12-6）。

#### R12-4.7　C.1 第 7 项：ν（S10）与 CRV-NODE-17 / 18 v16 —— **闭合：有 ν ⇒ 旧批准不可复用；P-i 抢提每段至多使已收批准作废一次，额外时延 = 重签一次；预置否决不比事后否决强；执行联署取 `opNonce − 1` 可执行、取 `opNonce` 不可执行；否决不受拒签面约束时近似 id 动作被否决。五条负控全部查出**

模块 `CoreV16Nu`（本轮新写，抽象见 R12-2 (6)）。时间锁 21 天、过期 30 天、批准期 26 天、否决宽限 72 h（3 天）、`E5 = 1`。全部运行穷尽，除另注。

- **(a) 撤销后重提**：对手持一份为 ν = 0 签的批准，提案被诚实第三域当天否决、72 h 后撤销。**有 ν**：`InvNoStaleApproval ∧ InvNoBadExec` 成立（`N16_a_stale`，378）——ν 已加一，旧批准对不上（回退 88）。**负控（无 ν）**：旧批准第二次被用（`N16n_a_stale_nonu`，`traces/C1-7_neg_without_nu_…`）；该变异下那笔提案仍从不执行（`N16o_a_stale_nonu_badexec`，11 794——诚实第三域每次都否决），即 S10 所说“否决所表达的反对被绕过一半”：重提可达、执行不可达。ADD（`addNonce`，无 P-i）同式：`N16_add` 成立、`N16n_add_nonu` 违例。
- **(b) P-i 抢提（v15，T4 复审 L-4）**：链超龄，对手在合约许可的任何时刻提 P-i。`InvPiBumpOnce ∧ InvPiNotVetoable ∧ InvNoRevert` 在诚实方做 P-ii / P-iii、已终局视图落后 0 / 1 天、重收集 0 / 1 / 2 天的 12 个组合里全部成立（`N16_b_pi_hk{2,3}_fl{0,1}_rs{0,1,2}`）；作废可达（`N16p_b_bump_reach`，探针违例）、每段至多一次（`NEWBUMPEP = 1`）、此后对手不能再推高 ν（P-i 顶替不了有效提案）。**量出的额外时延**（诚实方那笔操作的执行日，自第 0 天起）：

| 重收集 `RS`（天） | 已终局视图落后 `FL`（天） | 无对手（基线） | 有 P-i 抢提 | 差 |
|---|---|---|---|---|
| 0 | 0 | 21 | 21 | 0 |
| 0 | 1 | 21 | 22 | 1 |
| 1 | 0 / 1 | 22 | 23 / 23 | 1 |
| 2 | 0 / 1 | 23 | 25 / 25 | 2 |

  （基线各格实跑：`N16o_b_base_fl{0,1}_rs{0,1,2}`，= 签名日 + 21。P-ii 与 P-iii 同值。）即**每段多出的时延 = 重签一次所需的时间**（`max(RS, FL)`）；`RS = 1` 时“第 24 天起必已执行”成立、“第 23 天起”违例——最晚恰在第 23 天执行（`N16_b_pi_done / N16n_b_pi_done22`）。知-94 v15 的“诚实方为 ν + 1 重签一次即可顶替”机检成立，数值即一次重收集的时延，与 21 天时间锁相比可忽略。**负控**：P-i 不加 ν 而格内仍取 `opNonce − 1` ⇒ `opNonce = 0` 时格内 id 不是结构化 id，被否决（`N16n_b_pi_nobump`，`InvPiNotVetoable` 违例）——按 T4 复审 L-4 所述形态。不做 CRV-NODE-18 (iii) 的提交前重读 ⇒ 过期签名的提交到达合约并回退（`N16n_b_noreread`，`InvNoRevert` 违例），别的不变（`N16o_b_noreread_done`：执行日同为 23、作废仍至多一次）——(iii) 省的是无效交易，不是安全条件。
- **(c) 预置否决（v15，I-2）**：被俘获第三链有 `VK` 个否决，可打在格内提案上，也可预先打在未来 ν 的对象上；各在发出 `VLAT` 天后被诚实多数作废。`InvPiBumpOnce ∧ InvPiNotVetoable ∧ InvNoRevert` 全部成立；执行日：

| `VK` | `VLAT = 1` | `VLAT = 2` | `VLAT = 4`（72 h 内来不及作废） |
|---|---|---|---|
| 1 | 27 | 28 | 49 |
| 2 | 27 | 28 | 75 |
| 3 | 27 | 28 | ≥ 55（有界，260 554 033 未完） |

  读法：72 h 内作废得了的否决（`VLAT < 3`）不论多少个、预置与否，最坏只把执行推后 `3 + VLAT` 天（与 I-64 表同式；多个否决并不叠加——预置在未来 ν 上的否决在提案进格前就被作废）；作废不及（`VLAT ≥ 3`）的每个否决最坏各费约 26 天（提案在时间锁末被否决、72 h 后被撤销、重签重提、再 21 天），且每次撤销后对手可再抢一次 P-i（`NEWBUMPTOT = VK + 1`，每段仍只一次）。不带 P-i 抢提的对照 `N16o_c_veto2_lat4_nopi` 量出 72（带抢提 75：三段各多 1 天）。界（“第 n + 1 天起必已执行”成立、“第 n 天起”违例）：`VK = 1`、`VLAT = 1`：n = 27（`N16_c_veto1_lat1_done / N16n_c_veto1_lat1_done26`）；`VLAT = 4`：n = 49（`N16_c_veto1_lat4_done / N16n_c_veto1_lat4_done48`）；`VK = 2`、`VLAT = 4`：第 76 天起必已执行（`N16_c_veto2_lat4_done`）。**预置否决不是新增能力**（与事后否决同效，文稿 §4.5.7 (c) v15 (ii) 的说法机检成立）；真正贵的是“作废赶不上 72 h”的事后否决，这是 v13 起就有的一支。
- **(d) v16 M-2：执行联署的 ν**：按 CRV-NODE-18 v16 (ii)（已终局格内 `kind == 3`、ν = 已终局 `opNonce − 1`）⇒ 诚实 P-iii 可执行（`N16p_c_xs_text`、`N16p_b_pi_reach`，探针违例 = 可达）。**负控（v15 字面：取 `opNonce`）⇒ 不可达**：`ProbeNoHExec` 穷尽成立（`N16n_c_xs_lit` 1 652、无对手 `N16n_c_xs_lit_nopi` 163）——V108 复审 M-2 所说“D1 恢复路恒回退”复现。
- **(e) v16 M-1：否决不受拒签面约束**：被俘获多数批准一笔近似 `MAGIC` 的一般类动作；诚实第三域按链上 32 字节签否决 ⇒ `InvNearNotExec` 成立（`N16_d_near`）；**负控（v15 字面作用于否决：拒签）⇒ 该动作到期执行**（`N16n_d_near_refuse`，`traces/C1-7_neg_veto_refused_…`）。
- **合跑**：P-i 抢提 + 对手自有提案（旧批准）+ 一个被俘获否决同开：`InvNuRoom ∧ InvNoStaleApproval ∧ InvNoBadExec ∧ InvPiBumpOnce ∧ InvPiNotVetoable ∧ InvNoRevert` 穷尽成立——`N16_comb_vk1`（`VLAT = 4`，207 239，最晚执行日 52）、P-ii 版 `N16_comb_vk1_hk2`（201 467）、`VLAT = 1` `N16_comb_vk1_lat1`（88 510，30）；近似 id 动作与 P-i 抢提并存 `N16_near_with_race`（58 974）成立。把近似 id 这个独立的子自动机也乘进去的 `N16_all`（`VK = 2`，600 s，256 091 845）与 `N16_all_vk1`（900 s，468 286 536）未完，无违例，**有界**（这两条跑在“诚实方当天撤销对手提案”加入 `Urgent` 之前的模块上，R12-6）。`InvNuRoom`（ν 的上限 12 从未被取到）各运行成立，ν 最大 6（`VK = 2`）。

#### R12-4.8　C.2 第 10 项：入金待审查后可用（§10.4 v16；知-105 (a)(b) 代定）—— **闭合（小模型）：v16 规则 + (a)(b) 下七条不变量穷尽成立；伪造来源两种事件都被拒；v16 字面（不带 (a) / (b)）各有一条反例，正是知-105 所列的两个风险；十条变异全部查出**

模块 `CoreV16Hold`（本轮新写，抽象见 R12-2 (8)）。两笔入金、每笔 2 个单位、至多一笔伪造铸造、块高至 5、导入时延 1 块；对手同开：他址合约事件、被换下的前任锚登记在换下后发事件、换锚登记、停滞、强制扣减、退出。

- **正控（v16 规则 + (a) 锁随额度走 + (b) `bal_cov_v1` 按锚登记地址分键）**：`InvHeldNotSpent ∧ InvUnlockNeedsCover ∧ InvUnlockAfterSwap ∧ InvForgedContained ∧ InvExitIncludesHeld ∧ InvExitNoForged ∧ InvUnlockContinues` 穷尽成立——锁存前 `H16_text`（21 956 394）；锁存后 `H16_text_latch`（21 956 394）；锁存后专家见证被俘获 `H16_text_latch_expcap`、守卫者复核被俘获 `H16_text_latch_guacap`（各 21 956 394——合取之下一层诚实即够）；导入时延 2 块 `H16_text_dly2`（28 074 666）；两笔伪造 `H16_text_nf2`（23 436 370）。三笔入金的削减配置：`H16_nd3_plain`（410 381）、带停滞 `H16_nd3_stall`（107 762）、带伪造来源与换锚登记 `H16_nd3_src`（3 849 577）；三笔入金的全配置 `H16_text_nd3` 7 014 万未完（按 PID 停止，**有界**，无违例）。
- **伪造来源负控（V108 复审 M-3；附录 C.2 第 10 项 v16）**：导入只按事件签名收（v15 口径，`anysrc`）且 `bal_cov_v1` 按片 ⇒ `InvUnlockNeedsCover` 违例：他址合约 X 的事件（`H16n_src_anysrc_rogue_only`，`traces/C2-10_neg_forged_source_event_of_a_foreign_contract_…`）、被换下的前任在换下后新发的事件（`H16n_src_anysrc_oldreg_only`）各自都解锁了未被覆盖的入金；伪造铸造随之成为可用额（`H16n_src_anysrc_by_shard_forged`，`InvForgedContained` 违例）。v16 规则（发出地址 = 导入时 `Vault.currentReg()`）下两种事件都进不来（上面的正控即带这两个对手）。
- **知-105 (a)：强制扣减动用的待审查额**。v16 字面（进入收方后不带锁，`no_travel`）⇒ `InvForgedContained` **违例**（`H16n_a_no_travel`，`traces/C2-10_neg_forced_debit_without_travelling_hold_…`）：伪造铸造 → 对本账户的一笔强制扣减 → 该金额在收方即是可用额。其余六条在该字面下仍成立（`H16o_a_no_travel_rest`，45 084 754）——即 v16 字面的外溢面确如知-105 (a) 所写、限于强制扣减的收方。(a) 代定（锁随额度走：收方持一条同入金号的待审查记录）⇒ 成立，且“伪造的待审查单位停在收方”可达（`H16p_travel`，探针）。v15 的“强制扣减只动可用额”（`forced_spendable_only`）下七条同样成立（`H16o_forced_spendable_only`，11 421 966）——差别只在扣不扣得到，不在安全。
- **知-105 (b)：`bal_cov_v1` 的键**。当前锚登记 A 在被换下**之前**导出一条偏大的事实（`ADef`，§10.4 的前提之外——当前锚登记属被信任的一环）：v16 字面（按片不按地址，`cov_by_shard`）⇒ `InvUnlockAfterSwap` **违例**（`H16n_b_by_shard_adef`，`traces/C2-10_neg_cov_by_shard_…`）——换到 B 之后铸出的入金仍被 A 留下的偏大值直接解锁，换址恢复不了审查（§6.3 v16 所记失效模式）。(b) 代定（按锚登记地址分键、解锁只读当前地址的那一格）⇒ 成立（`H16_b_by_reg_adef`，51 457 750）。没有缺陷锚登记时两种键都成立（`H16_by_shard_only` 19 089 086；v16 字面两处都不改、无伪造铸造 `H16_text_by_shard` 22 791 218）。
- **观察（两条规则互为纵深）**：(b) 开时，即便导入不核来源（`anysrc`），七条仍成立（`H16o_src_anysrc_by_reg`，40 214 480）——他址事件落进它自己地址的那一格，解锁从不读它。即按地址分键不只治 (b) 的失效模式，也是 M-3 的第二道闸；M-3 的来源核对仍须保留（它还管去重键与 `bal_cov` 不被垃圾事实占用）。“换下前发出、换下后才导入的前任事实不收”（导入时刻口径）与“按发出时刻收”（`emit_time`）在模型内无安全差别（`H16o_src_emit_time` 28 377 774、按片 `H16o_src_emit_time_by_shard` 21 153 882 都成立）：前任若在任时就有缺陷，按片时两种口径同样违例（上一条），按地址时同样成立；v16 取“导入时刻”是保守取法，代价只在活性，如文稿所写。
- **其余负控**（全部查出）：用户扣减动用待审查额 `H16n_spend_held`（`InvHeldNotSpent`）；不核覆盖即解锁 `H16n_no_cover`、停滞中超时解锁 `H16n_timeout_unlock`（`InvUnlockNeedsCover`）；“本块有新事实才解锁”（v15 字面）`H16n_need_new_fact`、三笔入金 `H16n_nd3_need_new_fact`（`InvUnlockContinues`）；退出权益不含待审查额 `H16n_exit_spendable`（`InvExitIncludesHeld`）；锁存前专家见证被俘获 `H16n_prelatch_expcap`、锁存后两层都被俘获 `H16n_latch_bothcap`（`InvForgedContained`——都在前提之外：锁存前的放款谓词只有专家一层）；专家被俘获时退出钉住含伪造铸造的状态 `H16n_exit_forged_expcap`（`InvExitNoForged`，同为前提之外）。探针：解锁可达（`H16p_unlock`）、一条事实之后连续两块各解锁一笔（`H16p_two_unlocks`）、三笔全部解锁（`H16p_nd3_all_unlocked`）。
- **锁存前后两种谓词**：安全面上的差别就是上面两条前提之外的负控——锁存前专家见证一层被俘获即可让伪造铸造被“覆盖”，锁存后须两层同被俘获。延迟的平均值不是 TLC 能给的量（C.5，N/A）；模型内覆盖到解锁的最短路径在两种谓词下相同（检查点 → `DLY` 块后导入 → 下一个块末）。

#### R12-4.9　C.5 观察项

- **特性 253（“父头未知 ⇒ 弃权”）在冷重启配置下对出块活性的影响**——可建模的部分建了一个抽象 `CoreV16Abst`（R12-2 (9)；9 席、7 席定块、2 席拜占庭；**不是**共识协议模型）：
  - 旧规则（无记录的席跳过检查照签）：回退块可定块，当且仅当“无记录的诚实席 + 拜占庭席”≥ 定块门限——`A16n_old_back`（至多 7 席无记录，`InvNoBackFinal` 违例，`traces/C5_feature_253_off_…`）；**没有拜占庭席也可达**（`A16o_old_back_byz0`：诚实提议者自己没有记录、时钟偏慢即出回退块，其余无记录的席照签——V91 所述“诚实提议者时钟偏慢也会无意触发”）；无记录的席 ≤ 4 时不可达（`A16o_old_back_klack4` 成立）。
  - 253 开：`InvNoBackFinal` 成立；出块等取回——没有定块的轮数最多 = 取回时延的上限（`FMAX = 1 / 3 / 5` 轮 ⇒ 2 / 3 / 5 轮；`FMAX = 1` 时的 2 轮是两名拜占庭提议者的轮次），其后首个诚实提议者的那一轮定块（`PLive` 成立，`A16_f253_fmax*`，至 28 992 655 个状态）。**没有任何来源给得出链头块头时永不出块**（`A16n_f253_nosrc`，`PLive` 违例）——f-253 的取回是“本地见证块头库 → 守卫者位 22”，两处都给不出时即停；全体都有记录时 253 无代价（`A16_f253_nosrc_klack0`）。
  - 旧规则在同一配置里也并不更快：无记录的诚实提议者出的回退块凑不足门限时同样空转，最多 6 轮（`A16o_old_live`）。
  - **弃权频率**不是模型检查能给的量（N/A）；**取回时延**在模型里是参数，量出的结论是“停摆轮数 = 取回时延”，按 f-253 的退避（0.5 s 起、30 s 封顶）是秒到分钟的量级，在 CRV 模型的粒度（天）下为 0。**与 `rotmono` 推迟轮换的叠加**：253 激活后回退块不可定块（上），`rotmono` 的触发条件不出现，叠加为零；253 未激活时回退块可定块，其后 `rotmono` 的代价见 R12-4.5。EBMR 恢复块一支按 v16 不入模（余-78 N/A）。
- **`fbwait` 下回落支的额外等待**：`NEWFBWAIT`（P-iii 经回落支执行时距 `readyAt` 的天数）见 R12-4.1；出现**频率**与分布不是模型检查能给的量（N/A）。
- **合跑配置中 `rotmono` 推迟轮换的时长**：见 R12-4.5（锚登记照常：`SPLAG` 天；锚登记停证：停证时长 + 其后的恢复路）；**频率** N/A。
- **锁存前 `RecheckAbsent` 频率、入金待审查在两种谓词下的平均延迟**：统计量，N/A（R12-4.8 末条）。

#### R12-4.10　C.2 第 12 项：两条大回归对与两条大的全开重放 —— **两条回归对与第十轮逐值相同；全开重放一条成立、一条违例并带出 N12-3（无人提 P-i）**

- **回归对（`V13 = V14 = {}`，对第十轮定稿模块的原运行）**：`R16_D12_8b_pii_then_piii` 成立，94 625 846（TLA-10 `D12_8b_pii_then_piii`：94 625 846）；`R16_D12b_6_ovh_cap_exit` 成立，160 477 487（TLA-10 `D12b_6_ovh_cap_exit`：160 477 487）。两对的不同状态数与生成状态数都与第十轮**逐值相同**（`cmp16.py` 的比对行记在 `results.log` 的 `NOTE` 里）——即第十一、十二轮加进模块的全部开关在关掉时不改变状态图，在这两个最大的配置上也成立。
- **全开重放（v16 文稿：`V13 = V14 = ALL`）**：
  - `D12_3b_spring_capto28_iso`（小届跳板、落点届诚实、隔离，恒 7 天）⇒ `D16_12_spring_capto28_iso` **成立**（63 293 455；TLA-10 的 v12 文稿下为 62 603 550；规则与幽灵量都多了，数不同是应有的），量出背离总时长 47 天、背离至换回 24 天，与 TLA-10 相同。
  - `D12o_5_xhead_veto3_lat1_mono_ns`（三个被作废的否决、作废晚 1 天、非严格块头时间；**`PiUrg = FALSE`、见证链可断**）⇒ `D16_12_xhead_veto3_lat1_mono_ns` **`InvRecoverReachVeto` 违例**（3 548 735 处）。不是 (d) 的已知代价那一类（见证链在迹里第 53 天才断，界第 54 天已破）：成因是 `nodisp2` 下无人提 P-i——**N12-3**（R12-5）。加上“P-i 当天提”后同一重放在见证链完好时成立、见证链可断时对宽界成立（数见 N12-3）。

### R12-5 发现与建议

本轮没有发现盗取、多付、改去向类问题，**没有发现须改 CRV 字节之处**。v14 / v16 的四条节点规则与 guest 约束（`nodisp2`、`fbwait`、单调包络、`rotmono` v16 起点）、ν 的两条节点规则（CRV-NODE-17 / 18 v16）、D2-15 v14 的多片口径、§10.4 v16 的来源钉死在模型内都起作用——各自的负控（去掉 / 改回旧字面）全部查出，正控在其写明的前提下成立。须主会话定口径的三条（N12-3、N12-1、N12-2），都落在节点规则 / 披露上；另有观察 O12-1…O12-9。其中 **N12-3 是文稿所引数字（18 / 23 / 48 天）的一个未成文前提，建议在冻结前补一句节点规则**。

#### N12-3（中；CRV-NODE-13 v14 (d2) / GBC-29 (d2) / I-64 v14 / I-75 v14 / §4.11 说明 25 订正第 3 条 / 知-94 v14；节点规则缺一句，不改 CRV 字节）`nodisp2` 之后，超龄链在成熟读口可用时只剩 P-i 一条恢复路，而文稿没有一条节点规则规定“谁、何时提 P-i”

- **事实**：C.2 第 12 项的全开重放 `D16_12_xhead_veto3_lat1_mono_ns`（TLA-10 `D12o_5_xhead_veto3_lat1_mono_ns` 的常量——其中 `PiUrg = FALSE`：没有人有义务提 P-i）在 v16 文稿下 `InvRecoverReachVeto` **违例**（355 万个状态处；`traces/N12-3_…`）。迹：第 28 天 129 席届记录出现（t₀），链自第 27 天超龄、成熟读口可用——`nodisp2` 使 129 席成员与 D2 都不为 P-iii 签名（照规则），而 P-i 没有人提：其后 25 天什么都没有发生，恢复时刻越过 t₀ + 25 d。对照（清单 `91a`）：同一重放、见证链完好、仍无人提 P-i `D16n_12_veto3_nopiurg_witok` 违例 `InvRecoverReachVeto`；**P-i 当天提**（`PiUrg`）、见证链完好 `D16_12_veto3_piurg_witok` 成立（1 075 450，恢复 36 天）；P-i 当天提、见证链可断，对宽界 `44 + k(3 + 时延)` `D16_12_veto3_piurg_wide` 成立（81 862 479，50 天）。A 组配置、见证链完好：无人提 P-i ⇒ “≤ 24 天”违例（`V16n_n3_nopiurg_witok_pb24`，违例 `PB24`），量出 84 天（`V16o_n3_nopiurg_witok_track`，791 960，随时域增长）；**同一配置在 v13 文稿下不依赖 P-i**（`V16o_n3_nopiurg_witok_v13text`：`PB24` 成立，24 天）；P-i 当天提时 v16 文稿下 24 天（`V16_n3_piurg_witok_pb24` 成立）。见证链可断档同理（R12-4.3：不带 `PiUrg` 56 天、随时域增长）。
- **为什么算一条发现**：v13 及以前，恢复由诚实方主动走 P-iii（CRV-NODE-13：129 席自证 + D2 联署 + 提交），不依赖 P-i。`nodisp2`（v14 文稿）让诚实方在“链超龄 ∧ 成熟读口可用”时**不签** P-iii、把路让给 P-i——但 P-i 在文稿里只是“无许可、任何人可提”，**没有义务人**：CRV-NODE-1…18、GBC-29 没有一句要求任何诚实进程去提它。I-64 v14 的 23 天、I-75 v14 的 18 / 48 天、TLA-11 的候选运行、v14 所引的数与本轮全部正控，都带着模型开关 `PiUrg`（P-i 一可提就有人提）；这个前提没有落成规则。对手没有理由替诚实方提（他抢提只在想顶掉别的提案时，R13-L3）。
- **后果**：只涉活性——无人提时链一直超龄（授权不恢复，51 天后失去以太坊侧的 D1 刹车资格），直到成熟读口失效（那时 `nodisp2` 不再拦 P-iii）。不动资金去向。实现上“提交者 / 监护进程顺手提一笔 P-i”很自然，但多版本并存下不能靠默契。
- **建议**（主会话定）：在 CRV-NODE-13 v14 (d2) / GBC-29 (d2) 的同一句补义务——“(d2) 的判定为真（链已超龄且成熟读口可用）且格内没有未过期的 P-i 时，本席的提交进程 MUST 在一个粒度内提交 `proposeChainOp(P-i, c)`（无许可、不带签名；已有人提则回退无害）”；I-64 v14 / I-75 v14 的前提写明“P-i 当日提出”；门禁 73 加“超龄 ∧ 成熟读口可用 ∧ 格空 ⇒ P-i 被提出”的向量。**三原则**：① P-i 写入什么仍由合约判据把关（成熟头、龄、成形），提交义务不放宽任何授权；② 无新角色——任何一席的提交进程即可，仍无许可；③ 治本——`nodisp2` 把超龄链的恢复路由 P-iii 改到 P-i，就须把“提交”这一步的责任同时写进规则，否则 18 / 23 / 48 天都悬在一个未成文的前提上。

#### N12-1（低–中；CRV-NODE-3 v16 `rotmono` / §4.11 说明 23 订正第 1 条 / D3-14 (b) v16 / 知-98；节点规则与披露，不改 CRV 字节）`rotmono` 把“纯签名轮换”与“锚登记是否在登记检查点”耦合了起来：一个已被认证的回退块 + 其后锚登记停证 ⇒ 诚实链停在回退块前，停证够长即超龄

- **事实**（R12-4.5）：单调包络下三条 `InvNoFalse*` **只凭 `tseff` 就穷尽成立**（`V16o_5a_tseff_only_e9`，2 193 万）；`rotmono` 在包络之上不再添安全结论，添的是代价。锚登记照常时代价很小——跨过回退块的那一次 `rotate` 推迟恰 `SPLAG` 天（起点检查点的登记时延），不超龄。锚登记**同时停证**时：跨过回退块的 `rotate` 在整个停证期间都不签；停证长于“离超龄的余量”则链超龄，恢复 = 超龄日 + 21 天（P-i）且须锚登记已恢复（`V16o_5a_out12_45_d2tgt`：受阻段 39 天）；锚登记不回来就没有恢复路。对照：去掉 `rotmono`，同一配置下链在停证期间照常轮换、不超龄（`V16o_5a_out12_30_d2tgt_norm`）。
- **为什么算一条发现**：v13 及以前，纯签名轮换的链（一切 D2 链、窗后的 129 席 D1 链）不依赖锚登记——这是“D2 被俘获 / 锚登记停证时 D1 仍握有刹车”的基础之一。v16 起点把 `rotate` 的可签性系在“有一个状态块在回退块之后的检查点已被登记”上；登记要 D2 域（守卫者）与见证链配合。于是“**一个回退块已被认证** ∧ **被俘获的 D2 不再登记检查点**”时，诚实 D1 链在 26 天后超龄（`approve / signAlive / rotate` 停），51 天后失去以太坊侧的刹车资格；没有 `rotmono` 时它只会照常轮换。CRV-NODE-3 v16 的代价句写了“诚实链可停在回退块之前并超龄……不新增停摆来源”，按“停证 ≥ 约 35 天本来就走退出”这一条读是对的；但“停证 17–35 天”这一段里它是新增的：原先链不超龄，现在超龄并在锚登记恢复后另等 21 天。
- **可达性如实**：前提“一个回退块被认证”很窄——只在投票侧“父头未知跳过检查”的窗内（V91），特性 253 激活后在模型里不可达（R12-4.9）；目标是诚实 D1 链时还要 D2 被俘获。所以定为低–中。
- **候选**（主会话定）：(A) **保留 `rotmono`，把代价句与披露写实**——“锚登记照常：推迟一个登记时延（≤ 约 1–2 天）；锚登记停证：停证期间不轮换，停证超过离超龄的余量则超龄，恢复 = 超龄日 + 21 天且须锚登记恢复”，并写明这是对纯签名轮换新增的锚登记依赖；(B) **去掉 `rotmono`**——包络已按构造使第二支对诚实链恒假（本轮与第十一轮 `TsBack = 0` 档两次穷尽），`rotmono` 只剩“guest 的包络算错时的第二道闸”这一纵深作用；(C) 保留 `rotmono` 但给起点一个兜底——锚登记连续 N 天没有新登记时，起点退回“本机已核的最近检查点”（不要求已登记）。**三原则**：(A) 不放宽任何判据（①）、无新角色（②），但它保留了一条由对手可触发的活性耦合；(B) 去掉的是一条在模型里已无安全作用的规则，①的论证依赖“包络由两套 guest 按构造保证”这一前提，属主会话判断；(C) 是给节点规则加一个时间兜底，近于治标（③），不建议。本轮倾向 **(A)**（不动 v16 已定的规则，只把代价写准），同时把 (B) 的机检事实如实交出。

#### N12-2（低；D2-5 v14 / §4.5 说明 8 / I-79 v14 (v) / 附录 C.1 第 6 项；节点规则前提与披露，不改 CRV 字节）“已解绑席不计入作废”的缺口对一般支不止 35–37 天：最新届在链超龄时是 35–58 天

- **事实**（R12-4.6 (5)）：D2-5 (b)(c) 原文——非最新届叫停至 `snapshot + 30 d`、(c) 终点 `+ 37 d`；**最新届若超龄，叫停至届龄 51 d、(c) 终点为其后 7 d = 58 d**。D2-15 v14 的绑定期：一般支 35 天、窗内小届 53 天。量出：证明步不计已解绑席时，作废不可达的届龄区间是——一般支非最新届 35–37 天（3 天）、窗内小届 53–58 天（6 天）、**一般支最新届且链超龄 35–58 天**。D2-5 v14 与附录 C.1 第 6 项只写了前两个数（“若改取一般支 ≥ 37 d + `δ_max`”也是按非最新届算的）。
- **影响**：只涉“叫停的作废”（活性）；授权类不受影响（`InvI15 / InvI16 / InvI79` 在同一运行里成立）。要成立须：129 席链的 CRV 轮换停滞 35 天以上（本身已是超龄、走恢复路的状态），且同届诚实席里至少“多数余量”那么多人在该届之后不再入届并完成解绑。D2-5 v14 的节点规则（已解绑而未弃钥的席照签作废）在无人卖钥时使作废全程可达（`B16_void5_gen_latest_oblige`）。
- **建议**（主会话定）：(i) 把 D2-5 v14 / 说明 8 / I-79 v14 (v) 的口径写全——“一般支：非最新届 35–37 d、最新届且链超龄 35–58 d；窗内小届 53–58 d”，不改 35 / 53 天（用户 11-29 裁定的数）；或 (ii) 若要消除缺口而不动绑定期，可把最新届超龄后的叫停发出期与 (c) 终点收进 35 天之内——那是改 CRV 的 `AGED_STOP_MAX` 判据，**须改字节，不建议**。**三原则**：(i) 只是把证明前提写实，不放宽（①）；无新角色（②）；缺口的成因是“刹车发出期（51 d）长于一般支绑定期（35 d）”，治本只能二者取一（延长一般支绑定期到 58 d + `δ_max`，属改用户裁定的数），本轮不代拟。

#### 观察项

- **O12-1（附录 C.1 第 1 项负控栏对 `tseff` / `rotmono` 写得过强）**：`InvNoFalseDev` 违例只在两条都去掉时复现（`V16n_5_neither_dev`）；单去 `rotmono` 不违例（`V16o_5a_tseff_only_e9`）；单去 `tseff`（`tsmono` 生效）同样不违例（`V16o_5a_rotmono_only_e9_coop` 1 019 万穷尽；不带 `Coop` 的 `V16o_5a_rotmono_only_e9` 1.45 亿未完、无违例，有界——这一条即第十一轮候选 `rotmono` 的情形，当时 4 631 万穷尽）。附录的预期应改成“两条同去 ⇒ 复现”。
- **O12-2（合跑没有带出新行为）**：`nodisp2 + (d) + fbwait + rotmono + tseff` 合跑在不回退、不停证的配置里与第十一轮候选单跑**状态数逐值相同**（1 637 万 / 1 700 万 / 8 007 万 / 8 555 万 / 8 154 万）——四条规则在这些配置里互不作用，TLA-11 对候选各自穷尽的结论直接成立。
- **O12-3（“执行联署迟到 ≥ 2 天 / 被作废否决一支 46 d”是恒 7 天届长的数）**：届长 {7, 9} 下量出 **48 天**（`V16o_1_xlat2_e79 / 3_e79`；恒 7 天 `D16o_1_xlat2_e7 / 3_e7` 46 天；被作废否决一支本轮未重跑）。说明 25 订正第 4 条、C.4 第 60 v14 项、知-94 的“约 46 d”宜写成“≤ a + 22 d（a ≤ 26）= 48 d；恒 7 天届长时 46 d”。不改规则。
- **O12-4（`nodisp2` 单独足够）**：见 R12-4.2——去原 (d) 后十条全部成立且状态数逐值相同；(d) 可删可留，由主会话定。
- **O12-5（按锚登记地址分键也是 M-3 的第二道闸）**：R12-4.8——(b) 开时即便导入不核来源，他址事件也解锁不了任何入金（落进它自己那一格）。来源核对仍须保留。
- **O12-6（两片时 `δ_max` 约束的是处理片）**：R12-4.6 (1)——片 S 的领先量在“自首个 `ts_P ≥ ts_S(H_last)` 的块起计”里抵消，承重的是处理片 P 的块头时间领先量与出块速率；I-79 v14 的行文宜点明对象。一般支在“单片式跨片相减”下领先 2 天仍成立（9 天余量），该变异对一般支不是有判别力的负例（门禁 `G-CRV-BIND` 的多片负例宜用窗内小届一支）。
- **O12-7（预置否决与 P-i 抢提的数）**：R12-4.7——P-i 抢提每段多出的时延 = 一次重收集（`max(RS, FL)` 天）；72 h 内作废得了的否决不论几个、预置与否，只把执行推后 `3 + 作废时延`；作废不及的每个约 26 天。知-94 v15 可据此填数。
- **O12-8（特性 253 的代价与前提）**：R12-4.9——253 开时回退块不可定块，出块停摆轮数 = 取回链头块头的时延；**两个来源都给不出链头块头时永不出块**（f-253 的取回已是持续重试，这一句只是把前提写明：至少一个守卫者位或本地见证块头库答得出）。
- **O12-9（“P-i 当天提时 38 天”是恒 7 天届长的数）**：R12-4.3——见证链可断、P-i 当天提，届长 {7, 9} 下恢复量出 **44 天**（至第 70 天穷尽，`PB44` 成立；至第 84 天有界同值）。说明 25 订正第 5 条 (i) / 知-94 的“`nodisp2` + `PiUrg` 量出 38 天”宜写成“≤ 44 d（恒 7 天届长时 38 d）”。宽界 44 天本身不变。

### R12-6 局限、未做与操作记录

**仅有界（不得当闭合结论引用）**：`N16_c_veto3_lat4`（260 554 033）、`N16_all`（256 091 845）、`B16o_void_gen_nonlatest_track`（2 450 034）、`H16_text_nd3`（70 143 021）、`N16_all_vk1`（468 286 536）、`V16o_5a_rotmono_only_e9`（145 323 684）、`V16_5_d2tgt_e79_t56`（148 005 625）、`V16_4_third_e789`（90 538 584）、`V16o_4_third_e79_veto1`（95 660 555）、`V16_3_a13_witbreak_e79`（149 804 541）、`V16_3_a13_witbreak_e79_t66`（72 939 239）、`V16_3_l4_witbreak_e79_t84`（67 783 474）、`V16o_3_gap_e79_witbreak_t77`（73 557 817）、`V16_3_l4_witbreak_e79`（19 579 840）、`V16o_3_gap_e79_witbreak`（14 602 085）、`V16_5_d1tgt_e79_nbk1`（47 908 410）、`V16_5_d2tgt_e79_t56_nbk1`（92 685 330）。 全部无违例；量出的最大值在有界行里只是下界。

**局限**

- `CoreV16D1Auth` 仍是一片一条链、天步长；块头时间的“一个粒度”是一天，`LagX / TsBack / SPLAG` 的幅度同此；届长只取 {7}、{9}、{7, 9}、{7, 8, 9}。`tseff` 的“回退事件”写法对 `LagX = 2` 精确、对 `LagX = 3` 高估对手（R12-2 (2)）。`rotmono` 的起点按“锚登记接受检查点 ⇒ 当天（或 `SPLAG` 天后）本机可见”建模；“本机已核”恒真（诚实成员总能复算自己已提交的状态），没有建“锚登记登记了一个本机核不过的检查点”。停证是一个固定区间（`RegOut … RegBack − 1`），没有建反复停证。
- 第 5a 项的“活性”是有界量（R12-2 (4)），带 `Coop`；没有做时序逻辑意义上的活性检查。
- **VIEW 约简**（R12-4.0a）：凡写“穷尽（VIEW）”的结论都依赖其校核；带 VIEW 的运行给出的反例迹不保证逐步可重放。
- `CoreV16Nu`：一条链一格、`gen` 不变、链恒超龄；对手的四样能力是枚举出来的，不是任意对手；`VK ≤ 3`。`CoreV16BKey`：仍一次只建一条 D1 链；跨片状态证明当作如实、即时；量出部分 n = 5、对手自始握 2 把钥、名册不补人（只在名册够大时计）。`CoreV16Hold`：小整数金额、两笔（削减配置三笔）入金、`K_UNLOCK = 1`、同一发出者只留最新一条待导入事实、单片。`CoreV16Abst` 是抽象，不是共识协议。
- R13-L3 第三支量的是“自 Working 再次到 129 起”的时长；“自第一次到 129 起”无界（Working 何时复回不由协议决定）。

**未做 / 未跑**

- **附录 C.2 第 8 项**（移交 ES-D4 项；待 ES-D4 定稿）、**第 9 项**（B18 / B21 第二人复核的四处缺口）：未做。
- **附录 C.2 第 11 项**（TLA-11 有界项扩大：`LagX = 3`、小届跳板 {7, 9}、`E5 = 3` {7, 9}、`B13_text_bykey_id` 四换钥日、`L13_all_nogate`）：**未跑**——清单 `lists/90_c2_11_12.sh` 的 `e5 / lag3t56 / spring / bykey / lag3` 各项已备（在 v16 文稿档与本轮视图下），按预算在开跑前撤出队列（`queue/done/9*_9x_*.notrun.sh`）。
- **附录 C.3**（第 13–17 项，非资金项）：未做。
- **本轮自己列而没有跑 / 没有跑完的**：被作废否决致占格一支在 v16 文稿下的重量（`lists/21_c1_1_veto.sh`，撤出队列）；目标 D1 链届长 9 至第 56 天、届长 {7, 9} 不限回退次数（`V16_5_d1tgt_e9_t56`、`V16_5_d1tgt_e79`，`.skip`）；`V16_5_d1tgt_e9_t36`、`V16_5_d1tgt_e9_t56_nbk1`（从清单删去）；`H16_text_nd3_nom2`、`N16_all_vk1_hk2`（`.skip`）；n = 7 的作废量出各条（`.skip`，由 n = 5 取代）；见证链可断档届长 {7, 9} 的两条长运行只各跑了 300 s（按 PID 停止）。逐条有 `NOTE`。
- 复审类产物（`〈内部文稿 es-d11-core-v15-review〉` 等）只在交接文档转述的范围内用到，未另读。

**操作记录**

- 全程只在源机器，未用台架；未改仓库、未改 CORE 文稿；未派子代理；只写 `v16/**` 与本 README 末尾的本节（追加前 1 237 773 字节的 SHA-256 `0d262752…4115`，追加前后核对相同，见 `v16/README_before_round12.sha / .size`）。
- **任一时刻一个 TLC JVM**（`.lock`），整轮一条串行队列（`q.sh`）；常规 8 线程、堆 6 GiB + 堆外 6 GiB；`〈源机器数据盘〉/niumeta-heavy-build.lock.owner` 为空且 1 分钟负载 < 12 时放宽到 16 线程（内存不变），每次放宽在 `results.log` 记 `NOTE relaxed run …`。单次上限 120–3 600 s（默认 2 400 s 以内；没有超过 3 600 s 的运行）。没有用 `pgrep -f / pkill -f`；只对 `.pids`（队列进程，及其自己的进程组一次）与 `runs/<名称>/jvm.pid`（JVM）里记录的 PID 发过信号。
- **偏离（如实）**：(1) 开工时为核一个新模块的语法，在源机器 `/tmp/nuchk/` 下跑过一次 SANY（解析器，1–2 秒；它另把标准模块解到 `/tmp`），当时队列里有一个 TLC 在跑——这一次既在 `/data` 之外留过临时文件（已删），也不在运行锁之内；其后的语法核对都经 `gen16.sh`（在锁内、`runs/` 下）。(2) 直接调用（不经队列清单）的冒烟运行 `S16_*` 共 13 条，同样取运行锁、逐条记入 `results.log`。
- **按 PID 停止的运行**：`S16_hold_smoke`（两次：`CoreV16Hold` 头两版过大）；`B16o_void_gen_nonlatest_track`（n = 7 取对称过慢）、`B16o_void5_gen_nonlatest_track`（第一版配置 3 070 万仍慢）；`H16_text_nd3`（7 014 万未完）；队列进程组一次（见下）。逐条有 `NOTE … stopped by PID`。
- **模块中途改动**（都在 `results.log` 有 `NOTE`）：
  - `CoreV16D1Auth.tla` 生成三次。第一次生成后跑了 6 条回归即停队列（按 `q.sh` 的进程组发 `TERM`），加幽灵量 `pis`、追踪量 `NEWFBWAIT`、改 `rmT` 的结束条件，回归清单在第二版上**整份重跑**（R12-4.0 的数全部出自第二版）。第三次（09:03）只改一行：`tseff` 关而 `tsmono` 生效时，`rotmono` 的起点不得越过回退块（此前起点跟的是“成熟读口还答得出”，在 `tsmono` 下回退块后仍答 `T_PEND` 天——对照运行 `V16o_5a_rotmono_only_e9` 因此误报违例；v16 文稿档各运行都带 `tseff`，该行对它们逐字等价）。改后重跑该对照、两对回归（相同）与两条文稿档运行（与改前逐值相同：30.6 万 / 115 万）；旧文本留作 `CoreV16D1Auth.before_spacc.tla`。
  - `CoreV16BKey.tla`：量出部分改过一次（只在名册够大时计缺口；修回幽灵量 `vgap` 的求值日）——清单 13 里 n = 7 的两条违例出自“退出请求使名册变小”这一模型假象，不用；回归对在改后重核相同。
  - `CoreV16Nu.tla`：`Urgent` 加“诚实方当天撤销对手那笔可撤销的提案”（此前对手的提案可被任意久留在格内，把 `NEWDONEAT` 撑大；不变量不受影响）；不带 `AdvOp` 的运行状态图不变，带 `AdvOp` 的五条重跑（同名运行取最后一次），`N16_all / N16_all_vk1`（有界）由 `N16_comb_*` 取代。
  - `CoreV16Hold.tla` 写了三版（头两版状态数过大）；清单 14 全部出自第三版。
- **清单订正**：(1) `lists/75`（特性 253）首次 9 条里 8 条因 `.cfg` 把常量写成 `0..7` 而解析失败，改成集合字面量后整份重跑（`15f`）；(2) `B16p_2s_direct_behind` 因 `.cfg` 不收负数字面量失败，改用 MC 定义重跑；(3) 清单 `15e` 里窗内小届的四条量出运行因退出日都在第 14 天届界之后而空跑（放行日晚于 (c) 终点），在 `15g` 用含第 13 天的退出日重做；`B16_void5_gen_latest_oblige` 首次用 `CONSTRAINT` 表达“无人卖钥”，TLC 对不满足约束的状态照查不变量而误报，改把前提写进不变量重跑；(4) `V16_5_d1tgt_e9_t56`、`V16_5_d1tgt_e79` 在开跑前被放进 `.skip`（当时判断同配置 42 天的运行跑不完——它其后在 1 493 s 穷尽了，5 097 万），两条没有补跑（预算）；相邻配置在清单 45 里（R12-4.5）；(5) 回归里 `R16e_fbwait_as_v14` 与第十一轮差 4 997 个状态，查明是本轮幽灵量 `pis`，另跑“只隐去 `pis`”的一条核对相同。同名运行一律以最后一次为准。
- **队列顺序与裁剪**（都在开跑前，`NOTE` 有记）：清单 24、26 改排到 40 之后（先跑余下的必须项）；其后按预算撤出 `46_c1_1_veto`、`94–98_9x_*`（C.2 第 11 项），清单 45 的单次上限降到 1 500 s 并删去两条；见证链可断档届长 {7, 9} 的两条长运行改为各跑 300 s（`killlist16.sh` 按 `jvm.pid` 停止）。
- 轮末核对：队列 12-02 20:45 以 `queue/STOP` 停止；`.pids` 里的三个进程（两次启动的 `q.sh`、按名单停运行的 `killlist16.sh`）全部已退出；`runs/*/jvm.pid` 无残留；`runs/*/states`、`runs/*/jtmp` 全部清空；校核用的状态图导出（`g.dot`）全部已删；`runs/` 共 354 个运行目录、28 MB；`results.log` 391 行运行记录；`traces/` 40 份；`/data` 之外没有留下文件（`/tmp/nuchk` 已删）。

### R12-7 全部运行一览（由 `v16/results.log` 生成；同名运行取最后一次）

| 运行 | 模块 | 结果 | 不同状态数 | 深度 | 用时 / 线程 | 追踪量 |
|---|---|---|---|---|---|---|
| `S16_smoke_fb_on_ns` | V16D1Auth | 成立（穷尽） | 474537 | 95 | 12 s/8 | fbage=24 rec=24 |
| `S16_smoke_ts` | V16D1Auth | 成立（穷尽） | 83051 | 41 | 7 s/8 | rmb=1 rmgap=1 |
| `S16_smoke_ts_idle` | V16D1Auth | 违例 InvRmIdle | 1019 | 11 | 3 s/8 |  |
| `S16_smoke_ts_c13` | V16D1Auth | 违例 InvRmNoAge | 31657 | 29 | 5 s/8 | rmb=18 rmgap=18 |
| `R16_D13_3_fb_on_ns` | V16D1Auth | 成立（穷尽） | 474537 | 94 | 13 s/8 | fbage=24 rec=24 |
| `R16_D13o_3_regout30_fb_on` | V16D1Auth | 成立（穷尽） | 359517 | 85 | 10 s/8 | fbage=24 |
| `R16_D13c_3_regout30_fbwait` | V16D1Auth | 违例 PNoExecOut | 4082 | 44 | 4 s/8 | fbage=25 |
| `R16_D13_6_a51_on_safe` | V16D1Auth | 成立（穷尽） | 287331 | 76 | 9 s/8 |  |
| `R16_D13x_6_ts_on_dev` | V16D1Auth | 违例 InvNoFalseDev | 2723 | 12 | 3 s/8 |  |
| `R16_D13_2_gap` | V16D1Auth | 成立（穷尽） | 1879293 | 133 | 35 s/8 | bgap=18 fbage=24 |
| `S16_smoke_a6` | V16D1Auth | 成立（穷尽） | 241215 | 95 | 11 s/8 | fbage=24 rec3=24 rec=24 |
| `R16_D13_2_l4_on` | V16D1Auth | 成立（穷尽） | 1520576 | 151 | 29 s/8 | bgap=46 bgaph=25 |
| `R16_D13_2_gap_adv` | V16D1Auth | 成立（穷尽） | 1970644 | 134 | 36 s/8 | bgap=18 fbage=24 |
| `R16_D13_6_c14_on_e7` | V16D1Auth | 成立（穷尽） | 1544825 | 151 | 30 s/8 | bgap=46 bgaph=25 |
| `R16_D13_6_a51_ovh_cap` | V16D1Auth | 成立（穷尽） | 5113069 | 96 | 68 s/8 | ovhc=50 fbage=24 ovha=25 ovh=50 |
| `R16_D13c_2_l4_nd2_t200` | V16D1Auth | 成立（穷尽） | 6674744 | 214 | 111 s/8 | bgap=46 bgaph=25 |
| `R16_D13n_6_ts_off_exec` | V16D1Auth | 违例 InvNoFalseExec | 4009828 | 35 | 85 s/8 |  |
| `R16_D13_6_ts_back0_lag2` | V16D1Auth | 成立（穷尽） | 6845400 | 61 | 152 s/8 |  |
| `S16_nu_smoke` | V16Nu | 成立（穷尽） | 498 | 127 | 2 s/8 | doneat=23 nu=2 bumptot=1 bumpep=1 |
| `R16_D13c_6_ts_on_rotmono_e9_t45` | V16D1Auth | 成立（穷尽） | 9714015 | 49 | 225 s/8 |  |
| `S16_bk_text_d0` | V16BKey | 成立（穷尽） | 1057859 | 111 | 24 s/8 | relageinv=47 |
| `R16_D13_6_ts_on_exec_e9_t45` | V16D1Auth | 成立（穷尽） | 12076455 | 50 | 256 s/8 |  |
| `S16_bk_gen_bg35` | V16BKey | 成立（穷尽） | 1573199 | 111 | 35 s/8 | relageinv=65 |
| `R16_D13_2_a13_text_track` | V16D1Auth | 成立（穷尽） | 15998844 | 96 | 190 s/8 | fbage=24 rec=44 pida=2 |
| `S16_hold_smoke` | V16Hold | 成立（穷尽） | 21956394 | 24 | 70 s/8 |  |
| `R16_V13_1b_ns_lt_e79_t63` | V16D1Auth | 成立（穷尽） | 15074751 | 72 | 352 s/8 | dev=24 |
| `S16_hold_probe` | V16Hold | 违例 ProbeNoTwoUnlocks | 2934 | 10 | 2 s/8 |  |
| `R16_V13c_2_gap_e79_nd2` | V16D1Auth | 成立（穷尽） | 16371711 | 115 | 286 s/8 | bgap=18 fbage=24 |
| `R16_D13_3_fb_on_sigkeep` | V16D1Auth | 成立（穷尽） | 22805431 | 98 | 332 s/8 | fbage=24 |
| `R16_D13f_7b_dev_e7` | V16D1Auth | 成立（穷尽） | 42209876 | 100 | 437 s/16 | npd=1 dev=23 |
| `R16e_gap_e79_nd2_as_v14` | V16D1Auth | 成立（穷尽） | 16371711 | 115 | 296 s/8 | bgap=18 fbage=24 |
| `R16e_fbwait_as_v14` | V16D1Auth | 成立（穷尽） | 280152 | 96 | 10 s/8 | fbage=24 rec=23 |
| `R16e_regout30_fbwait_as_v14` | V16D1Auth | 违例 PNoExecOut | 4813 | 45 | 4 s/8 | fbage=25 fbwait=2 |
| `N16_a_stale` | V16Nu | 成立（穷尽） | 378 | 127 | 2 s/8 | doneat=25 nu=2 |
| `N16n_a_stale_nonu` | V16Nu | 违例 InvNoStaleApproval | 147 | 37 | 2 s/8 |  |
| `N16o_a_stale_nonu_badexec` | V16Nu | 成立（穷尽） | 11794 | 149 | 2 s/8 |  |
| `N16_b_pi_hk2_fl0_rs0` | V16Nu | 成立（穷尽） | 372 | 126 | 2 s/8 | doneat=21 nu=2 bumptot=1 bumpep=1 |
| `N16_b_pi_hk2_fl0_rs1` | V16Nu | 成立（穷尽） | 494 | 126 | 2 s/8 | doneat=23 nu=2 bumptot=1 bumpep=1 |
| `N16_b_pi_hk2_fl0_rs2` | V16Nu | 成立（穷尽） | 615 | 126 | 2 s/8 | doneat=25 nu=2 bumptot=1 bumpep=1 |
| `N16_b_pi_hk2_fl1_rs0` | V16Nu | 成立（穷尽） | 373 | 126 | 3 s/8 | doneat=22 nu=2 bumptot=1 bumpep=1 |
| `N16_b_pi_hk2_fl1_rs1` | V16Nu | 成立（穷尽） | 494 | 126 | 2 s/8 | doneat=23 nu=2 bumptot=1 bumpep=1 |
| `N16_b_pi_hk2_fl1_rs2` | V16Nu | 成立（穷尽） | 615 | 126 | 2 s/8 | doneat=25 nu=2 bumptot=1 bumpep=1 |
| `N16_b_pi_hk3_fl0_rs0` | V16Nu | 成立（穷尽） | 375 | 127 | 2 s/8 | doneat=21 nu=2 bumptot=1 bumpep=1 |
| `N16_b_pi_hk3_fl0_rs1` | V16Nu | 成立（穷尽） | 498 | 127 | 2 s/8 | doneat=23 nu=2 bumptot=1 bumpep=1 |
| `N16_b_pi_hk3_fl0_rs2` | V16Nu | 成立（穷尽） | 620 | 127 | 2 s/8 | doneat=25 nu=2 bumptot=1 bumpep=1 |
| `N16_b_pi_hk3_fl1_rs0` | V16Nu | 成立（穷尽） | 376 | 127 | 2 s/8 | doneat=22 nu=2 bumptot=1 bumpep=1 |
| `N16_b_pi_hk3_fl1_rs1` | V16Nu | 成立（穷尽） | 498 | 127 | 2 s/8 | doneat=23 nu=2 bumptot=1 bumpep=1 |
| `N16_b_pi_hk3_fl1_rs2` | V16Nu | 成立（穷尽） | 620 | 127 | 2 s/8 | doneat=25 nu=2 bumptot=1 bumpep=1 |
| `N16p_b_pi_reach` | V16Nu | 违例 ProbeNoHExec | 108 | 30 | 3 s/8 |  |
| `N16o_b_base_hk2` | V16Nu | 成立（穷尽） | 124 | 124 | 2 s/8 | doneat=22 nu=1 |
| `N16o_b_base_hk3` | V16Nu | 成立（穷尽） | 125 | 125 | 2 s/8 | doneat=22 nu=1 |
| `N16p_b_bump_reach` | V16Nu | 违例 PNoBump | 51 | 18 | 2 s/8 |  |
| `N16n_b_pi_nobump` | V16Nu | 违例 InvPiNotVetoable | 67 | 7 | 2 s/8 |  |
| `N16n_c_xs_lit` | V16Nu | 成立（穷尽） | 1652 | 165 | 3 s/8 |  |
| `N16n_c_xs_lit_nopi` | V16Nu | 成立（穷尽） | 163 | 159 | 2 s/8 |  |
| `N16p_c_xs_text` | V16Nu | 违例 ProbeNoHExec | 27 | 27 | 2 s/8 |  |
| `N16n_b_noreread` | V16Nu | 违例 InvNoRevert | 64 | 18 | 2 s/8 |  |
| `N16o_b_noreread_done` | V16Nu | 成立（穷尽） | 870 | 130 | 2 s/8 | doneat=23 nu=2 bumptot=1 bumpep=1 |
| `N16_c_veto1_lat1` | V16Nu | 成立（穷尽） | 57732 | 171 | 4 s/8 | doneat=27 nu=2 bumptot=1 bumpep=1 |
| `N16_c_veto1_lat2` | V16Nu | 成立（穷尽） | 57726 | 171 | 2 s/8 | doneat=28 nu=2 bumptot=1 bumpep=1 |
| `N16_c_veto1_lat4` | V16Nu | 成立（穷尽） | 125067 | 176 | 4 s/16 | doneat=49 nu=4 bumptot=2 bumpep=1 |
| `N16_c_veto2_lat1` | V16Nu | 成立（穷尽） | 2037873 | 173 | 12 s/16 | doneat=27 nu=2 bumptot=1 bumpep=1 |
| `N16_c_veto2_lat2` | V16Nu | 成立（穷尽） | 2048010 | 173 | 12 s/8 | doneat=28 nu=2 bumptot=1 bumpep=1 |
| `N16_c_veto2_lat4` | V16Nu | 成立（穷尽） | 15278970 | 185 | 38 s/8 | doneat=75 nu=6 bumptot=3 bumpep=1 |
| `N16_c_veto3_lat1` | V16Nu | 成立（穷尽） | 33946775 | 175 | 66 s/8 | doneat=27 nu=2 bumptot=1 bumpep=1 |
| `N16_c_veto3_lat2` | V16Nu | 成立（穷尽） | 34440676 | 175 | 72 s/8 | doneat=28 nu=2 bumptot=1 bumpep=1 |
| `N16_c_veto3_lat4` | V16Nu | **有界**（未跑完，无违例） | 260554033 | 68(progress) | 602 s/8 | doneat=55 nu=8 bumptot=4 bumpep=1 |
| `N16_c_veto2_lat4_hk2` | V16Nu | 成立（穷尽） | 14442686 | 180 | 34 s/8 | doneat=75 nu=6 bumptot=3 bumpep=1 |
| `N16o_c_veto2_lat4_nopi` | V16Nu | 成立（穷尽） | 1562563 | 179 | 11 s/8 | doneat=72 nu=3 |
| `N16_d_near` | V16Nu | 成立（穷尽） | 14697 | 127 | 2 s/8 |  |
| `N16n_d_near_refuse` | V16Nu | 违例 InvNearNotExec | 417 | 32 | 2 s/8 |  |
| `N16_all` | V16Nu | **有界**（未跑完，无违例） | 256091845 | 42(progress) | 602 s/8 | doneat=34 nu=7 bumptot=3 bumpep=1 |
| `R16e_fbwait_as_v14_nopis` | V16D1Auth | 成立（穷尽） | 275155 | 96 | 10 s/8 | fbage=24 rec=23 |
| `V16_v1a_count` | V16D1Auth | 成立（穷尽） | 89825 | 27 | 7 s/8 |  |
| `V16_v1a_full` | V16D1Auth | 成立（穷尽） | 89825 | 27 | 122 s/8 |  |
| `V16_v1a_view` | V16D1Auth | 成立（穷尽） | 68171 | 26 | 91 s/8 |  |
| `V16_v1b_count` | V16D1Auth | 成立（穷尽） | 18245 | 25 | 5 s/8 |  |
| `V16_v1b_full` | V16D1Auth | 成立（穷尽） | 18245 | 25 | 35 s/8 |  |
| `V16_v1b_view` | V16D1Auth | 成立（穷尽） | 18245 | 25 | 33 s/8 |  |
| `V16_v1c_count` | V16D1Auth | 成立（穷尽） | 46887 | 34 | 6 s/8 |  |
| `V16_v1c_full` | V16D1Auth | 成立（穷尽） | 46887 | 34 | 69 s/8 |  |
| `V16_v1c_view` | V16D1Auth | 成立（穷尽） | 46887 | 34 | 64 s/8 |  |
| `V16_v1d_count` | V16D1Auth | 成立（穷尽） | 293343 | 26 | 16 s/8 |  |
| `V16_v1d_full` | V16D1Auth | 成立（穷尽） | 293343 | 26 | 471 s/8 |  |
| `V16_v1d_view` | V16D1Auth | 成立（穷尽） | 256716 | 26 | 458 s/8 |  |
| `V16_v1e_count` | V16D1Auth | 成立（穷尽） | 69492 | 47 | 6 s/8 | fbage=24 |
| `V16_v1e_full` | V16D1Auth | 成立（穷尽） | 69492 | 47 | 119 s/8 | fbage=24 |
| `V16_v1e_view` | V16D1Auth | 成立（穷尽） | 62184 | 47 | 103 s/8 | fbage=24 |
| `V16_v1f_count` | V16D1Auth | 成立（穷尽） | 198414 | 51 | 9 s/8 |  |
| `V16_v1f_full` | V16D1Auth | 成立（穷尽） | 198414 | 51 | 284 s/8 |  |
| `V16_v1f_view` | V16D1Auth | 成立（穷尽） | 159926 | 51 | 288 s/8 |  |
| `V16_v1g_count` | V16D1Auth | 成立（穷尽） | 13920 | 58 | 4 s/16 | fbage=24 |
| `V16_v1g_full` | V16D1Auth | 成立（穷尽） | 13920 | 57 | 27 s/16 | fbage=24 |
| `V16_v1g_view` | V16D1Auth | 成立（穷尽） | 10373 | 56 | 21 s/16 | fbage=24 |
| `V16_v1h_count` | V16D1Auth | 成立（穷尽） | 2791 | 25 | 4 s/16 |  |
| `V16_v1h_full` | V16D1Auth | 成立（穷尽） | 2791 | 25 | 8 s/16 |  |
| `V16_v1h_view` | V16D1Auth | 成立（穷尽） | 2791 | 25 | 7 s/16 |  |
| `B16r_text_d0` | V16BKey | 成立（穷尽） | 1057859 | 111 | 18 s/16 | relageinv=47 |
| `B16r_gen_bg35` | V16BKey | 成立（穷尽） | 1573199 | 111 | 23 s/16 | relageinv=65 |
| `B16r_and_d2` | V16BKey | 违例 InvI79 | 85773 | 64 | 5 s/8 |  |
| `B16r_text_d1_drift1` | V16BKey | 成立（穷尽） | 1057859 | 111 | 24 s/8 | relageinv=48 |
| `B16_2s_d0` | V16BKey | 成立（穷尽） | 1057859 | 111 | 25 s/8 | relageinv=47 |
| `B16_2s_dp1` | V16BKey | 成立（穷尽） | 1086489 | 111 | 26 s/8 | relageinv=48 |
| `B16_2s_dp1_ds1` | V16BKey | 成立（穷尽） | 1057859 | 111 | 17 s/16 | relageinv=48 |
| `B16_2s_ds1` | V16BKey | 成立（穷尽） | 1029229 | 111 | 25 s/8 | relageinv=47 |
| `B16_2s_dp0_drift1` | V16BKey | 成立（穷尽） | 1057859 | 111 | 24 s/8 | relageinv=47 |
| `B16_2s_drift2_blocks_hold` | V16BKey | 成立（穷尽） | 1057859 | 111 | 25 s/8 | relageinv=47 |
| `B16_2s_fastP` | V16BKey | 成立（穷尽） | 1057859 | 111 | 16 s/16 | relageinv=47 |
| `B16_2s_fastP_slowS` | V16BKey | 成立（穷尽） | 1057859 | 111 | 25 s/8 | relageinv=47 |
| `B16_2s_fastP_dp1` | V16BKey | 成立（穷尽） | 1086489 | 111 | 26 s/8 | relageinv=48 |
| `B16_2s_gen` | V16BKey | 成立（穷尽） | 1573199 | 111 | 36 s/8 | relageinv=65 |
| `B16_2s_gen_dp1_fastS` | V16BKey | 成立（穷尽） | 1601829 | 111 | 35 s/8 | relageinv=66 |
| `B16_2s_gen_drift2` | V16BKey | 成立（穷尽） | 1573199 | 111 | 35 s/8 | relageinv=65 |
| `B16n_2s_dp2` | V16BKey | 违例 InvI79 | 81827 | 62 | 5 s/8 |  |
| `B16n_2s_fastP_drift2` | V16BKey | 违例 InvI79 | 81167 | 62 | 4 s/8 |  |
| `B16n_2s_direct_ahead_drift2` | V16BKey | 违例 InvI79 | 82542 | 62 | 4 s/8 |  |
| `B16n_2s_direct_ahead_drift2_i15` | V16BKey | 违例 InvI15 | 125459 | 74 | 6 s/16 |  |
| `B16o_2s_direct_ahead` | V16BKey | 成立（穷尽） | 1057859 | 111 | 19 s/16 | relageinv=47 |
| `B16p_2s_direct_behind` | V16BKey | 成立（穷尽） | 184364 | 106 | 6 s/8 |  |
| `B16p_2s_first_release` | V16BKey | 违例 ProbeNoRelease | 85216 | 65 | 4 s/16 |  |
| `B16n_2s_gen_direct_ahead_drift2` | V16BKey | 成立（穷尽） | 1630459 | 111 | 24 s/16 |  |
| `B16_evict_bound` | V16BKey | 成立（穷尽） | 5801032 | 111 | 104 s/8 | relageinv=47 |
| `B16_evict_bound_2s` | V16BKey | 成立（穷尽） | 5959267 | 111 | 109 s/8 | relageinv=48 |
| `B16_evict_bound_gen` | V16BKey | 成立（穷尽） | 8649262 | 111 | 160 s/8 | relageinv=65 |
| `B16n_evict_free` | V16BKey | 违例 InvI79 | 41 | 18 | 3 s/8 |  |
| `B16n_evict_free_i15` | V16BKey | 违例 InvI15 | 29195 | 27 | 3 s/8 |  |
| `B16n_evict_free_gen` | V16BKey | 违例 InvI79 | 45 | 19 | 2 s/8 |  |
| `B16_cancel` | V16BKey | 成立（穷尽） | 5050575 | 121 | 111 s/8 | relageinv=47 |
| `B16_cancel_gen` | V16BKey | 成立（穷尽） | 7573725 | 121 | 162 s/8 | relageinv=65 |
| `B16n_cancel_first` | V16BKey | 违例 InvI79 | 249878 | 57 | 6 s/16 |  |
| `B16n_cancel_first_gen` | V16BKey | 违例 InvI79 | 56094 | 37 | 5 s/8 |  |
| `B16_sticky` | V16BKey | 成立（穷尽） | 1057859 | 111 | 24 s/8 | relageinv=47 |
| `B16_sticky_2s` | V16BKey | 成立（穷尽） | 1086489 | 111 | 18 s/16 | relageinv=48 |
| `B16n_nosticky` | V16BKey | 违例 InvI79 | 57255 | 52 | 4 s/8 |  |
| `B16n_nosticky_i15` | V16BKey | 违例 InvI15 | 115034 | 61 | 6 s/8 |  |
| `B16_sticky_wend15` | V16BKey | 成立（穷尽） | 1057859 | 111 | 24 s/8 | relageinv=47 |
| `B16n_nosticky_wend15` | V16BKey | 违例 InvI79 | 73842 | 59 | 4 s/16 |  |
| `B16n_void_gen_nonlatest` | V16BKey | 违例 InvVoidReach | 326 | 19 | 7 s/16 |  |
| `B16o_void_gen_nonlatest_track` | V16BKey | **有界**（按 PID 停止，无违例） | 2450034 | 40(progress) | 706 s/8 | vgagemax=22 vgagemininv=100 vgap=6 |
| `S16_bk_wend8_probe` | V16BKey | 违例 PA0 | 75 | 22 | 2 s/16 |  |
| `B16n_void_small_latest` | V16BKey | 违例 InvVoidReach | 632 | 20 | 7 s/16 |  |
| `S16_bk_wend8_probe2` | V16BKey | 违例 PE0 | 1036 | 26 | 2 s/16 |  |
| `H16_text` | V16Hold | 成立（穷尽） | 21956394 | 24 | 56 s/16 |  |
| `S16_bk_wend999_probe2` | V16BKey | 违例 PE0 | 1112 | 25 | 3 s/8 |  |
| `H16_text_latch` | V16Hold | 成立（穷尽） | 21956394 | 24 | 67 s/8 |  |
| `H16_text_latch_expcap` | V16Hold | 成立（穷尽） | 21956394 | 24 | 70 s/8 |  |
| `H16_text_latch_guacap` | V16Hold | 成立（穷尽） | 21956394 | 24 | 70 s/8 |  |
| `H16_text_dly2` | V16Hold | 成立（穷尽） | 28074666 | 22 | 90 s/8 |  |
| `H16_text_nd3` | V16Hold | **有界**（按 PID 停止，无违例） | 70143021 | 17(progress) | 238 s/8 |  |
| `H16_text_nf2` | V16Hold | 成立（穷尽） | 23436370 | 24 | 73 s/8 |  |
| `H16n_a_no_travel` | V16Hold | 违例 InvForgedContained | 103 | 5 | 2 s/8 |  |
| `H16o_a_no_travel_rest` | V16Hold | 成立（穷尽） | 45084754 | 24 | 124 s/8 |  |
| `H16n_b_by_shard_adef` | V16Hold | 违例 InvUnlockAfterSwap | 7163 | 8 | 3 s/8 |  |
| `H16_b_by_reg_adef` | V16Hold | 成立（穷尽） | 51457750 | 24 | 145 s/8 |  |
| `H16_text_by_shard` | V16Hold | 成立（穷尽） | 22791218 | 23 | 67 s/8 |  |
| `H16_by_shard_only` | V16Hold | 成立（穷尽） | 19089086 | 23 | 60 s/8 |  |
| `H16n_src_anysrc_by_shard` | V16Hold | 违例 InvUnlockNeedsCover | 1187 | 7 | 3 s/8 |  |
| `H16n_src_anysrc_by_shard_forged` | V16Hold | 违例 InvForgedContained | 1564 | 7 | 2 s/8 |  |
| `H16n_src_anysrc_oldreg_only` | V16Hold | 违例 InvUnlockNeedsCover | 1921 | 8 | 2 s/8 |  |
| `H16n_src_anysrc_rogue_only` | V16Hold | 违例 InvUnlockNeedsCover | 835 | 7 | 3 s/16 |  |
| `H16o_src_anysrc_by_reg` | V16Hold | 成立（穷尽） | 40214480 | 25 | 100 s/16 |  |
| `H16o_src_emit_time` | V16Hold | 成立（穷尽） | 28377774 | 24 | 92 s/8 |  |
| `H16o_src_emit_time_by_shard` | V16Hold | 成立（穷尽） | 21153882 | 23 | 73 s/8 |  |
| `H16n_spend_held` | V16Hold | 违例 InvHeldNotSpent | 42 | 4 | 2 s/8 |  |
| `H16n_no_cover` | V16Hold | 违例 InvUnlockNeedsCover | 60 | 4 | 2 s/8 |  |
| `H16n_timeout_unlock` | V16Hold | 违例 InvUnlockNeedsCover | 6539 | 9 | 3 s/8 |  |
| `H16n_need_new_fact` | V16Hold | 违例 InvUnlockContinues | 25931 | 10 | 3 s/8 |  |
| `H16n_exit_spendable` | V16Hold | 违例 InvExitIncludesHeld | 551 | 6 | 2 s/8 |  |
| `H16n_prelatch_expcap` | V16Hold | 违例 InvForgedContained | 5754 | 8 | 2 s/8 |  |
| `H16n_latch_bothcap` | V16Hold | 违例 InvForgedContained | 5229 | 8 | 3 s/8 |  |
| `H16n_exit_forged_expcap` | V16Hold | 违例 InvExitNoForged | 741 | 7 | 2 s/8 |  |
| `H16p_unlock` | V16Hold | 违例 ProbeNoUnlock | 5846 | 8 | 2 s/8 |  |
| `H16p_two_unlocks` | V16Hold | 违例 ProbeNoTwoUnlocks | 2175 | 10 | 3 s/8 |  |
| `H16p_travel` | V16Hold | 违例 ProbeNoHeldAtReceiver | 80 | 5 | 2 s/8 |  |
| `H16o_forced_spendable_only` | V16Hold | 成立（穷尽） | 11421966 | 24 | 35 s/8 |  |
| `N16_c_veto1_lat1_done` | V16Nu | 成立（穷尽） | 57732 | 171 | 3 s/8 |  |
| `N16n_c_veto1_lat1_done26` | V16Nu | 违例 PDone | 10405 | 44 | 3 s/8 |  |
| `N16_c_veto1_lat4_done` | V16Nu | 成立（穷尽） | 125067 | 176 | 4 s/8 |  |
| `N16n_c_veto1_lat4_done48` | V16Nu | 违例 PDone | 39225 | 65 | 3 s/8 |  |
| `N16_c_veto2_lat4_done` | V16Nu | 成立（穷尽） | 15278970 | 185 | 37 s/8 |  |
| `N16_b_pi_done` | V16Nu | 成立（穷尽） | 498 | 127 | 2 s/8 |  |
| `N16n_b_pi_done22` | V16Nu | 违例 PDone | 300 | 126 | 2 s/8 |  |
| `N16_all_vk1` | V16Nu | **有界**（未跑完，无违例） | 468286536 | 119(progress) | 902 s/8 | doneat=111 nu=5 bumptot=2 bumpep=1 |
| `N16_add` | V16Nu | 成立（穷尽） | 48692 | 132 | 3 s/8 | doneat=50 nu=3 |
| `N16n_add_nonu` | V16Nu | 违例 InvNoStaleApproval | 151 | 38 | 3 s/8 |  |
| `B16n_2s_gen_direct_ahead_drift9` | V16BKey | 违例 InvI79 | 40825 | 42 | 4 s/8 |  |
| `B16o_2s_gen_first_drift9` | V16BKey | 成立（穷尽） | 1573199 | 111 | 35 s/8 | relageinv=65 |
| `B16n_void5_gen_nonlatest` | V16BKey | 违例 InvVoidReach | 2087981 | 52 | 27 s/8 |  |
| `B16o_void5_gen_nonlatest_track` | V16BKey | 成立（穷尽） | 1172049 | 85 | 38 s/8 | vgagemax=37 vgagemininv=65 vgap=3 |
| `A16n_old_back` | V16Abst | 违例 InvNoBackFinal | 144 | 2 | 2 s/8 |  |
| `A16o_old_back_klack4` | V16Abst | 成立（穷尽） | 722 | 8 | 2 s/8 |  |
| `A16o_old_back_byz0` | V16Abst | 违例 InvNoBackFinal | 529 | 2 | 2 s/8 |  |
| `A16_f253_fmax1` | V16Abst | 成立（穷尽） | 641 | 4 | 2 s/8 | empty=2 |
| `A16_f253_fmax3` | V16Abst | 成立（穷尽） | 701346 | 5 | 6 s/8 | empty=3 |
| `A16_f253_fmax5` | V16Abst | 成立（穷尽） | 28992655 | 7 | 45 s/8 | empty=5 |
| `A16n_f253_nosrc` | V16Abst | 违例 PLive | 3801 | 31 | 2 s/8 |  |
| `A16_f253_nosrc_klack0` | V16Abst | 成立（穷尽） | 6 | 4 | 2 s/8 | empty=2 |
| `A16o_old_live` | V16Abst | 成立（穷尽） | 809 | 8 | 3 s/8 | empty=6 |
| `H16_nd3_plain` | V16Hold | 成立（穷尽） | 410381 | 18 | 7 s/8 |  |
| `H16_nd3_stall` | V16Hold | 成立（穷尽） | 107762 | 17 | 7 s/8 |  |
| `H16_nd3_src` | V16Hold | 成立（穷尽） | 3849577 | 21 | 18 s/8 |  |
| `H16n_nd3_need_new_fact` | V16Hold | 违例 InvUnlockContinues | 3229 | 10 | 2 s/8 |  |
| `H16p_nd3_all_unlocked` | V16Hold | 违例 ProbeNoThreeUnlocks | 8718 | 11 | 3 s/8 |  |
| `N16o_b_base_fl0_rs0` | V16Nu | 成立（穷尽） | 125 | 125 | 2 s/8 | doneat=21 nu=1 |
| `N16o_b_base_fl0_rs1` | V16Nu | 成立（穷尽） | 125 | 125 | 2 s/8 | doneat=22 nu=1 |
| `N16o_b_base_fl0_rs2` | V16Nu | 成立（穷尽） | 125 | 125 | 2 s/8 | doneat=23 nu=1 |
| `N16o_b_base_fl1_rs0` | V16Nu | 成立（穷尽） | 125 | 125 | 2 s/8 | doneat=21 nu=1 |
| `N16o_b_base_fl1_rs1` | V16Nu | 成立（穷尽） | 125 | 125 | 3 s/8 | doneat=22 nu=1 |
| `N16o_b_base_fl1_rs2` | V16Nu | 成立（穷尽） | 125 | 125 | 2 s/8 | doneat=23 nu=1 |
| `N16_comb_vk1` | V16Nu | 成立（穷尽） | 207239 | 139 | 4 s/8 | doneat=52 nu=5 bumptot=2 bumpep=1 |
| `N16_comb_vk1_hk2` | V16Nu | 成立（穷尽） | 201467 | 136 | 4 s/8 | doneat=52 nu=5 bumptot=2 bumpep=1 |
| `N16_comb_vk1_lat1` | V16Nu | 成立（穷尽） | 88510 | 134 | 4 s/8 | doneat=30 nu=3 bumptot=1 bumpep=1 |
| `N16_near_with_race` | V16Nu | 成立（穷尽） | 58974 | 130 | 3 s/8 |  |
| `B16o_void5_gen_latest_track` | V16BKey | 成立（穷尽） | 1330865 | 84 | 45 s/8 | vgagemax=58 vgagemininv=65 vgap=7 |
| `B16o_void5_small_latest_track` | V16BKey | 成立（穷尽） | 664555 | 84 | 22 s/8 | vgagemax=58 vgagemininv=47 vgap=6 |
| `B16n_void5_small_latest` | V16BKey | 违例 InvVoidReach | 174677 | 63 | 7 s/8 |  |
| `B16n_void5_gen_latest` | V16BKey | 违例 InvVoidReach | 102450 | 52 | 7 s/8 |  |
| `B16_void5_gen_latest_oblige` | V16BKey | 成立（穷尽） | 1517457 | 85 | 50 s/8 |  |
| `B16o_void5_gen_latest_oblige_sold_track` | V16BKey | 成立（穷尽） | 1517457 | 85 | 48 s/8 | vgagemax=58 vgagemininv=65 vgap=7 |
| `B16o_void5_gen_nonlatest_bg38` | V16BKey | 成立（穷尽） | 1048275 | 84 | 36 s/8 |  |
| `B16n_void5_gen_nonlatest_bg37` | V16BKey | 违例 InvVoidReach | 113495 | 54 | 5 s/8 |  |
| `B16o_void5_gen_latest_bg59` | V16BKey | 成立（穷尽） | 282993 | 80 | 10 s/8 |  |
| `B16o_void5_small_latest_bb59` | V16BKey | 成立（穷尽） | 347161 | 84 | 12 s/8 |  |
| `B16n_void5_small_latest_bb58` | V16BKey | 违例 InvVoidReach | 210812 | 69 | 7 s/8 |  |
| `B16r2_text_d0` | V16BKey | 成立（穷尽） | 1057859 | 111 | 24 s/8 | relageinv=47 |
| `B16r2_gen_bg35` | V16BKey | 成立（穷尽） | 1573199 | 111 | 36 s/8 | relageinv=65 |
| `B16n_void5_gen_latest_nooblige_nosale` | V16BKey | 违例 InvVoidReachNoSale | 101218 | 52 | 5 s/8 |  |
| `D16_1_gap_e7` | V16D1Auth | 成立（穷尽） | 1957134 | 134 | 42 s/8 | bgap=18 fbage=24 |
| `V16_1_gap_e7` | V16D1Auth | 成立（穷尽） | 204256 | 130 | 10 s/8 | bgap=18 fbage=24 |
| `D16_1_l4_e7_t200` | V16D1Auth | 成立（穷尽） | 7082567 | 214 | 134 s/8 | bgap=46 bgaph=25 |
| `V16_1_l4_e7_t200` | V16D1Auth | 成立（穷尽） | 1235096 | 213 | 31 s/8 | bgap=46 bgaph=25 |
| `D16_1_gap_adv_e7` | V16D1Auth | 成立（穷尽） | 2049720 | 133 | 43 s/8 | bgap=18 fbage=24 |
| `V16n_1_gap_e79_no_nd2` | V16D1Auth | 违例 InvBrakeGapTotal | 6687225 | 95 | 132 s/8 | bgap=18 fbage=24 bgaph=18 |
| `V16o_1_gap_e79_no_nd2_track` | V16D1Auth | 成立（穷尽） | 16624486 | 115 | 327 s/8 | bgap=21 fbage=24 bgaph=21 |
| `V16_1_gap_e79` | V16D1Auth | 成立（穷尽） | 16371711 | 115 | 329 s/8 | bgap=18 fbage=24 |
| `V16n_1_gap_e79_tight17` | V16D1Auth | 违例 PGap17 | 6524240 | 95 | 126 s/8 | fbage=24 |
| `V16_1_gap_e79_adv` | V16D1Auth | 成立（穷尽） | 16997451 | 116 | 348 s/8 | bgap=18 fbage=24 |
| `V16_1_gap_e79_hon` | V16D1Auth | 成立（穷尽） | 16997451 | 116 | 205 s/16 | bgap=18 fbage=24 |
| `V16o_1_xlat1_e79` | V16D1Auth | 成立（穷尽） | 16557731 | 115 | 335 s/8 | bgap=18 fbage=25 fbwait=1 |
| `V16o_1_xlat2_e79` | V16D1Auth | 成立（穷尽） | 17131121 | 115 | 197 s/16 | bgap=48 fbage=25 fbwait=2 bgaph=27 |
| `V16o_1_xlat3_e79` | V16D1Auth | 成立（穷尽） | 17697386 | 115 | 339 s/8 | bgap=48 fbage=20 fbwait=3 bgaph=27 |
| `D16o_1_xlat1_e7` | V16D1Auth | 成立（穷尽） | 4085006 | 155 | 76 s/8 | bgap=18 fbage=25 fbwait=1 |
| `D16o_1_xlat2_e7` | V16D1Auth | 成立（穷尽） | 4104773 | 154 | 77 s/8 | bgap=46 fbage=25 fbwait=2 bgaph=25 |
| `D16o_1_xlat3_e7` | V16D1Auth | 成立（穷尽） | 3605905 | 154 | 68 s/8 | bgap=46 fbage=20 fbwait=3 bgaph=25 |
| `D16_1_fb_ns` | V16D1Auth | 成立（穷尽） | 241215 | 95 | 10 s/8 | fbage=24 rec=24 |
| `D16_1_fb_stay_e79_ns` | V16D1Auth | 成立（穷尽） | 4217988 | 79 | 75 s/8 | fbage=24 rec=24 |
| `D16_1_fb_sigkeep` | V16D1Auth | 成立（穷尽） | 15023846 | 99 | 282 s/8 | fbage=24 |
| `D16_1_fb_sigkeep_e5_3` | V16D1Auth | 成立（穷尽） | 16986389 | 100 | 302 s/8 | fbage=24 |
| `D16p_1_regout30` | V16D1Auth | 违例 PNoExecOut | 4683 | 45 | 3 s/8 | fbage=25 fbwait=2 |
| `D16n_1_regout30_no_fbwait` | V16D1Auth | 成立（穷尽） | 359517 | 85 | 11 s/8 | fbage=24 |
| `D16p_1_regout37` | V16D1Auth | 违例 PNoExecOut | 5210 | 44 | 3 s/8 | fbage=25 fbwait=2 |
| `D16n_1_regout37_no_fbwait` | V16D1Auth | 成立（穷尽） | 400950 | 86 | 11 s/8 | fbage=24 fbwait=5 |
| `D16w_5_xhead_mono` | V16D1Auth | 成立（穷尽） | 3925 | 93 | 3 s/8 | rec=23 hage=2 |
| `D16w_5_xhead_veto1_lat0_mono` | V16D1Auth | 成立（穷尽） | 81576 | 108 | 7 s/8 | rec=26 hage=5 |
| `D16w_5_xhead_veto1_lat1_mono` | V16D1Auth | 成立（穷尽） | 81992 | 109 | 6 s/8 | rec=27 hage=6 |
| `D16w_5_xhead_veto2_lat0_mono` | V16D1Auth | 成立（穷尽） | 227524 | 110 | 9 s/8 | rec=29 hage=8 |
| `D16w_5_xhead_veto2_lat1_mono` | V16D1Auth | 成立（穷尽） | 286562 | 110 | 11 s/8 | rec=31 hage=8 |
| `D16w_5_xhead_veto3_lat0_mono` | V16D1Auth | 成立（穷尽） | 374266 | 112 | 13 s/8 | rec=32 hage=8 |
| `D16w_5_xhead_veto3_lat1_mono` | V16D1Auth | 成立（穷尽） | 484537 | 112 | 14 s/8 | rec=35 hage=8 |
| `D16w_5b_plat1` | V16D1Auth | 成立（穷尽） | 241215 | 95 | 11 s/8 | fbage=24 rec=24 |
| `D16w_4d_hold_stay_23d` | V16D1Auth | 成立（穷尽） | 135374 | 96 | 7 s/8 | fbage=24 rec=23 held=14 |
| `D16w_5_stay_e7` | V16D1Auth | 成立（穷尽） | 135374 | 96 | 7 s/8 | fbage=24 rec=23 |
| `V16n_1_l4_e79_no_nd2` | V16D1Auth | 违例 PGap48 | 21829681 | 103 | 410 s/8 | bgap=48 bgaph=48 |
| `V16_1_l4_e79` | V16D1Auth | 成立（穷尽） | 80071695 | 137 | 1530 s/8 | bgap=48 bgaph=27 |
| `V16n_1_l4_e79_tight47` | V16D1Auth | 违例 PGap47 | 19606644 | 102 | 365 s/8 |  |
| `V16_1_l4_adv_e79` | V16D1Auth | 成立（穷尽） | 85551747 | 137 | 1004 s/16 | bgap=48 bgaph=27 |
| `V16_1_l4_hon_e79` | V16D1Auth | 成立（穷尽） | 82267159 | 137 | 1597 s/8 | bgap=48 bgaph=27 |
| `V16_1_nox_adv_e79` | V16D1Auth | 成立（穷尽） | 81538715 | 137 | 1610 s/8 | bgap=48 bgaph=27 |
| `V16n_5_neither_dev` | V16D1Auth | 违例 InvNoFalseDev | 2688 | 12 | 3 s/8 |  |
| `V16n_5a_c13_noage` | V16D1Auth | 违例 InvRmNoAge | 31657 | 29 | 4 s/8 | rmb=18 rmgap=18 |
| `V16n_5a_c13_prm3` | V16D1Auth | 违例 PRm3 | 1482 | 14 | 3 s/8 |  |
| `V16o_5a_c13_track` | V16D1Auth | 成立（穷尽） | 493008 | 71 | 20 s/8 | rmb=18 rmgap=45 |
| `V16n_5_strict_idle` | V16D1Auth | 违例 InvRmIdle | 309 | 11 | 2 s/8 |  |
| `V16n_5_strict_regout_noage` | V16D1Auth | 违例 InvRmNoAge | 1700943 | 37 | 79 s/8 | rmb=16 rmgap=16 |
| `V16o_5_strict_track` | V16D1Auth | 成立（穷尽） | 10570 | 51 | 4 s/8 | rmb=1 rmgap=1 |
| `V16_5_eq_ok` | V16D1Auth | 成立（穷尽） | 7852 | 71 | 4 s/8 |  |
| `V16_5_eq_ok_regout` | V16D1Auth | 成立（穷尽） | 37139 | 71 | 6 s/8 |  |
| `V16_5a_live_d2tgt_e9` | V16D1Auth | 成立（穷尽） | 306422 | 71 | 14 s/8 | rmb=1 rmgap=1 |
| `V16n_5a_live_d2tgt_e9_prm1` | V16D1Auth | 成立（穷尽） | 306422 | 71 | 14 s/8 |  |
| `V16_5a_live_d2tgt_e9_lag0` | V16D1Auth | 成立（穷尽） | 268539 | 71 | 13 s/8 |  |
| `V16_5a_live_d2tgt_e9_lag2` | V16D1Auth | 成立（穷尽） | 364724 | 71 | 16 s/8 | rmb=2 rmgap=2 |
| `V16_5a_live_d2tgt_e79` | V16D1Auth | 成立（穷尽） | 1617920 | 57 | 52 s/8 | rmb=1 rmgap=1 |
| `V16_5a_live_d1tgt_e9` | V16D1Auth | 成立（穷尽） | 5085594 | 48 | 133 s/8 | rmb=1 rmgap=1 |
| `V16o_5a_out12_20_d2tgt` | V16D1Auth | 成立（穷尽） | 497991 | 94 | 19 s/8 | rmb=2 rmgap=2 |
| `V16o_5a_out12_30_d2tgt` | V16D1Auth | 成立（穷尽） | 544335 | 94 | 21 s/8 | rmb=12 rmgap=12 |
| `V16o_5a_out12_45_d2tgt` | V16D1Auth | 成立（穷尽） | 1150369 | 94 | 38 s/8 | rmb=18 rmgap=39 |
| `V16o_5a_out12_never_d2tgt` | V16D1Auth | 成立（穷尽） | 2917509 | 78 | 83 s/8 | rmb=18 rmgap=52 |
| `V16o_5a_out12_30_d2tgt_norm` | V16D1Auth | 成立（穷尽） | 545186 | 94 | 18 s/8 |  |
| `V16o_5a_out12_30_d1tgt` | V16D1Auth | 成立（穷尽） | 66329419 | 95 | 1762 s/8 | rmb=12 rmgap=12 |
| `V16o_5a_tseff_only_e9` | V16D1Auth | 成立（穷尽） | 21929998 | 67 | 516 s/8 |  |
| `V16o_5a_rotmono_only_e9` | V16D1Auth | **有界**（未跑完，无违例） | 145323684 | 54(progress) | 2401 s/16 | rmb=18 rmgap=43 |
| `V16_5_d1tgt_e9` | V16D1Auth | 成立（穷尽） | 50973297 | 47 | 1493 s/8 | fbage=24 |
| `V16_5_d2tgt_e9_t63` | V16D1Auth | 成立（穷尽） | 24977660 | 67 | 710 s/8 |  |
| `V16_5_d2tgt_e79_t56` | V16D1Auth | **有界**（未跑完，无违例） | 148005625 | 57(progress) | 2401 s/16 |  |
| `D16_5_d2tgt_e9_t45` | V16D1Auth | 成立（穷尽） | 12459320 | 49 | 337 s/8 |  |
| `V16_5_d2tgt_e9_t45` | V16D1Auth | 成立（穷尽） | 3276431 | 49 | 61 s/16 |  |
| `V16_5_d2tgt_e79_t56_ts0` | V16D1Auth | 成立（穷尽） | 3522958 | 60 | 96 s/8 |  |
| `V16o_5a_rotmono_only_e9_coop` | V16D1Auth | 成立（穷尽） | 10192883 | 71 | 346 s/8 | rmb=18 rmgap=54 |
| `R16b_D13_3_fb_on_ns` | V16D1Auth | 成立（穷尽） | 474537 | 95 | 12 s/8 | fbage=24 rec=24 |
| `R16b_D13_2_gap` | V16D1Auth | 成立（穷尽） | 1879293 | 133 | 35 s/8 | bgap=18 fbage=24 |
| `V16b_5a_live_d2tgt_e9` | V16D1Auth | 成立（穷尽） | 306422 | 71 | 14 s/8 | rmb=1 rmgap=1 |
| `V16b_5a_out12_45_d2tgt` | V16D1Auth | 成立（穷尽） | 1150369 | 94 | 37 s/8 | rmb=18 rmgap=39 |
| `D16p_4_third_reach` | V16D1Auth | 违例 PNoPiSmall | 10483 | 52 | 3 s/8 | fbage=24 |
| `D16_4_third_e7` | V16D1Auth | 成立（穷尽） | 1089649 | 125 | 24 s/8 | fbage=24 rec3=24 rec=24 |
| `V16_4_third_e7` | V16D1Auth | 成立（穷尽） | 130825 | 121 | 9 s/8 | fbage=24 rec3=24 rec=24 |
| `V16_4_third_e7_p24` | V16D1Auth | 成立（穷尽） | 130825 | 121 | 8 s/8 | fbage=24 |
| `V16n_4_third_e7_p23` | V16D1Auth | 违例 P3B23 | 35964 | 78 | 4 s/8 | fbage=24 |
| `V16_4_third_e79` | V16D1Auth | 成立（穷尽） | 16903561 | 121 | 330 s/8 | fbage=24 rec3=24 rec=24 |
| `V16_4_third_e79_t140` | V16D1Auth | 成立（穷尽） | 52971510 | 151 | 1071 s/8 | fbage=24 rec3=24 rec=24 |
| `V16_4_third_e789` | V16D1Auth | **有界**（未跑完，无违例） | 90538584 | 104(progress) | 1801 s/8 | fbage=24 rec3=24 rec=24 |
| `V16o_4_third_e79_strict` | V16D1Auth | 成立（穷尽） | 12590643 | 122 | 232 s/8 | fbage=24 rec3=23 rec=23 |
| `V16o_4_third_e79_v13text` | V16D1Auth | 成立（穷尽） | 17238507 | 121 | 297 s/8 | fbage=24 rec3=24 rec=24 |
| `V16o_4_third_e79_xlat2` | V16D1Auth | 成立（穷尽） | 18226366 | 121 | 351 s/8 | fbage=25 rec3=26 rec=26 fbwait=2 |
| `V16o_4_third_e79_veto1` | V16D1Auth | **有界**（未跑完，无违例） | 95660555 | 89(progress) | 1801 s/8 | fbage=25 rec3=28 rec=28 fbwait=4 |
| `D16_2_gap_e7_nd2only` | V16D1Auth | 成立（穷尽） | 1957134 | 134 | 40 s/8 | bgap=18 fbage=24 |
| `D16_2_l4_e7_t200_nd2only` | V16D1Auth | 成立（穷尽） | 7082567 | 214 | 133 s/8 | bgap=46 bgaph=25 |
| `V16_2_gap_e79_nd2only` | V16D1Auth | 成立（穷尽） | 16371711 | 115 | 326 s/8 | bgap=18 fbage=24 |
| `V16_2_gap_e79_adv_nd2only` | V16D1Auth | 成立（穷尽） | 16997451 | 115 | 342 s/8 | bgap=18 fbage=24 |
| `V16_2_gap_e79_hon_nd2only` | V16D1Auth | 成立（穷尽） | 16997451 | 115 | 346 s/8 | bgap=18 fbage=24 |
| `V16_2_a6_witok_nd2only` | V16D1Auth | 成立（穷尽） | 130825 | 121 | 8 s/8 | fbage=24 rec=24 |
| `V16_2_a13_witbreak_nd2only` | V16D1Auth | 成立（穷尽） | 4682992 | 93 | 87 s/8 | fbage=24 rec=38 pida=2 |
| `V16_2_l4_e79_nd2only` | V16D1Auth | 成立（穷尽） | 80071695 | 137 | 1558 s/8 | bgap=48 bgaph=27 |
| `V16_2_l4_adv_e79_nd2only` | V16D1Auth | 成立（穷尽） | 85551747 | 137 | 1733 s/8 | bgap=48 bgaph=27 |
| `V16_2_nox_adv_e79_nd2only` | V16D1Auth | 成立（穷尽） | 81538715 | 137 | 1580 s/8 | bgap=48 bgaph=27 |
| `V16_3_a13_witbreak` | V16D1Auth | 成立（穷尽） | 4682992 | 93 | 84 s/8 | fbage=24 rec3=24 rec=38 pida=2 |
| `V16n_3_a13_witbreak_pb37` | V16D1Auth | 成立（穷尽） | 4682992 | 93 | 84 s/8 | fbage=24 |
| `V16_3_a13_witbreak_e79` | V16D1Auth | **有界**（未跑完，无违例） | 149804541 | 80(progress) | 2402 s/8 | fbage=24 rec3=24 rec=44 pida=2 |
| `V16o_3_a13_witbreak_nopiurg` | V16D1Auth | 成立（穷尽） | 12006693 | 93 | 191 s/8 | fbage=24 rec=56 pida=2 |
| `D16_3_a13_text_replay` | V16D1Auth | 成立（穷尽） | 8216966 | 96 | 121 s/8 | fbage=24 rec=38 pida=2 |
| `D16o_3_a13_text_replay_nopiurg` | V16D1Auth | 成立（穷尽） | 17705274 | 96 | 241 s/8 | fbage=24 rec=56 pida=2 |
| `V16_3_l4_witbreak_e7` | V16D1Auth | 成立（穷尽） | 61928906 | 137 | 1076 s/8 | bgap=75 bgaph=52 pida=2 |
| `V16_3_a13_witbreak_e79_t56` | V16D1Auth | 成立（穷尽） | 26851007 | 64 | 438 s/8 | fbage=24 rec3=11 rec=31 pida=2 |
| `V16_3_a13_witbreak_e79_t66` | V16D1Auth | **有界**（未跑完，无违例） | 72939239 | 72(progress) | 1201 s/8 | fbage=24 rec3=20 rec=41 pida=2 |
| `V16_3_l4_witbreak_e79_t84` | V16D1Auth | **有界**（未跑完，无违例） | 67783474 | 68(progress) | 1201 s/8 | bgap=15 bgaph=15 pida=1 |
| `V16o_3_gap_e79_witbreak_t77` | V16D1Auth | **有界**（未跑完，无违例） | 73557817 | 72(progress) | 1201 s/8 | bgap=19 fbage=24 bgaph=18 pida=2 |
| `V16_3_l4_witbreak_e79` | V16D1Auth | **有界**（按 PID 停止，无违例） | 19579840 | 60(progress) | 306 s/8 | bgap=7 bgaph=7 pida=1 |
| `V16o_3_gap_e79_witbreak` | V16D1Auth | **有界**（按 PID 停止，无违例） | 14602085 | 59(progress) | 305 s/8 | bgap=8 fbage=24 bgaph=7 pida=2 |
| `V16_3_a13_witbreak_e79_t70_v0` | V16D1Auth | 成立（穷尽） | 127536406 | 78 | 2169 s/8 | fbage=24 rec=44 |
| `V16_5_d1tgt_e9_t30` | V16D1Auth | 成立（穷尽） | 2707284 | 35 | 76 s/8 |  |
| `V16_5_d1tgt_e9_nbk1` | V16D1Auth | 成立（穷尽） | 44844492 | 47 | 1174 s/8 | fbage=24 |
| `V16_5_d1tgt_e79_nbk1` | V16D1Auth | **有界**（未跑完，无违例） | 47908410 | 36(progress) | 1501 s/8 | fbage=24 |
| `V16_5_d2tgt_e79_t42` | V16D1Auth | 成立（穷尽） | 19021530 | 45 | 556 s/8 |  |
| `V16_5_d2tgt_e79_t56_nbk1` | V16D1Auth | **有界**（未跑完，无违例） | 92685330 | 55(progress) | 1501 s/16 |  |
| `D16_12_spring_capto28_iso` | V16D1Auth | 成立（穷尽） | 63293455 | 112 | 1000 s/8 | devtot=47 npd=2 dev=24 |
| `D16_12_xhead_veto3_lat1_mono_ns` | V16D1Auth | 违例 InvRecoverReachVeto | 3548735 | 60 | 55 s/8 | rec=36 |
| `R16_D12_8b_pii_then_piii` | V16D1Auth | 成立（穷尽） | 94625846 | 91 | 1623 s/8 | npd=2 dev=24 |
| `D16n_12_veto3_nopiurg_witok` | V16D1Auth | 违例 InvRecoverReachVeto | 94445 | 55 | 6 s/8 | rec=32 |
| `D16_12_veto3_piurg_witok` | V16D1Auth | 成立（穷尽） | 1075450 | 112 | 26 s/8 | rec=36 |
| `D16_12_veto3_piurg_wide` | V16D1Auth | 成立（穷尽） | 81862479 | 112 | 1304 s/8 | rec=50 |
| `V16n_n3_nopiurg_witok_pb24` | V16D1Auth | 违例 PB24 | 20116 | 55 | 4 s/8 | fbage=24 |
| `V16o_n3_nopiurg_witok_track` | V16D1Auth | 成立（穷尽） | 791960 | 121 | 19 s/8 | fbage=24 rec=84 |
| `V16o_n3_nopiurg_witok_v13text` | V16D1Auth | 成立（穷尽） | 441932 | 120 | 12 s/8 | fbage=24 rec=24 |
| `V16_n3_piurg_witok_pb24` | V16D1Auth | 成立（穷尽） | 130825 | 121 | 7 s/8 | fbage=24 rec=24 |
| `R16_D12b_6_ovh_cap_exit` | V16D1Auth | 成立（穷尽） | 160477487 | 84 | 2222 s/8 | ovhc=50 ovha=25 ovh=50 |

`results.log` 的 `NOTE` 行（放宽运行、清单起止、脚本改动）：

- `2026-12-02 01:48:38 NOTE round 12 (V111 TLA-12) started; smoke runs S16_* above are tool-chain checks only`
- `01:48:38 NOTE list 10_regress.sh started`
- `01:50:02 NOTE list 10_regress.sh stopped by PID group of q.sh (928729) after 6 runs: module regenerated (ghost pis, tracker NEWFBWAIT, rmT episode end); the list is re-run in full on the final module, the R16_* lines above this NOTE are superseded`
- `01:50:49 NOTE list 10_regress.sh started`
- `02:15:12 NOTE S16_hold_smoke stopped by PID (tool-chain check; first version of CoreV16Hold far too large: 2.2e7 states at depth 13) - the model is cut down`
- `02:24:56 NOTE S16_hold_smoke (second version) stopped by PID: still > 6e7 states; pending facts reduced to the newest per emitter, budgets 1`
- `02:36:27 NOTE relaxed run R16_D13f_7b_dev_e7: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.60)`
- `02:48:54 NOTE regression list 10: pairs: 22 same, 1 different (cmp_regress.out)`
- `02:48:54 NOTE list 10_regress.sh finished`
- `02:48:54 NOTE list 11_c1_7_nu.sh started`
- `02:50:06 NOTE relaxed run N16_c_veto1_lat4: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.95)`
- `02:50:10 NOTE relaxed run N16_c_veto2_lat1: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.95)`
- `03:14:26 NOTE list 11_c1_7_nu.sh finished`
- `03:14:26 NOTE list 12a_regress_pis.sh started`
- `03:14:36 NOTE R16e_fbwait_as_v14_nopis 275155 distinct gen 627323 OK | D13c_3_fbwait 275155 distinct gen 627323 | SAME "NEWFBAGE"=24 "NEWREC"=23`
- `03:14:36 NOTE list 12a_regress_pis.sh finished`
- `03:14:36 NOTE list 12_view_validate.sh started`
- `03:18:16 NOTE vw16.py V16_v1a_full V16_v1a_view : full run: 89825 states, 68171 projections; view run: 68171 states, 68171 projections; projections equal: True; only in full 0, only in view 0`
- `03:19:50 NOTE vw16.py V16_v1b_full V16_v1b_view fx,rmb,rmT,rmAged: full run: 18245 states, 18245 projections; view run: 18245 states, 18245 projections; projections equal: True; only in full 0, only in view 0`
- `03:22:14 NOTE vw16.py V16_v1c_full V16_v1c_view fx,rmb,rmT,rmAged: full run: 46887 states, 46887 projections; view run: 46887 states, 46887 projections; projections equal: True; only in full 0, only in view 0`
- `03:38:12 NOTE vw16.py V16_v1d_full V16_v1d_view fx: full run: 293343 states, 256716 projections; view run: 256716 states, 256716 projections; projections equal: True; only in full 0, only in view 0`
- `03:43:11 NOTE vw16.py V16_v1e_full V16_v1e_view bgap,bgapH,bgapE,hE,pidis,pidA,fbOld: full run: 69492 states, 62184 projections; view run: 62184 states, 62184 projections; projections equal: True; only in full 0, only in view 0`
- `03:53:10 NOTE vw16.py V16_v1f_full V16_v1f_view bgap,bgapH,bgapE,hE,pidis,pidA,fbOld: full run: 198414 states, 159926 projections; view run: 159926 states, 159926 projections; projections equal: True; only in full 0, only in view 0`
- `03:53:55 NOTE relaxed run V16_v1g_count: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 5.72)`
- `03:53:59 NOTE relaxed run V16_v1g_full: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 6.87)`
- `03:54:26 NOTE relaxed run V16_v1g_view: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 6.25)`
- `03:54:47 NOTE vw16.py V16_v1g_full V16_v1g_view t0,pis,pidis,pidA: full run: 13920 states, 10373 projections; view run: 10373 states, 10373 projections; projections equal: True; only in full 0, only in view 0`
- `03:54:50 NOTE relaxed run V16_v1h_count: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 7.49)`
- `03:54:54 NOTE relaxed run V16_v1h_full: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 8.58)`
- `03:55:02 NOTE relaxed run V16_v1h_view: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 8.11)`
- `03:55:09 NOTE vw16.py V16_v1h_full V16_v1h_view fx,rmb,rmT,rmAged: full run: 2791 states, 2791 projections; view run: 2791 states, 2791 projections; projections equal: True; only in full 0, only in view 0`
- `03:55:10 NOTE list 12_view_validate.sh finished`
- `03:55:10 NOTE list 13_c1_6_bkey.sh started`
- `03:55:10 NOTE relaxed run B16r_text_d0: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 7.94)`
- `03:55:28 NOTE relaxed run B16r_gen_bg35: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.37)`
- `03:56:20 NOTE regression CoreV16BKey: pairs: 4 same, 0 different (cmp_bkey.out)`
- `03:57:11 NOTE relaxed run B16_2s_dp1_ds1: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.66)`
- `03:58:43 NOTE relaxed run B16_2s_fastP: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.74)`
- `04:01:51 NOTE relaxed run B16n_2s_direct_ahead_drift2_i15: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.58)`
- `04:01:57 NOTE relaxed run B16o_2s_direct_ahead: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.86)`
- `04:02:16 NOTE relaxed run B16p_2s_direct_behind: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.05)`
- `04:02:17 NOTE relaxed run B16p_2s_first_release: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.73)`
- `04:02:21 NOTE relaxed run B16n_2s_gen_direct_ahead_drift2: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.73)`
- `04:13:41 NOTE relaxed run B16n_cancel_first: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.84)`
- `04:14:16 NOTE relaxed run B16_sticky_2s: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.19)`
- `04:15:08 NOTE relaxed run B16n_nosticky_wend15: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.91)`
- `04:15:12 NOTE relaxed run B16n_void_gen_nonlatest: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.43)`
- `04:27:03 NOTE B16o_void_gen_nonlatest_track stopped by PID (n = 7 with SYMMETRY over 7 seats: 2.4e5 states / min); the remaining n = 7 measurement runs of list 13 are put on .skip and redone with n = 5 in list 15b (66_c1_6_bkey_more.sh)`
- `04:27:05 NOTE relaxed run S16_bk_wend8_probe: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.30)`
- `04:27:05 NOTE deferred B16o_void_gen_latest_track (.skip)`
- `04:27:05 NOTE deferred B16o_void_small_latest_track (.skip)`
- `04:27:07 NOTE relaxed run B16n_void_small_latest: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.30)`
- `04:27:14 NOTE relaxed run S16_bk_wend8_probe2: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.21)`
- `04:27:14 NOTE deferred B16_void_gen_latest_oblige (.skip)`
- `04:27:14 NOTE deferred B16o_void_gen_latest_oblige_sold_track (.skip)`
- `04:27:14 NOTE deferred B16o_void_gen_nonlatest_bg38 (.skip)`
- `04:27:14 NOTE deferred B16o_void_gen_latest_bg59 (.skip)`
- `04:27:14 NOTE deferred B16o_void_small_latest_bb59 (.skip)`
- `04:27:14 NOTE list 13_c1_6_bkey.sh finished`
- `04:27:14 NOTE list 14_c2_10_hold.sh started`
- `04:27:16 NOTE relaxed run H16_text: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.21)`
- `04:27:49 NOTE CoreV16BKey.tla regenerated: InvVoidReach / TrackVoid / vgap now require that the roster itself is large enough (VoidAll) - the two violations B16n_void_gen_nonlatest / B16n_void_small_latest of list 13 came from a roster that shrank after exit requests (an artefact: the model does not refill the roster), not from unbonding; superseded by list 15b.  Nothing else changed (state graph identical when BrakeOn = FALSE; the four regression pairs are re-run in list 15b)`
- `04:28:18 NOTE (correction of the NOTE of 04:27:49) the regeneration of CoreV16BKey.tla took effect only now; it also puts back the fix of the ghost vgap (StopLive / VoidOK evaluated at the new day), which a later copy of the generator had lost - vgap (NEWVGAP) of list 13 is not used`
- `04:37:09 NOTE H16_text_nd3 stopped by PID (> 7e7 states, growing); H16_text_nd3_nom2 put on .skip; cut-down ND = 3 configurations in list 15c (71_c2_10_hold_more.sh)`
- `04:37:12 NOTE deferred H16_text_nd3_nom2 (.skip)`
- `04:45:13 NOTE relaxed run H16n_src_anysrc_rogue_only: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.97)`
- `04:45:16 NOTE relaxed run H16o_src_anysrc_by_reg: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.97)`
- `04:50:43 NOTE list 14_c2_10_hold.sh finished`
- `04:50:43 NOTE list 15a_c1_7_nu_more.sh started`
- `05:06:40 NOTE deferred N16_all_vk1_hk2 (.skip)`
- `05:06:50 NOTE list 15a_c1_7_nu_more.sh finished`
- `05:06:50 NOTE list 15b_c1_6_bkey_more.sh started`
- `05:09:16 NOTE CoreV16Nu.tla: Urgent now also covers the cancel of the adversary own proposal (cell.own = a, kind 2) once it is cancellable; the state graph of every run without AdvOp is unchanged; the AdvOp runs (N16_a_stale, N16n_a_stale_nonu, N16o_a_stale_nonu_badexec, N16_add, N16n_add_nonu) are re-run in list 15d, N16_all / N16_all_vk1 (bounded) are replaced by N16_comb_*`
- `05:17:35 NOTE B16o_void5_gen_nonlatest_track stopped by PID (3e7 states, slow); the rest of list 15b put on .skip; cut-down configurations (one cut day, three exit days, horizon 72) in list 15e (67_c1_6_bkey_void.sh)`
- `05:17:36 NOTE deferred B16o_void5_gen_latest_track (.skip)`
- `05:17:36 NOTE deferred B16o_void5_small_latest_track (.skip)`
- `05:17:36 NOTE deferred B16n_void5_small_latest (.skip)`
- `05:17:36 NOTE deferred B16_void5_gen_latest_oblige (.skip)`
- `05:17:36 NOTE deferred B16o_void5_gen_latest_oblige_sold_track (.skip)`
- `05:17:36 NOTE deferred B16o_void5_gen_nonlatest_bg38 (.skip)`
- `05:17:36 NOTE deferred B16o_void5_gen_latest_bg59 (.skip)`
- `05:17:36 NOTE deferred B16o_void5_small_latest_bb59 (.skip)`
- `05:17:36 NOTE deferred B16n_void5_gen_nonlatest_bg37 (.skip)`
- `05:17:36 NOTE deferred B16n_void5_small_latest_bb58 (.skip)`
- `05:17:36 NOTE deferred B16r2_text_d0 (.skip)`
- `05:17:36 NOTE deferred B16r2_gen_bg35 (.skip)`
- `05:17:36 NOTE regression CoreV16BKey (regenerated): pairs: 0 same, 0 different (cmp_bkey2.out)`
- `05:17:36 NOTE list 15b_c1_6_bkey_more.sh finished`
- `05:17:36 NOTE list 15_c5_f253.sh started`
- `05:17:41 NOTE list 15_c5_f253.sh finished`
- `05:17:41 NOTE list 15c_c2_10_hold_more.sh started`
- `05:18:03 NOTE list 15_c5_f253.sh: 8 of 9 runs ended in a .cfg error (a range 0..7 as constant value); corrected list re-queued as 15f.  The NOTE regression CoreV16BKey (regenerated) 0 same of 05:17:36 compared runs that were on .skip; redone in list 15e`
- `05:18:18 NOTE list 15c_c2_10_hold_more.sh finished`
- `05:18:18 NOTE list 15d_c1_7_nu_base.sh started`
- `05:18:58 NOTE list 15d_c1_7_nu_base.sh finished`
- `05:18:58 NOTE list 15e_c1_6_bkey_void.sh started`
- `05:24:03 NOTE regression CoreV16BKey (regenerated): pairs: 2 same, 0 different (cmp_bkey2.out)`
- `05:24:03 NOTE list 15e_c1_6_bkey_void.sh finished`
- `05:24:03 NOTE list 15f_c5_f253.sh started`
- `05:25:09 NOTE list 15f_c5_f253.sh finished`
- `05:25:09 NOTE list 15g_c1_6_bkey_void2.sh started`
- `05:26:52 NOTE list 15g_c1_6_bkey_void2.sh finished`
- `05:26:52 NOTE list 20_c1_1_joint.sh started`
- `05:52:14 NOTE relaxed run V16_1_gap_e79_hon: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.86)`
- `06:01:14 NOTE relaxed run V16o_1_xlat2_e79: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.86)`
- `07:05:23 NOTE relaxed run V16_1_l4_adv_e79: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.76)`
- `08:15:34 NOTE list 20_c1_1_joint.sh finished`
- `08:15:34 NOTE list 22_c1_5_rotmono.sh started`
- `09:02:38 NOTE relaxed run V16o_5a_rotmono_only_e9: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.17)`
- `09:03:17 NOTE CoreV16D1Auth.tla regenerated (one line: the start point of rotmono does not pass a regression while tsmono is in force without tseff; previous text kept as CoreV16D1Auth.before_spacc.tla).  Affects only V14 with rotmono and without tseff (control V16o_5a_rotmono_only_e9, re-run in list 23); runs of list 22 generated after this moment use the new text, their configurations all have tseff`
- `09:20:25 NOTE V16_5_d1tgt_e9_t56 and V16_5_d1tgt_e79 put on .skip before they started (V16_5_d1tgt_e9 at horizon 42 is already > 4e7 states at depth 44 with a growing queue); adjacent configurations in list 24 (shorter horizons; one regression per run)`
- `09:27:35 NOTE deferred V16_5_d1tgt_e9_t56 (.skip)`
- `09:27:35 NOTE deferred V16_5_d1tgt_e79 (.skip)`
- `09:39:25 NOTE relaxed run V16_5_d2tgt_e79_t56: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.40)`
- `10:25:07 NOTE relaxed run V16_5_d2tgt_e9_t45: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.07)`
- `10:27:45 NOTE list 22_c1_5_rotmono.sh finished`
- `10:27:45 NOTE list 23_c1_5_rotmono_only.sh started`
- `10:27:45 NOTE relaxed run V16o_5a_rotmono_only_e9: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 11.25)`
- `11:13:50 NOTE queue reordered (before they started): lists 24_c1_5_d1tgt and 26_c1_1_veto moved behind 40_c1_3_witbreak (as 45_ / 46_): the remaining mandatory items first`
- `11:14:23 NOTE regression after the one-line regeneration: pairs: 2 same, 0 different (cmp_regress2.out)`
- `11:15:15 NOTE list 23_c1_5_rotmono_only.sh finished`
- `11:15:15 NOTE list 25_c1_4_third.sh started`
- `12:54:08 NOTE list 25_c1_4_third.sh finished`
- `12:54:08 NOTE list 30_c1_2_nd2only.sh started`
- `14:36:41 NOTE list 30_c1_2_nd2only.sh finished`
- `14:36:41 NOTE list 40_c1_3_witbreak.sh started`
- `15:00:45 NOTE budget: V16_3_l4_witbreak_e79 (3 600 s) and V16o_3_gap_e79_witbreak (2 400 s) put on .skip before they started; re-queued in list 41 with a 1 200 s limit together with a shorter-horizon configuration each`
- `15:28:47 NOTE deferred V16o_3_gap_e79_witbreak (.skip)`
- `15:29:04 NOTE budget: list 45 limited to 1 500 s per run and two of its runs dropped (V16_5_d1tgt_e9_t36, V16_5_d1tgt_e9_t56_nbk1); lists 46_c1_1_veto, 94_9x_e5, 95_9x_lag3t56, 96_9x_spring, 97_9x_bykey, 98_9x_lag3 taken out of the queue before they started (moved to queue/done/*.notrun.sh): NOT RUN; C.2 #12 (9x_t1, t2, r1, r2) stays, limit 2 400 s`
- `15:46:43 NOTE deferred V16_3_l4_witbreak_e79 (.skip)`
- `15:46:43 NOTE list 40_c1_3_witbreak.sh finished`
- `15:46:43 NOTE list 41_c1_3_witbreak_more.sh started`
- `16:59:12 NOTE V16_3_l4_witbreak_e79 stopped by PID after 300 s (budget; bounded either way)`
- `17:04:17 NOTE V16o_3_gap_e79_witbreak stopped by PID after 300 s (budget; bounded either way)`
- `17:04:19 NOTE list 41_c1_3_witbreak_more.sh finished`
- `17:04:19 NOTE list 42_c1_3_wide_e79.sh started`
- `17:40:28 NOTE list 42_c1_3_wide_e79.sh finished`
- `17:40:28 NOTE list 45_c1_5_d1tgt.sh started`
- `18:35:36 NOTE relaxed run V16_5_d2tgt_e79_t56_nbk1: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load 10.68)`
- `19:00:38 NOTE list 45_c1_5_d1tgt.sh finished`
- `19:00:38 NOTE list 90_9x_t1.sh started`
- `19:17:18 NOTE list 90_9x_t1.sh finished`
- `19:17:18 NOTE list 91_9x_t2.sh started`
- `19:18:13 NOTE list 91_9x_t2.sh finished`
- `19:18:13 NOTE list 92_9x_r1.sh started`
- `19:45:16 NOTE R16_D12_8b_pii_then_piii                94625846 distinct gen   531014334 OK        | D12_8b_pii_then_piii                  94625846 distinct gen   531014334 | SAME "NEWNPD"=2 "NEWDEV"=24`
- `19:45:16 NOTE list 92_9x_r1.sh finished`
- `19:45:16 NOTE list 91a_c2_12_followup.sh started`
- `20:08:16 NOTE list 91a_c2_12_followup.sh finished`
- `20:08:16 NOTE list 93_9x_r2.sh started`
- `20:45:18 NOTE R16_D12b_6_ovh_cap_exit                160477487 distinct gen   580146193 OK        | D12b_6_ovh_cap_exit                  160477487 distinct gen   580146193 | SAME "NEWOVHC"=50 "NEWOVHA"=25 "NEWOVH"=50`
- `20:45:18 NOTE list 93_9x_r2.sh finished`
- `20:45:33 NOTE queue stopped (queue/STOP)`


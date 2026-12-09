## 第二轮（v4）：ES-D11-CORE v4 / ES-D3 v6 的 TLA+ 复验

> 任务：T4 形式化验证第二轮 · 2026-11-27 · 只写 `〈模型目录〉/**`（本轮新增全部在 `v4/`），未改设计稿、未改仓库、未派子代理。
> 对象：`〈内部文稿 es-d11-core-v4〉`（§4.10、§9.6、附录 A）、`〈内部文稿 es-d3-v6〉`（§6.3 第 14 / 15 项、§4.3）。信标 v2.2 只读了与桥相接的口径（位 4 / 位 5 只告警），**未建模**。
> 全部数字取自 `v4/results.log` 与 `v4/runs/<名称>/tlc.log`；反例在 `v4/traces/`。第一轮各节（上文 §0–§8）原样保留，凡与本节冲突处以本节为准。
> 运行条件：TLC 2.19（同第一轮的 `tools/tla2tools.jar`）；**全部 JVM 合计 ≤ 16 GiB**（两个大运行各 `-Xmx4g` + 2 GiB 堆外指纹集，另至多一个 `-Xmx1500m` 的小运行；实测驻留合计 12.7–14.3 GiB）；单次运行 `timeout` ≤ 7 100 s；大运行两路串行队列，小运行单路串行。每次运行的标准模块解压目录改到各自的 `runs/<名称>/jtmp`（两个 TLC 同时启动时共用 `/tmp` 会互相覆盖）。
> **CPU 上限（协调方中途下达）**：16:25 起全部运行合计 ≤ 16 个工作线程，18:15 起 ≤ 8 个（`WORKERCAP`、`taskset`，`ParallelGCThreads = 2`）。此前两路大运行各 16–28 线程。受此影响而只有有界结论或未运行的配置列在 R2-6。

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

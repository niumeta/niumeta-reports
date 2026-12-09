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

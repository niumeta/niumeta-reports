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

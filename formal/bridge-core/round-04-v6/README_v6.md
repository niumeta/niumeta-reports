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

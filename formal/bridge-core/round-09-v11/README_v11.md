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

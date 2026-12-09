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

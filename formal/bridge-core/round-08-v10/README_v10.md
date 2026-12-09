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

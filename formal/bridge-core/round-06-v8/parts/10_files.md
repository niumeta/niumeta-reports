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

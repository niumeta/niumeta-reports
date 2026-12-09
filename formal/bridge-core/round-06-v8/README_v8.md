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

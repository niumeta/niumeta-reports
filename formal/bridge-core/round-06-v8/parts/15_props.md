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

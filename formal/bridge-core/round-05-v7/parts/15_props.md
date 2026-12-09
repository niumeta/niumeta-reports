### R5-3 性质（前四轮之外新增或改写的）

| 名称 | 定义 | 模块 |
|---|---|---|
| `InvNoReplay` / `InvNoReplayV` / `InvNoRejoin` / `InvNoHarm` / `InvNoStaleVoid` | 同第四轮，对象改为 v7 消息（`(k, stopSeq, issuedAt)`）与两支同笔 | `CoreV7WdSet` |
| `InvNoHoard` | 撤回签名不在签出 `STOP_ISSUE_WINDOW` 之后生效（R6-M4(a)） | `CoreV7WdSet` |
| `InvNoStaleWd`（观察） | 原因为真时没有诚实签名人被其撤回签名移出 | `CoreV7WdSet` |
| `InvNoInval` / `InvNoReset` | 并入 / 部分离开不使任何已收集签名失效 / 不使作废收集重来（C.1 第 4 项） | `CoreV7WdSet` / `CoreV7Wd` |
| `InvNoNewLever` | 原因为假而 `observe` 被挡（叫停已满宽限或 `LIVE_STREAK` 尾巴）⇒ `late`（见 R5-2 (2)）：对手的并入、离开、自撤、单独提交诚实撤回都不新增留痕 | `CoreV7Wd` |
| `InvNoTraceCL` | 同上，前提改为“原因本身持续时长 + max(`HOLD`, `VL`) ≥ 宽限”（“先起”变体的度量） | `CoreV7Wd` |
| `InvRelease`（子日） | 原因为假时同一次叫停连续在期 ≤ max(`HOLD`, `VL`) + 1 步 | `CoreV7Wd` |
| `InvLive10` | 主模型 `liveAge ≤ 10`（v7 下 K-1 的量级） | `CoreV7` |
| `InvVetoRelease` / `InvVetoBrake` / `InvVoidDelay` | 同第四轮，`Same = TRUE` | `CoreV7VetoWd` |
| `InvOpenKofM` | 按 v7 条文（近 M 窗中 ≥ K 窗有被直接见证且成熟的检查点、L3 锁存位成立、未日落）应翻转时档位确已翻转 | `CoreV7Tier` |
| `InvOpenLive` | 每个集 n ≥ 10、对手挡不住见证时，K 窗之后必已开放，与对手签不签无关 | `CoreV7Tier` |
| `InvSunsetNoExtend` / `InvSunsetEitherFirst` | 日落常量不被任何迁移改动；片未达 G1 时，以太坊镜像时刻已到或 L3 `boot_runoff` 已被见证之后入金闸恒假 | `CoreV7Tier` |
| `TierMonotone`（动作性质） | `tier` 只前进；`runoff` 只在 `< G1 → ≥ G1` 的那一步被清 | `CoreV7Tier` |
| `InvTierDeterministic` | 每次档位变化都等于独立写出的 v7 谓词（已提交锁存位 ∧ 计数器）的结果；兼作 `InvFoundationNeutral` 的动态一半 | `CoreV7Tier` |
| `InvRunoffExitReachable` | 开放之后，出金能力连续缺失不超过退出线而仍未进入退出的状态不存在 | `CoreV7Tier` |
| `InvNoOneWay` | 入金闸为真 ⇒ 档位 ≥ `Cold` 且现集成形 | `CoreV7Tier`、`CoreV7BA` |
| `InvBootDepositCap` / `InvBootOutflowRate` / `InvBootPerCkpt` / `InvDrainCapacity` / `InvNHatSmoothing` | C.7 第 32、33、34、40、44 项，左边是登记 / 热库的实现，右边是条文函数 | `CoreV7Quota` |
| `InvLossBound` | 伪造场景下累计被付的伪造出金 ≤ 攻破时余额 | `CoreV7Quota` |
| `InvNoPreOpenExit` / `InvVaultCeiling` / `BootLatched` / `InvRampFromDeposit` / `InvExitEnabled` | C.3 第 19 项、C.7 第 35 项、§4.3.3 说明 14；首笔入金后 49 天无已证状态则 `enterExit` 可调 | `CoreV7Vault` |
| `InvColdLiveness` / `InvColdSafety` / `InvThirty` / `InvFoundationNeutral` / `InvFlags` | C.7 第 42、43、45 项的确定性计数 | `CoreV7Cold` |
| `InvAnchorAge` | 任何成熟发生时，锚（上一条已成熟检查点或最近一次生效重钉）的龄 < 32 d | `CoreV7BA` |
| `InvNoAutoRecover` | 持续阻断且对手不放签时，没有重钉就没有任何条目成熟 | `CoreV7BA` |
| `InvExonerate` / `InvGuardianLocked` / `InvAdmitInLock` / `InvEvNotRunOut` / `InvConflictHorizon` | C.3 第 11、12 项（I-39） | `CoreV7Ev` |
| `InvPoolNoEvict`、`InvXsCouple` / `InvNoIntoClosed`、`InvPvBound` | C.3 第 14、15、10 项 | `CoreV7Pool`、`CoreV7Xs`、`CoreV7Pv` |

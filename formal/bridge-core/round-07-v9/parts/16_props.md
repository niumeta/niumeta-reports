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

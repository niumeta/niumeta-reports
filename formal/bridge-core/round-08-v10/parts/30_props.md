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

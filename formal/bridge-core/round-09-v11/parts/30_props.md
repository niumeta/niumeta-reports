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

### R10-3 性质（前九轮之外新增或改写的）

| 性质 | 模块 | 含义 |
|---|---|---|
| `InvNoFalseProp`、`InvNoFalseExec`（I-74 v12） | `D1Auth` | 合约从不接受对已提交 `act[0]` 的 P-ii 提案；这样的提案从不执行（`OthCap` 下才有区别；`InvNoFalseDev` 是其状态式） |
| `PEp2`（主性质）、`PEpL`、`PEp1 / PEpLt`（紧一天，预期违例） | `D1Auth` | 每次背离第 `TP + 1`（`LagX` 时再加 `LagX`）天起格内已有 P-ii 或两支之一为真 |
| `InvDevTotal`、`TrackDevTot`（`NEWDEVTOT`） | `D1Auth` | 反复背离的总时长 ≤ 末个被俘获届快照 + 26 + `TP` + 1 + 21（+ `LagX`）天；量出最大值 |
| `InvHeldWitness12`（I-75 v12，按字面） | `D1Auth` | `piiiHeld` ⇒ `act[0]` 是新于提案记录、未超龄的已提交小届，且 `authGen == genSnap`（不再带“格未死”的豁免） |
| `InvBrakeGapBounded`、`InvBrakeGapTotal`、`TrackBrakeGap`（`NEWBGAP / NEWBGAPH`） | `D1Auth` | “`act[0]` 届龄 > 51 天且格内是 P-iii”的连续天数 ≤ 17 + 1；不论格内是什么的连续天数 ≤ 17 + 1；量出最大值 |
| `PB23`、`PB24` | `D1Auth` | 恢复时刻 ≤ t₀ + 23 d + k × (3 d + 作废时延)；带 1 天提案时延时 ≤ t₀ + 24 d |
| `InvPiiCosignAge`、`ProbeApproveOld` | `D1Auth` | 被接受的 P-ii 联署 ⇒ 联署链未超龄（≤ 26 d）；届龄 > 26 d 的窗内小届 `approve` 可达（观察） |
| `PNoLand`、`PReDev`（探针，预期违例 = 可达） | `D1Auth` | 伪造小届带证明落回已提交记录；落回后旧 P-ii 已死而 `act[0]` 再次背离 |
| `InvI15`、`InvI16`、`InvI79` | `BKey` | 装入的热库从未由买来的钥批准；买来的钥从不轮换链；合约会接受 `act[0]` 的授权类签名时，名册内无人已出解绑期 |
| `TrackExitAfterSwap`（`NEWEXITAGEINV / NEWNOEXITAGE / NEWEXITAGEMAX`）、`ProbeNoExitAtExec`、`ProbeExitAlways` | `BKey` | 诚实换库：`executeHot` 时退出已可进入的最小签名届龄（= 100 − 追踪值）、不带退出的最大签名届龄 |
| `InvCap`、`TrackCap`（`NEWCELLS`） | `VetoCap` | 动作寿命不设上限时每链同时有效否决格 ≤ `Slots`；量出最大值 |
| `InvConflictStopOnce`、`InvExpelBudget`、`ProbeNoSecondStop` | `Latch` | 每个身份至多参与一次成立的冲突停桥；在册 + 已除名的对手身份 ≤ 其总身份数；第二次停桥是否可达 |
| `InvZeroWeightCensored`、`InvRerollUnknownAtShelve`、`ProbeNoSuccPick` | `Pin` | 被提议者审查一窗的诚实成员其记录恒按零权重；弃置决策时后继值不可知；后继轮过半方发牌开始后可择（观察） |
| `InvNoStuck`、`InvGradCross12` | `Grad` | 已毕业且 K / M 合格的片不会翻不了档（诚实 PV）；翻档 ⇒ L3 位真 ∧ (i)(ii) ∧ 所选形式的 (iii) |
| `PAdvStep`、`InvSnapCells`、`InvNoBlankMember`、`PDepStep / PBalCeil` | `Adv`、`GrSet`、`Quota` | 第二人复核另立的非转写式（R10-4.14） |

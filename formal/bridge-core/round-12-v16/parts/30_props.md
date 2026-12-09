### R12-3 性质（前十一轮之外新增或改写的）

| 性质 | 模块 | 含义 |
|---|---|---|
| `InvRmIdle` | `D1Auth` | CRV-NODE-3 v16“相等合法、只拒 `<`”的结果式：没有原始块头时间回退（`pcut = −1`）时，`rotmono` 从不拒任何 `rotate`（`rmT = −1 ∧ rmb = 0`）。`rm_strict` 下预期违例 |
| `InvRmNoAge`、`PRm1 / PRm2 / PRm3`、`TrackRm`（`NEWRMB / NEWRMGAP`） | `D1Auth`（后三条在 MC） | 第 5a 项的活性正控（写成界）：`Coop` 下诚实链从不在被 `rotmono` 拒的期间超龄；一段受阻自起至“链不超龄且无可轮换目标”≤ 1 / 2 / 3 天；量出最长连续被拒天数与最长受阻段 |
| `TrackRec3`（`NEWREC3`）、`P3B23 / P3B24`、`PNoPiSmall`（探针） | `D1Auth` | R13-L3 第三支：P-i 写入过小届（`pis`）的路径上，自 Working 复回 129 至 129 席记录成为 `act[0]` 的天数及其界；探针 = 这一支可达 |
| `NEWFBWAIT`（动作里的追踪量） | `D1Auth` | C.5：P-iii 经回落支执行时距 `readyAt` 的天数（回落支的额外等待） |
| `InvNoStaleApproval`、`InvNoBadExec` | `Nu` | S10：一份批准只够一次提案（对手手里那份旧批准的使用次数 ≤ 1）；诚实第三域否决的那笔提案从不执行 |
| `InvPiBumpOnce`（`NEWBUMPEP / NEWBUMPTOT`）、`InvPiNotVetoable`、`InvNoRevert`、`PDone`、`TrackNu`（`NEWDONEAT / NEWNU`） | `Nu` | v15：相邻两次“格被清空 / 过期覆写”之间，P-i 抢提使诚实方已收批准作废至多一次；格内的 P-i 从不被否决；按 CRV-NODE-18 (iii) 重读后没有一笔过期签名的提交到达合约；诚实方那笔操作至迟第 n 天执行；量出执行日、ν 的最大值 |
| `InvNearNotExec` | `Nu` | v16 M-1：被俘获多数批准的近似 `MAGIC` 一般类动作从不执行（诚实第三域的否决签得出） |
| `ProbeNoHExec`（探针） | `Nu` | 诚实方那笔操作可执行（文稿下违例 = 可达；`xs_lit` 下成立 = 不可达） |
| `InvI15 / InvI16 / InvI79` 在两片下 | `BKey` | 原式；放行条件换成 D2-15 v14 的多片口径 |
| `InvEvictBound` | `BKey` | 停机剔除的席在绑定期两支走完之前不放行 |
| `InvVoidReach`、`TrackVoid`（`NEWVGAGEMAX / NEWVGAGEMININV / NEWVGAP`） | `BKey` | D2-5 v14：`act[0]` 那一届的叫停存续期间，计入口径的同届成员 ≥ `TVOID`；量出不满足时合约所见届龄的最大值、最小值（100 − 值）与连续天数 |
| `InvHeldNotSpent` | `Hold` | §10.4 (2)(4)：可用额恒 ≥ 0；用户发起的扣减从不动用待审查额 |
| `InvUnlockNeedsCover` | `Hold` | §10.4 (3)(5)(6)：记录只在“经 v16 规则导入的、当时当前锚登记的真实覆盖事实”覆盖它时解锁——无论停滞、他址事件、被换下的前任（前提：当前锚登记无缺陷） |
| `InvUnlockAfterSwap` | `Hold` | 知-105 (b)：换锚登记之后铸出的入金只在真实覆盖下解锁（当前锚登记在被换下前有缺陷也如此） |
| `InvForgedContained` | `Hold` | 伪造铸造的金额在任何账户都不成为可用额（知-105 (a)：强制扣减把它带到哪里，锁跟到哪里） |
| `InvExitIncludesHeld`、`InvExitNoForged` | `Hold` | §10.4 (7)：退出权益 = 钉住状态里的全部余额（含待审查）；钉住的状态不含伪造铸造（见证层诚实时） |
| `InvUnlockContinues` | `Hold` | §10.4 (5) v16：游标处已被覆盖的记录在下一个块末解锁，本块有无新事实都如此 |
| `InvNoBackFinal`、`PLive`、`TrackAbst`（`NEWEMPTY`） | `Abst` | 回退块从不定块；第 n 轮前已有一块定块；量出没有定块的轮数 |

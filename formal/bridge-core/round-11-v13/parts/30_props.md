### R11-3 性质（前十轮之外新增或改写的）

| 性质 | 模块 | 含义 |
|---|---|---|
| `InvBrakeGapHeld`、`TrackBrakeGap13`（`NEWBGAPE`） | `D1Auth` | I-75 v13 的限定式：“`act[0]` 届龄 > 51 天 ∧ 格内是一份**曾进入保留**的 P-iii”的连续天数 ≤ 17 + 1；量出最大值。第十轮的 `InvBrakeGapBounded`（不限定）与 `InvBrakeGapTotal`（不论格内是什么）照旧并列 |
| `InvPiNotDisplaced`、`TrackPid`（`NEWPIDIS / NEWPIDA`） | `D1Auth` | CRV-NODE-13 v13 (d) / CRV-NODE-14 v13 的结果式：成熟读口可用时，未过期的 P-i 从不被一份 P-iii 提案顶替（`pidis = 0`）；量出被顶替次数（成熟读口可用时 / 一切） |
| `PPiOnTime`、`PGap48`、`PGap18 / PGap17` | `D1Auth`（MC） | R12-L4 场景：见证链完好时待生效的 P-i 不拖过 `readyAt`；无刹车连续天数 ≤ 48（= a + 22，a ≤ 26）；≤ 18 / 紧一天 ≤ 17（预期违例） |
| `PB44 / PB43`、`PB25` | `D1Auth`（MC） | I-64 v13 宽界：恢复时刻 ≤ t₀ + 44 d，紧一天违例；(ii′) 下回落支配置的恢复时刻 ≤ t₀ + 25 d（= 23 + `T_PEND`） |
| `InvFbNotPastHead`（`NEWFBAGE`） | `D1Auth` | (ii′) 的结果式：诚实 D2 联署的回落支写入，从不发生在“另有一条更新的已提交 129 席头”时；量出回落支写入的记录龄 |
| `PNoExecOut`（探针，预期违例 = 可达） | `D1Auth`（MC） | 锚登记停证之后、final 头为小届而本机头为 129 席时，P-iii 仍经回落支执行 |
| `ProbeNoHonApxLate`（探针） | `D1Auth` | 诚实小届在届龄 > 26 天签出 `approve`：(a′) 开时可达（违例），只有 (a) 且成员照字面弃钥时不可达 |
| `InvNoFalseDev / InvNoFalseProp / InvNoFalseExec` 在 `TsBack > 0` 下 | `D1Auth` | 第十轮的三条（I-74）原式；本轮在“块头时间可回退”的出块方下分别看 `tsmono` 关 / 开 / 加候选 `rotmono` |
| `InvI15`、`InvI16`、`InvI79`（v13 式）、`InvPendingNotSelected`、`TrackMargin`（`NEWRELAGEINV`） | `BKey` | 同第十轮，放行条件换成 D2-15 v13 的三条合取；退出待决的席位不入新届名册；量出“名册成员的钥被放行时合约看到的 `act[0]` 届龄”的最小值（100 − 追踪值） |
| `InvWitEv` | `BKey` | 见证成员的证据仍可受理（退出请求后 ≤ 33 天）时该席未放行（待-M 甲的对照） |
| `InvSoldOut`、`InvStartLate` | `BKeyR` | 第二人复核另写的两条：合约肯收 `act[0]` 的授权类签名时名册里没有已被买走的钥（不经 `Unbonded / Start`）；已放行 ⇒ 距退出请求与最后入届都满了解绑期 |

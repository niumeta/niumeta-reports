#### R11-4.6　CRV-NODE-14 v13、D2-5 v13 (a′)、D2-16（块头时间不回退）：各自的正控与变异负控 —— **三条规则都有判别力；CRV-NODE-14 只对诚实提交者成立；D2-16 挡住执行、挡不住提案（N11-2）**

**(1) CRV-NODE-14 v13（提交者）。** `HeldSig = hon`：提案用签名先签出，由诚实提交者其后提交；D2 诚实但执行联署永不到（`D2NoX`），使 P-iii 走到过期、P-i 被提出；届长 {7, 9}。

- 负控（v12 提交者：合约肯收就交）⇒ 成熟读口可用时未过期的 P-i 被顶替——`D13n_6_c14_off`（`InvPiNotDisplaced`，7 419 个状态处）；量出 至第 126 天顶替 2 次以上、缺口 ≥ 32 天（`V13n_6_c14_off_track`，396 万个状态处按 PID 停止，有界）。
- 正控（v13 提交者）：`InvPiNotDisplaced` 成立——届长 {7, 9}、至第 126 天 `V13_6_c14_on`（95 903 798，VIEW，穷尽；缺口量出 75 天——这是 N11-1 (i)(iii) 的抢位，不是顶替）；恒 7 天 `D13_6_c14_on_e7`（1 544 825，缺口 46 天）；诚实 D2 照常执行的 G4 配置 `D13_6_c14_on_g4`（22 981 071，`InvBrakeGapTotal` 同时成立，84 天时域内缺口 ≤ 12 天）。
- 边界：提交是无许可的，CRV-NODE-14 约束不了第三方——`HeldSig = adv` 下 `InvPiNotDisplaced` 违例（R11-4.2 / N11-1 违例二）。

**(2) D2-5 v13 (a′)。** 窗内有授权小届、锚登记自第 10 天停证、诚实成员照 (a) 的字面在届龄 26 天后弃动作钥（`KeyDrop`）。

- 负控（只有 (a)）⇒ 诚实小届在届龄 > 26 天的 `approve` **不可达**（`D13n_6_a51_off`，`ProbeNoHonApxLate` 成立，175 161 穷尽）——(A′) 留给诚实方的 25 天落空，R12-L6 复现。
- 正控（(a′) 开）⇒ 可达（`D13p_6_a51_on`，探针违例）；同时 `InvGradHardAuth ∧ InvNoForgedBySmall ∧ InvOutageWindow ∧ InvAuthBound` 成立（`D13_6_a51_on_safe`，287 331）；TLA-10 的 (A′) 回归在 `KeyDrop` 下不变——`D13_6_a51_regout_window`（244 282）、`D13_6_a51_ovh_cap`（5 113 069，`approve` 悬垂 50、`signAlive` 25）。(a′) 只恢复诚实方的可用性，合约侧的界不动（`D13o_6_a51_off_ovh_cap` 量出同值）。它所依赖的 53 天绑定期见 R11-4.5。

**(3) D2-16 / I-80（`tsmono`）。** 目标为诚实 D2 链（n = 24）；被俘获的 D1 出块、可把块头时间调回 1 天（`TsBack = 1`、`LagX = 2`），并联署一切合约肯收的 P-ii。**届长须含 9 天**：真实届长恰为 `CRV_EPOCH_MIN` 时届界块的块头时间既不得早于上一快照 + 7 天、又不得晚于实际时间，没有回退的余地——`lists/60` 里不带 {7, 9} 的几条是空跑，在 `lists/61 / 63` 重做（R11-6）。

- 负控（guest 不核，`tsmono` 关）⇒ 第二支对诚实链为真（`D13n_6_ts_off_dev`，`InvNoFalseDev`，3 179 个状态处），且那份 P-ii **到期执行**（`D13n_6_ts_off_exec`，`InvNoFalseExec`，383 万个状态处；VIEW 下 `V13n_6_ts_off_exec` 同样查出）——R12-L1 复现。
- 正控（`tsmono` 开）：`InvNoFalseExec` 成立——届长 9 天、至第 63 天 `V13_6_ts_on_exec_e9_t63`（62 401 422，VIEW，穷尽）；至第 45 天全图 `D13_6_ts_on_exec_e9_t45`（12 076 455，穷尽）；届长 {7, 9}、至第 49 天全图 `D13_6_ts_on_exec_e79_t49` 1 200 s 未完（6 871 万，无违例，有界）。成因是算术而不是比较符：锚登记停在回退块之前，P-ii 到期时成熟头已超 26 天。
- **`tsmono` 开时 `InvNoFalseDev`、`InvNoFalseProp` 仍违例**（`D13x_6_ts_on_dev`，3 163 个状态处；`D13x_6_ts_on_prop`，4 269 处；N11-2）。目标为诚实 D1 链（窗后 129 席届、纯签名轮换；D2 被俘获；回退块在 D1 诚实时被提交——文稿所说冷恢复跳过检查的情形）：`D13x_6_d1tgt_ts_on_dev`（`InvNoFalseDev`，43 232 个状态处；`traces/N11-2c_…txt`）同样违例；该配置的执行检查在 5 460 万（全图）/ 4 418 万（VIEW）个状态处按 PID 停止（有界，无违例），候选 `rotmono` 在这一配置上没有跑（R11-6）。
- 候选 `rotmono`（不是文稿）：`InvNoFalseDev ∧ InvNoFalseProp ∧ InvNoFalseExec` 穷尽成立——届长 9 天至第 63 天 `V13c_6_ts_on_rotmono_e9_t63`（46 313 757，VIEW）、至第 45 天全图 `D13c_6_ts_on_rotmono_e9_t45`（9 714 015）；届长 {7, 9} 至第 49 天全图 7 116 万未完（有界）；guest 不核而只有候选时（`D13c_6_rotmono_tsoff`）6 957 万未完、无违例（有界）。同一时域文稿下 `D13x_6_ts_on_dev_e9_t45` 违例。
- 块头时间根本不能回退（`TsBack = 0`，即把时间取成单调包络的候选 (B)）：三条性质穷尽成立（`D13_6_ts_back0_lag2`，6 845 400；TLA-10 `D12_1c_d2tgt_lag2 / lag3` 是它的全时域版本）。

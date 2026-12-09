#### R12-4.5　C.1 第 5、5a 项：`rotmono`（CRV-NODE-3 v16 起点）× 单调包络（D2-16 v14）—— **安全面：三条 `InvNoFalse*` 在目标 D1 链（届长 9、至第 42 天，5 097 万）与目标 D2 链（届长 9、至第 63 天，2 498 万）穷尽成立，届长 {7, 9} 至第 56 天有界；相等时间戳不被拒、严格写法的负控查出。活性（5a）：锚登记照常 ⇒ 推迟恰 `SPLAG` 天、不超龄；“起点永不前移”的负控查出；锚登记停证 ⇒ 停证期间不轮换（N12-1）。只留 `tseff` 时安全面同样穷尽成立（O12-1）**

出块方可把**原始**块头时间调回 1 天（`TsBack = 1`、`LagX = 2`），届长含 9 天（O11-6）；目标链两种：诚实 D2 链（n = 24；被俘获的 D1 出块并联署一切合约肯收的 P-ii——“回退块在 D2 诚实时被提交”）与诚实 D1 链（窗后 129 席届、纯签名轮换；D2 被俘获——“回退块在 D1 诚实时被提交”）。`SPLAG = 1`（另注者除外）。活性各条带 `Coop`（诚实链当天能轮换就轮换）。

- **负控与对照**（全部如预期）：
  - 两条都不开（= v13 文稿 + `nodisp2` + `fbwait`）⇒ `InvNoFalseDev` 违例（`V16n_5_neither_dev`，N11-2 复现）。
  - **只开 `tseff`**（去 `rotmono`）⇒ 三条 `InvNoFalse*` @r:V16o_5a_tseff_only_e9@（`V16o_5a_tseff_only_e9`，@d:V16o_5a_tseff_only_e9@）；**只开 `rotmono`**（去 `tseff`，`tsmono` 生效、锚登记停在回退块前）⇒ @r:V16o_5a_rotmono_only_e9@（`V16o_5a_rotmono_only_e9`，@d:V16o_5a_rotmono_only_e9@）。即附录 C.1 第 1 项负控栏“逐条去掉 `V14` 中一项 ⇒ `InvNoFalseDev` 违例”对这两条**不成立**：两条各自都足以使第二支对诚实链恒假，去掉一条不违例，两条都去才违例（O12-1）。
  - **起点永不前移（`C13` 的 `rotmono` = TLA-11 的读法）+ 包络、锚登记照常** ⇒ 活性正控违例：`InvRmNoAge`（`V16n_5a_c13_noage`，`traces/C1-5a_neg_start_point_never_moves_…`）、`PRm3`（`V16n_5a_c13_prm3`）；量出连续被拒 18 天后超龄、受阻段一直延到时域末（`V16o_5a_c13_track`：`NEWRMGAP = 45` = 63 − 18，@d:V16o_5a_c13_track@；其间三条 `InvNoFalse*` 成立）——链经 P-i 重锚越过回退块之后，其后每一届的轮换仍被拒，每 26 天超龄一次。
  - **`rotmono` 写成严格（拒 `==`）**：没有任何回退时诚实 `rotate` 即被拒（`V16n_5_strict_idle`，`InvRmIdle` 违例）；锚登记照常时每次只推迟 `SPLAG` 天（`V16o_5_strict_track`：`NEWRMB = 1`、不超龄）；**锚登记停证时诚实链超龄**（`V16n_5_strict_regout_noage`，`InvRmNoAge` 违例，连续被拒 16 天）——而按文稿（只拒 `<`）同一配置下 `InvRmIdle ∧ InvRmNoAge` 成立（`V16_5_eq_ok_regout`，@d:V16_5_eq_ok_regout@；锚登记照常 `V16_5_eq_ok` @d:V16_5_eq_ok@）。即“相等时间戳不被 `rotmono` 拒”的正控成立、“写成严格 ⇒ 轮换受阻”的负控查出；严格写法的代价在 v16 起点下是“每届推迟一个登记时延、锚登记一停证即超龄”，不是 TLA-11 读法下的永久停摆。
- **第 5a 项活性正控（锚登记照常）**——回退块提交后诚实链恢复轮换的天数（`InvNoFalseDev ∧ InvNoFalseProp ∧ InvNoFalseExec ∧ InvRmNoAge` 同时成立）：

| 运行 | 目标链 | 届长 | `SPLAG` | 不同状态数 | 最长连续被拒 / 最长受阻段 | 超龄 |
|---|---|---|---|---|---|---|
| `V16_5a_live_d2tgt_e9_lag0` | D2 | 9 | 0 | @d:V16_5a_live_d2tgt_e9_lag0@ | 0 / 0（`rotmono` 从不拒：检查点当天登记，区间恒空） | 否 |
| `V16_5a_live_d2tgt_e9`（另 `_prm1`：受阻段 ≤ 1 天成立） | D2 | 9 | 1 | @d:V16_5a_live_d2tgt_e9@ | @x:V16_5a_live_d2tgt_e9:RMB@ / @x:V16_5a_live_d2tgt_e9:RMGAP@ 天 | 否 |
| `V16_5a_live_d2tgt_e9_lag2` | D2 | 9 | 2 | @d:V16_5a_live_d2tgt_e9_lag2@ | @x:V16_5a_live_d2tgt_e9_lag2:RMB@ / @x:V16_5a_live_d2tgt_e9_lag2:RMGAP@ 天 | 否 |
| `V16_5a_live_d2tgt_e79` | D2 | {7, 9} | 1 | @d:V16_5a_live_d2tgt_e79@ | @x:V16_5a_live_d2tgt_e79:RMB@ / @x:V16_5a_live_d2tgt_e79:RMGAP@ 天 | 否 |
| `V16_5a_live_d1tgt_e9` | D1 | 9 | 1 | @d:V16_5a_live_d1tgt_e9@ | @x:V16_5a_live_d1tgt_e9:RMB@ / @x:V16_5a_live_d1tgt_e9:RMGAP@ 天 | 否 |

  **读法**：单调包络下锚登记照常前进，起点检查点在回退块之后 `SPLAG` 天越过它；跨过回退块的那一次 `rotate` 推迟 **恰 `SPLAG` 天**（检查点状态块到“本机见到它已被锚登记接受”的时延——检查点间隔 + 见证 + 登记 + 以太坊终局，量级 1–2 天），**不越过 26 天超龄线**。CRV-NODE-3 v16 代价句里“这一等待的长短未实测”可据此填：= 起点检查点的登记时延。
- **第 5a 项，锚登记同时停证**（停证自第 12 天；一次回退 `NBK = 1`；目标 D2 链、届长 9：届界在第 9、18、27 … 天，`act[0]` 的快照是第 9 天、第 36 天起超龄；`PiUrg`）：

| 运行 | 恢复给证日 | 不同状态数 | 最长连续被拒 | 最长受阻段（至链重新不超龄且追平） | 说明 |
|---|---|---|---|---|---|
| `V16o_5a_out12_20_d2tgt` | 20 | @d:V16o_5a_out12_20_d2tgt@ | @x:V16o_5a_out12_20_d2tgt:RMB@ 天 | @x:V16o_5a_out12_20_d2tgt:RMGAP@ 天 | 第 18 天届记录被拒到锚登记恢复 + `SPLAG` |
| `V16o_5a_out12_30_d2tgt` | 30 | @d:V16o_5a_out12_30_d2tgt@ | @x:V16o_5a_out12_30_d2tgt:RMB@ 天 | @x:V16o_5a_out12_30_d2tgt:RMGAP@ 天 | 未超龄，恢复后当天轮换 |
| `V16o_5a_out12_45_d2tgt` | 45 | @d:V16o_5a_out12_45_d2tgt@ | @x:V16o_5a_out12_45_d2tgt:RMB@ 天（其后超龄） | @x:V16o_5a_out12_45_d2tgt:RMGAP@ 天 | 第 36 天超龄、P-i 当天提，第 57 天（= 超龄日 + 21）写入成熟头 |
| `V16o_5a_out12_never_d2tgt` | 永不 | @d:V16o_5a_out12_never_d2tgt@ | @x:V16o_5a_out12_never_d2tgt:RMB@ 天 | ≥ @x:V16o_5a_out12_never_d2tgt:RMGAP@ 天（至时域末） | 锚登记不回来就没有恢复路（P-i 也要成熟读口） |
| `V16o_5a_out12_30_d2tgt_norm`（对照：去 `rotmono`） | 30 | @d:V16o_5a_out12_30_d2tgt_norm@ | 0 | 0 | 不带 `rotmono` 时纯签名轮换不看锚登记，停证期间链照常轮换 |
| `V16o_5a_out12_30_d1tgt`（目标 D1 链） | 30 | @d:V16o_5a_out12_30_d1tgt@ | @x:V16o_5a_out12_30_d1tgt:RMB@ 天 | @x:V16o_5a_out12_30_d1tgt:RMGAP@ 天 | @r:V16o_5a_out12_30_d1tgt@ |

  三条 `InvNoFalse*` 各条成立。**读法**：停证期间跨过回退块的 `rotate` 一直不签；停证短于“离超龄的余量”时恢复后当天轮换，长于它时链超龄、经 P-i 在**超龄日 + 21 天**（且须锚登记已恢复）写入成熟头——与 CRV-NODE-3 v16 的代价句一致（“诚实链可停在回退块之前并超龄，活性落到既有刹车 / 恢复路”）。但对照行表明这**是 `rotmono` 新带来的耦合**：没有 `rotmono` 时，纯签名轮换的链（一切 D2 链、窗后的 D1 链）在锚登记停证期间照常轮换、不超龄；有了它，“一个已被认证的回退块 + 其后锚登记停证”就让诚实链停在回退块前，停证够长即超龄并失去以太坊侧的刹车资格（N12-1，R12-5）。
- **第 5 项安全面，穷尽**（不带 `Coop`：诚实链也可以不急着轮换）：

| 运行 | 目标链 | 届长 / 时域 | `TsBack` | 结果 | 不同状态数 |
|---|---|---|---|---|---|
| `V16_5_d1tgt_e9`（TLA-11 `V13c_6_d1tgt_rotmono` 未跑的那条） | D1 | 9 / 42 天 | 1 | @r:V16_5_d1tgt_e9@ | @d:V16_5_d1tgt_e9@ |
| `V16_5_d1tgt_e9_t30` | D1 | 9 / 30 天 | 1 | @r:V16_5_d1tgt_e9_t30@ | @d:V16_5_d1tgt_e9_t30@ |
| `V16_5_d1tgt_e9_nbk1`（一次运行至多一个回退块） | D1 | 9 / 42 天 | 1 | @r:V16_5_d1tgt_e9_nbk1@ | @d:V16_5_d1tgt_e9_nbk1@ |
| `V16_5_d1tgt_e79_nbk1`（至多一个回退块） | D1 | {7, 9} / 42 天 | 1 | @r:V16_5_d1tgt_e79_nbk1@ | @d:V16_5_d1tgt_e79_nbk1@ |
| `V16_5_d2tgt_e9_t63` | D2 | 9 / 63 天 | 1 | @r:V16_5_d2tgt_e9_t63@ | @d:V16_5_d2tgt_e9_t63@ |
| `V16_5_d2tgt_e79_t56`（TLA-11 `V13c_6_ts_on_rotmono_e79_t56` 未跑的那条） | D2 | {7, 9} / 56 天 | 1 | @r:V16_5_d2tgt_e79_t56@ | @d:V16_5_d2tgt_e79_t56@ |
| `V16_5_d2tgt_e79_t42` | D2 | {7, 9} / 42 天 | 1 | @r:V16_5_d2tgt_e79_t42@ | @d:V16_5_d2tgt_e79_t42@ |
| `V16_5_d2tgt_e79_t56_nbk1`（至多一个回退块） | D2 | {7, 9} / 56 天 | 1 | @r:V16_5_d2tgt_e79_t56_nbk1@ | @d:V16_5_d2tgt_e79_t56_nbk1@ |
| `V16_5_d2tgt_e79_t56_ts0` | D2 | {7, 9} / 56 天 | 0 | @r:V16_5_d2tgt_e79_t56_ts0@ | @d:V16_5_d2tgt_e79_t56_ts0@ |
| `D16_5_d2tgt_e9_t45`（全图）/ `V16_5_d2tgt_e9_t45` | D2 | 9 / 45 天 | 1 | @r:D16_5_d2tgt_e9_t45@ / @r:V16_5_d2tgt_e9_t45@ | @d:D16_5_d2tgt_e9_t45@ / @d:V16_5_d2tgt_e9_t45@ |

  性质：`InvNoFalseDev ∧ InvNoFalseProp ∧ InvNoFalseExec`。
  “有界”的两条（`V16_5_d2tgt_e79_t56`；`V16_5_d1tgt_e79_nbk1` 若未完）无违例；目标 D1 链届长 9、至第 56 天与届长 {7, 9} 不限回退次数的两条（`V16_5_d1tgt_e9_t56`、`V16_5_d1tgt_e79`）没有跑（R12-6）。全图与 VIEW 的 45 天两条结论相同（V2）。`TsBack = 0`（块头时间只可停滞、不可回退）的 {7, 9} 至第 56 天穷尽成立——回退块是状态数的主要来源。

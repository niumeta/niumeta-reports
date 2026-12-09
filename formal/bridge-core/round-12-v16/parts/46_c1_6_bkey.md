#### R12-4.6　C.1 第 6 项：D2-15 v14 的 B 模型（两片、停机剔除、`H_last` 更新、窗内小届粘性；D2-5 v14 的量出）—— **闭合：两片口径（处理片自首个 `ts ≥ ts_s(H_last)` 的块起计块数）下 `InvI15 ∧ InvI16 ∧ InvI79` 成立；“单片式直接跨片相减”“停机剔除即放行”两条负控与另三条变异全部查出。量出：证明步不计已解绑席时，作废可达性在届龄 35–37 天（一般、非最新届）/ 53–58 天（窗内小届）有缺口——**且一般支的最新届在链超龄时缺口是 35–58 天，不是 35–37 天（N12-2）**

模块 `CoreV16BKey`（抽象见 R12-2 (7)）；n = 5（`T_act` = 5 把，同第十一轮）；退出请求在停证前最后两个届界前后提出，停证日取 4 个值。

- **回归**：单片、中性值 ⇒ 与 `CoreV13BKey` 逐值相同（不同状态数与生成状态数）：`B16r_text_d0` @d:B16r_text_d0@、`B16r_gen_bg35` @d:B16r_gen_bg35@、`B16r_text_d1_drift1` @d:B16r_text_d1_drift1@，`B16r_and_d2` 照旧在届龄恰 51 天处违例（N10-2）；`cmp_bkey.out` 4 对相同。模块中途为量出部分重生成过一次（只动叫停 / 作废的定义），其后再核两对相同（`cmp_bkey2.out`）。
- **(1) 两片，文稿口径（`first`）**——片 S 记录时刻领先 `DELTA`、出块速率 `BRATE`；片 P 领先 `DELTAP`（判定时再加 `DRIFTP`）、出块速率 `BRATEP`：

| 运行 | S：`DELTA / BRATE` | P：`DELTAP / DRIFTP / BRATEP` | 结果 | 不同状态数 | 名册成员被放行时合约所见届龄的最小值 |
|---|---|---|---|---|---|
| `B16_2s_d0` | 0 / 10 | 0 / 0 / 10 | 成立 | @d:B16_2s_d0@ | 53 天 |
| `B16_2s_dp1` | 0 / 10 | 1 / 0 / 10 | 成立 | @d:B16_2s_dp1@ | 52 天 |
| `B16_2s_dp1_ds1` | 1 / 10 | 1 / 0 / 10 | 成立 | @d:B16_2s_dp1_ds1@ | 52 天 |
| `B16_2s_ds1` | 1 / 10 | 0 / 0 / 10 | 成立 | @d:B16_2s_ds1@ | 53 天 |
| `B16_2s_dp0_drift1` | 0 / 10 | 0 / 1 / 10 | 成立 | @d:B16_2s_dp0_drift1@ | 53 天 |
| `B16_2s_drift2_blocks_hold` | 0 / 10 | 0 / **2** / 10 | **成立**（块数一支兜住） | @d:B16_2s_drift2_blocks_hold@ | 53 天 |
| `B16_2s_fastP` / `_fastP_slowS` | 0 / 10、9 | 0 / 0 / **11** | **成立**（时间一支兜住） | @d:B16_2s_fastP@ | 53 天 |
| `B16_2s_fastP_dp1` | 0 / 10 | 1 / 0 / 11 | 成立 | @d:B16_2s_fastP_dp1@ | 52 天 |
| `B16_2s_gen` / `_gen_dp1_fastS` / `_gen_drift2`（一般支 35 天） | — | — | 成立（`InvI16` 同） | @d:B16_2s_gen@ / @d:B16_2s_gen_dp1_fastS@ / @d:B16_2s_gen_drift2@ | 35 / 34 / 35 天 |

  前提之外照旧违例（与单片同）：P 的领先量恰 2 天（`B16n_2s_dp2`）、P 的两只钟同坏（出块快 10 % 且领先量再涨 2 天，`B16n_2s_fastP_drift2`）。**读法**：两片下承重的是**处理片 P** 的两只钟（`δ_max` 约束的是 P 的块头时间相对以太坊时钟的领先量；S 的领先量 `DELTA` 在“P 自首个 `ts_P ≥ ts_S(H_last)` 的块起计”里两边抵消——合约把 `act[0]` 看年轻多少，P 就晚多少开始计）。即 D2-15 v14 (a″) 的“`δ_max` 照算”成立，对象是处理片。
- **负控：单片式直接跨片相减（`direct`）**——P 的块高远在 S 之前（`HOFF = 5 000`，即两片高度无关）时块数一支恒真，合取式退化成只按时间：P 的领先量再涨 2 天 ⇒ `InvI79`、`InvI15` 违例（`B16n_2s_direct_ahead_drift2 / _i15`，`traces/C1-6_neg_one-shard_formula_across_two_shards.txt`）；同一时钟下文稿口径成立（上表 `B16_2s_drift2_blocks_hold`）。P 的块高在 S 之后时相反——块数一支永不满足，谁也放行不了（`B16p_2s_direct_behind`，`ProbeNoRelease` 穷尽成立 = 不可达；文稿口径下放行可达 `B16p_2s_first_release`）。一般支因 35 天对 26 天有 9 天余量，领先 2 天时退化后仍成立（`B16n_2s_gen_direct_ahead_drift2`，@d:B16n_2s_gen_direct_ahead_drift2@，**不构成负控**，如实）；领先 9 天才违例（`B16n_2s_gen_direct_ahead_drift9`），其时文稿口径仍成立（`B16o_2s_gen_first_drift9`）。
- **(2) 停机剔除（(c′)）**：剔除后仍绑定 ⇒ `InvI15 ∧ InvI79 ∧ InvEvictBound` 成立——`B16_evict_bound`（@d:B16_evict_bound@）、两片 `B16_evict_bound_2s`（@d:B16_evict_bound_2s@）、一般支 `B16_evict_bound_gen`（@d:B16_evict_bound_gen@）；**负控（剔除即放行）** ⇒ 违例（`B16n_evict_free / _i15 / _gen`：被剔除席的钥当天可买，而它还在 `act[0]` 的名册里）。
- **(3) 退出可撤回、`H_last` 随后续入届更新（(f′)(i)）**：成立（`B16_cancel` @d:B16_cancel@、一般支 `B16_cancel_gen` @d:B16_cancel_gen@）；**变异（`H_last` 取首次入届）** ⇒ 违例（`B16n_cancel_first / _gen`：撤回后再入届、再退出，按首次入届算的绑定期早已走完）。
- **(4) 窗内小届粘性（(f′)(ii)）**：窗在第 8 / 15 天前结束（其后是 129 席届）。粘性（入过窗内小届者整段按 53 天）⇒ `InvI15 ∧ InvI16 ∧ InvI79` 成立（`B16_sticky`、两片 `B16_sticky_2s`、`B16_sticky_wend15`）；**变异（只看最后一届的种类）** ⇒ 违例（`B16n_nosticky / _i15 / _wend15`：第 7 天小届的成员最后入的是第 14 天的 129 席届，其后 35 天放行，而合约上 `act[0]` 仍是那一届小届、届龄 ≤ 51 天，`approve` 仍被接受；`traces/C1-6_neg_in-window_small_epoch_not_sticky.txt`）。（三条正控的不同状态数与全小届配置相同——`act[0]` 的种类由其届号唯一确定，不添状态；`a0s = FALSE` 可达已另核。）
- **(5) D2-5 v14：已解绑席不计入作废（量出）**。n = 5、`T_stop` = 2、`T_void` = 3、对手自始握 2 把届钥（恰为可容忍的少数：其余 3 人缺一不可）；`act[0]` 那一届的叫停存续 7 天；名册本身够大（`VoidAll`）时才计。**证明步口径**（已放行的席不计）下，“叫停存续而可计成员不足 `T_void`”的届龄区间：

| 情形 | 发得出叫停的届龄上限 | 绑定期 | 量出的缺口（合约所见届龄） | 连续天数 | 运行 |
|---|---|---|---|---|---|
| 一般支、**非最新届**（叫停至 `snapshot + 30 d`） | 30 | 35 | **35–37 天** | 3 | `B16o_void5_gen_nonlatest_track`（@d:B16o_void5_gen_nonlatest_track@） |
| 一般支、**最新届且链超龄**（叫停至届龄 51 d） | 51 | 35 | **35–58 天** | 7（一次叫停的存续期；可接着再发） | `B16o_void5_gen_latest_track`（@d:B16o_void5_gen_latest_track@）；`B16n_void5_gen_latest` 违例 |
| 窗内小届（最新届） | 51 | 53 | **53–58 天** | 6 | `B16o_void5_small_latest_track`（@d:B16o_void5_small_latest_track@）；`B16n_void5_small_latest` 违例 |

  其间 `InvI15 / InvI16 / InvI79` 照旧成立（缺口只在作废一侧，不在授权一侧）。把绑定期取到 (c) 终点之后即无缺口：一般支非最新届 38 天成立、37 天违例（`B16o_void5_gen_nonlatest_bg38 / B16n_void5_gen_nonlatest_bg37`）；一般支最新届 59 天成立（`B16o_void5_gen_latest_bg59`）；窗内小届 59 天成立、58 天违例（`B16o_void5_small_latest_bb59 / B16n_void5_small_latest_bb58`）——即 D2-5 v14 末句所说“若改取 ≥ 37 d + `δ_max` / ≥ 58 d + `δ_max`”的那组数（文稿不取）。**节点规则口径**（`Oblige`：已解绑而未卖钥的席照签作废）：无人卖钥时作废全程可达（`B16_void5_gen_latest_oblige`，`sold = {}` 的状态上 `InvVoidReach` 成立）；卖钥者照旧不计，缺口区间不变（`B16o_void5_gen_latest_oblige_sold_track`，35–58 天）；同一条件下按证明步口径则违例（`B16n_void5_gen_latest_nooblige_nosale`）。**如实**：(i) 缺口要成立须同届至少 `n − T_void − (对手已握的把数) + 1` 个诚实席在该届之后不再入届并走完解绑（本配置 = 1 人）；(ii) 一般支“35–37 天”只对**非最新届**成立，最新届在链超龄时 (c) 的终点是届龄 58 天（D2-5 (b)(c) 原文），缺口是 **35–58 天**——附录 C.1 第 6 项与 D2-5 v14 只写了 35–37 天（N12-2，R12-5）。早先 n = 7 的几条因对 7 席取对称（5 040 个置换 / 状态）过慢，按 PID 停止 / 跳过，结果不用（R12-6）。

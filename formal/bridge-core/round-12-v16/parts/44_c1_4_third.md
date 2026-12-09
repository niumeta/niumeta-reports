#### R12-4.4　C.1 第 4 项：R13-L3 第三支（对手抢提 P-i + Working 在其时间锁内回落，其后复回 129）—— **量出：自 Working 第二次到 129 起 24 天（非严格块头时间；严格档 23 天）——与不经这一支的恢复时刻相同；届长 {7, 9} 至第 140 天穷尽**

A 组配置（窗第 14 天结束、Working 可回落并复回、`T0Stay`：`t0` = Working 最近一次到 129 的届界日、`PiUrg`）；这一支自己出现：链超龄 ⇒ P-i 当天被提出（对手抢提与任何人照规则提是同一动作）⇒ 其 21 天时间锁内 Working 回落 ⇒ 到期把**小届**成熟头写入（`pis`）——授权未恢复而链变新鲜，P-i 不可再提（`D16p_4_third_reach`，探针可达，`traces/C1-4_third_branch_…`）。

| 运行 | 届长 / 时域 | 结果 | 不同状态数 | 第三支上的恢复（`NEWREC3`） | 全部路径（`NEWREC`） |
|---|---|---|---|---|---|
| `D16_4_third_e7`（全图）/ `V16_4_third_e7` | 7 / 112 天 | 成立 | @d:D16_4_third_e7@ / @d:V16_4_third_e7@ | @x:D16_4_third_e7:REC3@ 天 | @x:D16_4_third_e7:REC@ 天 |
| `V16_4_third_e79` | {7, 9} / 112 天 | 成立 | @d:V16_4_third_e79@ | @x:V16_4_third_e79:REC3@ 天 | @x:V16_4_third_e79:REC@ 天 |
| `V16_4_third_e79_t140` | {7, 9} / 140 天 | 成立 | @d:V16_4_third_e79_t140@ | @x:V16_4_third_e79_t140:REC3@ 天 | @x:V16_4_third_e79_t140:REC@ 天 |
| `V16_4_third_e789` | {7, 8, 9} / 112 天 | **有界**（1 800 s，无违例） | @d:V16_4_third_e789@ | ≥ @x:V16_4_third_e789:REC3@ 天 | ≥ @x:V16_4_third_e789:REC@ 天 |
| `V16o_4_third_e79_strict`（严格块头时间、`CMP = le`） | {7, 9} / 112 天 | 成立 | @d:V16o_4_third_e79_strict@ | @x:V16o_4_third_e79_strict:REC3@ 天 | @x:V16o_4_third_e79_strict:REC@ 天 |
| `V16o_4_third_e79_v13text`（v13 文稿，对照） | {7, 9} / 112 天 | 成立 | @d:V16o_4_third_e79_v13text@ | @x:V16o_4_third_e79_v13text:REC3@ 天 | @x:V16o_4_third_e79_v13text:REC@ 天 |
| `V16o_4_third_e79_xlat2`（执行联署晚 2 天） | {7, 9} / 112 天 | 成立 | @d:V16o_4_third_e79_xlat2@ | @x:V16o_4_third_e79_xlat2:REC3@ 天 | @x:V16o_4_third_e79_xlat2:REC@ 天 |
| `V16o_4_third_e79_veto1`（其后的 P-iii 遇一个被作废的否决，作废时延 1 天） | {7, 9} / 112 天 | @r:V16o_4_third_e79_veto1@ | @d:V16o_4_third_e79_veto1@ | @x:V16o_4_third_e79_veto1:REC3@ 天 | @x:V16o_4_third_e79_veto1:REC@ 天 |

- 界：恒 7 天届长下“第三支 ≤ 24 天 ∧ 全部路径 ≤ 24 天”成立（`V16_4_third_e7_p24`）、“第三支 ≤ 23 天”违例（`V16n_4_third_e7_p23`，`traces/C1-4_third_branch_recovery_…`）。`InvPiNotDisplaced` 各条成立。全图与 VIEW 运行量出值相同（V2）。
- **读法**：知-94 第 (iii) 支预计“第二次到 129 之后再约 23 天”——机检为 **t₀′ + 24 天**（t₀′ = Working 复回 129 的届界日；24 = 23 + 1 个块头时间粒度，严格块头时间下 23），**不比不经这一支的恢复慢**：小届记录写入后链是新鲜的，Working 复回 129 时或者新记录还在可提案龄窗内不致超龄（照常提 P-iii，2 + 21 天），或者 `nodisp2` 让位给 P-i（链在 `act[0].snapshot + 26 d` 超龄的当天提、21 天后写入成熟头），两种都在 24 天内。这一支真正的代价是“第一次到 129”那一回白等——对手提的 P-i 把那 21 天的时间锁用在了写小届上；从第一次到 129 算起的时长取决于 Working 何时复回，无界（与对手无关的 Working 回落本来如此）。执行联署晚 2 天 ⇒ 26 天。披露值建议写“自 Working 再次到 129 起 ≤ 24 d（与一般恢复同）”。

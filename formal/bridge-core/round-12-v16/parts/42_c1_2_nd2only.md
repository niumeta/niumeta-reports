#### R12-4.2　C.1 第 2 项：`nodisp2` 单独是否足够（去原 (d)、留 `nodisp2`）—— **足够：去掉原 (d) 后全部性质照旧成立，且各配置的不同状态数与两条并存时逐值相同——在这些配置里 (d) 没有挡下任何 `nodisp2` 没挡的签名**

v16 文稿档去掉 `V13` 的 `nodisp`（原 (d)），其余不动；性质与 R12-4.1 相同。

| 运行 | 配置 | 结果 | 不同状态数 | 缺口 / 恢复 |
|---|---|---|---|---|
| `D16_2_gap_e7_nd2only`（全图） | G4、恒 7 天、120 天 | @r:D16_2_gap_e7_nd2only@ | @d:D16_2_gap_e7_nd2only@ | @x:D16_2_gap_e7_nd2only:BGAP@ 天 |
| `D16_2_l4_e7_t200_nd2only`（全图） | L4、恒 7 天、200 天 | @r:D16_2_l4_e7_t200_nd2only@ | @d:D16_2_l4_e7_t200_nd2only@ | @x:D16_2_l4_e7_t200_nd2only:BGAP@ 天 |
| `V16_2_gap_e79_nd2only` | G4、{7, 9}、105 天 | @r:V16_2_gap_e79_nd2only@ | @d:V16_2_gap_e79_nd2only@ | @x:V16_2_gap_e79_nd2only:BGAP@ 天 |
| `V16_2_gap_e79_adv_nd2only` | 同上、先签后交（任何人） | @r:V16_2_gap_e79_adv_nd2only@ | @d:V16_2_gap_e79_adv_nd2only@ | @x:V16_2_gap_e79_adv_nd2only:BGAP@ 天 |
| `V16_2_gap_e79_hon_nd2only` | 同上、诚实提交者 | @r:V16_2_gap_e79_hon_nd2only@ | @d:V16_2_gap_e79_hon_nd2only@ | @x:V16_2_gap_e79_hon_nd2only:BGAP@ 天 |
| `V16_2_a6_witok_nd2only` | A 组、见证链完好、112 天 | @r:V16_2_a6_witok_nd2only@ | @d:V16_2_a6_witok_nd2only@ | 恢复 @x:V16_2_a6_witok_nd2only:REC@ 天 |
| `V16_2_a13_witbreak_nd2only` | A 组、见证链可断、84 天 | @r:V16_2_a13_witbreak_nd2only@ | @d:V16_2_a13_witbreak_nd2only@ | 恢复 @x:V16_2_a13_witbreak_nd2only:REC@ 天 |
| `V16_2_l4_e79_nd2only` | L4、{7, 9}、126 天 | @r:V16_2_l4_e79_nd2only@ | @d:V16_2_l4_e79_nd2only@ | @x:V16_2_l4_e79_nd2only:BGAP@ 天 |
| `V16_2_l4_adv_e79_nd2only` | 同上、先签后交 | @r:V16_2_l4_adv_e79_nd2only@ | @d:V16_2_l4_adv_e79_nd2only@ | @x:V16_2_l4_adv_e79_nd2only:BGAP@ 天 |
| `V16_2_nox_adv_e79_nd2only` | D2 诚实而执行联署永不到、先签后交 | @r:V16_2_nox_adv_e79_nd2only@ | @d:V16_2_nox_adv_e79_nd2only@ | @x:V16_2_nox_adv_e79_nd2only:BGAP@ 天 |

- **读法**：十条全部成立，缺口 18 / 46 / 48 天、恢复 24 / 38 天，与 R12-4.1 / 4.3 两条并存时相同；不止结论相同，**状态数也逐值相同**（195.7 万、708.3 万、1 637.2 万、1 699.7 万……）。原因是包含关系：(d) 的条件是“格内有未过期的 P-i ∧ 成熟读口可用”，而 P-i 只在链超龄时进得了格——格内有未过期 P-i 时链或者仍超龄（`nodisp2` 同样不签），或者已不超龄（那份 P-i 已死，可被清掉 / 覆写）。两条唯一的差别在后一种：(d) 对着一份**已死**的 P-i 仍不签，`nodisp2` 许签；上述配置里这一差别没有产生不同的可达状态。
- **结论**：`nodisp2` 单独足够（本轮所跑配置内穷尽）；(d) 可删可留——留着无害（它只在“格内是已死 P-i 而链未超龄”时多拦一次，那一次拦不拦都不影响性质），删掉少一条规则。**是否删由主会话定**；v16 两条并存的现状机检成立，不构成冻结阻断。

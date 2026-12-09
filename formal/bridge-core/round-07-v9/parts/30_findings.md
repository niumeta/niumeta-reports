### R7-5 发现与建议

本轮没有发现盗取、多付、改去向类问题。下列各条按“是否影响不可变 CRV 的冻结”排序；N7-1…N7-3、N7-6、N7-7 与联合复审 v9 的 R9-H2 / R9-H1 / R9-M1 / R9-M2 / R9-M3 是同一问题（N7-1…N7-3 是本轮在复审到达之前由模型独立得到的，其后按协调方追加指示逐条在 v9 文本上复现并取最短轨迹；**模型里没有放任何候选改法**，下面的“候选改法”只是文字）。

#### N7-1（高；= R9-H2；CRV `rotate` / `hasAuth`；冻结前）窗内小届可纯签名轮换到伪造记录，`BOOT_SUNSET_ETH` 与毕业对 D1 授权都不硬

- **(a) 伪造 129 席记录**：`D9x_H2a_forged129_sunset`（`InvAuthHardCap`，38 步；`traces/R9-H2a_forged_129_record_keeps_authority_after_BOOT_SUNSET_ETH.txt`）。窗内小届有授权，`rotate` 的证明条件带 `¬hasAuth(c)`，所以它凭 `T_act(n)` 把钥（n = 10 时 7 把、n = 7 时 5 把）即可把链轮换到一条自造的 n = 129 记录；`hasAuth` 的 `act[0].n == 129` 一支不看时间，这条记录每 7 天自签续期，在 `BOOT_SUNSET_ETH` 当天及之后照常被接受 `approve`。越过毕业的同一形态：`D9x_H2a_forged129_grad`（毕业 26 天后伪造的 129 席届仍有授权且未超龄）。对照：小届诚实时不可达（`D9x_H2a_control_honest` 穷尽成立）。
- **(b) 伪造 `d1Boot = 1` 小届记录**：`D9x_H2b_forgedboot`（毕业后第 27 天伪造小届仍签出被接受的 `approve`；`traces/R9-H2b_forged_d1Boot_records_after_graduation.txt`）。被俘获小届不轮换到真实记录（其 `d1Boot = 0`），而是每周自签一条 `d1Boot = 1` 的小届记录，`bootEnded` 永不置位；有界测量（`D9x_H2b_forgedboot_max`，按 PID 截断）里伪造届在窗终止后第 37 天仍签出授权，模型里的上界只有 `BOOT_SUNSET_ETH`。
- **与 I-48 的关系**：I-48 (a)–(d) 的**字面**在同样的对手下成立（C.1 第 3 项全部正控穷尽，见 R7-4.3）——(b) 款只说“签名届 n == 129”，伪造的 129 席届满足它；(c)(d) 只管“写入过 `d1Boot = 0` 之后”与“无授权届到 129”。破的是 I-42 / I-62 的本意与说明 15“悬垂至多到 min(其轮换, 届龄 26 天, `BOOT_SUNSET_ETH`)”：该界只对**不伪造**的小届成立（R7-4.9：真实小届合约上 25 天、按 CRV-NODE-10 为 7 天）。
- **严重度**：高。这几把钥在窗终止前任何一天失守或被滥用，D1 一侧的后果由“有界”变“永久”；用出授权仍须同片 D2 配合（D2 创世窗不随日落关闭），赶走它只有背离重锚（也要 D2 联署）。不改资金去向。
- **候选改法（文字，交 v10）**：(a) 凡 `act[0].n < 129 ∧ new.n == 129` 的轮换一律带成熟证明（去掉证明条件里的 `¬hasAuth`）；(b) 小届授权另以锚登记 `bootEnd(s)` 作“且”并允许据此置 `bootEnded`，或如实披露“毕业对合约上的小届授权不硬，硬上限只有 36 个月”——须用户裁定（复审 v9 §5 第 3 项）。

#### N7-2（高；= R9-H1；CRV `rotate` / P-iii；冻结前）无授权小届按 7 天节拍自签伪造记录，恢复重锚永远提不进去

- **复现**：`D9x_H1_forged_small_witok`（`InvRecoverReachNoCell`，43 步；`traces/R9-H1_forged_small_records_block_recovery.txt`；见证链从未断、格从未被占）。窗终止（第 14 天）后 Working 达 129、记录 k = 2 于第 16 天 final；同一天被俘获的小届把链轮换到自造的 k = 2 小届记录（届号取时间约束允许的最大值）；此后 P-iii 的前置 `k* > act[0].k` 恒假（`blkK`），链不超龄所以 P-i 不可用，路径 (i) 要 `act[0]` 签名。t₀ + 25 天过去，D1 授权未恢复。带见证链可断 / 金库可退出的配置同样复现（`D9x_H1_forged_small`）；Working 一直不回落的形态见 `D9x_H1_forged_small_mono`。
- I-64 的前提（该 129 席记录 ≥ 99 名成员与同片 D2 诚实在线、final 读口可用）在轨迹里全部成立；被排除的只是“前一个小届诚实”，而说明 18 明写路径 (ii)“不依赖小届配合”。
- **候选改法（文字）**：无授权届的 `rotate` 一律须 `crvRecordFinal(c, new.k) == new`；P-iii（及 P-i / P-ii）的次序判据不以可伪造的 `act[0].k` 为下界（`rec ≠ act[0]` + 龄窗）。只改后一条时，真实届长每超出 7 天的部分仍会让伪造的 k 领先（模型里真实届长恒 7 天，伪造的 k 只追平）。

#### N7-3（中；= R9-M1，另加一个变体；CRV `chainOp[c]`；冻结前）每链一格的待生效重锚被占，P-iii 提不进去

- **P-i 先占（R9-M1）**：`D9x_M1_cell_witok`（`InvRecoverReach`，58 步；`traces/R9-M1_chainop_cell_taken_by_aged_reanchor.txt`）与 `D9x_M1_cell_mono`（Working 达 129 后不再回落、见证链已断；`traces/R9-M1_chainop_cell_taken_working_stays_129.txt`）。链超龄后任何人（无须任何钥）提 P-i，占格 21 + 30 = 51 天；见证链已断时它没有新鲜的成熟记录可写、执行不了也清不掉，诚实方每届 1 天宽的 P-iii 提案窗（记录龄第 2–3 天）逐个错过。**见证链完好时同样可违例**：P-i 到期写入的是当时最新的成熟头记录，Working 在其间回落一届即写入小届，t₀ 那条 129 席记录的 25 天界照样错过（第一条轨迹）。
- **变体（本轮新增）：占格的是更早一份已经执行不了的 P-iii 提案**——`D9x_M1b_cell_ownrec`（`InvRecoverReachNoA`，前提“从未被 P-i 占格”；`traces/N7-3_cell_blocked_by_dead_recovery_proposal.txt`）。诚实方按 CRV-NODE-13 为记录 R₁ 提了 P-iii，同日路径 (i) 先成功（授权恢复，提案因“仍 `¬hasAuth ∨ 超龄`”执行不了）；提案留在格里直到 `readyAt + 30 d`，其间 R₁ 龄超过 25 天，永远执行不了，也不满足“已过期”而清不掉。此后 Working 回落再回升时，新记录的 P-iii 被这份死提案挡在门外。不需要任何对手。
- **候选改法（文字）**：P-iii（与 P-ii）可顶替待生效的 P-i 或按类分格（复审 v9）；**另须**允许清除“已不可能执行”的 P-iii 提案（记录龄 > `RECOVER_EXEC_AGE_MAX`，或链已恢复授权且未超龄），否则分格之后变体仍在。
- 带前提的 `InvRecoverReachP`（没有诚实提案被占格或被 `k* > act[0].k` 挡住）在 v9 文本上成立（R7-4.4），即 G-REC 的其余环节（final 读口、3 d / 21 d / 25 d 龄窗、退出后可达、不依赖见证链）无其它缺口。

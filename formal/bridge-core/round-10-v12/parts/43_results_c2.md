#### R10-4.11　C.2 第 11 项：零权重读者两支 + 后继值表述（R11-L5、R11-L9；信标 v2.10 §4.6、§8.5 第 11 条）—— **闭合**

`CoreV12Pin`（4 名持钥成员、门限 3、`DUE` = 1 窗、第 7 窗弃置）。回归：`Pn12r_pin_base` 3 217 = `Pn11r_pin_base`。

- **负控**：读者只认“份额上链”一支（v2.9）⇒ 被提议者审查一窗的诚实成员被计非零权重（`Pn12n_reader_v29_censored`，`InvZeroWeightCensored`；`traces/C2-11_neg_…txt`：第 1 窗其份额被压、钉高仍待补，记录写入；第 2 窗他人份额先行补齐，它的份额成了无效交易，永远上不了链）。v2.8 规则、取顺延副本、无搁置上限、后继取已定稿钥轮、怠工记录进罚没五条旧负控照旧（`Pn12n_*`）。
- **正控**（v2.10 两支）：`InvZeroWeightCensored`（被审查一窗的诚实成员的记录恒按零权重）成立——审查一名 / 两名诚实成员、另有成员丢份额（`Pn12_reader_v210_censored`、`_both`、`_lost`）；`InvRerollUnknownAtShelve`、`InvShelveBounded`、`InvPinnedUnique`、`InvWithholdNoSlash`、`InvWithholdComplete` 同时成立。第九轮 C.2 第 12 项的七个配置在读者开启下全部成立（`Pn12_pin_base … Pn12_deal_starts_at_abandon`）。
- **观察**：连续审查两窗 ⇒ 非零权重（`Pn12o_reader_v210_censored_2w`，文稿“审查连续两窗才产生非零降权”，预期）。**R11-L9**：对手在后继轮过半时，发牌开始后“可在候选组钥间择”可达（`Pn12o_advmaj_successor_pick`），而同一配置的 `InvRerollUnknownAtShelve`（**弃置决策时**不可知）成立（`Pn12_advmaj_successor`）；基线（后继轮不过半）下不可达（`Pn12o_baseline_no_pick`）。与 v2.10 的表述一致。
- `InvZeroWeightCensored` 在这个小模型里接近规则的转写（记录、份额、离开待补三个时刻的比较），负控说明它有判别力；衰减与累计不改资格（C.3 第 20 项）未做。

#### R10-4.12　C.2 第 12 项：毕业交叉核按高度比较（R11-L4；§4.6.6 §7.2 v12）—— **闭合（缩小实例；两条向量各有正负控）**

`CoreV12Grad`（G = 4 代 183、4 取 3、兜底第 9 窗；条目高度 = 2 × 窗号，毕业窗内较早的未毕业条目高度少 1）。回归：`Gr12r_base` 2 999 650 = `Gr11r_base`。两条必备向量各立成负控与正控：(1) “段前一窗不合格且已装入”——`W_g` 取“前一窗”时该片永久翻不了档（`Gr12n_vec_prev_window`，高度式也救不了，`Gr12n_vec_prev_height`：卡在 (ii)）；`W_g` 取连续段最后一个合格窗时 `InvNoStuck`、`InvGradCross12`、`InvFlipNotBlockedByLaterBad`、`InvGradNeedsRun`、`InvDepositPostGrad` 成立（`Gr12_vec_last_height`，6 070 693）。(2) “同窗内 `grad_height` 之前的未毕业条目”——窗号式下 `lastZeroW = W_g`，(iii) 永不成立（`Gr12n_vec_early_window`）；高度式下同一组性质成立（`Gr12_vec_early_height`，6 499 903），且 `Grad` 可达（`Gr12p_grad_early`）。高度式下重放第九轮配置：`Gr12_cross_segment_s`（6 070 693，与窗号式逐值相同——无“同窗较早条目”时两式等价）、伪造毕业位的 `Gr12c_forged_t6`（`InvForgedFlipCleanG11`、`InvForgedSegCovered`，1 123 776）、新片 12 窗 `Gr12c_newshard_t12`（2 290 754）成立；负控去 (iii) ⇒ `Gr12cn_no3_seg_t6`、v9 式 ⇒ `Gr12n_v9cross_laterbad` 照旧查出。去 `gradHSeen`、v10 段尾式两条负控与 14 窗 / 12 窗有信任窗的两条正控为缩短轮末用时没有重放（R10-6）。

#### R10-4.13　C.2 第 13 项：EV-G1 / G2 成立即除名（R11-M3；§4.6.7.7 v12）—— **闭合（缩小常量）**

`CoreV12Latch`（基金会 4 席、`LN` = 8、9 个对手身份自成门限 T(13) = 9）。回归：`L12r_latch_base` 1 502 = `L11r_latch_base`。

- **负控**：不除名 ⇒ 停桥后经定向重钉，同一批身份再停一次（`L12n_noexpel_restop`，`InvConflictStopOnce`，1 200 个状态处）。
- **正控**（除名 + 重钉）：**`InvConflictStopOnce`**、`InvExpelBudget`、`InvConflictStopNeedsQuorum`、`InvNoNewLeverG` 成立——对手总身份数 9（恰够一次）时第二次停桥**不可达**（`L12_expel_once_ab9`，含 `ProbeNoSecondStop`）；总身份数 18 时第二次停桥可达，但用的全是新身份（`L12_expel_once_ab18`、`L12o_expel_second_stop_fresh`）——“约 49 个身份可停桥一次”的“一次”按身份成立，再停一次要另备同样多的新身份并再过一遍净增上限。锁存前的冲突置停本身照旧可达（`L12x_prelatch_conflict_stop`，文稿保留的残余）。第九轮 C.2 第 14 项的其余配置在除名开启下性质不变、不同状态数与第九轮相同（`L12_latch_base` 1 502、`_shrink` 3 165、`_advE` 4 858、`_advE_shrink` 12 458、`_run3` 1 834、`L12_24_fill_slow`），“带人数地板”“冲突只告警”“自创世合取”“规模达标即锁”四条负控照旧查出（`L12n_*`），锁存后少数弃签即挡的残余照旧可达（`L12x_R10M5b_*`）。
- 数值：49 / 73 / 23 窗、12 / 30 / 72、48 / 55 窗由 `../v10/stats10.py` 原样重跑，与第九轮相同（`stats12.out`）。

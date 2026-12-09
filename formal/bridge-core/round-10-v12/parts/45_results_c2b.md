#### R10-4.15　C.2 第 15 项：移交 ES-D4 项的模型（O9-5、O9-6）—— **不能闭合：ES-D4 没有定稿口径；只查了候选**

- **O9-5 (a) `W_g` 下界**（候选开关 `WgLow`，不是文稿）：锚登记另核 `W_g ≥ 激活窗 + G − 1` 时，TLA-9 `Gr11o_forged_cleanG_allbad_s` 那条轨迹（所称段伸出激活之前）**没有消失**（`Gr12o_forged_cleanG_allbad_wglow`，`InvForgedFlipCleanG` 仍违例：伪造方改报一个不早于 G 的 `W_g` 即可）——该下界只挡“显然为假的段”，伪造位之后装入的不合格窗不推迟翻档这一点不变（文稿措辞如此）；带下界的 `Gr12c_forged_t6_wglow` 没有跑。
- **O9-5 (b) `gradHSeen` 毒化**：在高度式下照旧可达（`Gr12o_ghs_poison`，R10-7）；处置口径（定向重钉时重置 / 换不继承该值的锚登记）ES-D4 未定，没有可建的规则。
- **O9-6 按片近似**：带 `C_s + a ≤ Q_s` 时 `InvShardWithinOwnQuota` 与其余性质成立（R10-4.16 的 `Q12c_*`），去掉 ⇒ `Q12o_no_pershard` 复现。它能否由“观察”转为“必须性质”取决于 D4-18 是否把按片条件写成硬约束——文稿目前仍是“ES-D4 定细节”。

#### R10-4.16　C.2 第 16 项：TLA-9 C.2 第 12、13、15、16 项回归 —— **闭合（性质不变；个别次要重放未跑，写明）**

- 第 12 项（信标后继钥轮）= R10-4.11，七个配置与五个负控在 `CoreV12Pin` 下性质不变。
- 第 13 项（D2-12 硬约束）：`V12` 全开重放 `D12b_13_d212_d2closed_d2cap / _d2open_d2cap / _honest_d2`（10 599 / 163 780 / 4 422 707）成立；负控 `D12bn_13_any_honest_d2_rotate / _hardcap / _piii`、`D12bn_13_d2cap_rotate_d2open` 照旧。
- 第 15 项（双层见证闸其余性质）：`CoreV11Dual` 无 v12 开关，原样重放 `U12r_dual_off / advE / advG`（339 / 687 / 687）、`U12_dual_off / advE / advG`（921 / 6 379 / 1 530）与三条负控，逐值相同；其余见第二人复核的 `CoreV12Dual / Adv / GrSet / GrBond`（R10-4.14）。
- 第 16 项（额度、`G2 / liftBoot`、两片）：`CoreV11Quota` 原样重放 `Q12c_two_money`（2 893 080）、`Q12c_two_exit`（11 841 564）、`Q12b_two_tiers`（682 404）、单片三条（37 313 / 37 313 / 28 959）成立，逐值相同；四条负控与 `Q12o_no_pershard` 照旧查出。`Q12c_two_reglie / _two_forgepv / _two_backstop` 为缩短轮末用时没有重跑（模块无 v12 开关，TLA-9 的结果适用）。

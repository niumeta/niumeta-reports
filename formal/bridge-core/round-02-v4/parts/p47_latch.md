#### R2-4.7 第 7 项：在任名单口径 `genesisOnly` 下的闩模型

**方式**：`CoreV4Latch.tla`，一条 D2 链，一步一个桥纪元，全空间穷尽、无时间上界。NiuMeta 侧：合格集 = 创世席 `Ng`（24 起，可退到 20）+ 外部席 `Ne`（0..90，每纪元净增 ≤ `max(1, ⌈N/16⌉)`，退出不限）；候选名单的票数任取（扣票、掉线不受限，只枚举各门限两侧的取值）；成形规则与 `L_abs` 照 D3 v6 §4.3；`genesisOnly(k) = genesisOnly(k−1) ∧ 在任名单 ⊆ 创世名单`。CRV 侧：n 的合规条件与 `windowClosed` 锁存照 §4.5.4。每个纪元诚实的 `act[0]` 都拿在任记录去 `rotate`。

@@T4:GEN:H1_,H0_@@

- **v4 口径下（`H1_latch_v4`）**：CRV 从不拒收 NiuMeta 侧上任的届（`InvNoReject`，覆盖爬坡、刀口扣票、回落三类序列）；窗口关闭后接受的届恒 ≥ 59（`InvFloor`）；CRV 所持届恒在 [21, 385] 且非创世届 ≥ 59（`InvHead`）；`windowClosed` 恰在第一份含非创世席的名单上任时置位（`InvWindow`）且不可逆（`LatchWindow`）。
- **负控**：`ELIG_DEF`（v3：`genesisOnly` 按合格集、成形下限 21）4 步即被拒收（复审 v4 H-4 反例 1）；`FLOOR21`（按在任名单定义、但成形下限仍为 D3 v5 的 `max(21, …)`）同样被拒收（反例 2 / 3）。即 H-4 的两处改动（定义 + 成形下限 59）缺一不可。
- `NO_LATCH`（`windowClosed` 不锁存）在 NiuMeta 侧单调时无违例，与第一轮“闩与 D3-8 互为冗余”的结论一致。
- 第一轮的闩模型（`../CoreV3Latch.tla`：`exitAt`、`shardExited`、退役、`ADD` 不复用片号）不受 v4 影响，本轮原样重跑（`H0_*`）。
- 未覆盖：创世席与外部席的具体身份（只计数）；延任届里已退出成员的在线率对检查点活性的影响（D3-SIM-2）；多片之间无耦合，未建。

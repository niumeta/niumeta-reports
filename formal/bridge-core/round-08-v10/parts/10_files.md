### R8-1 文件清单（`v10/`）

| 文件 | 内容 |
|---|---|
| `CoreV10D1Auth.tla`（由 `../v9/CoreV9D1Auth.tla` 改写） | **D1 授权模型的 v10 版**（A 组第 1–4、6、7、10–14 项；B 组第 20 项；复审 v10 R10-H1 / M1 / M4）。v10 合约规则作成开关集合 `V10`：`sp`（说明 20：`act[0].n < 129` 的 `rotate` 必带证明，目标小届读 final、目标 129 席读成熟）、`ord`（重锚次序判据 `rec ≠ act[0]` + 快照先后，P-i 执行须仍超龄）、`disp`（P-ii / P-iii 顶替 P-i）、`dead`（死提案清除与 `authGen`）、`xsel`（P-iii 执行时选记录）、`xnew`（只取 N7-4 一条：固定提案记录须新于 `act[0]`）、`d2w`（P-iii 须同片 D2 关窗）；模型特征 `pii`（背离重锚 P-ii：提案按字面须成熟状态里已有 `act[0].k` 号记录、同片 D2 联署、21 d、执行只核 `rec ≠ act[0]` 与龄窗；`pii_xhash` = 另一读法“执行也核 `recHash`”）。新对手能力：`Cap129`（129 席届被俘获，纯签名写伪造记录，快照取合约允许的任一值）、`RForge`（被俘获的小 Working 终结一块写入伪造 129 席名册：`d2cap` = 须被俘获 / 基金会 D2 联署检查点，`any` = D2-12 不成立时诚实 D2 也照签）、`VK / VLAT`（另一片 D1 链对待生效 P-iii 的否决 k 次，各在 `VLAT` 天后被作废，作废后延迟 72 h）。`ELEN` = 真实届长取值集合（`CRV_EPOCH_MIN` 仍 7 d）。`T0Stay` = I-64 的前提“自 t₀ 起 Working 保持 129”。`V10 = {}` 且新常量取中性值时状态图 = `CoreV9D1Auth`（逐值回归，`D10v_* / D10r_*` 成对运行）。**模块内没有任何候选改法**（协调方 20:06 指示；起初放入的 `pii_any / pii_nodead` 两个开关在任何结果产生前删去） |
| `CoreV10WdSet2.tla`（`mkset10.py` 由 `CoreV9WdSet2.tla` 逐处替换生成） | **消息层的 v10 并入规则**（A 组第 8 项）：`JoinRule = "v10"`（`STOP_JOIN`：`|S| ≥ 1 ∧ |stopSet ∪ S| ≥ T_stop ∧ (|S| ≥ T_stop ∨ S ⊄ stopSet)`；`|S| < T_stop` 不改 `stopUntil`）/ `"v9"`（= 第七轮模块）/ `"v10ext"`（负控：并集门限但任何并入都续期）；`R7`（RESUME-7；`FALSE` = 负控）；幽灵量 `mext` |
| `CoreV10VetoCap.tla`（`CoreV9VetoCap` + 背离重锚入区 `DevOn`） | **`vo` 容量引理**（A 组第 5 项；I-67 末句）：v10 的 P-iii = `RecNewer = TRUE` 且写入值为龄 2…25 d 的任一 final 记录；P-ii 写入成熟头记录、不要求新于 `act[0]` |
| `CoreV10Add.tla`（`CoreV9Add` + 前置与两步） | **`ADD(s)`**（A 组第 9 项；I-69）：`AddPre = none / prop / v10`、提案与执行两步（其间窗可终止、新片 Working 可变） |
| `CoreV10Latch.tla`（新写） | **复核层单向锁存**（B 组第 16、24 项；复审 v10 R10-M5）：宇宙 = 基金会席 + 诚实社区 + 对手身份，净增上限，逐窗签名 / 弃签 / 签假，锁存计数、冲突举证置停、换库继承；`LatchMode = v10 / v9 / size / clear` |
| `CoreV10Grad.tla`（`CoreV9Grad` + `CrossMode = "v10"`） | **毕业交叉核段尾 `grad_height`**（B 组第 17 项；I-72）；`TrackBad` 幽灵量记全部亲见不合格窗 |
| `CoreV10Stale.tla`、`CoreV10Side.tla`、`CoreV10Pin.tla`（新写小模型） | 方案 C + D4-25（第 19 项）；侧树窗作用域键 / 逐窗绝对核对 / 逐窗自审（第 22 项）；信标钉高的份额、怠工记录、搁置上限与后继钥轮（第 23 项；复审 v10 R10-L2） |
| 沿用模块（经 `gen10.sh` 从 `../v9`、`../v8` 复制进运行目录）：`CoreV9D1Auth`、`CoreV9Repin`、`CoreV9Dual`、`CoreV8Wd2`、`CoreV8Class2` | 逐值回归的对照方与第 15 项 |
| `run10.sh` / `gen10.sh` / `runlist.sh` / `waitl.sh` / `rv.sh`；`d1x.sh`、`d1v9.sh`、`ws10.sh`、`gr10.sh`、`rp10.sh`、`wd10.sh`；`lists/*.sh` | 运行脚本（一把运行锁 + 一把队列锁，任一时刻一个 JVM；模块在每次运行开始时复制进运行目录）与各批清单 |
| `trc.py` / `mktrace.sh` / `traces/`；`summ9.py`；`stats10.py` / `stats10.out`；`parts/`、`build_readme10.py`、`results.log` | 反例压缩、结果转表、附录 C.4 与复审 v10 数值的精确复算、本节各部分、每次运行一行的日志 |

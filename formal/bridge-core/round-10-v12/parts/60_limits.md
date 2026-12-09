### R10-6 局限、未做与操作记录

**仅有界（不得当闭合结论引用）**：D1 链、真实届长可变的不加前提配置——`D12_1b_ns_lt_e79_t63`（1 800 s，1.05 亿）与其 3 600 s 的重试（R10-7 的 `D12_1b_ns_lt_e79_t63x`）、`D12_1b_ns_lt_e789_t63`（按 PID 停止，3 549 万）、`D12_1b_e79_p777 / _p779`（前缀分情形，1.10 亿 / 按 PID 停止）、`D12_1b_e789_mono_t63`（带 Working 单调前提仍未完，9 922 万）；`D12_3b_spring_capto28_e79`（1.48 亿）；`D12_1c_d1cap_lag1_e9`（9 500 万）；`D12_9_stop_fn_t63`（1.44 亿）。全部无违例；各有穷尽的相邻配置（恒 7 天 / 恒 9 天；D2 链的 {7, 9} / {7, 8, 9}；带 Working 单调前提的 {7, 9}；`FN = {129}` 的叫停过近似）。量出的最大值在有界行里只是下界。

**局限**

- `CoreV12D1Auth` 仍是一片一条链、天步长；块头时间的“一个粒度”是一天。`LagX` 的前提是 D2 诚实（D3 第 12 项）；`StopOn` 是过近似，不是 `vo` 环本身。`Role = "D2"` 只建了 P-i / P-ii，没有 D2 的 `windowClosed`、多片否决。
- **真实届长 {7, 8, 9} 的 D1 链没有穷尽结果**（{7, 9} 只在“Working 单调”前提下穷尽，R10-4.1 (b)）；按届长前缀分情形不奏效（O10-7）。
- `NoDispPi` 是本轮的候选节点规则，**不是文稿**；它下面的结果只说明该规则的效果与代价，不构成对 v12 文稿的验证。
- `CoreV12BKey` 是新写的小模型：只跟踪 `T_act` 把钥、退出请求日与停证日各取少数几个值、时钟差是常量、解绑只按块头时间（未建块数一支）；R11-M4 的量出按说明 27 v12 的口径建，`Vault` 的待换库闸只体现在“`executeHot` 当刻才看两只钟”。附录建议把退出时钟接进 `CoreV12D1Auth` 的 `RegOut` 配置，没有照做。**本模块无第二人复核。**
- `CoreV12Grad / Pin / Latch` 的本轮新增部分与五个复核人变异开关同为缩小常量 / 抽象，无第二人复核；`InvZeroWeightCensored`、`InvPiiCosignAge`、`InvConflictStopOnce` 近于规则转写，靠负控说明判别力。
- `CoreV12VetoCap` 的 `lag6 / lag20 / xsel` 三条没有重跑（模块正文与第九轮逐字节相同；全范围 `C12_vo5_dev` 本轮穷尽，包含前两条的全部行为）。

**未做**

- C.1 第 1 项 (c) 的 `LagX = 3`、被俘获 D1 自己背离的那一条（`D12_1c_d1cap_lag3_e9`，按 `.skip` 推迟后未跑；`LagX = 1` 有界、紧一天的负控查出）；全时域（84 / 70 天）不加前提的 `D12_1b_ns_lt_e79 / _e789`、带前提的 `D12_1b_e789_mono`（70 天）与 `_mono_t56`；`C12o_cap5_all`（`vetoTab` 取 5 格的观察）。
- 为缩短轮末用时按 `.skip` 没有重放的次要配置（模块无相应 v12 改动或另有等价运行）：`Gr12cn_noseen_seg_t6`、`Gr12n_v10_forged_seg`、`Gr12c_base_t12`、`Gr12b_newshard`、`Gr12c_forged_t6_wglow`、`GB12_unbond43`（带冻结；不带冻结的 `GB12_unbond43_nofreeze` 已跑）、`GB12_exonerate`、`GB12o_timeonly_freeze`、`Q12v_two_exit / _two_money`、`Q12c_two_reglie / _two_forgepv / _two_backstop`。
- C.4：`D11_7b_dev_e79`、`D11_7_dev_e789`、`D11a_13_text_e79` 没有重跑（第九轮 1 200–1 800 s 未完；本轮同构的 {7, 9} 配置在不加前提时同样未完，见上）；`Gr11b_base` 14 窗、`Gr11c_forged_t7 … t9`、`Q11_two_*` 的扩大没有做；`C11o_*` 两条按附录不跑。
- C.2 第 15 项：ES-D4 尚无定稿口径，只按候选开关 `WgLow` 查了 `W_g` 下界、重放了 `gradHSeen` 毒化与按片近似（R10-4.15）；`gradHSeen` 的处置口径无从建模。
- C.3 全部（第 17–21 项）；C.5 第 52–57 项只原样重跑 `stats10.py`；C.6 里不在模型内的观察项。
- 联合复审 v12 未读（按任务要求保持独立）。

**操作记录**

- 全程只在源机器；任一时刻一个 JVM（`.lock`）；常规 8 线程、堆 6 GiB + 堆外 6 GiB；`〈源机器数据盘〉/niumeta-heavy-build.lock.owner` 为空且 1 分钟负载 < 12 时放宽到 16 线程（内存不变），每次放宽在 `results.log` 记 `NOTE relaxed run …`。单次上限 420–3 600 s。没有用 `pgrep -f / pkill -f`；只对 `.pids`（清单进程）与 `runs/<名称>/jvm.pid`（JVM）里记录的 PID 发过信号：按 PID 停止的运行两条（`D12_1b_ns_lt_e789_t63`、`D12_1b_e79_p779`），按 PID 结束的排队清单进程两个（`lists/14`、`lists/M2`，都在开跑前；改为直接启动、逐条取运行锁与主清单交替）；轮末核对 `.pids` 里的进程全部已退出、`runs/*/jvm.pid` 无残留。临时文件全在 `v12/runs/<名称>/`。
- **脚本事故一次**：`rg12.sh` 在 `lists/01` 运行期间被就地改了两次（加 `MCADD / CFGEXTRA`），正在执行的两个实例读到错位的脚本，丢了 `D12r_1_pgen_isolated`、`D12r_7b_dev_e7` 两行日志（运行本身完整，已由各自的 `tlc.log` 用 `log12.sh` 补记，行内注明）。此后凡在用的脚本只做“写新文件 + `mv`”的原子替换（`gen12.sh / rg12.sh / d1z.sh` 各一至两次，见 `NOTE`）。
- **`CoreV12D1Auth.tla` 中途重生成四次**（`mkd1v12.py`；旧文本留作 `CoreV12D1Auth.before_*.tla`）：`d2_final` 的回落支按 GBC-29 v14 (e3) 全文；`ESEQ` 由“定长序列”改为“前缀”；加候选常量 `NoDispPi`（两步）；加幽灵量 `agedR` 与 `InvRecoverReachHeld12`。每次只动各自开关下的分支；`V12 = {}` 的回归在最终模块上重跑（`D12f_*`，逐值相同）。运行目录里各有当次所用模块的副本。
- **清单订正**：`lists/03` 两条因重放模块里已有同名定义而解析失败，在 `lists/12` 重跑；`lists/04`、`lists/06` 里把 `InvBrakeGapBounded` 放进了没有 `PiUrg` 的配置（`D12_4_hold_* / D12_8_pii_then_piii`），运行停在该性质上，不作为这些配置的结论，改由 `lists/15 / 16 / 12` 的 `D12_4d_* / D12_8b_*` 给出；`lists/15` 的 `PHeld12`（前提“此刻未超龄”）被 P-i 执行重置，改为 `lists/16` 的 `InvRecoverReachHeld12`；`lists/13` 的前缀分情形作废（O10-7），余下各支按 `.skip` 不跑。
- `.skip` 机制：`gen12.sh / rg12.sh` 遇到名单里的运行名即记一行 `NOTE deferred` 并跳过，用来把耗时长、优先级低的运行挪到轮末（`lists/90`）。

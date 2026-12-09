## 第九轮（v11）：ES-D11-CORE v11 的 TLA+ 复验

> 任务：T4 形式化验证第九轮（W108 起跑、W108r 接手续做）· 2026-11-29 · 只写 `〈模型目录〉/v11/**` 与本 README 末尾的本节；未改设计稿、未改仓库、未派子代理；未读联合复审 v11（复审独立）。
> 对象：`〈内部文稿 es-d11-core-v11〉`（附录 C；§4.5.3 / §4.5.4 与说明 23–27；§4.6.6 §7.2 v11；§4.6.7；§4.10；§5.7 I-74…I-77），配套 `〈内部文稿 es-d3-v13〉`、`〈源机器数据盘〉/niumeta-seed-beacon-spec-v2.9.md`（只用到与 CORE v11 相接的口径）、`〈源机器数据盘〉/niumeta-guardian-recheck-design.md` §9.4（C.2 第 15 项各性质的定义）。
> 接手说明：首位代理建好 `CoreV11D1Auth / VetoCap / Grad / Pin` 四个模块与 `lists/00–04`，跑完 `lists/00` 与 `lists/01` 的前 21 条（至 01:43）后因额度中止、未留回报。W108r 自 `lists/01b` 起续跑（不重跑已完成的 21 条），补写 `CoreV11Latch / Dual / Adv / GrSet / GrBond / Quota` 六个模块与 `lists/06–13`，并写本节。
> 全部数字取自 `v11/results.log` 与 `v11/runs/<名称>/tlc.log`；反例在 `v11/traces/`；全部运行一览在 R9-7。前八轮各节原样保留。运行条件：**全程串行、任一时刻一个 JVM、8 线程、堆 6 GiB + 堆外 6 GiB**；C.1 单次上限 1 800 s，其余 420–1 500 s；等待一律 `tail --pid` 阻塞，没有 `pgrep / pkill`；操作记录见 R9-6。

### R9-0 结论

@@HEAD@@

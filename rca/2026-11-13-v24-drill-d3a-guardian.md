> 内部原始记录，台架 v24，2026-11-13。由 AI 模型（档位见正文）做只读分析，写于修复之前，所以文中的“未修复”“建议”反映的是当时的状态，后续结果见[故障档案](../INCIDENTS.zh-CN.md)。发布时只删去了内网地址、机器路径、主机编号和账号名，主机编号改为主机 A–D；另有少数尚未确认已修复的潜在问题段落已删去并注明。其余内容原样保留，包括当时的错误判断和更正。
> Internal original record, test bed v24, 2026-11-13. Read-only analysis by an AI model, written before the fix: "not fixed" and proposals reflect that moment. See the [incident archive](../INCIDENTS.md) for what happened next. Only internal addresses, paths, host numbers and account names were removed; a few passages on possible issues not yet confirmed fixed were removed and marked. Everything else is unchanged, including mistaken guesses and corrections.

# RCA：v24 演练 3a（S4 全量优雅重启）失败 —— g20 durable_head 停在 420

- 时间：2026-11-13T19:10Z 起；只读分析（未重启 / 未改动任何床进程）；源 〈构建树 v24-src〉 @6a931bb33
- 本目录另存 客机4 上 guardian-19/20/21.log 去色副本（采集时刻 19:10Z）

## 结论
g20 的故障与演练 3a 无关：它自创世起就在掉队，17:52Z（演练 1 开始前 17 分钟）已永久卡死在 420。
演练 3a 的判据（24 席逐席 durable_head 越过停机前 available 且 witness_gap=0）是第一个逐席检查守卫者的判据，所以到这里才暴露。
两层原因：
1. 触发（台架）：同机专家→守卫者 U2-L 被 ACL 拒（源地址变 〈内网地址〉），g20 是 客机4 上唯一一个 6 个同机专家全部被拒的守卫者。
2. 治本对象（代码，既有缺陷，非 v23/v24 回归）：守卫者落后链尖超过 512 高后，滞后补齐永远登记不上（内存聚合窗 512、淘汰最旧），无法自愈；重启也救不回。

## 1. 时间线（证据）
- 16:18:51Z 创世。16:23:06 g20 首个 `witness_gap first_missing=40 last_missing=41`；16:24:06 `durable_head liveness STALLED durable_head=39 lag_blocks=13`。
- 之后 lag 线性增长（samples/v24-t0NN/g-20.m）：16:29 dh=62/av=110；16:50 149/320；17:11 258/529；17:32 347/739；17:43 389/844；17:53 418/949；18:04 起 420 不动。
  其余 23 席同期 lag≈4。g20 到卡死前累计 72 次 witness_gap、101 次 ok_evidence_missing、77 次 STALLED。
- 17:51:56 起出现 `滞后补齐未完成 height=417.. err=D2 identity not registered after fill (root mismatch / incomplete)`；
  417–420 重试数次后成功，421 自 17:52:20 起从未成功（至 19:09 共 168 次）。此刻链尖≈934，421+512=933。
  17:54:24 最后一次缺口事件 `first_missing=421 last_missing=421`；此后 `witness_gap_repair_total{miss}` 144→537 单调涨、`repaired` 停在 103；`stamp_v2_total{signed}` 停在 15297（不再盖章）。
- 18:09–18:48 演练 1 / 2 期间各采样 g20 均 dh=420（drills-base / drill1-* / drill2-* / drill3a-pre）。
- 18:52:40 重启后：`重启回灌 … lo=1014 hi=1525 window=512`，`witness_gap first_missing=421 last_missing=1014`；缺口上报值 64（扫描上限），`deferred_no_certified_d1` 868 / miss 864；dh 仍 420。

## 2. 机制
### 2.1 硬卡死（代码）
- `mc-ledger-ultimate/src/cert_agg.rs:150` `max_tracked_heights: 512`；`:610` 登记新高度时容量满即删最旧高度。
- `client-guard/src/network/partition_d_ingest.rs:5216 lagging_fill_one`：取回 D2 → ingest → 以 `recorded_d2_patch_hash(s,h)`（读内存聚合窗）判成败（:5315）。
  落后 >512 时，补进去的旧高度就是窗内最旧项，链尖每 6 s 登记一个新高度就把它挤掉 ⇒ 恒 `not registered after fill`。
  486–517 一度成功、421–485 从不成功，与“淘汰最旧”一致（更旧的重试项先被挤掉）。
- 盖章门只沿连续已验 cert 前缀推进（`guardian_durable_head.rs` archived_certified_prefix），421 补不上 ⇒ durable_head 永停。
- 见证缺口修复（`witness_gap_repair.rs:86`）要求本机已提交该高度 D1，否则记 miss ⇒ 同样永停。见证镜像保留窗同为 512（`mirror_hub.rs:24`）。
- 该席 `prefix_base_state{missing}=1`、`prefix_base_height=0`（其余席 720），没有可跳过空洞的基。

### 2.2 为什么 g20 会落后（台架触发）
- 守卫者拒绝 `〈内网地址〉:<端口>`（U2-L ACL，allow_cidrs 不含 〈内网地址〉/16，正确行为）。停机前各席被拒的同机专家端口数：
  客机4：g19=4，g20=6，g21–g24=5；客机3：g13=5，g14=4，g15/g16=6，g17/g18=5；客机1/客机2 为 0–2。
- 专家侧：客机4 的 expert-14 只对 〈内网地址〉（g20）不可达（`witness_broadcast.rs:343 … missing=1 peers=〈内网地址〉:7444` 685 次；`gor.rs:678` 死目标冷却 100 次），对 g19/g21–g24 正常。
- 后果：凡是及时发布者只在 客机4 的高度，g20 的见证 / D1 / D2 全靠对端修复与滞后补齐；缺口高度约占 26%，每个约 25–30 s 才补上，非缺口高度推进不快于出块 ⇒ 净落后约 0.55 块 / 6 s，94 分钟后越过 512。
- NAT 来源（本次已读到规则，客机4 `nft list ruleset`）：
  `POSTROUTING ip saddr 〈内网地址〉 oifname "eth0" snat to 〈内网地址〉`（计数 631，不再增长）。守卫者地址由各席启动时 `niumeta-seat-bind-ip` 绑到 lo。
  推断：初次部署时专家先于守卫者地址上 lo 拨号，首包走 eth0 被 SNAT 并建立 conntrack；专家 QUIC 源端口固定、每 60 s 重试，条目不过期，之后即使走 lo 仍被改写源地址。
  佐证：本次 S4 重启按“先守卫者后专家”起，重启后 g19/g20/g21 的 ACL 拒绝为 0。未直接读 conntrack 表（客体无 conntrack 工具）。
- 未解释完全：g15/g16 同为 6/6 被拒却只有 46 次缺口、lag 4。g20 的缺口密度高出约 8 倍，推测是落后后的正反馈（越落后越多高度靠修复），未用 debug 日志证实。

## 3. 是否回归
- 不是 db44f24c7 / 6a931bb33 的回归：二者只改 `mc-consensus` 专家 RC-Sync（catchup.rs / message.rs），不触及守卫者 D 层与监督门。
- 特性 7 关账根未见牵连：g20 `close_anchor_installed` 与他席相同、conflict=0、replay_verified 与委员会链始终在链尖。
- v21 / v22 演练 3a 均 24/24 通过；当时也有同机 ACL 拒绝与 ok_evidence_missing（v22 g15–g18 约 80 次），但 lag 始终 4，没有任何席越过 512。v23 停在演练 2，无 3a 数据。
- 判定：512 窗外不可自愈是既有缺陷，v24 这次由台架启动顺序 / 拓扑首次触发到 g20 身上。

## 4. 演练判据
- 3a 要求 24/24 是对的（环成员须持全量账本；一席永久不盖章是真缺陷），不要放宽。
- 演练 1 / 2 没有逐席守卫者检查：演练 1 无守卫者判据；演练 2（S1）的耐久门输出 `== guardians (0 seats)`，守卫者检查为空集（M2_GUARDIANS_ON_〈源机器〉=0），也不调用 durable_past_prestop。
  drills-base 采样时 g20 已 dh=420 / gap=1 / lag≈680，验收抽取（ext24.sh 的 PAT）不含 durable_head / witness_gap。

## 5. 修复建议（不放宽 ACL、不降安全、不引入中心）
1. 代码（治本）：滞后补齐与缺口修复不得依赖随链尖滑动的 512 内存窗。窗外高度按同一套校验（cert 对已提交环验签、D1/D2 身份 == cert）直接落盘并推进连续前缀；或聚合窗淘汰时保护 [连续前缀+1, +N] 追赶带。须有“落后 >512 后追平”的回归测试。
2. 代码（次要）：缺口修复在本机无已提交 D1 时先取 D1（现直接记 miss）；落后期追赶速率不应低于出块速率。
3. 台架：守卫者地址在客体开机时一次性全部绑到 lo（先于任何席位进程），或初次部署固定先守卫者后专家。不要把 〈内网地址〉/16 加进 allow_cidrs。
4. 验收：基线与每个演练前后加逐席检查（durable_head lag ≤ 允许值、witness_gap_heights=0、repair miss 不增长）；修掉耐久门 `guardians (0 seats)` 的空检查。
5. 当前床：g20 不会自愈。恢复需要代码修复后重建，或对 g20 单席擦盘重入；本次未做任何操作。

## 6. 置信度
- 时间线、g20 先于演练已卡死：高。
- 512 窗致永久卡死：高（代码 + 421+512=933 的时刻吻合 + 重启日志 window=512）。
- 台架同机 ACL 拒绝是 g20 落后的触发：中高；conntrack 固化 SNAT 的具体机制：中（未读 conntrack 表）。
- g20 与 g15/g16 差异的完整解释：低—中。
- 非 v23/v24 回归：高。

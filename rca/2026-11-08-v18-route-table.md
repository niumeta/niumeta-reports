> 内部原始记录，台架 v18，2026-11-08。由 AI 模型（档位见正文）做只读分析，写于修复之前，所以文中的“未修复”“建议”反映的是当时的状态，后续结果见[故障档案](../INCIDENTS.zh-CN.md)。发布时只删去了内网地址、机器路径、主机编号和账号名，主机编号改为主机 A–D；另有少数尚未确认已修复的潜在问题段落已删去并注明。其余内容原样保留，包括当时的错误判断和更正。
> Internal original record, test bed v18, 2026-11-08. Read-only analysis by an AI model, written before the fix: "not fixed" and proposals reflect that moment. See the [incident archive](../INCIDENTS.md) for what happened next. Only internal addresses, paths, host numbers and account names were removed; a few passages on possible issues not yet confirmed fixed were removed and marked. Everything else is unchanged, including mistaken guesses and corrections.

# RCA：守卫者路况表缺失（Zone-aware fail-closed）— v18 台架，2026-11-07

现象：6 个守卫者每 30 s 一条 `zone_aware_l2_route.rs:201 路况表缺失或过期，fail-closed`（guardian-1 至 08:50Z 307 条），
同时 `landing_reject_bias.rs:131 Landing 候选 depth 全为 u32::MAX（无心跳 depth）`。

链路：守卫者 `on_l2_seeds_received`（l2_routing.rs）只在信标列出的 Expert 行带 `queue_depth`/`queue_depth_at_ms` 时写
`shard_queue_depths_beacon`；信标 `node_to_node_info` 的 `qd`/`qt` 取自该 Expert 最近一次注册/续租帧
（`L1Registration.queue_depth`，`BeaconClient::build_registration` ← `queue_depth_fn`）。

根因：client-expert `build_expert_beacon_client` 构造两个 BeaconClient——查询客户端 `client` 注入了 `with_queue_depth_fn`，
而真正发注册/心跳帧的 `heartbeat_client`（`register_and_start_heartbeat(30)`）**没有注入** ⇒ 所有 Expert 的注册帧
`queue_depth = None` ⇒ 信标行无深度 ⇒ 守卫者 per_shard_min 恒空 ⇒ 路况快照从不写入 ⇒ 全部 Zone-aware 读写选路返回空。

修复：heartbeat_client 同样注入 `with_queue_depth_fn`（同一 `Arc<RwLock<u64>>`）。只是路由提示（排序），不作信任判定；
不改已提交字节、不新增特性、不放宽 fail-closed。

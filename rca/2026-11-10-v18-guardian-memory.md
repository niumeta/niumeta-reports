> 内部原始记录，台架 v18，2026-11-10。由 AI 模型（档位见正文）做只读分析，写于修复之前，所以文中的“未修复”“建议”反映的是当时的状态，后续结果见[故障档案](../INCIDENTS.zh-CN.md)。发布时只删去了内网地址、机器路径、主机编号和账号名，主机编号改为主机 A–D；另有少数尚未确认已修复的潜在问题段落已删去并注明。其余内容原样保留，包括当时的错误判断和更正。
> Internal original record, test bed v18, 2026-11-10. Read-only analysis by an AI model, written before the fix: "not fixed" and proposals reflect that moment. See the [incident archive](../INCIDENTS.md) for what happened next. Only internal addresses, paths, host numbers and account names were removed; a few passages on possible issues not yet confirmed fixed were removed and marked. Everything else is unchanged, including mistaken guesses and corrections.

# 守卫者（client-guard）空载内存线性上涨根因（T4 Fable high，只读取证，2026-11-10）

台架 v18（运行中，取证时高度 ≈ 39 600）。证据目录 E = `〈证据目录〉/v18/`；本次新增 `E/guard-mem-rca/`（脚本 `scripts/`、中间输出 `*.out`、两次现场 `/proc` 快照 `live-20261109T234935Z-*` / `live-20261110T000417Z-*`）。时间序列取自既有 `E/samples/v18-t000..t379`（10 min 一刻，共 380 刻；守卫者在 t155 = 11-08 08:30Z 全体重启过一次，故分两段）。
标记：〔测〕实测 · 〔核〕读代码核实 · 〔推〕推断。未重启、未改配置、未 attach；未用 sudo。

## 0. 结论（先读这里）

1. **是混合体，不是单一泄漏**：重启后前 6–10 h 是**爬坡**（4096 高度窗的一批索引 + redb 页缓存回暖，活页到 ≈ 1.7–2.0 GB 后转平）；之后仍有**真实的按块线性增长**：`RssAnon−THP` 均值 **+9.0 MB/h**（≈ 15 KB/块）、mimalloc 活页 **+10.4 MB/h**；`VmRSS` **+14.0 MB/h**（≈ 336 MB/天·席，每台主机 6 席 ≈ 1.7–2.5 GB/天），多出的 ≈ 5 MB/h 是透明大页（THP）充胀与抖动，不是对象。
2. **不是专家那种「purge 关 ⇒ committed 高水位」**：守卫者 purge 是开着的（`purge_calls` ≈ 110 次/块、`purged` ≈ 115 MB/块），`VmRSS`（≈ 1.8–2.6 GB）< 活页 < `committed`（≈ 3.0–4.0 GB）。短时 RSS 起伏几乎全是 THP：两次现场快照相隔 15 min，g-8 RSS +197 MB / THP +288 MB，g-15 RSS −124 / THP −284 〔测，`glive.out`〕。
3. **已定位、代码坐实的无界结构（真泄漏）**：
   - **A.** `ConflictingCertObservationCache.inner`（`client-guard/src/storage/smt_self_heal_orchestrator.rs:48-81`）——**插入无删除**，每高度一份已采纳 cert 的克隆，≈ **3.0 KB/块**（≈ 1.8 MB/h，43 MB/天·席）。与 512 B / 1024 B 两个尺寸类的确定性增长（r² 0.97–1.00）逐项对上。
   - **B.** `SupervisionKvSnapshotStore`（`client-guard/src/storage_lifecycle/supervision_kv_snapshot.rs:32-34,129-139`）的 `sup/ok_agg/{shard}/{tick}`、`sup/ok_final/{shard}/{tick}` 两族键——**插入无删除，内存与盘同增，且跨重启保留**；连带 `SupervisionSanctionsHub.pruned_ok_ticks`（`network/supervision_sanctions.rs:35,499-501`）每 tick 一条永不删。≈ 0.75 KB/块堆内 + 0.69 KB/块盘上。现场盘上普查：g-8 的 `supervision_kv.redb` 内 `sup/ok_agg` **39 776** 个互异 tick、`sup/ok_final` 39 775 个（= 创世以来每块一条）。另：其恢复路径 `restore_ok_evidence_from_kv` 是**死代码**（见 §3.B）。
   - **C.** redb 页缓存**帽不生效**：守卫者每席开 ≈ 28 个 redb 库，全部走 `Database::create` 默认 **1 GiB/库**缓存（`mc-infra/mc-kv-store/src/redb_backend.rs:19`、`compat/db.rs:209`；`compat/config.rs` 的 `cache_capacity` 被忽略）。缓存页是 `Arc<[u8]>`（16 + 4096 B ⇒ 落 5120 B 类），实际上界 = 各库文件大小，而文件随高度单调增长（`replay_ledger` 1.62 KB/块、`supervision_kv` 0.64 KB/块）。5120 B 类实测 +5.8 KB/块（页粒度上界；按文件增速折算下界 3.3 KB/块）。
4. **有界但帽大、当前仍在爬坡**：`HOME_INDEX`（`bridge/stamp_view.rs:24`，帽 65 536 块 ≈ 4.5 天，≈ 0.25 KB/块，稳态 10–15 MB）。**条件性、台架未触发**：`header_packages`（`network/partition_d_ingest.rs:1221`）只在推送路径 `:7981-7988` 裁到 512，四条拉取插入点不裁；台架拉取全部 miss，故未增长。
5. **归因覆盖率**：A + B + C + HOME_INDEX ≈ 7.3–9.8 KB/块，占实测 15–17 KB/块的 **45–60 %**。未归因残余见 §6（3072 B 类 +0.9 KB/块、重载席 512/1024 类的超额、16 384 / 28 672 类）。**守卫者只导出 top-8 尺寸类，是残余无法定名的直接原因。**
6. 修复全部是进程内索引 / 缓存的保留策略与一处恢复路径修正：不改已提交字节、不改块有效性、不新增验签 / `ConsensusFeature`。风险：仅守卫者一项，最紧的主机（客机2，MemAvailable 43 GB，6 席合计 +73 MB/h）约 24 天耗尽；叠加 v18 专家尚未部署的修复（`df911cd27`）前的专家增长后以专家 RCA §6 的外推为准。**不影响本轮台架**。

## 1. 增长速率（逐席，〔测〕）

口径：`niumeta_guardian_proc_vm_rss_bytes`（= `/proc/<pid>/status` VmRSS，现场核对 g-8 一致）、`proc_rss_anon_minus_thp_bytes`、`mimalloc_page_bin_bytes_total`（活页 = 页数 × 页大小，是对象字节的**上界**）。窗 = 重启后 6.1 h → 39.2 h（t191 → t379，190 刻，高度 19 708 → 39 530），线性拟合，单位 MB 与 MB/h。`E/guard-mem-rca/gts2.out`。

| 席 | RSS 起→止 | RSS 斜率 (r²) | Anon−THP 斜率 | 活页斜率 | 席 | RSS 起→止 | RSS 斜率 (r²) | Anon−THP 斜率 | 活页斜率 |
|---|---|---|---|---|---|---|---|---|---|
| g-1 | 1634→2276 | +19.1 (0.79) | +9.2 | +8.4 | g-13 | 1679→2082 | +12.0 (0.58) | +11.7 | +8.7 |
| g-2 | 1855→2315 | +14.9 (0.72) | +12.1 | +13.3 | g-14 | 1451→1928 | +17.2 (0.66) | +9.4 | +10.8 |
| g-3 | 1450→2045 | +15.5 (0.64) | +12.6 | +9.8 | g-15 | 1303→1827 | +5.9 (0.20) | +4.4 | +4.9 |
| g-4 | 1441→2251 | +18.0 (0.74) | +10.0 | +9.1 | g-16 | 1502→2050 | +12.9 (0.62) | +11.1 | +11.0 |
| g-5 | 1693→2275 | +16.8 (0.72) | +7.7 | +12.7 | g-17 | 1335→1732 | +11.4 (0.65) | +7.6 | +12.8 |
| g-6 | 1345→2328 | +20.0 (0.72) | +11.7 | +12.3 | g-18 | 1370→1817 | +13.0 (0.58) | +8.6 | +9.0 |
| g-7 | 1291→1747 | +13.8 (0.79) | +9.4 | +13.3 | g-19 | 1500→2399 | +19.6 (0.70) | +12.0 | +9.9 |
| g-8 | 1135→1731 | +15.5 (0.83) | +9.5 | +15.3 | g-20 | 1331→1823 | +10.5 (0.47) | +5.6 | +6.2 |
| g-9 | 1646→1765 | +9.9 (0.51) | +3.7 | +6.6 | g-21 | 1331→1818 | +10.3 (0.51) | +8.7 | +13.9 |
| g-10 | 1134→1671 | +12.0 (0.74) | +8.1 | +10.5 | g-22 | 1380→2019 | +16.9 (0.64) | +14.5 | +10.5 |
| g-11 | 1198→1696 | +11.0 (0.68) | +3.9 | +8.3 | g-23 | 1530→2084 | +16.2 (0.71) | +8.8 | +13.4 |
| g-12 | 1285→1914 | +11.2 (0.66) | +4.4 | +8.4 | g-24 | 1695→1973 | +12.9 (0.62) | +11.1 | +11.1 |

均值：RSS +14.0、Anon−THP +9.0、活页 +10.4 MB/h；按主机 RSS 斜率合计 客机1 104 / 客机2 73 / 客机3 72 / 客机4 86 MB/h。重启前一段（创世起，6.1–26.9 h）RSS +10.6 ～ +29.7 MB/h，偏高是因为仍含爬坡。
现场 `/proc`（11-09 23:49:35Z 与 11-10 00:04:17Z，进程已运行 39.6 h）：24 席 VmRSS 合计 48.36 → 48.66 GB；单席 1.65–2.60 GB，VmHWM 1.95–2.80 GB，AnonHugePages 0.30–1.34 GB，线程 190–252、fd 45–49 恒定（无线程 / 句柄泄漏）。

## 2. 真泄漏还是高水位：三段判据〔测〕

全床中位数随高度（`gseries.out`，MB）：

| 高度 | RSS | Anon−THP | 活页 | committed | 512 类 | 1024 类 | 3072 类 | 5120 类 |
|---|---|---|---|---|---|---|---|---|
| 16 240（重启后 10 min）| 997 | 545 | 592 | 1647 | – | – | – | 33 |
| 20 549（+4.3k 块）| 1454 | 1084 | 1732 | 2812 | – | – | 53 | 165 |
| 24 952 | 1761 | 1189 | 2017 | 3013 | 56 | – | 58 | 208 |
| 30 615 | 1707 | 1257 | 2043 | 3152 | 66 | 62 | 62 | 218 |
| 35 020 | 1798 | 1330 | 2075 | 3275 | 67 | 66 | 66 | 240 |
| 39 425 | 2011 | 1372 | 2224 | 3315 | 71 | 75 | 69 | 274 |

- **爬坡段（重启后 ≈ 4 096 块 / 6.8 h）**：活页 0.6 → 1.7 GB。来源是帽 = 4096 高度的一批索引（守卫者 HDC 索引 `hdc_chain_index.rs:35-52`，每块 24 条承诺 ⇒ ≈ 98 k 条，3072 类基座 ≈ 50 MB；`ring_v2_view` `groups` / `digests`、`committee_authority.admitted`、`committee_anchors`、L3 `ack_seen` 等，均已核实有帽）与 redb 缓存回暖。**不是泄漏**。
- **线性段**：512 / 1024 / 3072 三类对高度的拟合 r² = 0.97–1.00（逐席，`gbins2-bins.out`），分段斜率在 20.5k–39.6k 四个窗内稳定（`gkink.out`：3072 类 966 / 895 / 920 / 897 B/块）⇒ 确定性按块保留，不是碎片。重启会把 512 / 1024 类清回基座（重启前 16.2k 时 66 / 60 MB，重启后要到 25k–30k 才重回 56 / 61 MB）⇒ 主体是**纯内存、重启即丢**的结构，与 A 吻合；5120 类重启后立即回到 130+ MB ⇒ 来自盘，与 C 吻合。
- **分配器 / THP 段**：大尺寸类（≥ 98 KB）的「占用」是页粒度假象——每个接触过该类的线程堆各占一张 4 MiB 页（床上 ≈ 20–50 张），块数不可由此反推；purge 抖动来自每次 U2 发送新建的 QUIC 端点（`quic_client_endpoint_created_total{path="per_call"}` 1.0 M ≈ **43 个/块**，每个 ≈ 2.9 MiB 接收缓冲 ⇒ 43 × 2.9 ≈ 125 MB/块，与 `purged` 115 MB/块吻合）。这是抖动放大器，不是泄漏。

## 3. 定位到的结构（文件:行 + 分类）

### A. `ConflictingCertObservationCache` —— 插入无删除〔核 + 测〕
- 定义 `client-guard/src/storage/smt_self_heal_orchestrator.rs:48-52`：`RwLock<HashMap<(ShardId, u64), Vec<StorageAvailabilityCert>>>`。整个类型只有 `observe`（`:60-81`）与 `certs_at`（`:83-89`）两个方法，**无任何 remove / retain / 帽**。
- 写入：`network/ledger_cert_aggregator.rs:1091,1099,2549,2553,2561,3987,3998,4025`——每个 `Adopted` / `Replaced` / `IdentityConflict` / `PendingObjects` 分支都 `observe(&cert)`；正常运行每高度采纳一次（`cert_assembly_total{ok}` ≈ 1.0/块）。同 `d1_meta_hash` 就地覆盖，故每高度 1 份。
- 单份体积（`mc-ledger-ultimate-types/src/cert.rs:24-44`；盘上 `certs/{h}.cert` 1665 B ⇒ 15 个 ack）：`ack_guardian_ids` 15 × 32 = 480 B ⇒ **512 类 1 个**；`ack_endorsements` 15 × 64 = 960 B ⇒ **1024 类 1 个**；外层 `Vec` 首次 push 容量 4 × 288 B = 1152 B ⇒ 1280 类 1 个；`group_acks` 48 B；HashMap 桶 ≈ 57 B。合计 ≈ **3.0 KB/高度**。
- 与实测：轻载席 1024 类斜率 0.85–1.30 KB/块 ≈ 每块 1 个 ✓；512 类 0.95–1.24 KB/块 ≈ 每块 2 个（本结构给 1 个，另 1 个未定名，见 §6）。
- 读方只有 `MergingCertEvidenceSource::candidate_certs`（`:171-190`）：先取盘上 `certs/{h}.cert`，再并入缓存里**与盘上不同**的 cert。已采纳 cert 本就在盘上（全量保存，永不删）⇒ 缓存里与盘同一份的条目是纯冗余。

### B. 监督 Ok 证据 KV 与 `pruned_ok_ticks` —— 插入无删除（内存 + 盘，跨重启）〔核 + 测〕
- `SupervisionKvSnapshotStore`（`storage_lifecycle/supervision_kv_snapshot.rs:32-34`）：`inner: BTreeMap<String, Vec<u8>>`、`provenance: BTreeMap<String, _>`，`put`（`:129-139`）同时写 sled 树与两张表；类型**没有删除接口**；`open`（`:59-82`）启动时把整棵树读回内存。
- 写入方 `SupervisionSanctionsHub::persist_ok_evidence_kv`（`network/supervision_sanctions.rs:402-425`）每个监督 tick 写两键（聚合 SCALE ≈ 306 B + 落定 6 B）；`prune_below_supervised_tick`（`:495-514`）只剪内存三表，**不删 KV**，并把每个被剪 tick 记入 `pruned_ok_ticks`（`:35`，无删除）。
- 体量：每 tick ≈ 750 B 堆内（两表叶节点 + 键串 + 值）+ 盘上 692 B（g-8：27.5 MB / 39 776 tick）。h = 39.6k 时已 ≈ 30 MB 堆内 + 27.5 MB 文件（进而进 C 的缓存）。
- **连带缺陷（功能）**：`restore_ok_evidence_from_kv`（`:428-473`）经 `export_replay_snapshot()` 取数，而后者只导出 `mc_config::SUPERVISION_KV_REPLAY_KEYS` 白名单（全是 `wa/…`，`mc-config/src/supervision_kv_replay.rs:36-43`）⇒ `sup/ok_agg/` 永远取不到 ⇒ ADR-SUP-38 S3 的重启恢复从未生效。即这两族键**只写、不读、不删**。

### C. redb 页缓存 —— 缓存帽不生效〔核 + 测〕
- redb 2.6.3 `tree_store/page_store/cached_file.rs:314-369`：读缓存按 `max_read_cache_bytes` 淘汰，缺省 `Builder::new()` = 1 GiB（`db.rs:1140`）；全仓只有 `Database::create`，无 `set_cache_size`。
- 现场每席 redb 文件合计 186–195 MB（`glive.out`；`replay_ledger/shard-0.redb` 114 MB、`supervision_kv.redb` 27.5–36.5 MB、其余 25 个库多为 1.6 MB 空库）；× 5120/4096 = 233–244 MB，与 5120 类中位 274 MB 同量级（差额含写缓冲与同尺寸的其它对象）。创世段末（h = 16.1k）文件合计 ≈ 134 MB ⇒ 167 MB，对实测 175 MB。
- 文件为何只增不减：`LedgerKv` 无删除语义，逻辑删除写空值，空值键物理保留（v18 专家 RCA §4.1 已述，守卫者 `replay_ledger_kv.rs:113-118` 同）；`sroot/{h}` 每高度一条永不剪；加上 B。

### D. 已核实有界（排除项，摘要）
`hdc_chain_index`（每块 `prune`，窗 max(4096, HDC 持有窗)）；`partition_d_storage` 的 `acks` / `archived` / `pending_d1_d2`（指标稳定在 ≈ 1000 / ≈ 510 / < 10）；`header_packages` 推送路径 512；`committee_anchors` 4096；L3 `LedgerCertAggregator`（`cert_agg.rs`，各表有帽）；`GuardianReplayLedgerKv.dirty`（落盘即清）；`KvAccountLedger.leaf_hash_index` / SMT（删账户真删叶）；RPC `NonceCache`（键数与窗口双帽）；`GC unlink_gated` 只拦文件删除，不影响任何内存修剪。`/metrics` 行数 2 739 → 2 786，无标签基数泄漏。两名搜索子代理的完整「有界清单」未逐条复核，仅作排除线索。

## 4. 复现测试（先红后绿；建议写法，未提交代码）

```rust
// client-guard/src/storage/smt_self_heal_orchestrator.rs tests（A；修复前 len == 20_000）
#[test]
fn conflict_cert_cache_is_bounded_and_keeps_real_conflicts() {
    let cache = ConflictingCertObservationCache::new();
    cache.observe(&make_cert(Hash([0x11; 32]), 16, 7));            // 同高互斥两份 = 真证据
    cache.observe(&make_cert(Hash([0x22; 32]), 16, 7));
    for h in 1..=20_000u64 {
        cache.observe(&make_cert(Hash([0x11; 32]), 16, h));        // 每高度一份已采纳 cert
        cache.prune_below(0, conflict_evidence_floor(h));          // 修复新增（L3 给下限）
    }
    assert!(cache.tracked_heights() <= CONFLICT_EVIDENCE_KEEP_BELOW_CONTIGUOUS as usize + CONFLICT_EVIDENCE_PINNED_CAP);
    assert_eq!(cache.certs_at(0, 7).len(), 2, "互斥证据不得被窗口剪掉");
}
// client-guard/src/network/supervision_sanctions.rs tests（B）
#[test]
fn ok_evidence_kv_and_pruned_ticks_are_bounded() {           // 修复前：键数 == 2N、pruned == N − W
    let (hub, store) = hub_with_memory_kv();
    for t in 1..=20_000u64 { hub.import_ok_evidence(0, t, agg(t), fin(t)); hub.prune_below_supervised_tick(0, t.saturating_sub(4096)); }
    assert!(store.count_prefix("sup/") <= 2 * 4097);
    assert!(hub.pruned_tick_marks() <= 4097);
}
#[test]
fn ok_evidence_survives_restart_within_window() {            // 修复前恒红：恢复路径读不到 sup/ 键
    let dir = tempfile::tempdir().unwrap();
    { let (hub, _) = hub_with_kv_at(dir.path()); hub.import_ok_evidence(0, 42, agg(42), fin(42)); }
    let (hub, _) = hub_with_kv_at(dir.path()); hub.restore_ok_evidence_from_kv();
    assert!(hub.export_ok_evidence(0, 42).is_some());
}
// mc-infra/mc-kv-store tests（C）：Config::cache_capacity(8 MiB) 与缺省值必须落到 redb Builder（暴露只读访问器断言）；
// 另加：缺省缓存帽 × 守卫者打开的库数 ≤ 进程预算 的编译期 / 启动期断言。
```
台架验收：v19 补全尺寸类导出与三个长度 gauge（§5.4）后，重启后 ≥ 12 h 的窗内 `RssAnon−THP` 斜率应由 ≈ 9 降到 ≤ 4 MB/h，512 / 1024 类转平。

## 5. 修复规格（函数级；L4 只装配，判定在 L3；不降安全）

### 5.1 A：冲突 cert 观测簿保留窗
- **L3**（`mc-ledger-ultimate/src/smt_self_heal.rs`，与 §5.4 判定表同处）新增纯函数与常量：`CONFLICT_EVIDENCE_KEEP_BELOW_CONTIGUOUS`（取与 `CLOSE_ANCHOR_KEEP_BELOW_CONTIGUOUS` = 1024 同值并 `const _: () = assert!` 钉住 ≥ 自愈探测回看跨度）、`conflict_evidence_floor(contiguous_cert_height) -> u64`、`conflict_evidence_is_redundant(observed, adopted_on_disk) -> bool`（同 `d1_meta_hash ∧ cert_hash` ⇒ 冗余）、`CONFLICT_EVIDENCE_PINNED_CAP`（互斥条目的硬帽）。
- **L4**（`smt_self_heal_orchestrator.rs`）`ConflictingCertObservationCache` 改 `BTreeMap<(ShardId,u64), Vec<_>>`，新增 `prune_below(shard, floor)` 与 `tracked_heights()`：下限以下**只删单份条目**；同高 ≥ 2 份互斥（真 NetworkFork 证据）的条目**不随窗口删**，仅在 0xCC 提交成功回执后或超过硬帽（淘汰最低高度并计数告警）时移除。调用点：`ledger_cert_aggregator.rs:2781 close_book_prune()` 同处（已有 `contiguous_cert_height()`）。
- 安全论证：已采纳 cert 永久在盘（全量保存，`certs/{h}.cert`），`candidate_certs` 先读盘；被剪的只是与盘重复的副本。未采纳的异 `d1` cert（`IdentityConflict` / `PendingObjects`）在窗内保留、成对互斥者钉住 ⇒ 分叉取证能力不降。

### 5.2 B：监督 Ok 证据 KV
- `SupervisionKvSnapshotStore` 增 `remove(&str)`、`scan_prefix(&str) -> Vec<(String, Vec<u8>)>`、`count_prefix`（纯存储适配，无判定）。
- `SupervisionSanctionsHub::prune_below_supervised_tick`：对被剪的 `(shard, tick)` 同步 `remove("sup/ok_agg/…")` / `remove("sup/ok_final/…")`。保留下限沿用调用方已算好的既有 L3 下限 `mc_supervision::rest_poll::guardian_evidence_keep_floor`（`rest_poll.rs:950`；L4 `supervision_coordinator.rs:716-721 pin_supervision_evidence` 每 tick 传入 `min_keep`，含 `SUPERVISION_OK_EVIDENCE_ARCHIVE_TICKS` = 4096 且不越过本席最低 pending），**不新造数值**——盖章门仍需要的证据一律不删。
- `restore_ok_evidence_from_kv` 改用 `scan_prefix("sup/ok_agg/")` / `("sup/ok_final/")`（不得把 `sup/*` 加进 `SUPERVISION_KV_REPLAY_KEYS`——那是 Flash Sync / restore 白名单 SSoT，另有语义）；启动恢复后立刻按下限剪一次，清掉历史 ≈ 8 万键。
- `pruned_ok_ticks` 改为「每片水位 `pruned_below[shard]` + 最近 4096 个被剪 tick 的集合（`pop_first`）」。`ever_held_ok_evidence` 对水位以下一律答「曾持有」⇒ 水位以下从未持有的 tick 由 404 变 410。**这是对外可见的语义微调，须负责人确认**；若不接受，则只加帽 4096、水位以下答 404。

### 5.3 C：redb 缓存帽
- `mc-kv-store`：`compat/db.rs:209`、`redb_backend.rs:19`、`RedbTree::open_standalone_deferred_durability` 改用 `redb::Builder::new().set_cache_size(n).create(path)`；`Config::cache_capacity` 真正生效（`tip_body_store.rs:62`、`persist_store.rs:47`、`storage_purgatory.rs:133`、`service/build.rs:220` 已有的设置随之生效）；缺省由 1 GiB 降为小值（建议 sled-compat 库 16 MiB、`replay_ledger` 128 MiB，数值由实现评审按读放大实测定），进程级总帽启动期打印。纯缓存，命中率下降只影响读延迟，不影响任何判定。
- 治本的另一半（文件只增不减）沿用专家 RCA §8.2 配套项：`LedgerKv` 增 `kv_delete` 真删空值键、`sroot/` 按既有保留窗剪。属 L3 `mc-ledger`，守卫者与专家同受益，另案排期。

### 5.4 观测补齐（先做，否则残余定不了名）
- `runtime_adapter/mimalloc_stats.rs`：`PAGE_BIN_TOP_N` 8 → 全量（≤ 74 个 bin，按 `block_size` 标签，同专家口径）。
- 新 gauge（L4 只搬运 L3 / 适配器的 `len()`）：`conflict_cert_cache_heights`、`supervision_kv_entries{prefix}`、`sanctions_pruned_ok_ticks`、`header_packages_len`、`hdc_index_entries`（`hdc_chain_index.rs:374 total_entries()` 现无指标）、`bridge_home_index_len`。

### 5.5 顺带（非本次主因）
- `header_packages`：五个插入点统一经一个「插入并裁到 512」的私有函数（`partition_d_ingest.rs:2374,2717,6777,8527,7984`）。
- 每次 U2 发送新建 QUIC 端点（`network/u2_tx_transport.rs`，43 个/块）改为复用共享端点——消除 115 MB/块的 purge 抖动与 THP 充胀的主要来源；涉及连接复用与对端身份绑定，按通讯规范评审后另案。

## 6. 置信度与未决项

- **高**：A（代码无删除路径 + 512 / 1024 类尺寸与每块个数吻合 + 重启清零行为吻合）；B（代码 + 盘上 39 776 tick 普查）；C 的机制（redb 源码 + 无 `set_cache_size`）；「不是 committed 高水位」（purge 计数、RSS < 活页）。
- **中**：C 的量（5120 类是页粒度上界，且该类曾三次全床同步回落 ≈ 50 MB，原因未明）；总归因 45–60 %。
- **未决**：① 3072 类 HDC 基座之上的 +0.9 KB/块（16 席 ≈ 0.26 个/块，另 8 席 ≈ 0.45 个/块）未定名。② 512 类每块第二个对象、以及 客机1 六席与 g-14 / 19 / 22 / 23 在 512 / 1024 类上高出的 1–2 个/块未定名（与任何已导出计数器的跨席相关 ≤ 0.9，且最高者是偶发量）。③ 存在一类大小**恰为 16 B × 链高**的大对象（尺寸类随高度逐级迁移：h = 5.9k 在 98 304 类、20.5k 在 327 680 类、33.1k 越过 524 288 类后落出页箱统计；重启后立即恢复 ⇒ 源自盘上每高度一条的数据），在多个线程上反复分配；它本身只占几百 KB，但是 O(h) 的每次操作成本，源头未找到（`Vec<(u8,u64)>` / `Vec<(u64,u64)>` 候选已排查 `ring_v2_view`、`stamp_view`、`mirror_hub`、`partition_d` 目录扫描，均非）。④ 两名子代理报的四个条件性增长项：其中 `runtime_adapter/adapter.rs:75` `account_cache` 已于 c6b4bb3582 改为有界；其余三项〔此处删去一段尚未确认已修复的潜在问题描述，确认修复后补发〕。⑤ 第四次床「客机2 约 6 G/天」的历史斜率高于本次（客机2 ≈ 1.75 GB/天），当时版本与负载不同，未回溯。
- 做法上的限制：没有读进程堆（不 attach、不读 `/proc/<pid>/mem`，堆内有密钥材料）；因此尺寸类 ↔ 结构的对应，除 A / B / C 有独立证据外，其余是推断。5.4 落地后一次 12 h 复测即可收口 ①②③。

## 7. 子代理与模型

主分析：T4（Fable high）。搜索子代理 2 个：Explore，`sonnet` / `medium`——`client-guard/src/network/**` 与其余子目录的长生命周期集合扫描；其结论中经本会话读码复核后采纳的只有 A、`header_packages`、`pruned_ok_ticks`、`HOME_INDEX` 与 §3.D 所列排除项。B、C、三段判据、16 B × h 现象与全部量化由主分析完成。

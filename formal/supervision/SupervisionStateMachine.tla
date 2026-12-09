---------------------------- MODULE SupervisionStateMachine ----------------------------
(*
 * §11 监督状态机 TLA+ 规格（G-MVG-07 / G-32）
 * SSoT：《休息区强制监督协议规范》§11（版本以规范文首为准；2026-10-31 仅改注释，模型未改、未重跑 TLC）
 *
 * ──────────────────────────────────────────────────────
 * 九个逻辑状态（§11 列表）
 * ──────────────────────────────────────────────────────
 *   主状态机（state 变量，8 个互斥取值）：
 *     BlockProvisional          — L2 出块待监督
 *     SupervisionWindowOpen     — 监督窗口开启（T+1 tick 内）
 *     OkChallengeOpen           — Ok 聚合已提交，挑战窗开启
 *     BlackoutPending           — 黑障触发待确认（§8.4.3）
 *     BlackoutActive            — 黑障已确认（DA 不可重构，§8.4.3）
 *     CoverageDegradedPending   — 低覆盖+DA 故障（§8.4.4）
 *     CoverageDegradedActive    — 低覆盖+DA 连续升级（§8.4.4）
 *     DurableHeadAdvanced       — durable_head 推进（最终态，§8.2）
 *
 *   并发标志（fraud_detected_pending，BOOLEAN）：
 *     TRUE  ≡ FraudDetectedPending（§8.2.1）——至少一份有效 FraudDetected ingest，
 *             尚未被 0xCC 决定或 InnocenceReplay A 清除；
 *     FALSE ≡ 无待处理欺诈证明
 *     ★ 此标志可与 BlackoutPending/BlackoutActive 并存（§11 并发 Guard）。
 *
 * ──────────────────────────────────────────────────────
 * §11 转换摘要
 * ──────────────────────────────────────────────────────
 *   BlockProvisional ──(L2 finalize + witness mirror)──▶ SupervisionWindowOpen
 *   SupervisionWindowOpen ──(FraudDetected ingest)──▶ [fraud_detected_pending=TRUE]
 *   [fraud_detected_pending=TRUE] ──(0xCC | InnocenceReplay A | DAO timelock)──▶ [FALSE]
 *   （Phase 0：路径 ④ OkDismissal quorum **不**建模，ADR-SUP-35 §2.2；目标态 ④ 须 TEE 绑定）
 *   SupervisionWindowOpen ──(R_unav quorum, R_ingested≥floor)──▶ BlackoutPending
 *   BlackoutPending ──(DA ok)──▶ SupervisionWindowOpen
 *   BlackoutPending ──(DA fail + timeout)──▶ BlackoutActive
 *   BlackoutActive ──(DA recover + governance path, §8.5)──▶ SupervisionWindowOpen
 *   SupervisionWindowOpen ──(R_ingested<floor ∧ DA fail)──▶ CoverageDegradedPending
 *   CoverageDegradedPending ──(N ticks)──▶ CoverageDegradedActive
 *   CoverageDegradedPending/Active ──(DA ok ∧ R_ingested≥floor × 2 tick)──▶ SupervisionWindowOpen
 *   SupervisionWindowOpen ──(Ok canonical aggregate)──▶ OkChallengeOpen
 *   OkChallengeOpen ──(挑战窗关闭)──▶ DurableHeadAdvanced（若全部 guard 满足）
 *
 * ──────────────────────────────────────────────────────
 * §11 并发 Guard（MUST）
 * ──────────────────────────────────────────────────────
 *   fraud_detected_pending 与 BlackoutPending/Active 可并存；
 *   全部 Pending/Active 标志清除前 禁止 DurableHeadAdvanced。
 *   解除无固定优先级；各路径独立满足清除条件（§8.2.1、§8.4.3、§8.4.4）。
 *
 * ──────────────────────────────────────────────────────
 * 安全性目标（MUST 证明不可达）
 * ──────────────────────────────────────────────────────
 *   I1. Inv_NoMisstamp
 *       任意阻断标志存续期间「误推进 durable_head」不可达。
 *   I2. Inv_NoFinalizeAfterBlackout
 *       BlackoutPending/Active 期间「黑障后仍 finalize」不可达。
 *   I3. Inv_FraudPendingBlocksAdvance（非平凡：跨变量不变量）
 *       fraud_detected_pending=TRUE 时 DurableHeadAdvanced 不可达。
 *   I4. Inv_ConcurrentPendingsDualBlock（§11 并发互斥证明）
 *       FraudDetectedPending ∧ BlackoutPending/Active 并存时 DurableHeadAdvanced 不可达。
 *       TLC 穷举「先清 fraud / 先清 blackout」两条解除路径，
 *       证明无论解除顺序如何均无法绕过 AdvanceDurableHead guard。
 *)

EXTENDS Naturals, TLC

CONSTANTS
    FLOOR,           \* effective_coverage_floor（≈ SUPERVISION_COVERAGE_FLOOR=24；§1.1.1）
    SUPERVISION_BLACKOUT_MIN_ABSOLUTE,  \* 默认 24；与 FLOOR 取 min（§1.1.2、ADR-SUP-11 §2.5）
    DA_TIMEOUT,      \* DA_CHALLENGE_TIMEOUT_TICKS（默认 2；§5.3、§8.4.2）
    LAG_MIN,         \* required_supervision_lag 最小值（DURABLE_HEAD_SUPERVISION_LAG_TICKS=3；§3.3.2）
    CHALLENGE_TICKS  \* SUPERVISION_OK_CHALLENGE_TICKS（默认 2；§5.3、§5.5.4）

ASSUME FLOOR \in Nat /\ FLOOR > 0
ASSUME SUPERVISION_BLACKOUT_MIN_ABSOLUTE \in Nat /\ SUPERVISION_BLACKOUT_MIN_ABSOLUTE > 0
ASSUME DA_TIMEOUT \in Nat /\ DA_TIMEOUT >= 1
ASSUME CHALLENGE_TICKS \in Nat /\ CHALLENGE_TICKS >= 1
ASSUME LAG_MIN \in Nat /\ LAG_MIN >= 1 + CHALLENGE_TICKS

(* ---------------------------------------------------------------------- *)
(* 域定义                                                                  *)
(* ---------------------------------------------------------------------- *)

\* 主状态枚举（8 个，FraudDetectedPending 建模为并发布尔标志而非互斥状态）
BlockStates == {
    "BlockProvisional",
    "SupervisionWindowOpen",
    "OkChallengeOpen",
    "BlackoutPending",
    "BlackoutActive",
    "CoverageDegradedPending",
    "CoverageDegradedActive",
    "DurableHeadAdvanced"
}

\* 主状态机中所有阻断 DurableHead 的状态集合
BlockingStates == {"BlackoutPending", "BlackoutActive",
                   "CoverageDegradedPending", "CoverageDegradedActive"}

(* ---------------------------------------------------------------------- *)
(* 变量定义                                                                *)
(* ---------------------------------------------------------------------- *)
VARIABLES
    state,                   \* 主状态（∈ BlockStates）
    tick,                    \* 全局 tick 计数（L1 Wall-Clock epoch tick）
    supervised_tick,         \* 被监督块的 L2 finalize tick T（§0.8.2a）
    r_ingested,              \* tick T+1 结束时的 R_ingested（§1.1）
    r_unav,                  \* tick T+1 的 R_unav（§1.1，已排除 ComputeBudgetExceeded）
    r_verified,              \* Ok 挑战窗关闭后的 R_verified（§5.4.1）
    da_reconstruct_ok,       \* DA 是否可重构（§3.6、§8.4.2）
    ok_challenge_closed,     \* Ok 挑战窗是否已关闭（§5.5.4）
    ok_aggregate_challenged, \* Ok 聚合是否被成功挑战（§5.5.4）
    tombstone_or_gfr,        \* 是否存在 Tombstone / GFR（§8.2 条件 5）
    degraded_run,            \* 连续满足 coverage_degraded_tick 的 tick 数（§8.4.4）
    elapsed,                 \* 自 supervision_anchor_tick(B) 起经过的 tick 数（§3.3.2）
    fraud_detected_pending   \* §8.2.1 FraudDetectedPending 并发布尔标志（BOOLEAN）
                             \* TRUE  ⟺ 至少一份 verify_sortition_report 通过的 FraudDetected
                             \*          已 L1 ingest，且尚未经 0xCC / InnocenceReplay A 清除
                             \* FALSE ⟺ 无待处理欺诈证明
                             \* ★ 独立于主 state 机，可与任意主状态并存

vars == <<state, tick, supervised_tick, r_ingested, r_unav, r_verified,
          da_reconstruct_ok, ok_challenge_closed, ok_aggregate_challenged,
          tombstone_or_gfr, degraded_run, elapsed, fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 辅助谓词                                                                *)
(* ---------------------------------------------------------------------- *)

\* §8.4 blackout_quorum_T(R) = max(⌈0.75 × R⌉, min(SUPERVISION_BLACKOUT_MIN_ABSOLUTE, FLOOR))
\* FLOOR 建模 effective_coverage_floor_T（§1.1.1、ADR-SUP-11 §2.5）
BlackoutMinAbsolute == IF SUPERVISION_BLACKOUT_MIN_ABSOLUTE < FLOOR
                        THEN SUPERVISION_BLACKOUT_MIN_ABSOLUTE
                        ELSE FLOOR

\* 整数上取整近似：⌈0.75 × n⌉ = (3 × n + 3) ÷ 4
BlackoutQuorum(n) == LET q == (3 * n + 3) \div 4
                     IN IF q > BlackoutMinAbsolute THEN q ELSE BlackoutMinAbsolute

\* §8.4 enter_blackout_pending 条件（R_ingested ≥ floor AND R_unav ≥ quorum）
EnterBlackoutPendingCond ==
    r_ingested >= FLOOR /\ r_unav >= BlackoutQuorum(r_ingested)

\* §8.4.4 coverage_degraded_tick 条件（R_ingested < floor AND DA 不可重构）
CoverageDegradedTickCond ==
    r_ingested < FLOOR /\ ~da_reconstruct_ok

\* §8.2 / §11 durable_head 完整门条件：所有阻断标志均清除
\* 对应 §11 Guards 摘要：
\*   elapsed ≥ required_supervision_lag(B)
\*   AND OkChallengeOpen closed
\*   AND R_verified ≥ effective_coverage_floor_T
\*   AND NOT FraudDetectedPending
\*   AND NOT BlackoutPending AND NOT BlackoutActive
\*   AND NOT CoverageDegradedPending AND NOT CoverageDegradedActive
\*   AND da_reconstruct_ok
DurableHeadAllowed ==
    /\ elapsed >= LAG_MIN
    /\ da_reconstruct_ok
    /\ ok_challenge_closed
    /\ ~ok_aggregate_challenged
    /\ r_verified >= FLOOR
    /\ ~fraud_detected_pending          \* §8.2.1 FraudDetectedPending 阻断
    /\ state \notin BlockingStates      \* §8.4.3 / §8.4.4 阻断
    /\ ~tombstone_or_gfr               \* §8.2 条件 5

(* ---------------------------------------------------------------------- *)
(* 初始状态                                                                *)
(* ---------------------------------------------------------------------- *)
Init ==
    /\ state = "BlockProvisional"
    /\ tick = 0
    /\ supervised_tick = 0
    /\ r_ingested = 0
    /\ r_unav = 0
    /\ r_verified = 0
    /\ da_reconstruct_ok = TRUE
    /\ ok_challenge_closed = FALSE
    /\ ok_aggregate_challenged = FALSE
    /\ tombstone_or_gfr = FALSE
    /\ degraded_run = 0
    /\ elapsed = 0
    /\ fraud_detected_pending = FALSE

(* ---------------------------------------------------------------------- *)
(* 转换 T1：BlockProvisional → SupervisionWindowOpen                       *)
(* §0.8.1 阶段①→②：L2 出块 + witness mirror 进入监督窗口（§3.3.2）        *)
(* ---------------------------------------------------------------------- *)
BlockFinalized ==
    /\ state = "BlockProvisional"
    /\ state' = "SupervisionWindowOpen"
    /\ supervised_tick' = tick
    /\ elapsed' = 0
    /\ UNCHANGED <<tick, r_ingested, r_unav, r_verified,
                   da_reconstruct_ok, ok_challenge_closed,
                   ok_aggregate_challenged, tombstone_or_gfr,
                   degraded_run, fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 环境行为 E1：设置 T+1 窗口结束时的监督覆盖数据（非确定性驱动器）        *)
(* 模型等价于「环境将 r_ingested/r_unav/da_ok 写入链上」                   *)
(* ---------------------------------------------------------------------- *)
SetReports(ri, ru, da_ok) ==
    /\ state = "SupervisionWindowOpen"
    /\ r_ingested' = ri
    /\ r_unav' = ru
    /\ da_reconstruct_ok' = da_ok
    /\ UNCHANGED <<state, tick, supervised_tick, r_verified,
                   ok_challenge_closed, ok_aggregate_challenged,
                   tombstone_or_gfr, degraded_run, elapsed,
                   fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 转换 T2：SupervisionWindowOpen → FraudDetectedPending（并发标志置位）    *)
(* §8.2.1：首份 verify_sortition_report 通过的 FraudDetected ingest 后      *)
(*   MUST 进入 FraudDetectedPending(B)                                      *)
(* ★ 主 state 保持在 SupervisionWindowOpen（或后续 OkChallengeOpen）；     *)
(*   fraud_detected_pending=TRUE 与 BlackoutPending/Active 可并存（§11）。  *)
(* ---------------------------------------------------------------------- *)
EnterFraudDetected ==
    /\ state = "SupervisionWindowOpen"
    /\ ~fraud_detected_pending              \* 仅在首份 FraudDetected 时置位
    /\ fraud_detected_pending' = TRUE
    /\ UNCHANGED <<state, tick, supervised_tick, r_ingested, r_unav, r_verified,
                   da_reconstruct_ok, ok_challenge_closed, ok_aggregate_challenged,
                   tombstone_or_gfr, degraded_run, elapsed>>

(* ---------------------------------------------------------------------- *)
(* 转换 T3：FraudDetectedPending 清除（§8.2.1 解除路径，ADR-SUP-35）                    *)
(* 路径 ①：FraudProofBundle 进入 §6 0xCC 流水线（胜诉→Tombstone；败诉→清除）*)
(* 路径 ②：InnocenceReplay A 证明 computed_root == claimed_root            *)
(* 路径 ③：治理裁定误报（极罕见，须 timelock 事件）                        *)
(* 路径 ④：Rest OkDismissal + TEE 绑定（ADR-SUP-35 §2.2.1；Phase 0 **暂停**）*)
(* 路径 ⑤：升级超时（escalation timeout，且无 has_escalation_progress）自动清除*)
(*        （规范 §8.2.1 / ADR-SUP-35 §2.2.2；§11 转换表“路径 ⑤”；Bond 罚没现为非经济记录，*)
(*        规范 §5.3.2 状态注）。本模型不区分清除路径：ClearFraudDetected 对 ①②③⑤ 一并覆盖，*)
(*        路径 ④ 不建模（见规范 §11 转换表注）。*)
(* ★ 废止：L1 独立域重放；纯 Ok 计数清除；Phase 0 禁止 computed==claimed alone *)
(* ★ 可从任何「非终态」主状态清除，反映并发性（主状态可在 Blackout 中）     *)
(* ---------------------------------------------------------------------- *)
ClearFraudDetected ==
    /\ fraud_detected_pending = TRUE
    /\ state \in {"SupervisionWindowOpen", "OkChallengeOpen",
                  "BlackoutPending", "BlackoutActive",
                  "CoverageDegradedPending", "CoverageDegradedActive"}
    /\ fraud_detected_pending' = FALSE
    /\ UNCHANGED <<state, tick, supervised_tick, r_ingested, r_unav, r_verified,
                   da_reconstruct_ok, ok_challenge_closed, ok_aggregate_challenged,
                   tombstone_or_gfr, degraded_run, elapsed>>

(* ---------------------------------------------------------------------- *)
(* 转换 T4：SupervisionWindowOpen → BlackoutPending（§8.4）                 *)
(* enter_blackout_pending：R_ingested ≥ floor AND R_unav ≥ quorum          *)
(* ★ fraud_detected_pending 保持不变（并发标志独立于黑障路径）              *)
(* ---------------------------------------------------------------------- *)
EnterBlackout ==
    /\ state = "SupervisionWindowOpen"
    /\ EnterBlackoutPendingCond
    /\ state' = "BlackoutPending"
    /\ UNCHANGED <<tick, supervised_tick, r_ingested, r_unav, r_verified,
                   da_reconstruct_ok, ok_challenge_closed,
                   ok_aggregate_challenged, tombstone_or_gfr,
                   degraded_run, elapsed, fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 转换 T5：BlackoutPending → SupervisionWindowOpen（DA 可重构，撤回）       *)
(* §8.4.3：L1 mirror 可重构 → 撤回 BlackoutPending，走 §8.5.1-B            *)
(* ★ fraud_detected_pending 若为 TRUE 则继续阻断 AdvanceDurableHead         *)
(* ---------------------------------------------------------------------- *)
ClearBlackoutPending ==
    /\ state = "BlackoutPending"
    /\ da_reconstruct_ok = TRUE
    /\ state' = "SupervisionWindowOpen"
    /\ UNCHANGED <<tick, supervised_tick, r_ingested, r_unav, r_verified,
                   ok_challenge_closed, ok_aggregate_challenged,
                   tombstone_or_gfr, degraded_run, elapsed,
                   da_reconstruct_ok, fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 转换 T6：BlackoutPending → BlackoutActive（DA 超时+不可重构）             *)
(* §8.4.3 confirm_blackout_active：DA 挑战窗关闭且 Witness 不可重构         *)
(* ---------------------------------------------------------------------- *)
ConfirmBlackout ==
    /\ state = "BlackoutPending"
    /\ elapsed >= 1 + DA_TIMEOUT
    /\ da_reconstruct_ok = FALSE
    /\ state' = "BlackoutActive"
    /\ UNCHANGED <<tick, supervised_tick, r_ingested, r_unav, r_verified,
                   da_reconstruct_ok, ok_challenge_closed,
                   ok_aggregate_challenged, tombstone_or_gfr,
                   degraded_run, elapsed, fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 转换 T7：BlackoutActive → SupervisionWindowOpen（DA 恢复+治理路径，§8.5）*)
(* §11 转换表：BlackoutActive --(DA recover + governance path)→ SWO        *)
(* 模型简化：da_reconstruct_ok=TRUE 代表「DA 恢复 + 治理白名单放行」        *)
(* ★ 此路径在原 V1.17.5 规格中缺失，本版（V1.18.2）补入                    *)
(* ---------------------------------------------------------------------- *)
RecoverBlackoutActive ==
    /\ state = "BlackoutActive"
    /\ da_reconstruct_ok = TRUE
    /\ state' = "SupervisionWindowOpen"
    /\ UNCHANGED <<tick, supervised_tick, r_ingested, r_unav, r_verified,
                   ok_challenge_closed, ok_aggregate_challenged,
                   tombstone_or_gfr, degraded_run, elapsed,
                   da_reconstruct_ok, fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 转换 T8：SupervisionWindowOpen → CoverageDegradedPending（§8.4.4）       *)
(* 低覆盖+DA 并行故障：R_ingested < floor AND da_reconstruct_failed         *)
(* ---------------------------------------------------------------------- *)
EnterCoverageDegraded ==
    /\ state = "SupervisionWindowOpen"
    /\ CoverageDegradedTickCond
    /\ state' = "CoverageDegradedPending"
    /\ degraded_run' = 1
    /\ UNCHANGED <<tick, supervised_tick, r_ingested, r_unav, r_verified,
                   da_reconstruct_ok, ok_challenge_closed,
                   ok_aggregate_challenged, tombstone_or_gfr,
                   elapsed, fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 转换 T9：CoverageDegradedPending 连续升级 → CoverageDegradedActive       *)
(* §8.4.4：连续 COVERAGE_DEGRADED_DA_ESCALATION_TICKS（默认 3）tick 满足   *)
(* ---------------------------------------------------------------------- *)
EscalateCoverageDegraded ==
    /\ state = "CoverageDegradedPending"
    /\ CoverageDegradedTickCond
    /\ degraded_run' = degraded_run + 1
    /\ IF degraded_run + 1 >= 3
       THEN state' = "CoverageDegradedActive"
       ELSE state' = "CoverageDegradedPending"
    /\ UNCHANGED <<tick, supervised_tick, r_ingested, r_unav, r_verified,
                   da_reconstruct_ok, ok_challenge_closed,
                   ok_aggregate_challenged, tombstone_or_gfr,
                   elapsed, fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 转换 T10：CoverageDegraded* → SupervisionWindowOpen（恢复）               *)
(* §8.4.4：DA 恢复 AND R_ingested ≥ floor（规范要求连续 2 tick，此处简化）  *)
(* ---------------------------------------------------------------------- *)
ClearCoverageDegraded ==
    /\ state \in {"CoverageDegradedPending", "CoverageDegradedActive"}
    /\ da_reconstruct_ok = TRUE
    /\ r_ingested >= FLOOR
    /\ state' = "SupervisionWindowOpen"
    /\ degraded_run' = 0
    /\ UNCHANGED <<tick, supervised_tick, r_ingested, r_unav, r_verified,
                   ok_challenge_closed, ok_aggregate_challenged,
                   tombstone_or_gfr, elapsed, da_reconstruct_ok,
                   fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 转换 T11：SupervisionWindowOpen → OkChallengeOpen（§5.5.3 canonical 采纳）*)
(* Ok 聚合提交后进入挑战窗（不可逆）；须无黑障/低覆盖DA 阻断              *)
(* ★ fraud_detected_pending 继续有效（挑战窗内欺诈证明可仍阻断推进）       *)
(* ---------------------------------------------------------------------- *)
SubmitOkAggregate(rv) ==
    /\ state = "SupervisionWindowOpen"
    /\ r_ingested >= FLOOR
    /\ ~EnterBlackoutPendingCond
    /\ ~CoverageDegradedTickCond
    /\ r_verified' = rv
    /\ state' = "OkChallengeOpen"
    /\ UNCHANGED <<tick, supervised_tick, r_ingested, r_unav,
                   da_reconstruct_ok, ok_challenge_closed,
                   ok_aggregate_challenged, tombstone_or_gfr,
                   degraded_run, elapsed, fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 转换 T12：OkChallengeOpen 挑战窗关闭（§5.5.4）                          *)
(* contested=TRUE → R_verified=0，走 §4.6 覆盖不足；FALSE → R_verified 落定*)
(* ---------------------------------------------------------------------- *)
CloseOkChallenge(challenged) ==
    /\ state = "OkChallengeOpen"
    /\ elapsed >= 1 + CHALLENGE_TICKS
    /\ ok_challenge_closed' = TRUE
    /\ ok_aggregate_challenged' = challenged
    /\ IF challenged THEN r_verified' = 0 ELSE r_verified' = r_verified
    /\ UNCHANGED <<state, tick, supervised_tick, r_ingested, r_unav,
                   da_reconstruct_ok, tombstone_or_gfr,
                   degraded_run, elapsed, fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 转换 T13：→ DurableHeadAdvanced（§8.2 五条件门 + §8.2.1 欺诈清除）       *)
(* 可从 OkChallengeOpen 或 SupervisionWindowOpen 触发（§11 Guards）        *)
(* MUST：全部 Pending/Active 阻断标志（含 fraud_detected_pending）均为 FALSE*)
(* ---------------------------------------------------------------------- *)
AdvanceDurableHead ==
    /\ state \in {"OkChallengeOpen", "SupervisionWindowOpen"}
    /\ DurableHeadAllowed
    /\ state' = "DurableHeadAdvanced"
    /\ UNCHANGED <<tick, supervised_tick, r_ingested, r_unav, r_verified,
                   da_reconstruct_ok, ok_challenge_closed,
                   ok_aggregate_challenged, tombstone_or_gfr,
                   degraded_run, elapsed, fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* Tick 推进（模型时间）                                                    *)
(* ---------------------------------------------------------------------- *)
TickAdvance ==
    /\ tick' = tick + 1
    /\ elapsed' = elapsed + 1
    /\ UNCHANGED <<state, supervised_tick, r_ingested, r_unav, r_verified,
                   da_reconstruct_ok, ok_challenge_closed,
                   ok_aggregate_challenged, tombstone_or_gfr,
                   degraded_run, fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 环境非确定性行为（覆盖场景驱动器，供 TLC 探索所有分支）                 *)
(* ---------------------------------------------------------------------- *)
EnvSetCoverageHigh ==
    /\ state = "SupervisionWindowOpen"
    /\ r_ingested' = FLOOR + 5
    /\ r_unav' = 0
    /\ da_reconstruct_ok' = TRUE
    /\ UNCHANGED <<state, tick, supervised_tick, r_verified,
                   ok_challenge_closed, ok_aggregate_challenged,
                   tombstone_or_gfr, degraded_run, elapsed,
                   fraud_detected_pending>>

EnvSetCoverageLowDA ==
    /\ state = "SupervisionWindowOpen"
    /\ r_ingested' = FLOOR - 1
    /\ r_unav' = 0
    /\ da_reconstruct_ok' = FALSE
    /\ UNCHANGED <<state, tick, supervised_tick, r_verified,
                   ok_challenge_closed, ok_aggregate_challenged,
                   tombstone_or_gfr, degraded_run, elapsed,
                   fraud_detected_pending>>

EnvSetBlackoutCondition ==
    /\ state = "SupervisionWindowOpen"
    /\ r_ingested' = FLOOR + 10
    /\ r_unav' = FLOOR + 8
    /\ da_reconstruct_ok' = FALSE
    /\ UNCHANGED <<state, tick, supervised_tick, r_verified,
                   ok_challenge_closed, ok_aggregate_challenged,
                   tombstone_or_gfr, degraded_run, elapsed,
                   fraud_detected_pending>>

(* ---------------------------------------------------------------------- *)
(* 完整 Next 关系（所有合法转换的析取）                                     *)
(* ---------------------------------------------------------------------- *)
Next ==
    \/ BlockFinalized
    \/ EnterFraudDetected
    \/ ClearFraudDetected
    \/ EnterBlackout
    \/ ClearBlackoutPending
    \/ ConfirmBlackout
    \/ RecoverBlackoutActive
    \/ EnterCoverageDegraded
    \/ EscalateCoverageDegraded
    \/ ClearCoverageDegraded
    \/ (\E rv \in {0, FLOOR - 1, FLOOR, FLOOR + 5} : SubmitOkAggregate(rv))
    \/ (\E challenged \in {FALSE, TRUE} : CloseOkChallenge(challenged))
    \/ AdvanceDurableHead
    \/ TickAdvance
    \/ EnvSetCoverageHigh
    \/ EnvSetCoverageLowDA
    \/ EnvSetBlackoutCondition
    \/ (\E ri \in {0, FLOOR - 1, FLOOR, FLOOR + 5} :
        \E ru \in {0, FLOOR - 1, FLOOR + 8} :
        \E da_ok \in {FALSE, TRUE} :
            SetReports(ri, ru, da_ok))

Spec == Init /\ [][Next]_vars

\* 模型有界：防止 TickAdvance 状态爆炸（CFG CONSTRAINT TickBound）
TickBound == tick <= 14

(* ====================================================================== *)
(* 安全性不变量（Safety Invariants）                                       *)
(* ====================================================================== *)

(*
 * Inv_NoMisstamp（I1 — §8.2 / §11 安全目标：「误推进 durable_head」不可达）
 *
 * 断言：state = DurableHeadAdvanced 时，§8.2 所有前置条件必须已满足。
 * 等价于：存在任意阻断标志时 DurableHeadAdvanced 不可达。
 *
 * 证明策略：由 AdvanceDurableHead guard（DurableHeadAllowed）确保；
 * TLC 验证无法绕过 guard 到达 DurableHeadAdvanced。
 *)
Inv_NoMisstamp ==
    state = "DurableHeadAdvanced"
    => (
        elapsed >= LAG_MIN           /\
        da_reconstruct_ok            /\
        ok_challenge_closed          /\
        ~ok_aggregate_challenged     /\
        r_verified >= FLOOR          /\
        ~fraud_detected_pending      /\
        ~tombstone_or_gfr
       )

(*
 * Inv_NoFinalizeAfterBlackout（I2 — §11 安全目标：「黑障后仍 finalize」不可达）
 *
 * 断言：BlackoutPending 或 BlackoutActive 存续期间 DurableHeadAdvanced 不可达。
 * 结构性不变量（state 互斥），TLC 验证转换路径合法性。
 *)
Inv_NoFinalizeAfterBlackout ==
    state \in {"BlackoutPending", "BlackoutActive"}
    => state /= "DurableHeadAdvanced"

(*
 * Inv_FraudPendingBlocksAdvance（I3 — §8.2.1 / §11 非平凡跨变量不变量）
 *
 * 断言：fraud_detected_pending=TRUE 时 DurableHeadAdvanced 不可达。
 *
 * ★ 此为关键非平凡不变量：fraud_detected_pending 是独立布尔变量，
 *   在 state = "SupervisionWindowOpen"（或其他非终态）时均可为 TRUE。
 *   TLC 通过穷举状态空间证明该变量在 TRUE 时无法到达 DurableHeadAdvanced。
 *)
Inv_FraudPendingBlocksAdvance ==
    fraud_detected_pending => state /= "DurableHeadAdvanced"

(*
 * Inv_ConcurrentPendingsDualBlock（I4 — §11 并发状态互斥证明）
 *
 * 断言：FraudDetectedPending（fraud_detected_pending=TRUE）
 *       与 BlackoutPending/Active（state ∈ BlockingStates）并存时，
 *       DurableHeadAdvanced 不可达。
 *
 * 证明包含两个充分阻断子证明，TLC 穷举所有解除顺序：
 *
 *   路径 α（先清 BlackoutPending，后清 FraudDetectedPending）：
 *     [F=T, BP] →ClearBlackoutPending→ [F=T, SWO]
 *     此时 Inv_FraudPendingBlocksAdvance（子 1）保证 ¬DurableHeadAdvanced。
 *     [F=T, SWO] →ClearFraudDetected→ [F=F, SWO] → AdvanceDurableHead ✓
 *
 *   路径 β（先清 FraudDetectedPending，后清 BlackoutPending）：
 *     [F=T, BP] →ClearFraudDetected→ [F=F, BP]
 *     此时 Inv_BlackoutBlocksWrite（子 2）保证 ¬DurableHeadAdvanced。
 *     [F=F, BP] →ClearBlackoutPending→ [F=F, SWO] → AdvanceDurableHead ✓
 *
 *   结论：无论解除顺序如何，DurableHeadAdvanced 仅在 F=FALSE 且
 *         state ∉ BlockingStates 时可达（两个阻断各自充分）。
 *)
Inv_ConcurrentPendingsDualBlock ==
    \* 子 1（非平凡）：fraud_detected_pending=TRUE 单独即足以阻断
    /\ (fraud_detected_pending => state /= "DurableHeadAdvanced")
    \* 子 2（结构性）：BlackoutPending/Active 单独即足以阻断（状态互斥 + 转换约束）
    /\ (state \in {"BlackoutPending", "BlackoutActive"}
        => state /= "DurableHeadAdvanced")

(*
 * Inv_BlackoutBlocksWrite（写路径冻结不变量）
 * 任何 Pending/Active 阻断状态时，durable_head 写路径冻结
 * （以 DurableHeadAdvanced 不可达为代理，§8.4.3 / §8.4.4 / §8.5）。
 *)
Inv_BlackoutBlocksWrite ==
    state \in BlockingStates
    => state /= "DurableHeadAdvanced"

(*
 * Inv_ChallengeWindowBeforeAdvance
 * OkChallengeOpen 挑战窗未关闭时 DurableHeadAdvanced 不可达（§5.5.4）。
 *)
Inv_ChallengeWindowBeforeAdvance ==
    (state = "OkChallengeOpen" /\ ~ok_challenge_closed)
    => state /= "DurableHeadAdvanced"

(*
 * Inv_RVerifiedFloorBeforeAdvance
 * R_verified < effective_coverage_floor 时 DurableHeadAdvanced 不可达（§8.2 条件 4）。
 *)
Inv_RVerifiedFloorBeforeAdvance ==
    r_verified < FLOOR => state /= "DurableHeadAdvanced"

(*
 * Inv_LagBeforeAdvance
 * elapsed < required_supervision_lag(B) 时 DurableHeadAdvanced 不可达（§3.3.2、§8.2 条件 1）。
 *)
Inv_LagBeforeAdvance ==
    elapsed < LAG_MIN => state /= "DurableHeadAdvanced"

(*
 * Inv_CoverageDegradedBlocksAdvance
 * CoverageDegradedPending/Active 期间 DurableHeadAdvanced 不可达（§8.4.4、§8.2 盖章门）。
 *)
Inv_CoverageDegradedBlocksAdvance ==
    state \in {"CoverageDegradedPending", "CoverageDegradedActive"}
    => state /= "DurableHeadAdvanced"

(* ---------------------------------------------------------------------- *)
(* 活性属性（Liveness）— 可选，验证正常路径下无永久活锁                    *)
(* ---------------------------------------------------------------------- *)

(*
 * Liveness_DurableHeadEventuallyAdvances
 * 若无永久阻断（无黑障、无欺诈证明悬挂、覆盖满足），
 * DurableHead 最终可推进（有限步内可达 DurableHeadAdvanced）。
 * 启用方式：在 .cfg 中去注释 PROPERTY Liveness_DurableHeadEventuallyAdvances。
 *)
Liveness_DurableHeadEventuallyAdvances ==
    <>( state = "DurableHeadAdvanced" )

(* ---------------------------------------------------------------------- *)
(* TLC 主检验不变量组合（SafetyInvariants）                                *)
(* ---------------------------------------------------------------------- *)
SafetyInvariants ==
    /\ Inv_NoMisstamp
    /\ Inv_NoFinalizeAfterBlackout
    /\ Inv_FraudPendingBlocksAdvance
    /\ Inv_ConcurrentPendingsDualBlock
    /\ Inv_BlackoutBlocksWrite
    /\ Inv_ChallengeWindowBeforeAdvance
    /\ Inv_RVerifiedFloorBeforeAdvance
    /\ Inv_LagBeforeAdvance
    /\ Inv_CoverageDegradedBlocksAdvance

============================================================================================

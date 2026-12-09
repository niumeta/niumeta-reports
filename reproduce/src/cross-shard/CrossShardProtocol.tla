---- MODULE CrossShardProtocol ----
\* =============================================================================
\* NiuMeta 跨分片协议 — TLA+ 形式化规范
\* 来源：ADR-CROSS-SHARD-001 V1.8，附录 G.3
\*
\* 本规范验证 3 条 P0 安全不变量：
\*
\*   [INV-1] ERA_NoDoublespend
\*     ∀ msg_id: ¬(Claimed(msg_id) ∧ Refunded(msg_id))
\*     同一 ERA 收据不能同时被 Claim 和退款（含 EmergencyRefund）
\*
\*   [INV-2] Switching_NoPendingEscrow
\*     ∀ account: SwitchingState(account) → PendingEscrows(account, old_shard) = ∅
\*     账户进入 Switching 状态前，旧 Shard 中该账户的所有
\*     Pending ERA_Escrow 必须已全部 drain
\*
\*   [INV-3] EmergencyRefund_ValidWitness
\*     ∀ emr_proposal: approved → witness_set = CanonicalWitnesses(msg_id, source_shard)
\*     每个被批准的 EmergencyRefund 提案必须携带确定性哈希选出的
\*     见证 Shard 集（防止 Source Shard 单方面伪造 Target 沉默）
\*
\* 工具：TLC（有界模型检查）或 Apalache（类型化模型检查）
\* 推荐运行参数（见 CrossShardProtocol.cfg）：
\*   Shards = {S0, S1, S2, S3, S4}，Accounts = {A0, A1}，
\*   MsgIds = {M0, M1, M2}，WITNESS_COUNT = 3
\* =============================================================================

EXTENDS Integers, FiniteSets, TLC

\* ---------------------------------------------------------------------------
\* 常量声明
\* ---------------------------------------------------------------------------
CONSTANTS
    Shards,         \* 分片 ID 集合（小模型：{S0,S1,S2,S3,S4}，生产：40 个）
    Accounts,       \* 账户集合（小模型：{A0,A1}）
    MsgIds,         \* ERA 收据 msg_id 集合（小模型：{M0,M1,M2}）
    WITNESS_COUNT   \* 见证 Shard 数量（生产：5，小模型：3）

\* 模型约束：见证数量合法
ASSUME /\ WITNESS_COUNT \in Nat
       /\ WITNESS_COUNT >= 1
       /\ WITNESS_COUNT < Cardinality(Shards)

\* 哨兵值（表示"未赋值"）
NULL == "NULL"

\* ---------------------------------------------------------------------------
\* 状态变量
\* ---------------------------------------------------------------------------
VARIABLES
    \* ── ERA 收据状态集（互斥，每个 msg_id 最多属于一个集合）──────────────
    escrow_msgs,     \* SUBSET MsgIds  — Pending Escrow（已锁仓，等待 Claim）
    claimed_msgs,    \* SUBSET MsgIds  — 已 Claim（正常完成，资金已到账）
    refunded_msgs,   \* SUBSET MsgIds  — 已 Refund（非包含证明退款）
    emr_msgs,        \* SUBSET MsgIds  — 已 EmergencyRefund（紧急多见证退款）

    \* ── 收据元数据 ────────────────────────────────────────────────────────
    msg_source,      \* [MsgIds -> Shards ∪ {NULL}]   — 收据来源 Shard
    msg_account,     \* [MsgIds -> Accounts ∪ {NULL}] — 发起账户

    \* ── 账户主权分片绑定 ──────────────────────────────────────────────────
    account_home,    \* [Accounts -> Shards] — 账户当前 Home Shard

    \* ── 账户迁移状态 ──────────────────────────────────────────────────────
    switching_set,   \* SUBSET Accounts         — 处于 Switching 状态的账户集
    old_shard,       \* [Accounts -> Shards ∪ {NULL}] — Switching 时的旧 Shard

    \* ── EmergencyRefund 见证提案 ──────────────────────────────────────────
    emr_witness      \* [MsgIds -> SUBSET Shards]
                     \*   — 已提交的见证 Shard 集（{} 表示尚未提案）

vars == <<escrow_msgs, claimed_msgs, refunded_msgs, emr_msgs,
          msg_source, msg_account,
          account_home, switching_set, old_shard,
          emr_witness>>

\* ---------------------------------------------------------------------------
\* 辅助运算符
\* ---------------------------------------------------------------------------

\* 尚未进入任何状态的"空闲" msg_id
FreeMsg ==
    MsgIds \ (escrow_msgs \cup claimed_msgs \cup refunded_msgs \cup emr_msgs)

\* 账户 acct 在 shard 上当前 Pending 的 Escrow 收据集
PendingEscrowsOf(acct, shard) ==
    {m \in escrow_msgs : msg_account[m] = acct /\ msg_source[m] = shard}

\* CanonicalWitnesses(m, src_shard)
\*   确定性见证 Shard 选择函数（协议抽象）
\*
\*   生产实现：select_witness_shards(msg_id, source_height)
\*             = BLAKE3(msg_id || source_height) mod |Shards| 循环选出 WITNESS_COUNT 个
\*   模型实现：对固定的 (m, src_shard)，CHOOSE 在 TLC 内部以确定性顺序求值，
\*             结果唯一且稳定，满足"攻击者无法预测/干预"的抽象语义。
\*   Apalache 用法：可将本运算符替换为具体整数映射以获得纯函数语义。
CanonicalWitnesses(m, src_shard) ==
    CHOOSE ws \in SUBSET (Shards \ {src_shard}) : Cardinality(ws) = WITNESS_COUNT

\* ---------------------------------------------------------------------------
\* 类型不变量（TypeOK）
\* ---------------------------------------------------------------------------
TypeOK ==
    \* 状态集类型
    /\ escrow_msgs   \in SUBSET MsgIds
    /\ claimed_msgs  \in SUBSET MsgIds
    /\ refunded_msgs \in SUBSET MsgIds
    /\ emr_msgs      \in SUBSET MsgIds
    \* 元数据类型
    /\ msg_source  \in [MsgIds -> Shards \cup {NULL}]
    /\ msg_account \in [MsgIds -> Accounts \cup {NULL}]
    \* 账户绑定类型
    /\ account_home  \in [Accounts -> Shards]
    /\ switching_set \in SUBSET Accounts
    /\ old_shard     \in [Accounts -> Shards \cup {NULL}]
    \* 见证提案类型
    /\ emr_witness \in [MsgIds -> SUBSET Shards]
    /\ \A m \in MsgIds :
        Cardinality(emr_witness[m]) \in {0, WITNESS_COUNT}
    \* 状态集互斥（协议不变量前提）
    /\ escrow_msgs  \cap claimed_msgs  = {}
    /\ escrow_msgs  \cap refunded_msgs = {}
    /\ escrow_msgs  \cap emr_msgs      = {}
    /\ claimed_msgs \cap refunded_msgs = {}
    /\ claimed_msgs \cap emr_msgs      = {}
    /\ refunded_msgs \cap emr_msgs     = {}
    \* 迁移状态一致性
    /\ \A a \in Accounts :
        (a \in switching_set) => (old_shard[a] \in Shards)
    /\ \A a \in Accounts :
        (a \notin switching_set) => (old_shard[a] = NULL)

\* ---------------------------------------------------------------------------
\* P0 安全不变量定义
\* ---------------------------------------------------------------------------

\* [INV-1] ERA 无双花
\* 同一收据不能同时处于 Claimed 状态和任何退款状态。
\* 这是跨分片协议的核心安全保证：资金不会被"双重支付"。
ERA_NoDoublespend ==
    /\ claimed_msgs \cap refunded_msgs = {}
    /\ claimed_msgs \cap emr_msgs      = {}

\* [INV-2] Switching 期间旧 Shard 无 Pending Escrow
\* 账户进入 Switching 状态时，旧 Shard 中不存在该账户的 Pending ERA_Escrow。
\* 防止：旧 Shard Pending Escrow 被 finalize 的同时新 Shard 接受同账户同 nonce 新 Escrow。
\*
\* 注意：此不变量在 StartMigration 动作的前置条件中强制，
\*       且 Switching 期间 InitiateEscrow 被禁止（old_shard 不再是 HomeShard），
\*       因此 Switching 全程保持此性质。
Switching_NoPendingEscrow ==
    \A acct \in switching_set :
        LET old_sh == old_shard[acct]
        IN  old_sh \in Shards =>
                PendingEscrowsOf(acct, old_sh) = {}

\* [INV-3] EmergencyRefund 见证有效性
\* 所有已批准并执行的 EmergencyRefund（emr_msgs）的见证 Shard 集
\* 必须等于 CanonicalWitnesses(msg_id, source_shard)。
\* 防止：攻击者控制 Source Shard 后自选偏向己方的见证集触发虚假 EmergencyRefund。
EmergencyRefund_ValidWitness ==
    \A m \in emr_msgs :
        LET src == msg_source[m]
            ws  == emr_witness[m]
        IN  /\ src \in Shards
            /\ Cardinality(ws) = WITNESS_COUNT
            /\ ws = CanonicalWitnesses(m, src)

\* 总安全不变量（TLC 验证入口）
Safety ==
    /\ TypeOK
    /\ ERA_NoDoublespend
    /\ Switching_NoPendingEscrow
    /\ EmergencyRefund_ValidWitness

\* ---------------------------------------------------------------------------
\* 初始状态
\* ---------------------------------------------------------------------------
Init ==
    \* 协议启动：无任何在途收据
    /\ escrow_msgs   = {}
    /\ claimed_msgs  = {}
    /\ refunded_msgs = {}
    /\ emr_msgs      = {}
    \* 所有 msg_id 元数据清空
    /\ msg_source  = [m \in MsgIds |-> NULL]
    /\ msg_account = [m \in MsgIds |-> NULL]
    \* 所有账户初始绑定到第一个 Shard（创世状态）
    /\ account_home  = [a \in Accounts |-> CHOOSE s \in Shards : TRUE]
    /\ switching_set = {}
    /\ old_shard     = [a \in Accounts |-> NULL]
    /\ emr_witness   = [m \in MsgIds |-> {}]

\* ---------------------------------------------------------------------------
\* 动作（Actions）
\* ---------------------------------------------------------------------------

\* ── 动作 1：发起跨分片 Escrow（Source Shard 锁仓） ────────────────────────
\*
\* 协议对应：0xAA sub_op=0x01 ERA_Escrow
\* 前置条件：
\*   - msg_id 未被使用（FreeMsg）
\*   - from_account 的当前 Home Shard 是 src_shard（HomeShard 强制路由）
\*   - from_account 不处于 Switching 状态（迁移中旧 Shard 拒绝新 Escrow）
\*   - src_shard ≠ tgt_shard（同 Shard 转账不走跨分片路径）
InitiateEscrow(m, acct, src_shard, tgt_shard) ==
    /\ m \in FreeMsg
    /\ src_shard \in Shards
    /\ tgt_shard \in Shards
    /\ src_shard /= tgt_shard
    /\ account_home[acct] = src_shard       \* HomeShard 强制路由（§2.1）
    /\ acct \notin switching_set             \* Switching 期间禁止在旧 Shard 发起新 Escrow（§2.6）
    /\ escrow_msgs'  = escrow_msgs \cup {m}
    /\ msg_source'   = [msg_source  EXCEPT ![m] = src_shard]
    /\ msg_account'  = [msg_account EXCEPT ![m] = acct]
    /\ UNCHANGED <<claimed_msgs, refunded_msgs, emr_msgs,
                   account_home, switching_set, old_shard, emr_witness>>

\* ── 动作 2：Target Shard 执行 ERA_Claim（正常完成路径） ───────────────────
\*
\* 协议对应：0xAA sub_op=0x02 ERA_Claim
\* 前置条件：
\*   - msg_id 处于 Escrowed 状态
\*   - msg_id 未出现在 emr_msgs（Quarantine 防双花检查，§8.8）
ClaimEscrow(m) ==
    /\ m \in escrow_msgs
    /\ m \notin emr_msgs                    \* Quarantine：EmergencyRefund 执行后禁止 Claim
    /\ escrow_msgs'  = escrow_msgs \ {m}
    /\ claimed_msgs' = claimed_msgs \cup {m}
    /\ UNCHANGED <<refunded_msgs, emr_msgs, msg_source, msg_account,
                   account_home, switching_set, old_shard, emr_witness>>

\* ── 动作 3：Source Shard 执行 ERA_Refund（非包含证明退款） ───────────────
\*
\* 协议对应：0xAA sub_op=0x03 ERA_Refund
\* 前置条件：
\*   - msg_id 处于 Escrowed 状态
\*   - Target 提供的 ClaimIndexTree 非包含证明合法（模型中隐含：refund 只能从 escrow 发起）
RefundEscrow(m) ==
    /\ m \in escrow_msgs
    /\ escrow_msgs'   = escrow_msgs \ {m}
    /\ refunded_msgs' = refunded_msgs \cup {m}
    /\ UNCHANGED <<claimed_msgs, emr_msgs, msg_source, msg_account,
                   account_home, switching_set, old_shard, emr_witness>>

\* ── 动作 4：提交 EmergencyRefund 提案（Source Shard 99/129 共识发起） ─────
\*
\* 协议对应：0xAA sub_op=0x06 EmergencyRefundProposal
\* 前置条件：
\*   - msg_id 处于 Escrowed 状态
\*   - 尚未提交过提案（emr_witness[m] = NULL）
\*   - 见证 Shard 集必须等于 CanonicalWitnesses(m, src_shard)
\*     （协议宪法级：select_witness_shards 确定性哈希，攻击者无法预控 tx_hash）
ProposeEmergencyRefund(m, witness_set) ==
    /\ m \in escrow_msgs
    /\ emr_witness[m] = {}                 \* 每个 msg_id 只允许一次提案
    /\ msg_source[m] \in Shards
    /\ witness_set = CanonicalWitnesses(m, msg_source[m])  \* 强制确定性见证集
    /\ emr_witness' = [emr_witness EXCEPT ![m] = witness_set]
    /\ UNCHANGED <<escrow_msgs, claimed_msgs, refunded_msgs, emr_msgs,
                   msg_source, msg_account,
                   account_home, switching_set, old_shard>>

\* ── 动作 5：执行 EmergencyRefund（见证背书通过后退款） ────────────────────
\*
\* 协议对应：执行已通过多见证验证的 EmergencyRefundProposal
\* 前置条件：
\*   - msg_id 处于 Escrowed 状态（尚未被 Claim）
\*   - 已存在有效的见证提案（emr_witness[m] ≠ {}）
\*   - msg_id 未被正常 Claim（防止 Claim-EmergencyRefund 竞态双花）
ExecuteEmergencyRefund(m) ==
    /\ m \in escrow_msgs
    /\ emr_witness[m] /= {}                \* 必须已有有效见证提案
    /\ m \notin claimed_msgs               \* 防 Claim 竞态（Quarantine 逻辑）
    /\ escrow_msgs' = escrow_msgs \ {m}
    /\ emr_msgs'    = emr_msgs \cup {m}
    /\ UNCHANGED <<claimed_msgs, refunded_msgs, msg_source, msg_account,
                   account_home, switching_set, old_shard, emr_witness>>

\* ── 动作 6：开始账户迁移（进入 Switching 状态） ───────────────────────────
\*
\* 协议对应：0xAA sub_op=0x08 AccountMigrationInit
\* 前置条件（ADR §2.6 V1.8 修复）：
\*   - 账户当前不在 Switching 状态
\*   - 旧 Shard（当前 Home Shard）中该账户的所有 Pending ERA_Escrow 必须已全部 drain
\*   - 新 Shard 与旧 Shard 不同
\*
\* 此前置条件是 [INV-2] Switching_NoPendingEscrow 的关键保证点：
\* 进入 Switching 时旧 Shard 无 Pending Escrow，且 Switching 期间
\* InitiateEscrow 被 HomeShard 强制路由阻断（account_home 已更新为 new_shard），
\* 故 Switching 全程 PendingEscrowsOf(acct, old_sh) 保持为空。
StartMigration(acct, new_shard) ==
    LET old_sh == account_home[acct]
    IN  /\ acct \notin switching_set
        /\ new_shard \in Shards
        /\ old_sh /= new_shard
        /\ PendingEscrowsOf(acct, old_sh) = {}  \* drain 前置条件（INV-2 保证源）
        /\ switching_set' = switching_set \cup {acct}
        /\ old_shard'     = [old_shard    EXCEPT ![acct] = old_sh]
        /\ account_home'  = [account_home EXCEPT ![acct] = new_shard]
        /\ UNCHANGED <<escrow_msgs, claimed_msgs, refunded_msgs, emr_msgs,
                       msg_source, msg_account, emr_witness>>

\* ── 动作 7：完成账户迁移（退出 Switching 状态） ───────────────────────────
\*
\* 协议对应：AccountMigrationState 转为 Migrated（§2.6）
\* 前置条件：账户处于 Switching 状态
CompleteMigration(acct) ==
    /\ acct \in switching_set
    /\ switching_set' = switching_set \ {acct}
    /\ old_shard'     = [old_shard EXCEPT ![acct] = NULL]
    /\ UNCHANGED <<escrow_msgs, claimed_msgs, refunded_msgs, emr_msgs,
                   msg_source, msg_account, account_home, emr_witness>>

\* ---------------------------------------------------------------------------
\* 下一步状态关系（Next）
\* ---------------------------------------------------------------------------
Next ==
    \/ \E m \in MsgIds, acct \in Accounts, src \in Shards, tgt \in Shards :
            InitiateEscrow(m, acct, src, tgt)
    \/ \E m \in MsgIds :
            ClaimEscrow(m)
    \/ \E m \in MsgIds :
            RefundEscrow(m)
    \/ \E m \in MsgIds :
            LET src == msg_source[m]
            IN  /\ src \in Shards
                /\ ProposeEmergencyRefund(m, CanonicalWitnesses(m, src))
    \/ \E m \in MsgIds :
            ExecuteEmergencyRefund(m)
    \/ \E acct \in Accounts, new_sh \in Shards :
            StartMigration(acct, new_sh)
    \/ \E acct \in Accounts :
            CompleteMigration(acct)

\* ---------------------------------------------------------------------------
\* 规范（Spec）
\* ---------------------------------------------------------------------------
Spec == Init /\ [][Next]_vars

\* ---------------------------------------------------------------------------
\* 活性性质（Liveness）— 可选，需配合弱公平性算子
\* ---------------------------------------------------------------------------

\* 每个 Escrowed 收据最终必须到达某个终态
\* 注意：此性质需要 WF_vars(Next) 弱公平性假设，暂作文档用途
Liveness_EscrowTerminates ==
    \A m \in MsgIds :
        (m \in escrow_msgs) ~> (m \in claimed_msgs \cup refunded_msgs \cup emr_msgs)

\* ---------------------------------------------------------------------------
\* TLC 约束（可选，用于加速状态空间探索）
\* ---------------------------------------------------------------------------

\* 限制同时 Pending 的 Escrow 数量（防止状态空间爆炸）
StateConstraint ==
    Cardinality(escrow_msgs) <= 3

====

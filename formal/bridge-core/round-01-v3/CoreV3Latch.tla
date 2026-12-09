----------------------------- MODULE CoreV3Latch -----------------------------
(***************************************************************************)
(* ES-D11-CORE v3 irreversible latches.                                    *)
(*                                                                         *)
(* (1) R-19 / 4.5.4: D2 committee size floor.  A D2 epoch record written   *)
(*     by rotate or re-anchor must satisfy                                 *)
(*         windowClosed \/ ~genesisOnly  =>  59 <= n <= 385                *)
(*         otherwise                         21 <= n <= 385                *)
(*     and writing a record with genesisOnly = FALSE sets windowClosed,    *)
(*     which is never cleared.  NiuMeta side (D3-8): genesisOnly is        *)
(*     monotone: once FALSE, FALSE for every later epoch.                  *)
(*     Committee sizes are abstracted to the classes                       *)
(*         "lt21" | "w" (21..58) | "ok" (59..385) | "gt385".               *)
(* (2) Vault.exitAt and CRV.shardExited[s]: set once, never cleared; an    *)
(*     exited shard's chains are retired in the same transaction and the   *)
(*     shard number is never re-added (ADD(s) requires ~shardExited[s]).   *)
(*                                                                         *)
(* The adversary proposes arbitrary records (any size class, any           *)
(* genesisOnly flag consistent with D3-8 unless mutant GUEST_NONMONO) and  *)
(* any order of exit / add operations; the contract guards decide.         *)
(***************************************************************************)
EXTENDS Integers, FiniteSets

CONSTANTS Shards, Mut      \* Mut: NO_LATCH (windowClosed not latched), GUEST_NONMONO (D3-8 violated),
                           \*      READD (ADD(s) without the ~shardExited[s] guard)

VARIABLES
    windowClosed,   \* CRV, per D2 chain (one D2 chain per shard)
    nmGenesis,      \* NiuMeta side: genesisOnly of the latest committed D2 epoch of the shard
    head,           \* size class and genesisOnly flag of the D2 epoch CRV currently holds as act[0]
    everOpen,       \* ghost: a non-genesis record was accepted at some point
    exitAt,         \* Vault.exitAt != 0
    shardExited,    \* CRV.shardExited
    registered,     \* CRV: shard has (non-retired) chains
    retired,        \* CRV: the shard's chains are retired
    badAccept       \* ghost: an under-size record was accepted after the window had closed

vars == <<windowClosed, nmGenesis, head, everOpen, exitAt, shardExited, registered, retired, badAccept>>

Sizes == {"lt21", "w", "ok", "gt385"}

Init ==
    /\ windowClosed = [s \in Shards |-> FALSE]
    /\ nmGenesis = [s \in Shards |-> TRUE]
    /\ head = [s \in Shards |-> [n |-> "w", g |-> TRUE]]     \* Phase 0: 21..24 foundation guardians
    /\ everOpen = [s \in Shards |-> FALSE]
    /\ exitAt = FALSE
    /\ shardExited = [s \in Shards |-> FALSE]
    /\ registered = [s \in Shards |-> TRUE]
    /\ retired = [s \in Shards |-> FALSE]
    /\ badAccept = FALSE

\* NiuMeta commits the next D2 epoch of shard s; the guest pins genesisOnly (monotone, D3-8)
NmCommit(s, g) ==
    /\ (g => nmGenesis[s]) \/ "GUEST_NONMONO" \in Mut
    /\ nmGenesis' = [nmGenesis EXCEPT ![s] = g]
    /\ UNCHANGED <<windowClosed, head, everOpen, exitAt, shardExited, registered, retired, badAccept>>

\* rotate / re-anchor writes a D2 record (n, g) taken from the latest committed epoch
WriteD2(s, n) ==
    LET g == nmGenesis[s] IN
    /\ registered[s] /\ ~retired[s]
    /\ IF windowClosed[s] \/ ~g THEN n = "ok" ELSE n \in {"w", "ok"}
    /\ head' = [head EXCEPT ![s] = [n |-> n, g |-> g]]
    /\ windowClosed' = [windowClosed EXCEPT ![s] = IF "NO_LATCH" \in Mut THEN ~g ELSE (@ \/ ~g)]
    /\ everOpen' = [everOpen EXCEPT ![s] = @ \/ ~g]
    /\ badAccept' = (badAccept \/ (everOpen[s] /\ n # "ok"))
    /\ UNCHANGED <<nmGenesis, exitAt, shardExited, registered, retired>>

EnterExit ==
    /\ ~exitAt /\ exitAt' = TRUE
    /\ UNCHANGED <<windowClosed, nmGenesis, head, everOpen, shardExited, registered, retired, badAccept>>

\* enterShardExit(s): needs >= 2 live shards; automatic retirement in the same transaction (C5-2)
EnterShardExit(s) ==
    /\ registered[s] /\ ~shardExited[s]
    /\ Cardinality({x \in Shards : registered[x] /\ ~shardExited[x]}) >= 2
    /\ shardExited' = [shardExited EXCEPT ![s] = TRUE]
    /\ retired' = [retired EXCEPT ![s] = TRUE]
    /\ UNCHANGED <<windowClosed, nmGenesis, head, everOpen, exitAt, registered, badAccept>>

\* ADD(s): shard not registered and never exited (shard numbers are not reused)
AddShard(s) ==
    /\ (~registered[s] \/ ("READD" \in Mut /\ shardExited[s]))
    /\ (~shardExited[s] \/ "READD" \in Mut)
    /\ registered' = [registered EXCEPT ![s] = TRUE]
    /\ retired' = [retired EXCEPT ![s] = FALSE]
    /\ shardExited' = [shardExited EXCEPT ![s] = IF "READD" \in Mut THEN FALSE ELSE @]
    /\ UNCHANGED <<windowClosed, nmGenesis, head, everOpen, exitAt, badAccept>>

Next ==
    \/ \E s \in Shards, g \in BOOLEAN : NmCommit(s, g)
    \/ \E s \in Shards, n \in Sizes : WriteD2(s, n)
    \/ EnterExit
    \/ \E s \in Shards : EnterShardExit(s)
    \/ \E s \in Shards : AddShard(s)

Spec == Init /\ [][Next]_vars

---------------------------------------------------------------------------
\* R-19: after the first non-genesis D2 epoch was accepted, every accepted D2 epoch has n >= 59
InvFloor       == ~badAccept
\* the committee CRV holds is never outside [21, 385], and is >= 59 whenever it is not genesis-only
InvHeadRange   == \A s \in Shards : head[s].n \in {"w", "ok"} /\ (~head[s].g => head[s].n = "ok")
\* irreversible latches (action properties)
LatchWindow    == [][\A s \in Shards : windowClosed[s] => windowClosed'[s]]_vars
LatchExit      == [][exitAt => exitAt']_vars
LatchShardExit == [][\A s \in Shards : shardExited[s] => shardExited'[s]]_vars
LatchRetired   == [][\A s \in Shards : retired[s] => retired'[s]]_vars
\* an exited shard is retired (same transaction) and stays so
InvRetired     == \A s \in Shards : shardExited[s] => retired[s]
=============================================================================

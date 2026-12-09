------------------------------ MODULE CoreV10Add ------------------------------
(***************************************************************************)
(* ROUND 8 (C.1 A #9; I-69; CORE v10 4.5.4 ADD row).  CoreV9Add + the v10  *)
(* precondition "the new shard's D1 head record has n = 129 or (d1Boot = 1 *)
(* and now < BOOT_SUNSET_ETH)", checked at proposal AND re-checked at      *)
(* execution (21 d later, with the head record of that moment).            *)
(*   AddPre  = "none" (v9) / "prop" (mutation: proposal only) / "v10"      *)
(*   TwoStep = FALSE: ADD is one step (the round-7 model; with AddPre =    *)
(*             "none" the same state graph as CoreV9Add)                   *)
(*   End     : the first graduation / the backstop (a shard activated      *)
(*             later has no trust window: d1Boot = 0) - for this model the *)
(*             same instant as BOOT_SUNSET_ETH for the small epochs.       *)
(*   Fall    : (FallMay) the Working of a registered shard changes size.   *)
(* authorized <=> 2 * okCount > shardCount; a D1 chain approves iff        *)
(* hasAuth (D2 always can).                                                *)
(***************************************************************************)
EXTENDS Integers, FiniteSets
CONSTANTS MAXS, NewN, EndMay, AddPre, TwoStep, FallMay
VARIABLES reg, n, elig, ended, pend
vars == <<reg, n, elig, ended, pend>>
HasAuth(s) == n[s] = 129 \/ (elig[s] /\ ~ended)
OkMax == Cardinality({s \in reg : HasAuth(s)})
Authorized == 2 * OkMax > Cardinality(reg)
Init == /\ reg = {1} /\ n = [s \in 1..MAXS |-> IF s = 1 THEN 129 ELSE 0] /\ elig = [s \in 1..MAXS |-> s = 1] /\ ended = FALSE /\ pend = 0
End == EndMay /\ ~ended /\ ended' = TRUE /\ UNCHANGED <<reg, n, elig, pend>>
\* the new shard's D1 head record may give authority: n = 129, or a boot record (activated inside the window) before the end
PreOK(k) == k = 129 \/ ~ended
Add == /\ ~TwoStep
       /\ \E s \in (1..MAXS) \ reg : \E k \in NewN :
            /\ Authorized /\ (AddPre # "none" => PreOK(k))
            /\ reg' = reg \cup {s} /\ n' = [n EXCEPT ![s] = k] /\ elig' = [elig EXCEPT ![s] = ~ended] /\ UNCHANGED <<ended, pend>>
\* two steps: proposal (authorized, head record k of that moment) ... 21 d ... execution with the head record k2 of that moment;
\* elig = "the shard was activated inside the window" is fixed at proposal (activation precedes the proposal)
Propose == /\ TwoStep /\ pend = 0
           /\ \E s \in (1..MAXS) \ reg : \E k \in NewN :
                /\ Authorized /\ (AddPre # "none" => PreOK(k))
                /\ pend' = s /\ elig' = [elig EXCEPT ![s] = ~ended] /\ UNCHANGED <<reg, n, ended>>
Exec == /\ TwoStep /\ pend # 0
        /\ \E k2 \in NewN :
             /\ (AddPre = "v10" => (k2 = 129 \/ (elig[pend] /\ ~ended)))
             /\ reg' = reg \cup {pend} /\ n' = [n EXCEPT ![pend] = k2] /\ pend' = 0 /\ UNCHANGED <<elig, ended>>
Fall == /\ FallMay /\ \E s \in reg : \E k \in NewN : k # n[s] /\ n' = [n EXCEPT ![s] = k] /\ UNCHANGED <<reg, elig, ended, pend>>
Next == End \/ Add \/ Propose \/ Exec \/ Fall
Spec == Init /\ [][Next]_vars
\* I-69: an executed ADD never takes away a global quorum that existed just before it, and the new shard's D1 has authority
AddKeepsGov == [][(reg' # reg /\ (TwoStep => Authorized)) => Authorized']_vars
AddNewHasAuth == [][(reg' # reg) => \A s \in reg' \ reg : n'[s] = 129 \/ (elig'[s] /\ ~ended')]_vars
InvGov == Authorized
TypeOK == reg \subseteq 1..MAXS
=============================================================================

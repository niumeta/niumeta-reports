------------------------------ MODULE CoreV9Add ------------------------------
(***************************************************************************)
(* ROUND 7.  Joint review v9 R9-M3 (first bullet): ADD(s) and the global   *)
(* quorum `authorized` / markAlive (CORE v9 4.5.3 / 4.5.4).                *)
(* Shards 1..MAXS; each registered shard has a D1 chain whose act[0] has   *)
(* n = 129 (auth) or is a small epoch (auth only inside ITS trust window). *)
(*   ADD(s): authorized by more than half of the registered shards (both   *)
(*           domains; D2 always has authority) + 21 d (abstracted);        *)
(*           checks only that the new shard's head records are fresh and   *)
(*           n compliant (7..129) - NOT that its D1 chain has authority.   *)
(*   bootEligible(s) = FALSE for a shard activated after the first         *)
(*           graduation / the backstop (no trust window: 4.6.6 7.3).       *)
(* authorized  <=>  2 * okCount > shardCount, okCount = shards whose D1    *)
(* and D2 both approve; a D1 chain can approve iff hasAuth.                *)
(***************************************************************************)
EXTENDS Integers, FiniteSets
CONSTANTS MAXS, NewN, EndMay
VARIABLES reg, n, elig, ended
vars == <<reg, n, elig, ended>>
HasAuth(s) == n[s] = 129 \/ (elig[s] /\ ~ended)
OkMax == Cardinality({s \in reg : HasAuth(s)})          \* every chain that may approve does
Authorized == 2 * OkMax > Cardinality(reg)
Init == /\ reg = {1} /\ n = [s \in 1..MAXS |-> IF s = 1 THEN 129 ELSE 0] /\ elig = [s \in 1..MAXS |-> s = 1] /\ ended = FALSE
\* the first graduation / the backstop: from now on newly activated shards have no trust window
End == EndMay /\ ~ended /\ ended' = TRUE /\ UNCHANGED <<reg, n, elig>>
Add == \E s \in (1..MAXS) \ reg : \E k \in NewN :
         /\ Authorized
         /\ reg' = reg \cup {s} /\ n' = [n EXCEPT ![s] = k] /\ elig' = [elig EXCEPT ![s] = ~ended] /\ UNCHANGED ended
Next == End \/ Add
Spec == Init /\ [][Next]_vars
\* an ADD never takes away the global quorum that authorized it
AddKeepsGov == [][(reg' # reg) => Authorized']_vars
InvGov == Authorized
TypeOK == reg \subseteq 1..MAXS
=============================================================================

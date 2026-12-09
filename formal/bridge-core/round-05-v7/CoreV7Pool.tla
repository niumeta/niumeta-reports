------------------------------ MODULE CoreV7Pool ------------------------------
(***************************************************************************)
(* ES-D11-CORE v7 4.6.1 pool condition 5, 4.9 (ExpertAttestRenew; R6-M6,   *)
(* R5-M5).  Appendix C.3 #14 InvPoolNoEvict.  ONE honest seat; Working     *)
(* refuses its daily TEE attestation.  One step = one day.                 *)
(*   age    days since the timestamp of the seat's last ACCEPTED daily     *)
(*          attestation (pool condition: age <= GRACE)                     *)
(*   pend   ages (days since enqueue) of the seat's pending forced         *)
(*          renewals in ForceQueue (one enqueued per day when Forced)      *)
(* Working (the adversary) decides when a forced request is consumed, but  *)
(* an honest chain must consume it before it is FQD = 7 days old (criterion*)
(* Q; otherwise advances are rejected and the bridge stalls / exits).      *)
(* FreshMode "enqueue" (v7): the attestation counts with the enqueue time  *)
(*           at[id];  "consume" (v6): its freshness is judged at the       *)
(*           consumption height (older than ATTF days => rejected)         *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC
CONSTANTS GRACE, Forced, FreshMode, ATTF
FQD == 7
VARIABLES age, pend
vars == <<age, pend>>
Min(a, b) == IF a < b THEN a ELSE b
Init == age = 0 /\ pend = {}
Day(cons) ==
  LET p1   == {a + 1 : a \in pend} \cup (IF Forced THEN {0} ELSE {})
      due  == {a \in p1 : a >= FQD}
      take == cons \cup due
      ok   == {a \in take : FreshMode = "enqueue" \/ a <= ATTF}
      best == IF ok = {} THEN GRACE + 2 ELSE CHOOSE a \in ok : \A b \in ok : a <= b
  IN  /\ age' = Min(Min(age + 1, best), GRACE + 2)
      /\ pend' = p1 \ take
Next == \E cons \in SUBSET {a + 1 : a \in pend} : Day(cons)
Spec == Init /\ [][Next]_vars
TypeOK == age \in 0..(GRACE + 2) /\ pend \subseteq 0..FQD
\* the honest seat never falls out of the pool because Working refuses its attestations
InvPoolNoEvict == age <= GRACE
TrackAge == IF age > TLCGet(1) THEN TLCSet(1, age) /\ PrintT(<<"NEWAGE", age>>) ELSE TRUE
=============================================================================

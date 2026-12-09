------------------------------- MODULE CoreV7Xs -------------------------------
(***************************************************************************)
(* ES-D11-CORE v7 4.6 item 8 (f), item 13 (c), 12.4 item 6 (provisional    *)
(* rule InvXsCouple), R6-L10.  Appendix C.3 #15 InvXsCouple'.  Shards s    *)
(* (witnessed normally), t (its witness is stalled from day StallFrom on:  *)
(* nothing of t matures), u (activated, tier < Cold: not yet pinned).      *)
(* One step = one day = one checkpoint entry of s.  The state of s is      *)
(* CUMULATIVE: xin = cross-shard inflow from t that s has taken in beyond  *)
(* the Xout[t -> s] of t's last MATURED state.                             *)
(* Couple "direct" (12.4 item 6, provisional): an entry of s is postponed  *)
(*        only if it contains new inflow from t beyond t's witnessed       *)
(*        Xout[t -> s];  "global" (mutant): B-2 as an all-shard condition  *)
(* IntoClosed  mutant: L3 accepts a cross-shard transfer into a shard with *)
(*        tier < Cold                                                      *)
(* Xfer   cross-shard transfers t -> s may happen while t is stalled       *)
(***************************************************************************)
EXTENDS Integers, TLC
CONSTANTS Couple, IntoClosed, Xfer, StallFrom, DMAX
VARIABLES d, xin, sStall, uIn, badPostpone, clean
vars == <<d, xin, sStall, uIn, badPostpone, clean>>
Min(a, b) == IF a < b THEN a ELSE b
Init == d = 0 /\ xin = FALSE /\ sStall = 0 /\ uIn = FALSE /\ badPostpone = FALSE /\ clean = TRUE
Day(x, y) ==
  LET tStalled == d >= StallFrom
      xin1 == IF tStalled THEN (xin \/ (x /\ Xfer)) ELSE FALSE        \* a running t witnesses its Xout the same day
      mat  == IF Couple = "direct" THEN ~xin1 ELSE ~tStalled
  IN  /\ d' = Min(d + 1, DMAX)
      /\ xin' = xin1
      /\ sStall' = IF mat THEN 0 ELSE Min(sStall + 1, 9)
      /\ uIn' = (uIn \/ (y /\ IntoClosed))
      \* an entry of s that contains no new inflow from t is postponed
      /\ badPostpone' = (badPostpone \/ (~mat /\ ~xin1))
      /\ clean' = (clean /\ ~xin1)
Next == \E x, y \in BOOLEAN : Day(x, y)
Spec == Init /\ [][Next]_vars
\* C.3 #15 (a): entries of s without new inflow from t mature although t's witness is stalled
InvXsCouple == ~badPostpone
\* C.3 #15 (b) / R6-L10: no value moves into a shard that cannot pay out (tier < Cold)
InvNoIntoClosed == ~uIn
\* observation: does s keep maturing while t is stalled?  (fails as soon as ONE transfer t -> s has happened: the state
\* of s is cumulative, every later entry of s "contains new inflow from t")
ObsSNotStalled == sStall <= 3
=============================================================================

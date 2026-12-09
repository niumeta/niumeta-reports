----------------------------- MODULE CoreV4Latch -----------------------------
(***************************************************************************)
(* ES-D11-CORE v4 4.5.4 / D3 v6 4.3 (review v4 H-4): the D2 committee      *)
(* floor latch under the incumbent-list definition of genesisOnly.         *)
(* One D2 chain (the latch is per chain); one step = one bridge epoch.     *)
(*                                                                         *)
(* NiuMeta side (D3 v6):                                                   *)
(*   eligible set = Ng genesis seats + Ne external seats; per epoch the    *)
(*   net increase is <= max(1, ceil(N/16)); seats may leave freely.        *)
(*   candidate list L = the tickets handed in (any number: withholding     *)
(*   and unavailability are free), "mixed" iff it contains an external.    *)
(*   L_abs = 21 if L is genesis-only and every earlier incumbent list was  *)
(*           genesis-only, else 59                                         *)
(*   formed iff |L| >= max(L_abs, ceil(2 * min(N, Target) / 3)); otherwise *)
(*   the incumbent list stays in office (extension).                       *)
(*   genesisOnly(k) = genesisOnly(k-1) /\ (incumbent list at H_k is a      *)
(*   subset of the genesis key file)                                       *)
(* CRV: a D2 record (n, genesisOnly) written by rotate / re-anchor needs   *)
(*   windowClosed \/ ~genesisOnly => 59 <= n <= 385, else 21 <= n <= 385;  *)
(*   writing genesisOnly = FALSE latches windowClosed.                     *)
(*                                                                         *)
(* Mut: ELIG_DEF  = v3: genesisOnly by ELIGIBLE set, formation floor 21    *)
(*      FLOOR21   = incumbent-list definition but D3 v5 floor max(21, ...) *)
(*      NO_LATCH  = windowClosed follows the last record instead of latching*)
(***************************************************************************)
EXTENDS Integers, FiniteSets

CONSTANTS G0, GMin, NeMax, Target, Mut

VARIABLES Ng, Ne, inc, gOnly, everMixedElig, windowClosed, head, rejected, belowAfterClose

vars == <<Ng, Ne, inc, gOnly, everMixedElig, windowClosed, head, rejected, belowAfterClose>>

Max(a, b) == IF a > b THEN a ELSE b
Min(a, b) == IF a < b THEN a ELSE b
Ceil(a, b) == (a + b - 1) \div b

Init == /\ Ng = G0 /\ Ne = 0
        /\ inc = [n |-> G0, mixed |-> FALSE]      \* genesis committee in office
        /\ gOnly = TRUE /\ everMixedElig = FALSE
        /\ windowClosed = FALSE
        /\ head = [n |-> G0, g |-> TRUE]
        /\ rejected = FALSE /\ belowAfterClose = FALSE

Epoch ==
  \E ng \in {Ng, Max(Ng - 1, GMin)} :
  \E ne \in {x \in 0..NeMax : x <= Ne + Max(1, Ceil(Ng + Ne, 16))} :
  LET N == ng + ne
      need(mixed) == Max(IF "ELIG_DEF" \in Mut \/ "FLOOR21" \in Mut THEN 21
                         ELSE IF ~mixed /\ gOnly THEN 21 ELSE 59,
                         Ceil(2 * Min(N, Target), 3))
  IN
  \* tickets: lg genesis + le external, only the threshold classes matter
  \E mixed \in (IF ne > 0 THEN BOOLEAN ELSE {FALSE}) :
  \E l \in {x \in {0, 20, 21, 58, 59, need(mixed) - 1, need(mixed), ng, N} :
              x >= (IF mixed THEN 1 ELSE 0) /\ x <= (IF mixed THEN N ELSE ng) /\ x <= 385} :
  LET formed == l >= need(mixed)
      inc1   == IF formed THEN [n |-> l, mixed |-> mixed] ELSE inc
      eme1   == everMixedElig \/ ne > 0
      g1     == IF "ELIG_DEF" \in Mut THEN ~eme1 ELSE gOnly /\ ~inc1.mixed
      ok     == IF windowClosed \/ ~g1 THEN inc1.n >= 59 /\ inc1.n <= 385 ELSE inc1.n >= 21 /\ inc1.n <= 385
  IN
  /\ Ng' = ng /\ Ne' = ne /\ inc' = inc1 /\ gOnly' = g1 /\ everMixedElig' = eme1
  \* the honest act[0] members sign rotate(c, record of the incumbent list); CRV accepts or reverts
  /\ rejected' = (rejected \/ ~ok)
  /\ head' = IF ok THEN [n |-> inc1.n, g |-> g1] ELSE head
  /\ windowClosed' = IF ok THEN (IF "NO_LATCH" \in Mut THEN ~g1 ELSE windowClosed \/ ~g1) ELSE windowClosed
  /\ belowAfterClose' = (belowAfterClose \/ (ok /\ windowClosed /\ inc1.n < 59))

Next == Epoch
Spec == Init /\ [][Next]_vars

\* CRV never rejects the record of the committee that NiuMeta put in office (review v4 H-4, cases 1-3)
InvNoReject == ~rejected
\* R-19: once the window has closed, every accepted D2 epoch has n >= 59
InvFloor    == ~belowAfterClose
InvHead     == head.n >= 21 /\ head.n <= 385 /\ (~head.g => head.n >= 59)
\* the window closes exactly when the first mixed list takes office
InvWindow   == windowClosed = ~gOnly \/ "ELIG_DEF" \in Mut
LatchWindow == [][windowClosed => windowClosed']_vars
=============================================================================

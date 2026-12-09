----------------------------- MODULE CoreV9Repin ----------------------------
(***************************************************************************)
(* ROUND 7.  ES-D11-CORE v9 4.6 item 13 (b') (TLA-6 N-8 / N-9), appendix   *)
(* C.1 #6: the directed re-pin slots against a minority that vetoes.       *)
(* Successor of ../v8/CoreV8Repin2.tla.  Time unit = 1 / U day (U = 1: one *)
(* day; U = 2: 12 h).  "age" = age of the old matured state.               *)
(*   proposeRepin  at the times in PD, age <= PROPMAX (v9: 16 d; v8: 18 d),*)
(*                 needs a free slot (SLOTS = 4)                           *)
(*   executeRepin  time in [p + 21 d, min(p + 30 d, 39 d)], no valid veto, *)
(*                 and the post-void delay VOID_DELAY = 3 d counted        *)
(*                 VoidCnt = "last":  from the LAST voided veto (v8)       *)
(*                 VoidCnt = "first": from the FIRST voided veto of this   *)
(*                                    proposal, once (v9, CRV.firstVoidAt) *)
(*   veto          one minority group (an m epoch: once; banned by the     *)
(*                 void) vetoes EVERY pending proposal; it is voided VLAT  *)
(*                 units later; VB groups at the start, VADD more every    *)
(*                 VRP units (0: none) up to a bank of VCAP                *)
(* Inside a step: proposal -> adversary veto -> honest execution -> expiry.*)
(* All constants below are in days and multiplied by U.                    *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC
CONSTANTS U, PD, SLOTS, VB, VRP, VADD, VCAP, VLAT, PROPMAX, VoidCnt, LandBy
VARIABLES day, st, vu, fv, lv, vb, inst, full, used
vars == <<day, st, vu, fv, lv, vb, inst, full, used>>
AGEMAX == 39 * U
TL == 21 * U
SETTTL == 30 * U
VD == 3 * U
Hi(p) == IF p + SETTTL < AGEMAX THEN p + SETTTL ELSE AGEMAX
Init == /\ day = 0 /\ st = [p \in PD |-> "none"] /\ vu = [p \in PD |-> 0] /\ fv = [p \in PD |-> -1] /\ lv = [p \in PD |-> -1]
        /\ vb = VB /\ inst = -1 /\ full = FALSE /\ used = 0
Pend(s) == {p \in PD : s[p] = "pend"}
Step(veto) ==
  LET d    == day + 1
      vb1  == IF VRP > 0 /\ d % VRP = 0 THEN (IF vb + VADD < VCAP THEN vb + VADD ELSE (IF vb > VCAP THEN vb ELSE VCAP)) ELSE vb
      canP == d \in PD /\ d <= PROPMAX * U /\ Cardinality(Pend(st)) < SLOTS
      st1  == IF canP THEN [st EXCEPT ![d] = "pend"] ELSE st
      vOK  == veto /\ vb1 > 0 /\ Pend(st1) # {}
      vu1  == IF vOK THEN [p \in PD |-> IF st1[p] = "pend" THEN d + VLAT ELSE vu[p]] ELSE vu
      fv1  == IF vOK THEN [p \in PD |-> IF st1[p] = "pend" /\ fv[p] = -1 THEN d + VLAT ELSE fv[p]] ELSE fv
      lv1  == IF vOK THEN [p \in PD |-> IF st1[p] = "pend" THEN d + VLAT ELSE lv[p]] ELSE lv
      dly(p) == IF VoidCnt = "first" THEN fv1[p] ELSE lv1[p]
      ready == {p \in Pend(st1) : d >= p + TL /\ d <= Hi(p) /\ d >= vu1[p] /\ (dly(p) = -1 \/ d >= dly(p) + VD)}
      top  == IF ready = {} THEN -1 ELSE CHOOSE p \in ready : \A x \in ready : x <= p
      st2  == [p \in PD |-> IF p \in ready THEN "done" ELSE IF st1[p] = "pend" /\ d >= Hi(p) THEN "exp" ELSE st1[p]]
  IN /\ day' = d /\ vb' = (IF vOK THEN vb1 - 1 ELSE vb1) /\ st' = st2 /\ vu' = vu1 /\ fv' = fv1 /\ lv' = lv1
     /\ inst' = (IF ready = {} THEN inst ELSE IF top > inst THEN top ELSE inst)
     /\ full' = (full \/ (d \in PD /\ d <= PROPMAX * U /\ ~canP))
     /\ used' = (IF vOK THEN used + 1 ELSE used)
\* once a pin is installed the question is answered: stop branching (state-space reduction)
Next == day < AGEMAX + 2 /\ (IF inst # -1 THEN Step(FALSE) ELSE \E veto \in BOOLEAN : Step(veto))
Spec == Init /\ [][Next]_vars
TypeOK == vb >= 0 /\ inst \in PD \cup {-1}
\* at least one pin takes effect inside the 39 d line
InvRepinLands == day > AGEMAX => inst # -1
PinMonotone == [][inst' >= inst]_vars
InvSlotFree == ~full
\* margin: some pin has taken effect by LandBy days (cfg)
InvLandsBy == day > LandBy * U => inst # -1
=============================================================================

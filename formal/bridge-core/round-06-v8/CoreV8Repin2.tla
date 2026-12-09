----------------------------- MODULE CoreV8Repin2 ----------------------------
(***************************************************************************)
(* ES-D11-CORE v8 4.6 item 13 (b) (review v7 R7-M5, TLA-5 L-6), I-51,      *)
(* appendix C.2 #27, C.4 #42: the directed re-pin slots against a minority *)
(* that vetoes (each veto is voided VLAT days later; execution then waits  *)
(* VOID_DELAY = 3 d).  One step = one day; "age" = age of the old matured  *)
(* state t_old(s) (= days since the stall began).                          *)
(*   proposeRepin  at the days in PD, age <= REPIN_STATE_AGE_MAX - 21 = 18,*)
(*                 needs a free slot (SLOTS = 4; 1 = v7)                   *)
(*   executeRepin  day in [p + 21, min(p + 30, 39)] (set validity / (d2):  *)
(*                 30 d from tau*; age test: 39), no valid veto, day >=    *)
(*                 lastVoidAt + 3                                          *)
(*   veto          one minority group (an m epoch: once, banned after the  *)
(*                 void) vetoes EVERY pending proposal (the same signer set*)
(*                 may veto several h before any of them is voided);       *)
(*                 VB groups at the start, VADD more every VRP days (0: no)*)
(*                 up to a bank of VCAP (an epoch can issue a veto only up *)
(*                 to epoch age 26 d: about 4 weekly epochs per chain)     *)
(* Inside a day: proposal -> adversary veto -> honest execution -> expiry. *)
(* Install = "later": only a pin with a later c* replaces (v8);            *)
(*           "any": the executed pin is installed (negative control).      *)
(***************************************************************************)
EXTENDS Integers, FiniteSets
CONSTANTS PD, SLOTS, VB, VRP, VADD, VCAP, VLAT, Install, ExecOrder
VARIABLES day, st, blk, vb, inst, older, full
vars == <<day, st, blk, vb, inst, older, full>>
AGEMAX == 39
TL == 21
SETTTL == 30
VD == 3
Hi(p) == IF p + SETTTL < AGEMAX THEN p + SETTTL ELSE AGEMAX
Init == day = 0 /\ st = [p \in PD |-> "none"] /\ blk = [p \in PD |-> 0] /\ vb = VB /\ inst = -1 /\ older = FALSE /\ full = FALSE
Pend(s) == {p \in PD : s[p] = "pend"}
Step(veto, ex) ==
  LET d    == day + 1
      vb1  == IF VRP > 0 /\ d % VRP = 0 THEN (IF vb + VADD < VCAP THEN vb + VADD ELSE (IF vb > VCAP THEN vb ELSE VCAP)) ELSE vb
      canP == d \in PD /\ d <= AGEMAX - TL /\ Cardinality(Pend(st)) < SLOTS
      st1  == IF canP THEN [st EXCEPT ![d] = "pend"] ELSE st
      vOK  == veto /\ vb1 > 0 /\ Pend(st1) # {}
      blk1 == IF vOK THEN [p \in PD |-> IF st1[p] = "pend" THEN d + VLAT + VD ELSE blk[p]] ELSE blk
      ready == {p \in Pend(st1) : d >= p + TL /\ d <= Hi(p) /\ d >= blk1[p]}
      \* honest executes what is executable (ExecOrder "all": every ready slot, ascending; "one": the adversary picks)
      exs  == IF ready = {} THEN {} ELSE IF ExecOrder = "all" THEN ready ELSE {ex} \cap ready
      top  == IF exs = {} THEN -1 ELSE CHOOSE p \in exs : \A x \in exs : x <= p
      low  == IF exs = {} THEN -1 ELSE CHOOSE p \in exs : \A x \in exs : x >= p
      st2  == [p \in PD |-> IF p \in exs THEN "done" ELSE IF st1[p] = "pend" /\ d >= Hi(p) THEN "exp" ELSE st1[p]]
  IN /\ day' = d /\ vb' = (IF vOK THEN vb1 - 1 ELSE vb1) /\ st' = st2 /\ blk' = blk1
     /\ inst' = (IF exs = {} THEN inst ELSE IF Install = "later" THEN (IF top > inst THEN top ELSE inst) ELSE low)
     /\ older' = (older \/ (exs # {} /\ Install # "later" /\ low < inst))
     /\ full' = (full \/ (d \in PD /\ d <= AGEMAX - TL /\ ~canP))
Next == day < AGEMAX + 2 /\ \E veto \in BOOLEAN : \E ex \in PD : Step(veto, ex)
Spec == Init /\ [][Next]_vars
TypeOK == vb >= 0 /\ inst \in PD \cup {-1}
\* at least one pin takes effect inside the 39 d line
InvRepinLands == day > AGEMAX => inst # -1
\* only a later pin replaces an installed one
InvLaterPin == ~older
PinMonotone == [][inst' >= inst]_vars
\* a weekly honest proposal always finds a free slot
InvSlotFree == ~full
ProbeNoPin == inst = -1
=============================================================================

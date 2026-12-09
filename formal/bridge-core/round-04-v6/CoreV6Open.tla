----------------------------- MODULE CoreV6Open -----------------------------
(***************************************************************************)
(* ES-D11-CORE v6 4.6 item 14 (D4-17): the opening latch of one shard.     *)
(* Appendix C.3 #11 InvNoOneWay, #12 InvOpenDeterministic, #19             *)
(* InvDegradedDeposit.  One step = one balance window.  Small model.       *)
(*   ready   PV-11 bridge_open_ready of the witnessed checkpoint (L3 rule, *)
(*           latched on the NiuMeta side)                                  *)
(*   cnt     registry counter: consecutive windows with a directly         *)
(*           witnessed, matured checkpoint whose set had n >= 232 and      *)
(*           >= 95 % signers (reset by any window that misses)             *)
(*   open    the latch (never falls back)                                  *)
(*   deg     setDegraded: the installed set has n < 232                    *)
(* depositCheck = open /\ ~deg /\ fresh (the age / freeze conditions of    *)
(* the other items, abstracted as "fresh"); a leaf is payable iff open /\  *)
(* a witnessed matured checkpoint covers it ("wm": this window has one).   *)
(* Mut: "TWOBITS"  deposits have their own bit, set when ready (R5-M7)     *)
(*      "GOVSET"   a role may set open                                     *)
(*      "DEGPAY"   a degraded window also stops payouts                    *)
(*      "DEGCLOSE" a degraded window clears open                           *)
(***************************************************************************)
EXTENDS Integers, TLC

CONSTANTS K_OPEN, Mut
VARIABLES ready, cnt, open, depBit, deg, wm, dep, pay, lastOK, payStop
vars == <<ready, cnt, open, depBit, deg, wm, dep, pay, lastOK, payStop>>

Init == /\ ready = FALSE /\ cnt = 0 /\ open = FALSE /\ depBit = FALSE /\ deg = FALSE /\ wm = FALSE
        /\ dep = FALSE /\ pay = FALSE /\ lastOK = FALSE /\ payStop = 0

\* one window: environment / adversary choices: rdy (the L3 rule becomes true), big (n >= 232), full (>= 95 % signed),
\* w (this window's checkpoint is witnessed and matures), fresh, gov (a role tries to set the latch)
Win(rdy, big, full, w, fresh, gov) ==
  LET ready1 == ready \/ rdy
      cnt1   == IF w /\ big /\ full THEN (IF cnt < K_OPEN THEN cnt + 1 ELSE cnt) ELSE 0
      d417   == w /\ ready1 /\ cnt1 >= K_OPEN            \* D4-17: evaluated in advanceSets when the set is installed
      open1  == IF "DEGCLOSE" \in Mut /\ ~big THEN FALSE
                ELSE open \/ d417 \/ ("GOVSET" \in Mut /\ gov)
      depB1  == depBit \/ ("TWOBITS" \in Mut /\ ready1)
      deg1   == ~big
      dep1   == (IF "TWOBITS" \in Mut THEN depB1 ELSE open1) /\ ~deg1 /\ fresh
      pay1   == open1 /\ w /\ ~("DEGPAY" \in Mut /\ deg1)
  IN /\ ready' = ready1 /\ cnt' = cnt1 /\ open' = open1 /\ depBit' = depB1 /\ deg' = deg1 /\ wm' = w
     /\ dep' = dep1 /\ pay' = pay1
     /\ lastOK' = d417
     \* consecutive windows in which the shard is open, its checkpoint is witnessed and matured, yet nothing is payable
     /\ payStop' = IF open1 /\ w /\ ~pay1 THEN (IF payStop < 3 THEN payStop + 1 ELSE 3) ELSE 0

Next == \E rdy \in BOOLEAN : \E big \in BOOLEAN : \E full \in BOOLEAN : \E w \in BOOLEAN : \E fresh \in BOOLEAN :
        \E gov \in BOOLEAN : Win(rdy, big, full, w, fresh, gov)
Spec == Init /\ [][Next]_vars

\* #11 I-37: deposits are accepted only on a shard whose latch is open (never a one-way bridge)
InvNoOneWay == dep => open
\* #11: the latch is monotone
OpenMonotone == [][open => open']_vars
\* #12: the latch flips only in a step in which the D4-17 conditions hold
OpenDeterministic == [][(~open /\ open') => lastOK']_vars
\* #19: in a degraded window deposits are off; payouts are not stopped by degradation; the latch does not fall back
InvDegradedDeposit == deg => ~dep
InvDegradedPay     == payStop = 0
\* reachability probes
InvNeverOpen == ~open
InvNeverDepAfterDeg == TRUE
=============================================================================

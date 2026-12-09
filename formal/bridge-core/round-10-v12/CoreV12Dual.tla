------------------------------ MODULE CoreV12Dual ------------------------------
(***************************************************************************)
(* ROUND 10 reviewer switch (C.2 #14): ConfLazy = TRUE: a conflict may go unreported (rep).  FALSE: CoreV11Dual. *)
(***************************************************************************)
(* ROUND 9 (C.2 #15 = TLA-8 B #18).  CoreV9Dual (two-layer witness gate of *)
(* ONE shard, one step = one balance window) + the v10 / v11 rules:        *)
(*   latch     q.witnessed := witE /\ (witG \/ ~grLatched); the latch is   *)
(*             set after RUNL consecutive matured entries that carry the   *)
(*             recheck (n >= GR_LATCH_N /\ GF_CAN_SIGN = 0 is abstracted   *)
(*             into the permission lt), never cleared.  Latch0 = TRUE is   *)
(*             the v9 conjunction from genesis.                            *)
(*   conflict  (ConfOn) D4-14 / D4-22: two valid signatures of different   *)
(*             content for the same entry (two expert witnesses, two       *)
(*             rechecks, or one of each) => evidence-type stop: nothing    *)
(*             matures until a directed re-pin; "stop only": no entry is   *)
(*             consumed and no set is written in that step.  ConfTTL: a    *)
(*             conflict report accepts only sets inside their validity     *)
(*             (FALSE = mutation: the threshold keys of an expired set -   *)
(*             OldKeys, held by an outsider - count as well).              *)
(*   custody   (Custody) the two next sets are installed from the PV of    *)
(*             the matured entry: a consumed forged digest installs sets   *)
(*             of the forger (fake), whose signatures the forger makes.    *)
(*   GOff      the honest recheck layer may be absent in a window (before  *)
(*             the latch that does not block: RecheckAbsent).              *)
(* ConfOn = FALSE /\ Custody = FALSE /\ Latch0 = TRUE /\ LatchMay = FALSE  *)
(* /\ GOff = FALSE /\ OldKeys = FALSE is the state graph of CoreV9Dual.    *)
(* GateMode "v11" | "single" (the E signature alone) | "flags" (two flags  *)
(* not bound to one digest).  RepinMode "both" | "Eonly".                  *)
(***************************************************************************)
EXTENDS Integers
CONSTANTS TTL, RP, TMAX, AdvLayer, GateMode, RepinMode, Latch0, LatchMay, RUNL, GOff, OldKeys, ConfOn, ConfTTL, Custody, ConfLazy
VARIABLES w, eSet, gSet, consumed, forged, stall, repinned, since,
          latched, lrun, fake, stopped, forgedPost, forgedG, gWriteBad, stopMoved, absBlockPre
vars == <<w, eSet, gSet, consumed, forged, stall, repinned, since,
          latched, lrun, fake, stopped, forgedPost, forgedG, gWriteBad, stopMoved, absBlockPre>>
Init == /\ w = 0 /\ eSet = 0 /\ gSet = 0 /\ consumed = 0 /\ forged = FALSE /\ stall = 0 /\ repinned = FALSE /\ since = 0
        /\ latched = Latch0 /\ lrun = 0 /\ fake = FALSE /\ stopped = FALSE /\ forgedPost = FALSE /\ forgedG = FALSE
        /\ gWriteBad = FALSE /\ stopMoved = FALSE /\ absBlockPre = FALSE
Subs == {{}, {"t"}, {"f"}, {"t", "f"}}
Step(sE, sG, pick, rp, off, old, lt, rep) ==
  LET t   == w + 1
      eOK == t - eSet <= TTL
      gOK == t - gSet <= TTL
      sigE == IF ~eOK THEN {} ELSE IF AdvLayer = "E" \/ fake THEN sE ELSE IF AdvLayer = "off" /\ ~repinned /\ sE = {} THEN {} ELSE {"t"}
      gAdv == AdvLayer = "G" \/ fake
      sigG == IF ~gOK THEN {} ELSE IF gAdv THEN sG
              ELSE IF (AdvLayer = "off" /\ ~repinned /\ sG = {}) \/ (GOff /\ off) THEN {} ELSE {"t"}
      gHon == gOK /\ ~gAdv /\ sigG = {"t"}
      oldc == OldKeys /\ old /\ ~ConfTTL /\ (sigE \cup sigG) # {}
      conf == ConfOn /\ (rep \/ ~ConfLazy) /\ ((\E a \in sigE, b \in sigG : a # b) \/ sigE = {"t", "f"} \/ sigG = {"t", "f"} \/ oldc)
      can  == IF GateMode = "v11" THEN (IF latched THEN sigE \cap sigG ELSE sigE)
              ELSE IF GateMode = "single" THEN sigE
              ELSE (IF sigE # {} /\ (sigG # {} \/ ~latched) THEN sigE \cup sigG ELSE {})
      mat  == ~conf /\ ~stopped /\ can # {}
      dig  == IF pick \in can THEN pick ELSE CHOOSE d \in can : TRUE
      witG == mat /\ dig \in sigG
      doRp == rp /\ ~mat /\ stall + 1 >= RP
      lr2  == IF latched \/ ~LatchMay THEN lrun ELSE IF mat THEN (IF witG /\ lt THEN lrun + 1 ELSE 0) ELSE lrun
      eS2  == IF mat \/ doRp THEN t ELSE eSet
      gS2  == IF mat \/ (doRp /\ RepinMode = "both") THEN t ELSE gSet
  IN /\ w' = t
     /\ consumed' = (IF mat THEN consumed + 1 ELSE consumed)
     /\ forged' = (forged \/ (mat /\ dig = "f"))
     /\ stall' = (IF mat THEN 0 ELSE stall + 1)
     /\ eSet' = eS2 /\ gSet' = gS2
     /\ repinned' = (repinned \/ doRp)
     /\ since' = (IF doRp THEN 0 ELSE IF repinned /\ ~mat THEN since + 1 ELSE IF mat THEN 0 ELSE since)
     /\ lrun' = lr2 /\ latched' = (latched \/ (LatchMay /\ lr2 >= RUNL))
     /\ fake' = (IF ~Custody THEN FALSE ELSE IF doRp THEN FALSE ELSE IF mat THEN dig = "f" ELSE fake)
     /\ stopped' = (IF doRp THEN FALSE ELSE stopped \/ conf)
     \* I-52 after the latch; before the latch: a forged digest is consumed only in a window the honest recheck layer did not sign
     /\ forgedPost' = (forgedPost \/ (mat /\ dig = "f" /\ latched /\ ~fake))
     /\ forgedG' = (forgedG \/ (mat /\ dig = "f" /\ gHon))
     \* D4-21: grSets is written only by a matured entry (after the latch: one both layers signed) or an executed pin
     /\ gWriteBad' = (gWriteBad \/ (gS2 # gSet /\ ~doRp /\ ~(mat /\ (~latched \/ fake \/ (dig \in sigE /\ dig \in sigG)))))
     \* "stop only": the step that sets the stop consumes nothing and writes no set
     /\ stopMoved' = (stopMoved \/ (conf /\ (mat \/ (~doRp /\ (eS2 # eSet \/ gS2 # gSet)))))
     \* before the latch the absence of the recheck never blocks a honest expert digest
     /\ absBlockPre' = (absBlockPre \/ (~latched /\ ~fake /\ ~stopped /\ ~conf /\ "t" \in sigE /\ sigG = {} /\ ~mat))
Next == w < TMAX /\ \E sE \in Subs, sG \in Subs, pick \in {"t", "f"}, rp \in BOOLEAN,
                       off \in (IF GOff THEN BOOLEAN ELSE {FALSE}), old \in (IF OldKeys THEN BOOLEAN ELSE {FALSE}),
                       lt \in (IF LatchMay THEN BOOLEAN ELSE {FALSE}),
                       rep \in (IF ConfLazy THEN BOOLEAN ELSE {TRUE}) : Step(sE, sG, pick, rp, off, old, lt, rep)
Spec == Init /\ [][Next]_vars
TypeOK == w \in 0..TMAX /\ lrun \in 0..TMAX
\* ---- round 7 (regression) ----
InvDualGate == ~forged
InvSetTtlPair == eSet = gSet
InvNoFrozenDual == (AdvLayer = "off" /\ repinned) => since <= 1
ProbeNoStall == stall <= TTL
\* ---- round 9 ----
\* I-52 v10: after the latch no forged digest is consumed while at most one layer is captured
InvDualGateLatched == ~forgedPost
\* before the latch the cross-conflict rule is the counter-proof: no forged digest matures in a window the honest recheck signed
InvForgedNeedsGAbsent == ~forgedG
\* GR 9.4 #3 / D4-21
InvSetCustodyG == ~gWriteBad /\ (fake => forged)
\* GR 9.4 #7 / D4-22: stop only; nobody without a currently valid threshold key can set it
InvCrossConflictStopOnly == ~stopMoved /\ (AdvLayer = "off" => ~stopped)
InvLatchMonotone == [][latched => latched']_vars
InvPreLatchAbsentNoBlock == ~absBlockPre
ProbeNoLatch == ~latched
ProbeNoForgedPreLatch == ~(forged /\ ~forgedPost)
ProbeNoStop == ~stopped
=============================================================================

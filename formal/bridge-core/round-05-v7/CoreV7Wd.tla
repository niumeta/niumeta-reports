------------------------------- MODULE CoreV7Wd -------------------------------
(***************************************************************************)
(* ES-D11-CORE v7 4.5.3 note 12 (TLA-4 K-1 / K-2), appendix C.1 #3 - #5:   *)
(* stop() / resume(c, i, W, V) of ONE epoch entry at real size (N seats, A *)
(* the attacker's), signer sets as class counts (seat symmetry; as         *)
(* ../v6/CoreV6Wd.tla), but in SUB-DAY steps: one step = 1 / SPD day, so   *)
(* that "does the same-epoch void land inside STOP_GRACE counted from      *)
(* stopSince" is a state property instead of a rounding switch (Quick).    *)
(*   hin / ain   honest / attacker seats inside stopSet                    *)
(*   hbn / abn   honest / attacker seats banned in this epoch              *)
(* Rule = "V7"   v7: withdraw and void bound to (k, stopSeq); both in one  *)
(*               call.  Honest signers of a stop that the attacker's       *)
(*               quorum joined ("merged") do not leave on their own: once  *)
(*               the reason has been false for more than HOLD steps and    *)
(*               the void quorum is collected (VL steps after the reason   *)
(*               went; the signers inside count, they leave in the same    *)
(*               call) one resume(W, V) erases the stop.  Joins / leaves   *)
(*               do not invalidate collected signatures.                   *)
(*        "SEQ2" v7 binding, but two separate calls (honest signers leave  *)
(*               after HOLD, the void follows when collected)              *)
(*        "V6"   v6 text: void bound to stopSetHash: only seats outside    *)
(*               stopSet sign, collection starts once the honest signers   *)
(*               have left, and EVERY change of stopSet (join, partial     *)
(*               leave) restarts it; two calls                             *)
(* LateRule: when is a trace (72 h + LIVE_STREAK tail, or a stood stop)    *)
(*   NOT attributable to the adversary - the premise of InvNoNewLever:     *)
(*   "since"    v7 RESUME-3: (age of stopSince when the reason went) +     *)
(*              max(HOLD, VL) >= STOP_GRACE                                *)
(*   "voidable" v6 RESUME-3 (latency counted from "voidable", any VL <     *)
(*              STOP_GRACE complies): only when the honest signers alone   *)
(*              would have left a trace: (length of the reason) + HOLD >=  *)
(*              STOP_GRACE                                                 *)
(* Inside a step: reason -> adversary (join / start / renew; submit the    *)
(* honest withdrawals that exist; withdraw its own) -> honest stop / merge *)
(* / renew -> honest resume -> void -> expiry.                             *)
(***************************************************************************)
EXTENDS Integers, TLC

CONSTANTS N, T_STOP, MAJ, A, HS, SPD, HOLD, VL, Rule, LateRule, AdvWd, Fine, PreStart, CondMax, CountRst

VARIABLES cond, cl, fd, hbud, on, su, sa, hin, hbn, ain, abn, hfd, ve, tailRem, bl, uf, nst, qf,
          late, lateCL, nrst, brakeLost
vars == <<cond, cl, fd, hbud, on, su, sa, hin, hbn, ain, abn, hfd, ve, tailRem, bl, uf, nst, qf,
          late, lateCL, nrst, brakeLost>>

GR     == SPD            \* STOP_GRACE = 24 h
TTL    == 7 * SPD        \* STOP_TTL
STREAK == 7 * SPD        \* LIVE_STREAK (the 72 h supply wait lies inside it)
ISSUE  == SPD            \* STOP_ISSUE_WINDOW
FDCAP  == HOLD + 1
BLCAP  == STREAK + GR
RSTCAP == 50
ASSUME HS <= N - A /\ HS >= T_STOP /\ A < MAJ /\ VL < GR /\ HOLD < GR
ASSUME Rule \in {"V7", "SEQ2", "V6"} /\ LateRule \in {"since", "voidable"}
Min(a, b) == IF a < b THEN a ELSE b
Max(a, b) == IF a > b THEN a ELSE b
LAT == Max(HOLD, VL)

Init == /\ cond = FALSE /\ cl = 0 /\ fd = FDCAP /\ hbud = 1 /\ on = FALSE /\ su = 0 /\ sa = 0
        /\ hin = 0 /\ hbn = 0 /\ ain = 0 /\ abn = 0 /\ hfd = ISSUE + 1 /\ ve = 0 /\ tailRem = 0 /\ bl = 0 /\ uf = 0
        /\ nst = 0 /\ qf = FALSE /\ late = FALSE /\ lateCL = FALSE /\ nrst = 0 /\ brakeLost = FALSE

Step(c1, k, renew, r, hx) ==
  LET fd1   == IF c1 THEN 0 ELSE Min(fd + 1, FDCAP)            \* 1 at the first step with the reason false
      \* ---- adversary: start / join / renew ----
      aFree == A - ain - abn
      hfresh == hfd <= ISSUE /\ hin > 0
      joinOK == k >= 1 /\ k <= aFree /\
                (IF on THEN (k + ain >= T_STOP \/ (hfresh /\ k + ain + hin >= T_STOP))
                       ELSE k >= T_STOP /\ (PreStart \/ hbud = 0))
      kk    == IF joinOK THEN k ELSE 0
      onA   == on \/ kk > 0
      ainA  == ain + kk
      saA   == IF on THEN sa ELSE 0
      newQ  == onA /\ ainA >= T_STOP /\ ~(on /\ qf)
      suA   == IF (kk > 0 \/ (renew /\ onA)) /\ ainA >= T_STOP THEN TTL ELSE IF on THEN su ELSE IF kk > 0 THEN TTL ELSE 0
      \* ---- adversary: submit the honest withdrawals that have been signed (reason false for more than HOLD) ----
      hxOK  == hx /\ onA /\ hin > 0 /\ ~c1 /\ fd1 > HOLD
      hinX  == IF hxOK THEN 0 ELSE hin
      hbnX  == hbn + (IF hxOK THEN hin ELSE 0)
      \* ---- adversary: withdraw r of its own signers ----
      rv    == IF r = -1 THEN ainA ELSE r
      rOK   == AdvWd /\ onA /\ rv >= 1 /\ rv <= ainA
      rr    == IF rOK THEN rv ELSE 0
      ainB  == ainA - rr
      abnB  == abn + rr
      endB  == (rr > 0 \/ hxOK) /\ hinX + ainB < T_STOP
      onB   == onA /\ ~endB
      hinB  == IF endB THEN 0 ELSE hinX
      hbnB  == IF endB THEN hbnX + hinX ELSE hbnX
      ainC  == IF endB THEN 0 ELSE ainB
      abnC  == IF endB THEN abnB + ainB ELSE abnB
      chgA  == on /\ onB /\ (kk > 0 \/ rr > 0 \/ hxOK)
      \* ---- honest: stop / merge / renew while the reason holds ----
      hFree == N - A - hinB - hbnB
      hNew  == c1 /\ hinB = 0 /\ hFree >= HS
      hRen  == c1 /\ hinB >= T_STOP
      onD   == onB \/ hNew
      hinD  == IF hNew THEN HS ELSE hinB
      suD   == IF hNew \/ (hRen /\ onB) THEN TTL ELSE IF onB THEN suA ELSE 0
      saD   == IF onB THEN saA ELSE 0
      hfdD  == IF hNew \/ (hRen /\ onB) THEN 0 ELSE Min(hfd + 1, ISSUE + 1)
      chgD  == chgA \/ (hNew /\ onB)
      \* ---- honest: withdrawal on its own (not merged, or the two-call rules) ----
      merged == ainC >= T_STOP
      wSep  == onD /\ hinD > 0 /\ ~c1 /\ fd1 > HOLD /\ (~merged \/ Rule # "V7")
      hinE  == IF wSep THEN 0 ELSE hinD
      hbnE  == hbnB + (IF wSep THEN hinD ELSE 0)
      endE  == wSep /\ ainC < T_STOP
      onE   == onD /\ ~endE
      ainE  == IF endE THEN 0 ELSE ainC
      abnE  == IF endE THEN abnC + ainC ELSE abnC
      chgE  == chgD \/ (wSep /\ ~endE)
      \* ---- same-epoch void ----
      nonS  == IF Rule = "V6" THEN N - A - hinE ELSE N - A
      inS   == IF Rule = "V6" THEN hinE + ainE ELSE ainE
      elig  == onE /\ ~c1 /\ nonS > inS /\ nonS >= MAJ
      ve0   == IF Rule = "V6" /\ chgE THEN 0 ELSE ve
      void  == elig /\ ve0 >= VL /\ (hinE = 0 \/ (Rule = "V7" /\ fd1 > HOLD))
      onG   == onE /\ ~void
      hinG  == IF void THEN 0 ELSE hinE
      ainG  == IF void THEN 0 ELSE ainE
      hbnG  == IF void THEN hbnE + hinE ELSE hbnE
      abnG  == IF void THEN abnE + ainE ELSE abnE
      \* ---- expiry, tails ----
      on2   == onG /\ suD > 1
      tail1 == IF (endB /\ saA >= GR) \/ (endE /\ saD >= GR) \/ (onG /\ suD = 1 /\ saD + 1 >= GR) THEN STREAK
               ELSE IF tailRem > 0 THEN tailRem - 1 ELSE 0
      sa2   == Min(saD + 1, GR)
      blocked == (on2 /\ sa2 >= GR) \/ tail1 > 0
      \* the reason goes in this step while a stop with honest signers is in effect
      goes  == cond /\ ~c1 /\ onA /\ hin > 0
  IN
  /\ cond' = c1
  /\ cl' = IF c1 THEN (IF cond THEN Min(cl + 1, CondMax) ELSE 1) ELSE 0
  /\ fd' = fd1
  /\ hbud' = IF c1 /\ ~cond THEN hbud - 1 ELSE hbud
  /\ on' = on2
  /\ su' = IF on2 THEN suD - 1 ELSE 0
  /\ sa' = IF on2 THEN sa2 ELSE 0
  /\ hin' = IF on2 THEN hinG ELSE 0
  /\ ain' = IF on2 THEN ainG ELSE 0
  /\ hbn' = hbnG
  /\ abn' = abnG
  /\ hfd' = IF on2 THEN hfdD ELSE ISSUE + 1
  /\ ve' = IF elig /\ ~void THEN Min(ve0 + 1, VL) ELSE 0
  /\ tailRem' = tail1
  /\ bl' = IF ~c1 /\ blocked THEN Min(bl + 1, BLCAP) ELSE 0
  /\ uf' = IF on2 /\ ~c1 THEN Min(uf + 1, LAT + 3) ELSE 0
  /\ nst' = IF c1 THEN 0 ELSE IF newQ THEN Min(nst + 1, 3) ELSE nst
  /\ qf' = (on2 /\ ((on /\ qf) \/ ainA >= T_STOP))
  /\ late' = (late \/ (goes /\ (IF LateRule = "since" THEN saA + LAT >= GR ELSE cl + HOLD >= GR)))
  /\ lateCL' = (lateCL \/ (cond /\ ~c1 /\ cl + LAT >= GR))
  /\ nrst' = IF ~CountRst THEN 0 ELSE IF Rule = "V6" /\ chgE /\ ve > 0 /\ onE THEN Min(nrst + 1, RSTCAP) ELSE nrst
  /\ brakeLost' = (brakeLost \/ (endB /\ c1 /\ hin >= T_STOP))

Ks == {0, A} \cup (IF Fine THEN {1} ELSE {}) \cup (IF T_STOP - ain > 0 /\ T_STOP - ain <= A THEN {T_STOP - ain} ELSE {})
Rs == {0} \cup (IF AdvWd THEN {-1} \cup (IF Fine THEN {1} ELSE {}) ELSE {})
Next == \E c1 \in (IF cond THEN (IF cl < CondMax THEN BOOLEAN ELSE {FALSE}) ELSE (IF hbud > 0 THEN BOOLEAN ELSE {FALSE})) :
        \E k \in Ks : \E renew \in BOOLEAN : \E r \in Rs : \E hx \in (IF AdvWd THEN BOOLEAN ELSE {FALSE}) :
           Step(c1, Min(k, A - ain - abn), renew, r, hx)
Spec == Init /\ [][Next]_vars

TypeOK == /\ hin \in 0..(N - A) /\ hbn \in 0..(N - A) /\ ain \in 0..A /\ abn \in 0..A
          /\ hin + hbn <= N - A /\ ain + abn <= A /\ su \in 0..TTL /\ sa \in 0..GR
\* C.1 #3 (K-1): observe() is blocked with the reason false (stood stop or LIVE_STREAK tail) only when the node rule
\* could not have been met (LateRule): the adversary's joins / leaves / own withdrawals add no trace
InvNoNewLever == bl > 0 => late
\* C.1 #5 ("the attacker starts first"): the same with the premise "the reason itself lasted too long"
InvNoTraceCL  == bl > 0 => lateCL
\* the attacker cannot end a stop that carries an honest quorum while its reason holds
InvBrake   == ~brakeLost
\* with the reason false a stop instance is in effect for at most max(HOLD, VL) + 1 consecutive steps
InvRelease == uf <= LAT + 1
\* while the reason stays false the attacker's quorum enters at most one stop instance
InvOnce    == nst <= 1
\* C.1 #4: no collected void signature is ever invalidated by a set change
InvNoReset == nrst = 0
TrackBlk == IF bl > TLCGet(2) THEN TLCSet(2, bl) /\ PrintT(<<"NEWBLK", bl>>) ELSE TRUE
TrackRst == IF nrst > TLCGet(3) THEN TLCSet(3, nrst) /\ PrintT(<<"NEWRST", nrst>>) ELSE TRUE
TrackUf  == IF uf > TLCGet(1) THEN TLCSet(1, uf) /\ PrintT(<<"NEWHOLD", uf>>) ELSE TRUE
=============================================================================

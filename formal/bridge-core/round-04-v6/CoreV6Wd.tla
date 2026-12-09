------------------------------- MODULE CoreV6Wd -------------------------------
(***************************************************************************)
(* ES-D11-CORE v6 4.5.3 note 12 (TLA-3 J-1): resume() withdraw branch,     *)
(* one epoch entry of N seats, A of them the attacker's.  Successor of     *)
(* ../v5/CoreV5Wd.tla.  Round 4: the signer sets are modelled exactly up   *)
(* to seat symmetry (appendix C.1 #2): seats of one role (honest /         *)
(* attacker) and one status are interchangeable, so the bitmaps stopSet    *)
(* and banned are represented by the class counts                          *)
(*    hin / ain   honest / attacker seats inside stopSet                   *)
(*    hbn / abn   honest / attacker seats banned in this epoch             *)
(* (the concrete-bitmap model with signed messages is CoreV6WdSet.tla).    *)
(* Rule = "REMAIN"   v5: R \subseteq stopSet /\ |stopSet \ R| < T_stop     *)
(*        "PARTIAL"  v6: R \subseteq stopSet always leaves and is banned;  *)
(*                   what is left < T_stop => the stop ends (erased inside *)
(*                   STOP_GRACE, "ended now" with the G-8 tails after it), *)
(*                   the rest is banned too; otherwise the stop goes on    *)
(*                   and those who left count as non-signers for the void  *)
(*        "NOBAN"    mutant of PARTIAL: a withdrawer is not banned         *)
(* One step = one day; inside a day: adversary (join / start / renew,      *)
(* withdraw) -> honest (stop / renew while the condition holds; RESUME-4   *)
(* withdrawal once the condition has been false for a day; RESUME-1 void   *)
(* by honest seats outside stopSet, VL days after it became possible).     *)
(* stop(c, j, issuedAt, S): |S| >= T_stop, S disjoint from banned; the     *)
(* attacker may put fresh honest stop signatures (issued <= ISSUE_W = 1 d  *)
(* ago, signer still in stopSet and not banned) into its own S.            *)
(***************************************************************************)
EXTENDS Integers, TLC

CONSTANTS N, T_STOP, MAJ, A, HS, Rule, TailOn, HoldMax, VL, AdvWd, Fine, HonBatch,
          CondOnce, \* TRUE: the honest condition holds on one day only ("gone after minutes"), and never again once
                    \* honest seats have signed a stop in this epoch
          CountChg, \* TRUE: count the adversary's set-changing calls after the honest signers left (C.1 #4)
          Quick     \* TRUE: the honest withdrawal of day 1 lands inside STOP_GRACE (condition gone after minutes,
                    \* RESUME-4 hold 1 h): a stop has stood >= STOP_GRACE from its day 2 on (FALSE: from day 1 on,
                    \* the pessimistic rounding of the main model)

VARIABLES cond, fd, on, su, sa, hin, hbn, ain, abn, hfd, ve, tailRem, nst, qf, nchg, uf, bl, brakeLost, brakeWeak
vars == <<cond, fd, on, su, sa, hin, hbn, ain, abn, hfd, ve, tailRem, nst, qf, nchg, uf, bl, brakeLost, brakeWeak>>

TTL    == 7
STREAK == 7
FDCAP  == HoldMax + 1
ASSUME HS <= N - A /\ HS >= T_STOP /\ A < MAJ /\ Rule \in {"REMAIN", "PARTIAL", "NOBAN"}
Ban == Rule # "NOBAN"
Min(a, b) == IF a < b THEN a ELSE b
GR == IF Quick THEN 2 ELSE 1          \* sa value from which a stop has stood >= STOP_GRACE
UFCAP == HoldMax + 1

Init == /\ cond = FALSE /\ fd = FDCAP /\ on = FALSE /\ su = 0 /\ sa = 0
        /\ hin = 0 /\ hbn = 0 /\ ain = 0 /\ abn = 0 /\ hfd = 2 /\ ve = 0 /\ tailRem = 0 /\ nst = 0 /\ qf = FALSE /\ nchg = 0 /\ uf = 0 /\ bl = 0
        /\ brakeLost = FALSE /\ brakeWeak = FALSE

Day(c1, k, renew, r, coS, w) ==
  LET fd1   == IF c1 THEN 0 ELSE Min(fd + 1, FDCAP)
      \* ---- adversary: start / join / renew ----
      aFree == A - ain - abn
      hfresh == hfd <= 1 /\ hin > 0
      joinOK == k >= 1 /\ k <= aFree /\
                (IF on THEN (k + ain >= T_STOP \/ (hfresh /\ k + ain + hin >= T_STOP)) ELSE k >= T_STOP)
      kk    == IF joinOK THEN k ELSE 0
      onA   == on \/ kk > 0
      ainA  == ain + kk
      saA   == IF on THEN sa ELSE 0
      newQ  == onA /\ ainA >= T_STOP /\ ~(on /\ qf)          \* the attacker's quorum enters a (new) stop instance
      suA   == IF (kk > 0 \/ (renew /\ onA)) /\ ainA >= T_STOP THEN TTL ELSE IF on THEN su ELSE IF kk > 0 THEN TTL ELSE 0
      \* ---- adversary: withdraw r of its own signers ----
      rv    == IF r = -1 THEN ainA ELSE r                      \* -1 = all of its signers
      rOK   == AdvWd /\ onA /\ rv >= 1 /\ rv <= ainA /\
               (Rule = "REMAIN" => hin + ainA - rv < T_STOP)
      rr    == IF rOK THEN rv ELSE 0
      ainB  == ainA - rr
      abnB  == abn + (IF Ban THEN rr ELSE 0)
      endB  == rr > 0 /\ hin + ainB < T_STOP                 \* stop ended by the attacker's withdrawal
      onB   == onA /\ ~endB
      hinB  == IF endB THEN 0 ELSE hin
      hbnB  == IF endB THEN hbn + hin ELSE hbn               \* the remaining signers are banned with it
      ainC  == IF endB THEN 0 ELSE ainB
      abnC  == IF endB THEN abnB + ainB ELSE abnB
      \* ---- honest: stop / merge / renew while the condition holds ----
      hFree == N - A - hinB - hbnB
      hNew  == c1 /\ hinB = 0 /\ hFree >= HS
      hRen  == c1 /\ hinB >= T_STOP
      onD   == onB \/ hNew
      hinD  == IF hNew THEN HS ELSE hinB
      suD   == IF hNew \/ (hRen /\ onB) THEN TTL ELSE IF onB THEN suA ELSE 0
      saD   == IF onB THEN saA ELSE 0
      hfdD  == IF hNew \/ (hRen /\ onB) THEN 0 ELSE Min(hfd + 1, 2)
      \* ---- honest: RESUME-4 withdrawal (w of the honest signers; the attacker may co-sign with all of its own) ----
      wv    == IF w = -1 THEN hinD ELSE w                      \* -1 = all honest signers
      wCan  == onD /\ hinD > 0 /\ ~c1 /\ fd1 >= 1 /\ wv >= 1 /\ wv <= hinD
      coA   == IF coS /\ AdvWd THEN ainC ELSE 0
      wOK   == wCan /\ (Rule = "REMAIN" => hinD + ainC - wv - coA < T_STOP)
      ww    == IF wOK THEN wv ELSE 0
      cc    == IF wOK THEN coA ELSE 0
      hinE  == hinD - ww
      ainE  == ainC - cc
      hbnE  == hbnB + (IF Ban THEN ww ELSE 0)
      abnE  == abnC + (IF Ban THEN cc ELSE 0)
      endE  == wOK /\ hinE + ainE < T_STOP
      onE   == onD /\ ~endE
      hinF  == IF endE THEN 0 ELSE hinE
      hbnF  == IF endE THEN hbnE + hinE ELSE hbnE
      ainF  == IF endE THEN 0 ELSE ainE
      abnF  == IF endE THEN abnE + ainE ELSE abnE
      \* ---- honest: RESUME-1 same-epoch void (seats outside stopSet; those who left count) ----
      nonS  == N - A - hinF
      elig  == onE /\ ~c1 /\ fd1 >= 1 /\ nonS > hinF + ainF /\ nonS >= MAJ
      void  == elig /\ ve >= VL
      onG   == onE /\ ~void
      ended == endB \/ endE
      on2   == onG /\ suD > 1
      tail1 == IF (ended /\ ~void /\ TailOn /\ saD >= GR) \/ (onG /\ suD = 1) THEN STREAK
               ELSE IF tailRem > 0 THEN tailRem - 1 ELSE 0
  IN
  /\ cond' = c1 /\ fd' = fd1
  /\ on' = on2
  /\ su' = IF on2 THEN suD - 1 ELSE 0
  /\ sa' = IF on2 THEN Min(saD + 1, 2) ELSE 0
  /\ hin' = IF on2 THEN hinF ELSE 0
  /\ ain' = IF on2 THEN ainF ELSE 0
  /\ hbn' = IF void THEN hbnF + hinF ELSE hbnF
  /\ abn' = IF void THEN abnF + ainF ELSE abnF
  /\ hfd' = IF on2 THEN hfdD ELSE 2
  /\ ve'  = IF elig /\ ~void THEN Min(ve + 1, VL) ELSE 0
  /\ tailRem' = tail1
  \* attacker-quorum entries into a stop since the condition was last true
  /\ nst' = IF c1 THEN 0 ELSE IF newQ THEN Min(nst + 1, 3) ELSE nst
  /\ qf' = (on2 /\ ((on /\ qf) \/ ainA >= T_STOP))
  \* C.1 #4: calls of the adversary that change stopSet (hence stopSetHash) after the honest signers left it
  /\ nchg' = IF ~CountChg \/ ~on2 THEN 0
            ELSE nchg + (IF on /\ hin = 0 /\ hbn > 0 /\ kk > 0 THEN 1 ELSE 0)
                      + (IF on /\ hin = 0 /\ hbn > 0 /\ rr > 0 /\ ~endB THEN 1 ELSE 0)
  \* consecutive days in effect with the condition false (same instance)
  /\ uf' = IF on2 /\ ~c1 THEN Min(uf + 1, UFCAP) ELSE 0
  \* consecutive days with the condition false on which observe() is blocked (stood stop or LIVE_STREAK tail)
  /\ bl' = IF ~c1 /\ ((on2 /\ Min(saD + 1, 2) >= GR) \/ tail1 > 0) THEN Min(bl + 1, 40) ELSE 0
  \* brake lost: the attacker's withdrawal ends a stop that still carries an honest quorum while the condition holds
  /\ brakeLost' = (brakeLost \/ (endB /\ c1 /\ hin >= T_STOP))
  \* observation: ... that carries fewer than T_stop honest signatures (some left earlier, the condition came back)
  /\ brakeWeak' = (brakeWeak \/ (endB /\ c1 /\ hin > 0 /\ hin < T_STOP))

Ks == {0, A} \cup (IF Fine THEN {1} ELSE {}) \cup (IF T_STOP - ain > 0 /\ T_STOP - ain <= A THEN {T_STOP - ain} ELSE {})
Rs == {0} \cup (IF AdvWd THEN {-1} \cup (IF Fine THEN {1} ELSE {}) ELSE {})
Ws == {-1} \cup (IF HonBatch THEN {1} ELSE {})
Next == \E c1 \in (IF CondOnce /\ (cond \/ hin > 0 \/ hbn > 0) THEN {FALSE} ELSE BOOLEAN) : \E k \in Ks : \E renew \in BOOLEAN : \E r \in Rs : \E coS \in BOOLEAN : \E w \in Ws :
           Day(c1, Min(k, A - ain - abn), renew, r, coS, w)
Spec == Init /\ [][Next]_vars

TypeOK == /\ hin \in 0..(N - A) /\ hbn \in 0..(N - A) /\ ain \in 0..A /\ abn \in 0..A
          /\ hin + hbn <= N - A /\ ain + abn <= A /\ su \in 0..TTL /\ sa \in 0..2
\* safety: the attacker cannot end an honest stop while its condition holds
InvBrake   == ~brakeLost
InvBrakeW  == ~brakeWeak
\* a stop is not in effect for more than 1 + VL consecutive days on which the honest condition is false
\* (covers an honest stop whose condition went, with or without attacker members inside, and the attacker's own)
InvRelease == uf <= 1 + VL
InvHold    == uf < HoldMax
\* "at most one effective action per epoch": while the condition stays false the attacker's quorum enters at
\* most one stop instance (a withdrawal or a void bans it; a stop that ran to its natural end under a true
\* condition does not count)
InvOnce    == nst <= 1
\* observation: the stop or its LIVE_STREAK tail still blocks observe() HoldMax days after the condition went
InvTail    == ~((on \/ tailRem > 0) /\ fd >= HoldMax)
\* metrics for InvNoNewLever (compare AdvWd = TRUE against FALSE): register 1 = longest run of days "in effect,
\* condition false"; register 2 = longest run of days "condition false, observe() blocked (stood stop or tail)"
TrackHold == IF uf > TLCGet(1) THEN TLCSet(1, uf) /\ PrintT(<<"NEWHOLD", uf>>) ELSE TRUE
TrackChg  == IF nchg > TLCGet(3) THEN TLCSet(3, nchg) /\ PrintT(<<"NEWCHG", nchg>>) ELSE TRUE
TrackBlk  == IF bl > TLCGet(2) THEN TLCSet(2, bl) /\ PrintT(<<"NEWBLK", bl>>) ELSE TRUE
=============================================================================

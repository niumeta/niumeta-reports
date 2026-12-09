----------------------------- MODULE CoreV7VetoWd -----------------------------
(***************************************************************************)
(* ES-D11-CORE v7 4.5.3 note 14 (K-4 adopted) / appendix C.2 #8:           *)
(* voidVeto(c, i, h, W, V) with the withdraw branch and both branches in   *)
(* one call (Same = TRUE; FALSE = the round-4 candidate, ../v6/CoreV6VetoWd*)
(* which this module is otherwise).  With Same, honest vetoers of a cell   *)
(* that the attacker's quorum joined do not leave on their own: W + V land *)
(* together once the void quorum (the leavers count) is collected; the     *)
(* adversary may still submit the honest withdrawals alone (sp).           *)
(* isomorphic to J-1, and does the candidate fix close it?                 *)
(* One epoch entry (N seats, A the attacker's, A < majority), one queued   *)
(* HONEST action h (pendingHot / pendingCap / a chain operation: time lock *)
(* 21 d, expiry 30 d).  The cell (c, k) of vetoTab[h] is modelled exactly  *)
(* up to seat symmetry by class counts (hin / ain inside the cell's signer *)
(* set, hbn / abn banned), as in CoreV6Wd.tla.                             *)
(*   veto(c, j, h, S): |S| >= T_stop, S disjoint from banned; the message  *)
(*     is (c, k, gen, h) WITHOUT issuedAt, so an honest veto signature is  *)
(*     reusable by anyone for as long as its signer is not banned; a cell  *)
(*     that exists and is not voided merges S; a voided cell reverts.      *)
(*   voidVeto(c, i, h, R): R disjoint from the cell's set, |R| > count,    *)
(*     |R| >= majority; cell voided, its signers banned, lastVoidAt = now. *)
(*   cancel: anyone, once a valid cell has stood VETO_GRACE = 72 h.        *)
(*   execute: time lock over, not expired, no valid cell,                  *)
(*     now >= lastVoidAt + VOID_DELAY (72 h).                              *)
(* Rule = "CUR"  current contract (v6 text): no withdraw branch            *)
(*        "WD"   candidate (note 14): voidVeto withdraw branch, same shape *)
(*               as J-1: R inside the cell's set always leaves and is      *)
(*               banned; what is left < T_stop => cell voided and          *)
(*               lastVoidAt = now; otherwise the cell stays valid and      *)
(*               those who left may sign the same-epoch voidVeto           *)
(*        "WD_NOLV" mutant of WD: a withdrawal that voids the cell does    *)
(*               not write lastVoidAt                                      *)
(* Honest behaviour: HV seats veto while a reason holds (cond); once the   *)
(* reason has been false for a day they sign the withdrawal (WD) and every *)
(* honest seat outside the cell signs voidVeto (RESUME-1), which lands VL  *)
(* days after it became possible.  One step = one day; inside a day:       *)
(* cancel (adversary first) -> adversary veto / join / leave -> honest     *)
(* veto, withdrawal, void -> execute.                                      *)
(***************************************************************************)
EXTENDS Integers, TLC

CONSTANTS N, T_STOP, MAJ, A, HV, Rule, VL, RelD, Fine, Same

VARIABLES t, cond, fd, hbud, cell, since, hin, ain, hbn, abn, ve, lastVoid, lastEnd, st,
          badCancel, brakeLost, brakeWeak, badExec
vars == <<t, cond, fd, hbud, cell, since, hin, ain, hbn, abn, ve, lastVoid, lastEnd, st,
          badCancel, brakeLost, brakeWeak, badExec>>

VG == 3      \* VETO_GRACE
VD == 3      \* VOID_DELAY
TL == 21
EXPIRY == 30
H  == TL + EXPIRY + 1
NEVER == -10
FDCAP == RelD + 2
ASSUME HV <= N - A /\ HV >= T_STOP /\ A < MAJ /\ Rule \in {"CUR", "WD", "WD_NOLV"}
WD == Rule # "CUR"
Min(a, b) == IF a < b THEN a ELSE b

Init == /\ t = 0 /\ cond = FALSE /\ fd = FDCAP /\ hbud = 1 /\ cell = "none" /\ since = 0
        /\ hin = 0 /\ ain = 0 /\ hbn = 0 /\ abn = 0 /\ ve = 0 /\ lastVoid = NEVER /\ lastEnd = NEVER
        /\ st = "pending" /\ badCancel = FALSE /\ brakeLost = FALSE /\ brakeWeak = FALSE /\ badExec = FALSE

Day(c1, doCancel, k, r, w, sp) ==
  LET fd1   == IF c1 THEN 0 ELSE Min(fd + 1, FDCAP)
      \* ---- cancel (anyone; the adversary moves first) ----
      canc  == doCancel /\ st = "pending" /\ cell = "on" /\ t >= since + VG
      \* ---- adversary: veto / join ----
      aFree == A - ain - abn
      joinOK == k >= 1 /\ k <= aFree /\
                (IF cell = "on" THEN k + ain + hin >= T_STOP ELSE cell = "none" /\ k >= T_STOP)
      kk    == IF joinOK THEN k ELSE 0
      cellA == IF kk > 0 THEN "on" ELSE cell
      sinA  == IF kk > 0 /\ cell = "none" THEN t ELSE since
      ainA  == ain + kk
      \* ---- adversary: withdraw r of its own signers (WD only) ----
      rv    == IF r = -1 THEN ainA ELSE r
      rOK   == WD /\ cellA = "on" /\ rv >= 1 /\ rv <= ainA
      rr    == IF rOK THEN rv ELSE 0
      ainB  == ainA - rr
      endB  == rr > 0 /\ hin + ainB < T_STOP
      cellB == IF endB THEN "void" ELSE cellA
      abnB  == abn + rr + (IF endB THEN ainB ELSE 0)
      hbnB  == IF endB THEN hbn + hin ELSE hbn
      hinB  == IF endB THEN 0 ELSE hin
      ainC  == IF endB THEN 0 ELSE ainB
      \* ---- honest: veto while the reason holds (once) ----
      hNew  == c1 /\ hbud > 0 /\ hinB = 0 /\ cellB \in {"none", "on"} /\ N - A - hbnB >= HV /\ st = "pending" /\ ~canc
      cellD == IF hNew THEN "on" ELSE cellB
      sinD  == IF hNew /\ cellB = "none" THEN t ELSE sinA
      hinD  == IF hNew THEN HV ELSE hinB
      \* ---- honest: withdrawal (WD) once the reason has been false for a day ----
      wv    == IF w = -1 THEN hinD ELSE w
      merged == ainC >= T_STOP
      wOK   == WD /\ cellD = "on" /\ hinD > 0 /\ ~c1 /\ fd1 >= 1 /\ wv >= 1 /\ wv <= hinD /\ (~Same \/ ~merged \/ sp)
      ww    == IF wOK THEN wv ELSE 0
      hinE  == hinD - ww
      endE  == ww > 0 /\ hinE + ainC < T_STOP
      cellE == IF endE THEN "void" ELSE cellD
      hbnE  == hbnB + ww + (IF endE THEN hinE ELSE 0)
      abnE  == abnB + (IF endE THEN ainC ELSE 0)
      hinF  == IF endE THEN 0 ELSE hinE
      ainF  == IF endE THEN 0 ELSE ainC
      \* ---- honest: voidVeto by the seats outside the cell's set ----
      nonS  == IF Same THEN N - A ELSE N - A - hinF
      inS   == IF Same THEN ainF ELSE hinF + ainF
      elig  == cellE = "on" /\ ~c1 /\ fd1 >= 1 /\ nonS > inS /\ nonS >= MAJ
      void  == elig /\ ve >= VL
      cellG == IF void THEN "void" ELSE cellE
      wdEnd == endB \/ endE
      lv1   == IF void \/ (wdEnd /\ Rule # "WD_NOLV") THEN t ELSE lastVoid
      le1   == IF void \/ wdEnd THEN t ELSE lastEnd
      \* ---- execute (honest keeper) ----
      exec  == st = "pending" /\ ~canc /\ t >= TL /\ t <= TL + EXPIRY /\ cellG # "on" /\ t >= lv1 + VD
      st1   == IF canc THEN "cancelled" ELSE IF exec THEN "executed"
               ELSE IF st = "pending" /\ t > TL + EXPIRY THEN "expired" ELSE st
  IN
  /\ t' = t + 1 /\ cond' = c1 /\ fd' = fd1
  /\ hbud' = IF hNew THEN 0 ELSE hbud
  /\ cell' = cellG /\ since' = sinD
  /\ hin' = IF cellG = "on" THEN hinF ELSE 0
  /\ ain' = IF cellG = "on" THEN ainF ELSE 0
  /\ hbn' = IF void THEN hbnE + hinF ELSE hbnE
  /\ abn' = IF void THEN abnE + ainF ELSE abnE
  /\ ve' = IF elig /\ ~void THEN Min(ve + 1, VL) ELSE 0
  /\ lastVoid' = lv1 /\ lastEnd' = le1
  /\ st' = st1
  \* an honest action is cancelled although the honest veto's reason has been gone for >= RelD days
  /\ badCancel' = (badCancel \/ (canc /\ ~cond /\ fd >= RelD /\ hbud = 0))
  \* the attacker ends a veto that still carries an honest quorum while its reason holds
  /\ brakeLost' = (brakeLost \/ (endB /\ c1 /\ hin >= T_STOP))
  /\ brakeWeak' = (brakeWeak \/ (endB /\ c1 /\ hin > 0 /\ hin < T_STOP))
  \* an execution earlier than VOID_DELAY after the last void / withdrawal-void
  /\ badExec' = (badExec \/ (exec /\ t < le1 + VD))
  /\ (IF exec /\ t - TL > TLCGet(1) THEN TLCSet(1, t - TL) /\ PrintT(<<"NEWDELAY", t - TL>>) ELSE TRUE)

Ks == {0, A} \cup (IF Fine THEN {1} ELSE {}) \cup (IF T_STOP - ain > 0 /\ T_STOP - ain <= A THEN {T_STOP - ain} ELSE {})
Rs == {0} \cup (IF WD THEN {-1} \cup (IF Fine THEN {1} ELSE {}) ELSE {})
\* the honest vetoers leave together (they all sign once the reason has been false for a day; anyone submits);
\* Fine only makes the ATTACKER join / leave one seat at a time.  (A first version also let the scheduler release the
\* honest withdrawals one per day, which is not a behaviour of honest seats: README R4-6.)
Ws == {-1}
\* choices that cannot take effect today are not enumerated (same reachable states, fewer generated ones)
Next == \/ t < H /\ \E c1 \in BOOLEAN :
                    \E dc \in (IF st = "pending" /\ cell = "on" /\ t >= since + VG THEN BOOLEAN ELSE {FALSE}) :
                    \E k \in Ks :
                    \E r \in (IF WD /\ (cell = "on" \/ k > 0) THEN Rs ELSE {0}) :
                    \E w \in (IF WD /\ hin > 0 THEN Ws ELSE {-1}) :
                    \E sp \in (IF Same /\ WD /\ hin > 0 THEN BOOLEAN ELSE {FALSE}) :
                      Day(c1, dc, Min(k, A - ain - abn), r, w, sp)
        \/ t >= H /\ UNCHANGED vars
Spec == Init /\ [][Next]_vars

TypeOK == hin \in 0..(N - A) /\ ain \in 0..A /\ hin + hbn <= N - A /\ ain + abn <= A
\* C.2 #6 / #7 (a): an honest action is not cancelled once the honest veto's reason has been gone RelD days
InvVetoRelease == ~badCancel
\* C.2 #7 (b): while the honest vetoers stay, the attacker can neither withdraw nor void their veto
InvVetoBrake   == ~brakeLost
InvVetoBrakeW  == ~brakeWeak
\* C.2 #7 (c): every execution is >= 72 h after the last void or withdrawal-void
InvVoidDelay   == ~badExec
\* reachability probes
InvNoCancel    == st # "cancelled"
InvNoExec      == st # "executed"
=============================================================================

------------------------------- MODULE CoreV7Ev -------------------------------
(***************************************************************************)
(* ES-D11-CORE v7 4.6.3 (EV-1, exoneration, response window, horizon,      *)
(* unbonding relations; exception 83 as corrected), 4.6 item 12 (D4-14).   *)
(* Appendix C.3 #11 InvConflictHorizon, #12 InvExonerate (I-39).           *)
(* ONE witness signature of a set w, one accusation.  Time in days since   *)
(* tau_origin(w): t = committed header time, h = block height in "days of  *)
(* blocks" (h <= t; the chain may halt HaltBud days in total).             *)
(*   Kind "honest"   the member signed (c, X) by RBA-2 holding the stamp   *)
(*                   certificates for c and for the PV-2 base height x_b;  *)
(*                   colluding guardians of the archive group double-stamp *)
(*                   the height Field ("c" or "xb"), an EV-1 is filed      *)
(*        "liar"     the member signed a false X' (a real EV-1 exists)     *)
(* EV-1 is admitted while (t <= EVH) OR (h <= EVH) (v7; Accept = "and" is  *)
(* the v6 text).  Admission freezes the stake; the slash is executed       *)
(* RESPOND = 8 d later unless an exoneration has landed.  The exoneration  *)
(* transaction may be refused by Working (Censor): it then goes through    *)
(* ForceQueue and lands within FQD = 7 d if evidence / exoneration are in  *)
(* the closed set of forced requests (Forced), else never while refused.   *)
(* Exoneration: a certificate of the same archive group for the height the *)
(* accused field was taken from; ExoScope = "c" (v6) accepts height c      *)
(* only.  An accepted exoneration turns the two certificates into guardian *)
(* double-stamp evidence, which needs the guardian's key still locked:     *)
(* unbonding UG days (header time) after its exit request, which is after  *)
(* its stamp, i.e. at t >= 0.  Expert unbonding: both UE days of header    *)
(* time and UE days of blocks after the exit request (t >= 0).             *)
(* D4-14: reportBalanceConflict is accepted only while the set is valid    *)
(* (now <= tau_origin + SET_TTL; ConflictTtl = FALSE: no expiry).  A key   *)
(* bought after its unbonding (BuyOld) can sign a second "witness".        *)
(***************************************************************************)
EXTENDS Integers, TLC

CONSTANTS Kind, Field, Accept, ExoScope, Forced, Censor, HaltBud, UG, UE, ConflictTtl, BuyOld

EVH     == 33      \* BA_EV_HORIZON
RESPOND == 8       \* BA_EV_RESPOND
FQD     == 7       \* FQ_DEADLINE
SET_TTL == 30
TMAXD   == 60
VARIABLES t, h, hb, filed, adm, admT, exoSub, exoLand, slashed, rejected, gEv, gLocked, expLocked, stopped, lateStop, admBad
vars == <<t, h, hb, filed, adm, admT, exoSub, exoLand, slashed, rejected, gEv, gLocked, expLocked, stopped, lateStop, admBad>>

Init == /\ t = 0 /\ h = 0 /\ hb = HaltBud /\ filed = FALSE /\ adm = FALSE /\ admT = -1 /\ exoSub = -1 /\ exoLand = FALSE
        /\ slashed = FALSE /\ rejected = FALSE /\ gEv = "none" /\ gLocked = TRUE /\ expLocked = TRUE
        /\ stopped = FALSE /\ lateStop = FALSE /\ admBad = FALSE

Admissible == IF Accept = "or" THEN (t <= EVH \/ h <= EVH) ELSE (t <= EVH /\ h <= EVH)
\* does an exoneration exist for this accusation?  (honest member: it holds the certificate of the accused height)
ExoExists == Kind = "honest" /\ (ExoScope = "both" \/ Field = "c")

Day(halt, file, conflict) ==
  LET t1 == t + 1
      h1 == IF halt THEN h ELSE h + 1
      \* NiuMeta-side transactions (evidence, exoneration, slash) need a block: nothing happens on a halted day
      \* ---- the accuser files EV-1 (once; refused if outside the horizon) ----
      fileNow == file /\ ~filed /\ ~halt
      admNow  == fileNow /\ Admissible
      rejNow  == fileNow /\ ~Admissible
      \* ---- exoneration: an honest accused submits it the day after admission (to ForceQueue too: an Ethereum
      \*      transaction, no NiuMeta block needed); it lands at once unless Working refuses it; a refused one lands
      \*      when the forced request falls due (FQD), provided exonerations are in the closed set ----
      es1     == IF adm /\ exoSub < 0 /\ ExoExists /\ ~slashed THEN t ELSE exoSub
      landNow == ~halt /\ ~exoLand /\ es1 >= 0 /\ ~slashed /\ (IF Censor THEN Forced /\ t >= es1 + FQD ELSE TRUE)
      \* ---- the slash is executed in the first block after the response window if nothing has landed (a forced
      \*      exoneration that falls due in the same block is consumed first: ordering assumption, see README) ----
      slashNow == ~halt /\ adm /\ ~exoLand /\ ~landNow /\ ~slashed /\ t >= admT + RESPOND
      \* ---- unbonding (worst case: exit requested at t = 0, right after the stamp / the signature): locked until
      \*      BOTH the header-time clock and the block-height clock are over ----
      gl1     == ~(t1 >= UG /\ h1 >= UG)
      el1     == ~(t1 >= UE /\ h1 >= UE)
      \* ---- D4-14 (Ethereum side): a second, conflicting "witness" signed with keys bought after unbonding ----
      confNow == conflict /\ BuyOld /\ ~stopped /\ t >= UE /\ h >= UE /\ (~ConflictTtl \/ t <= SET_TTL)
  IN
  /\ t' = t1 /\ h' = h1 /\ hb' = IF halt THEN hb - 1 ELSE hb
  /\ filed' = (filed \/ fileNow) /\ adm' = (adm \/ admNow) /\ admT' = IF admNow THEN t ELSE admT
  /\ rejected' = (rejected \/ rejNow)
  /\ exoSub' = es1 /\ exoLand' = (exoLand \/ landNow)
  /\ slashed' = (slashed \/ slashNow)
  /\ gEv' = IF landNow THEN (IF gLocked THEN "punished" ELSE "unbonded") ELSE gEv
  /\ gLocked' = gl1 /\ expLocked' = el1
  /\ stopped' = (stopped \/ confNow) /\ lateStop' = (lateStop \/ confNow)
  /\ admBad' = (admBad \/ (admNow /\ ~expLocked))

Next == \/ t >= TMAXD /\ UNCHANGED vars
        \/ t < TMAXD /\ \E halt \in (IF hb > 0 THEN BOOLEAN ELSE {FALSE}) : \E file, conflict \in BOOLEAN :
                           Day(halt, file, conflict)
Spec == Init /\ [][Next]_vars

TypeOK == t \in 0..TMAXD /\ h \in 0..TMAXD /\ h <= t
\* C.3 #12 (i): an honest member (RBA-2) is never slashed by EV-1, whatever the guardians double-stamp
InvExonerate    == Kind = "honest" => ~slashed
\* (iii): the converted guardian evidence always lands on a key that is still locked
InvGuardianLocked == gEv # "unbonded"
\* I-39: whenever an EV-1 is admitted the accused expert's stake is still locked (admission freezes it)
InvAdmitInLock  == ~admBad
\* (iv): a real EV-1 filed while either clock is inside the horizon is admitted (it cannot be "run out" by a halt)
InvEvNotRunOut  == (Kind = "liar" /\ rejected) => (t > EVH /\ h > EVH)
\* C.3 #11: no evidence-type stop from a conflict built with keys that were bought after their unbonding
InvConflictHorizon == ~lateStop
\* probes
ProbeNoSlash == ~slashed
ProbeNoExo   == ~exoLand
=============================================================================

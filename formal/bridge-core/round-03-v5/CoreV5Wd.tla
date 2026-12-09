------------------------------- MODULE CoreV5Wd -------------------------------
(***************************************************************************)
(* ES-D11-CORE v5 4.5.3 note 12 (TLA-2 G-3 + G-8): self-withdraw of an     *)
(* HONEST stop in one epoch entry of N seats (D1: N = 129, T_stop = 44,    *)
(* majority 65; D2: N = 59 / 257, T_stop = N \div 3 + 1), A of which are   *)
(* the attacker's.  Successor of ../v4/CoreV4Wd.tla; new in round 3:       *)
(*   - any A < N (round 2: A <= 30 only), D2 sizes                         *)
(*   - the attacker may RENEW the stop alone once its members inside       *)
(*     stopSet reach T_stop (stop(c, j, issuedAt, S) with S = its own      *)
(*     signatures: stopSet \cup= S, until := issuedAt + 7 d)               *)
(*   - effect of a withdrawal after STOP_GRACE (G-8): "ended now", 72 h /  *)
(*     7 d tails (TailOn); before the grace: erased                        *)
(* Rule = "FULL"    v4: R == stopSet                                       *)
(*        "REMAIN"  v5: R \subseteq stopSet /\ |stopSet \ R| < T_stop      *)
(*        "ANY"     mutant: any non-empty R \subseteq stopSet              *)
(*        "PARTIAL" candidate (README J-1)  : R \subseteq stopSet always    *)
(*                  LEAVES stopSet (and is banned); the stop is erased /   *)
(*                  ended iff what is left is < T_stop; members that left  *)
(*                  count as non-signers for the same-epoch void           *)
(* honest: sign stop while the condition holds (HS signers; weekly         *)
(*   renewal); RESUME-4: sign the withdrawal once the condition has been   *)
(*   false for a day; RESUME-1: non-signers sign the same-epoch void       *)
(*   (|R| > stopCount, |R| >= majority, R disjoint from stopSet)           *)
(***************************************************************************)
EXTENDS Integers

CONSTANTS N, T_STOP, MAJ, A, HS, Rule, TailOn, HoldMax

VARIABLES cond, fd, on, aj, hin, su, sa, banned, tailRem, brakeLost
vars == <<cond, fd, on, aj, hin, su, sa, banned, tailRem, brakeLost>>

TTL    == 7
STREAK == 7
FDCAP  == HoldMax + 1
ASSUME HS <= N - A /\ HS >= T_STOP

Init == cond = FALSE /\ fd = FDCAP /\ on = FALSE /\ aj = 0 /\ hin = 0 /\ su = 0 /\ sa = 0 /\ banned = FALSE
        /\ tailRem = 0 /\ brakeLost = FALSE

Day(c1, join, advWd, advCoSign, advRenew) ==
  LET fd1   == IF c1 THEN 0 ELSE IF fd < FDCAP THEN fd + 1 ELSE FDCAP
      hstop == c1 /\ ~banned                       \* honest stop / weekly renewal
      on1   == on \/ hstop
      hin1  == IF hstop THEN HS ELSE hin
      aj1   == IF on1 THEN (IF join > aj THEN join ELSE aj) ELSE 0
      renew == on1 /\ advRenew /\ aj1 >= T_STOP    \* the attacker's members alone carry a renewal
      su1   == IF hstop \/ renew THEN TTL ELSE su
      sa1   == IF on THEN sa ELSE 0
      size  == hin1 + aj1
      \* attacker-only withdrawal (R = its own aj1 signers)
      advErase == /\ on1 /\ advWd /\ aj1 > 0
                  /\ CASE Rule = "ANY" -> TRUE
                       [] Rule \in {"REMAIN", "PARTIAL"} -> hin1 < T_STOP
                       [] OTHER -> FALSE
      \* honest withdrawal (RESUME-4)
      honWd == on1 /\ hin1 > 0 /\ fd1 >= 1 /\ ~c1
      left  == IF advCoSign THEN 0 ELSE aj1
      honErase == /\ honWd
                  /\ CASE Rule = "FULL" -> aj1 = 0 \/ advCoSign
                       [] Rule \in {"REMAIN", "PARTIAL"} -> left < T_STOP
                       [] OTHER -> TRUE
      hin2  == IF honWd /\ Rule = "PARTIAL" THEN 0 ELSE hin1
      \* same-epoch void (RESUME-1) by the honest members that are not in stopSet (this morning's stopSet)
      nonSign == N - A - hin
      voidErase == on /\ fd1 >= 1 /\ ~c1 /\ nonSign > hin + aj1 /\ nonSign >= MAJ
      wdErase == advErase \/ honErase
      erase == wdErase \/ voidErase
      on2   == on1 /\ ~erase /\ su1 > 1
      \* G-8: a withdrawal after the grace leaves the 7 d LIVE_STREAK tail; a natural expiry too; a void does not
      tail1 == IF (wdErase /\ ~voidErase /\ TailOn /\ sa1 >= 1) \/ (on1 /\ ~erase /\ su1 = 1) THEN STREAK
               ELSE IF tailRem > 0 THEN tailRem - 1 ELSE 0
  IN
  /\ cond' = c1 /\ fd' = fd1
  /\ on' = on2
  /\ aj' = IF on2 THEN (IF advWd /\ Rule = "PARTIAL" THEN 0 ELSE aj1) ELSE 0
  /\ hin' = IF on2 THEN hin2 ELSE 0
  /\ su' = IF on2 THEN su1 - 1 ELSE 0
  /\ sa' = IF on2 THEN (IF sa1 < 2 THEN sa1 + 1 ELSE 2) ELSE 0
  /\ banned' = (banned \/ erase \/ (honWd /\ Rule = "PARTIAL"))
  /\ tailRem' = tail1
  \* brake lost: a stop that still carries honest signatures is erased while the honest condition holds
  /\ brakeLost' = (brakeLost \/ (advErase /\ c1 /\ hin1 > 0))

Next == \E c1 \in BOOLEAN : \E join \in {0, 1, A} : \E advWd \in BOOLEAN : \E advCoSign \in BOOLEAN :
        \E advRenew \in BOOLEAN :
           join <= A /\ Day(c1, join, advWd, advCoSign, advRenew)
Spec == Init /\ [][Next]_vars

\* safety: the attacker cannot erase an honest stop while its condition holds
InvBrake   == ~brakeLost
\* purpose of L-4: an honest stop whose condition has been gone for two days is no longer in effect
InvRelease == ~(on /\ fd >= 2)
\* the same with a horizon: ... gone for HoldMax days (a minority that can renew alone holds it for ever)
InvHold    == ~(on /\ fd >= HoldMax)
\* observation: the stop or its LIVE_STREAK tail still blocks observe() HoldMax days after the condition went
InvTail    == ~((on \/ tailRem > 0) /\ fd >= HoldMax)
=============================================================================

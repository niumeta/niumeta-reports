------------------------------- MODULE CoreV4Wd -------------------------------
(***************************************************************************)
(* ES-D11-CORE v4 4.5.3 note 12 (review v4 L-4): self-withdraw of an       *)
(* HONEST stop.  One epoch entry (n = 129, T_stop = 44, majority = 65),    *)
(* of which A seats are the attacker's (A <= 30: an h epoch).              *)
(*   honest : when the stop condition holds, HS honest members sign stop   *)
(*            (HS = 44: the aggregator submits a minimal set; larger: every*)
(*            member whose rule fires is included); weekly renewal;        *)
(*            RESUME-4: once the condition has been false for one day,     *)
(*            the honest signers sign the withdrawal; RESUME-1: honest     *)
(*            non-signers sign the same-epoch void (reason evaluates false)*)
(*   attacker: may JOIN the stop set at any time (stop(c, j, issuedAt, S)  *)
(*            with S = some honest signatures of the same message + its    *)
(*            own: |S| >= T_stop, stopSet := stopSet \cup S); may sign or  *)
(*            refuse a withdrawal; may try to withdraw alone               *)
(* Rule = "FULL"   : v4 text: R == stopSet                                 *)
(*        "ANY"    : mutant: any non-empty R \subseteq stopSet             *)
(*        "REMAIN" : candidate: R \subseteq stopSet and |stopSet \ R| <    *)
(*                   T_stop (what is left can no longer carry a stop)      *)
(* In every rule the stop is erased and stopSet is banned (as in v4).      *)
(***************************************************************************)
EXTENDS Integers

CONSTANTS A, HS, Rule

VARIABLES cond, falseDays, on, aj, su, banned, brakeLost, stuck
vars == <<cond, falseDays, on, aj, su, banned, brakeLost, stuck>>

N      == 129
T_STOP == 44
MAJ    == 65
TTL    == 7

Init == cond = FALSE /\ falseDays = 2 /\ on = FALSE /\ aj = 0 /\ su = 0 /\ banned = FALSE
        /\ brakeLost = FALSE /\ stuck = FALSE

\* one day: environment sets the condition; attacker joins / tries to withdraw; honest stop, withdraw, void
Day(c1, join, advWd, advCoSign) ==
  LET fd1   == IF c1 THEN 0 ELSE IF falseDays < 2 THEN falseDays + 1 ELSE 2
      \* honest stop / renewal (the epoch's honest signers are banned after an erasure: other epochs must act)
      on1   == on \/ (c1 /\ ~banned)
      su1   == IF c1 /\ ~banned THEN TTL ELSE su
      aj1   == IF on1 THEN (IF join > aj THEN join ELSE aj) ELSE 0
      size  == HS + aj1
      \* attacker-only withdrawal attempt (R = its own aj1 signers)
      advErase == /\ on1 /\ advWd /\ aj1 > 0
                  /\ CASE Rule = "ANY" -> TRUE
                       [] Rule = "REMAIN" -> size - aj1 < T_STOP
                       [] OTHER -> FALSE
      \* honest withdrawal (RESUME-4): honest signers sign once the condition has been false for a day
      honWd == on1 /\ fd1 >= 1 /\ ~c1
      honErase == /\ honWd
                  /\ CASE Rule = "FULL" -> aj1 = 0 \/ advCoSign
                       [] Rule = "REMAIN" -> (IF advCoSign THEN 0 ELSE aj1) < T_STOP
                       [] OTHER -> TRUE
      \* same-epoch void (RESUME-1): honest non-signers, |R| > stopCount and >= majority
      nonSign == N - A - HS
      voidErase == on1 /\ fd1 >= 1 /\ ~c1 /\ nonSign > size /\ nonSign >= MAJ
      erase == advErase \/ honErase \/ voidErase
      on2   == on1 /\ ~erase /\ su1 > 1
  IN
  /\ cond' = c1 /\ falseDays' = fd1
  /\ on' = on2
  /\ aj' = IF on2 THEN aj1 ELSE 0
  /\ su' = IF on2 THEN su1 - 1 ELSE 0
  /\ banned' = (banned \/ erase)
  \* brake lost: the stop is erased on a day on which the honest stop condition holds
  /\ brakeLost' = (brakeLost \/ (advErase /\ c1))
  \* lever: the condition has been false for two days and the stop is still in effect
  /\ stuck' = (stuck \/ (on2 /\ fd1 >= 2))

Next == \E c1 \in BOOLEAN : \E join \in 0..A : \E advWd \in BOOLEAN : \E advCoSign \in BOOLEAN :
           Day(c1, join, advWd, advCoSign)
Spec == Init /\ [][Next]_vars

\* safety: the attacker cannot erase an honest stop while its condition holds
InvBrake   == ~brakeLost
\* purpose of L-4: an honest stop whose condition is gone does not keep the bridge stopped
InvRelease == ~stuck
=============================================================================

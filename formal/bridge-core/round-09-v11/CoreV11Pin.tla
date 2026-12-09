----------------------------- MODULE CoreV11Pin -----------------------------
(***************************************************************************)
(* ROUND 9 (C.2 #12; beacon v2.9 8.5 item 11; R10-L2 / O8-4).              *)
(* Key round r (2, 3): dealing window opens at DSr, is closed at DEALr,    *)
(* the round is final at FINr; round 4 lies after TMAX.  Fail2: round 2    *)
(* fails (failed / skipped): its epoch carries the key of round 1.         *)
(* ShelveMode "v29": successor k' = first round with dealStart > abandon   *)
(*   height that finalises ITSELF (carry = 0).                             *)
(* "v29carry" (mutation): first round with dealStart > abandon height,     *)
(*   also when it failed - the reader then reads the carried copy of the   *)
(*   old key round.                                                        *)
(* Known(r, t): can somebody compute the first value of round r at window  *)
(*   t?  final => everybody; a party with >= threshold shares of r as soon *)
(*   as dealing has STARTED (it sees the honest dealings and deals last);  *)
(*   the carried copy of round 1: a party with >= threshold shares of 1.   *)
(***************************************************************************)
(***************************************************************************)
(* ROUND 8 (C.1 B #23; beacon v2.8 4.6 / 8.5 item 10; R9-L3; joint review  *)
(* v10 R10-L2).  One pinned height (H*, k = 1) of key round 1 that stays   *)
(* pending, its readers, the key-holding members and the successor.        *)
(* Step = one window.  Members 1..NM of round 1, AdvM of them adversary;   *)
(* threshold TP = NM \div 2 + 1.  A honest member submits its share        *)
(* (TbPinShare) in the window after registration unless it LOST the share  *)
(* (LostM: TEE hardware fault; it can never submit); adversary members     *)
(* submit when they like.  The pin is filled as soon as TP shares are on   *)
(* chain.                                                                  *)
(* v2.8: DUE windows after registration every member without a share gets  *)
(*   a withhold record (weight down only); SHELVE windows after it the pin *)
(*   is abandoned and the reader reads the successor: the first key round  *)
(*   whose FINALISATION is after the abandon height.  Key round 2 has its  *)
(*   dealing closed at window DEAL2 and is final at FIN2 (DEAL2 < FIN2);   *)
(*   key round 3 is dealt and final after TMAX (always unknown).           *)
(*   An adversary that holds >= TP shares of round 2 (AdvMaj2: beyond the  *)
(*   baseline) can compute the successor value as soon as round 2's        *)
(*   dealing is closed; everybody can once it is final (its first height   *)
(*   is signed by the online honest members).                              *)
(* ShelveMode "v28" | "none" (v2.7: wait for ever) | "final" (mutation:    *)
(*   successor = the latest ALREADY FINAL key round).                      *)
(* ExitMode "v27" (own share submitted, or EXITMAX windows, or filled /    *)
(*   abandoned) | "v26" (until the pin is filled).                         *)
(* WithholdUse "weight" (v2.8) | "slash" (mutation: the record also cuts   *)
(*   the stake).                                                           *)
(***************************************************************************)
EXTENDS Integers, FiniteSets
CONSTANTS NM, AdvM, LostM, DUE, SHELVE, EXITMAX, DEAL2, FIN2, TMAX, ShelveMode, ExitMode, WithholdUse, AdvMaj2,
          DS2, DS3, DEAL3, FIN3, Fail2, AdvMaj3
VARIABLES now, sh, st, wh, stake, succ, knewSucc, exitReq, exitDone, waited, val, late
vars == <<now, sh, st, wh, stake, succ, knewSucc, exitReq, exitDone, waited, val, late>>
V29 == ShelveMode \in {"v29", "v29carry"}
Mem == 1..NM
HonM == Mem \ AdvM
TP == NM \div 2 + 1
Init == /\ now = 0 /\ sh = {} /\ st = "pending" /\ wh = {} /\ stake = [i \in Mem |-> 1] /\ succ = 0 /\ knewSucc = FALSE
        /\ exitReq = {} /\ exitDone = {} /\ waited = 0 /\ val = 0 /\ late = 0
\* could the adversary compute the value of the first height of key round r at window t ?
AdvMaj1 == Cardinality(AdvM) >= TP
Known(r, t) == IF r = 2 THEN (IF Fail2 THEN V29 /\ AdvMaj1
                              ELSE t >= FIN2 \/ (AdvMaj2 /\ t >= (IF V29 THEN DS2 ELSE DEAL2)))
               ELSE IF r = 3 THEN (t >= FIN3 \/ (AdvMaj3 /\ t >= DS3)) ELSE FALSE
K28(t) == IF FIN2 > t THEN 2 ELSE IF FIN3 > t THEN 3 ELSE 4
K29(t) == IF DS2 > t /\ (~Fail2 \/ ShelveMode = "v29carry") THEN 2 ELSE IF DS3 > t THEN 3 ELSE 4
Tick == /\ now < TMAX
        /\ \E adv \in SUBSET AdvM, rq \in SUBSET Mem :
           LET t    == now + 1
               sh2  == IF st # "pending" THEN sh ELSE sh \cup adv \cup (HonM \ LostM)
               fill == st = "pending" /\ Cardinality(sh2) >= TP
               ab   == st = "pending" /\ ~fill /\ ShelveMode # "none" /\ t >= SHELVE
               st2  == IF fill THEN "filled" ELSE IF ab THEN "abandoned" ELSE st
               \* successor key round: v2.8 = first round finalised strictly after the abandon height
               k2   == IF ShelveMode = "final" THEN (IF t >= FIN2 THEN 2 ELSE 1) ELSE IF V29 THEN K29(t) ELSE (IF FIN2 > t THEN 2 ELSE 3)
               wh2  == IF st2 = "pending" /\ t >= DUE THEN wh \cup (Mem \ sh2) ELSE wh
               er2  == exitReq \cup rq
               blocked(i) == IF ExitMode = "v26" THEN st2 = "pending"
                             ELSE st2 = "pending" /\ i \notin sh2 /\ t < EXITMAX
               ed2  == exitDone \cup {i \in er2 : ~blocked(i)}
           IN /\ now' = t /\ sh' = sh2 /\ st' = st2 /\ wh' = wh2 /\ exitReq' = er2 /\ exitDone' = ed2
              /\ val' = (IF fill THEN 1 ELSE val)                       \* the value of (H*, 1) is a function of the key round only
              /\ succ' = (IF ab THEN k2 ELSE succ)
              /\ late' = (IF ab /\ V29 /\ ~Fail2 THEN K29(t) - K28(t) ELSE late)
              /\ knewSucc' = (knewSucc \/ (ab /\ (k2 = 1 \/ Known(k2, t))))
              /\ waited' = (IF st2 = "pending" THEN t ELSE waited)
              /\ stake' = [i \in Mem |-> IF WithholdUse = "slash" /\ i \in wh2 THEN 0 ELSE stake[i]]
Spec == Init /\ [][Tick]_vars
TypeOK == st \in {"pending", "filled", "abandoned"}
InvPinnedUnique == st = "filled" => val = 1
\* no reader waits for one pinned height longer than SHELVE windows
InvShelveBounded == waited < SHELVE
\* at the abandon height nobody can compute the successor value
InvRerollUnknown == ~knewSucc
\* v2.9 cost: the successor is at most one key round later than under v2.8
InvSuccLate1 == late <= 1
\* the withhold record never touches the stake; a member's exit is delayed by at most EXITMAX windows
InvWithholdNoSlash == \A i \in Mem : stake[i] = 1
InvPinExitBounded == \A i \in exitReq : (now >= EXITMAX \/ i \in sh \/ st # "pending") => i \in exitDone
\* a honest member that submitted its share is never held back
InvHonestExitFree == \A i \in exitReq \cap sh : i \in exitDone
\* every member that has no share on chain DUE windows after registration is recorded (also a honest one that lost it)
InvWithholdComplete == (st = "pending" /\ now >= DUE) => (Mem \ sh) \subseteq wh
=============================================================================

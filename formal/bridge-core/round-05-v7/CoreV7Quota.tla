------------------------------ MODULE CoreV7Quota -----------------------------
(***************************************************************************)
(* ES-D11-CORE v7 4.6 item 15 (D4-18), D4-10 (g), 4.6.6 section 5 / 6:     *)
(* the cold-start quota of ONE shard below G2 (tier Cold, open).           *)
(* Appendix C.7 #32 #33 #34 #40 #44.  SMALL model: one step = one window = *)
(* one day; money in units of 1 M USDC (Q_FLOOR 10, Q_CEIL 50; R(d) is a   *)
(* non-decreasing ramp 1 .. RMAX = 2; the real R(d) never exceeds 1 M, the *)
(* value 2 only serves to exercise "D binds").                             *)
(*   nR      the last NH installed sets' n;  n-hat = min                   *)
(*   C       global liabilities = vault + hot balance (TN - PN - burned)   *)
(*   cl / fcl  claimable withdrawal leaves (honest / forged), unpaid       *)
(*   dw      windows since the last consumed checkpoint                    *)
(* Q(n-hat) = n-hat >= 10 ? max(Q_FLOOR, Q_CEIL * min(n-hat, 232) / 232)   *)
(*                        : Q_CEIL * n-hat / 232;   D = max(Q, C) / 10;    *)
(* I = 2 * D * dw (D4-10 (g));  paid per day <= min(R(d), D).              *)
(* The registry / hot vault compute with the switches below; the ghosts    *)
(* compare against the functions as the text states them (Qspec, Dspec).   *)
(*   QMode  "min" (v7) | "cur" (n-hat = newest n) | "max"                  *)
(*   FloorAlways  mutant: the floor also applies for n-hat < 10            *)
(*   DMode  "max" (v7: max(Q, C) / 10) | "q" (Q / 10)                      *)
(*   PayMode "min" (v7: min(R, D)) | "max"                                 *)
(*   CapG   D4-10 (g) on / off                                             *)
(* Breach = the forgery scenario of 4.6.6 section 6 row 3 (both proof      *)
(* systems, >= T* witness keys and D2 lost): from then on the adversary    *)
(* adds forged leaves x to every consumed checkpoint.  DepAfter: honest    *)
(* users keep depositing after the breach (nothing on chain tells them).   *)
(***************************************************************************)
EXTENDS Integers, Sequences, FiniteSets, TLC

CONSTANTS NH, NSet, QMode, FloorAlways, DMode, PayMode, CapG, Breach, DepAfter, Honest

QF == 10
QC == 50
BQN == 232
RMAX == 2
VARIABLES nR, C, cl, fcl, r, dw, br, b0, loss, qv, badDep, badPay, badCkpt, lowCap
vars == <<nR, C, cl, fcl, r, dw, br, b0, loss, qv, badDep, badPay, badCkpt, lowCap>>

Min(a, b) == IF a < b THEN a ELSE b
Max(a, b) == IF a > b THEN a ELSE b
Shift(s, x) == Append(Tail(s), x)
MinOf(s) == CHOOSE x \in {s[i] : i \in 1..Len(s)} : \A j \in 1..Len(s) : x <= s[j]
MaxOf(s) == CHOOSE x \in {s[i] : i \in 1..Len(s)} : \A j \in 1..Len(s) : x >= s[j]
Qraw(n, fl) == IF n >= 10 \/ fl THEN Max(QF, (QC * Min(n, BQN)) \div BQN) ELSE (QC * n) \div BQN
Qspec(s) == Qraw(MinOf(s), FALSE)
NReg(s) == IF QMode = "min" THEN MinOf(s) ELSE IF QMode = "cur" THEN s[Len(s)] ELSE MaxOf(s)
Qreg(s) == Qraw(NReg(s), FloorAlways)

Init == /\ nR \in {[i \in 1..NH |-> n] : n \in NSet} /\ C = 0 /\ cl = 0 /\ fcl = 0 /\ r = 1 /\ dw = 1
        /\ br = FALSE /\ b0 = 0 /\ loss = 0 /\ qv = Qreg(nR)
        /\ badDep = FALSE /\ badPay = FALSE /\ badCkpt = FALSE /\ lowCap = FALSE

Step(nn, wit, a, req, x, pp, brk, rup) ==
  LET br1   == br \/ brk
      \* ---- this window's checkpoint: honest requests + forged leaves; D4-10 (g) ----
      ds0   == Max(Qspec(nR), C) \div 10
      dr0   == (IF DMode = "max" THEN Max(Qreg(nR), C) ELSE Qreg(nR)) \div 10
      hreq  == IF req THEN Min(2 * ds0 * dw, C - cl) ELSE 0       \* L3 rejects more than 2 D per window
      fx    == IF br1 THEN x ELSE 0
      capOK == ~CapG \/ hreq + fx <= 2 * dr0 * dw
      cons  == wit /\ capOK                                        \* the entry matures and is consumed
      nR1   == IF cons /\ nn >= 4 THEN Shift(nR, nn) ELSE nR
      cl1   == IF cons THEN cl + hreq ELSE cl
      fcl1  == IF cons THEN Min(fcl + fx, QC) ELSE fcl
      \* ---- deposit ----
      q1    == Qreg(nR1)
      aa    == IF a = -1 THEN q1 - C ELSE a
      depOK == aa > 0 /\ NReg(nR1) >= 10 /\ C + aa <= q1 /\ (~br1 \/ DepAfter)
      C1    == IF depOK THEN C + aa ELSE C
      \* ---- payout (forged leaves are paid first) ----
      ds1   == Max(Qspec(nR1), C1) \div 10
      dr1   == (IF DMode = "max" THEN Max(q1, C1) ELSE q1) \div 10
      lim   == IF PayMode = "min" THEN Min(r, dr1) ELSE Max(r, dr1)
      p     == IF pp THEN Min(Min(cl1 + fcl1, lim), C1) ELSE 0
      pf    == Min(p, fcl1)
  IN
  /\ nR' = nR1 /\ qv' = q1
  /\ C' = C1 - p /\ cl' = cl1 - (p - pf) /\ fcl' = fcl1 - pf
  /\ r' = IF rup THEN Min(r + 1, RMAX) ELSE r
  /\ dw' = IF cons THEN 1 ELSE Min(dw + 1, 3)
  /\ br' = br1 /\ b0' = IF brk /\ ~br THEN C ELSE b0
  /\ loss' = Min(loss + pf, (IF brk /\ ~br THEN C ELSE b0) + 1)
  \* C.7 #32: an accepted deposit with C + A above the quota as the text defines it (seven-window minimum)
  /\ badDep' = (badDep \/ (depOK /\ (C + aa > Qspec(nR1) \/ MinOf(nR1) < 10)))
  \* C.7 #33: more than min(R(d), D) paid in a day
  /\ badPay' = (badPay \/ p > Min(r, ds1))
  \* C.7 #34: a consumed checkpoint adds more than I = 2 D dw
  /\ badCkpt' = (badCkpt \/ (cons /\ hreq + fx > 2 * ds0 * dw))
  \* C.7 #40 (I-45): the day's capacity is below min(R(d), C / 10)
  /\ lowCap' = (lowCap \/ lim < Min(r, C1 \div 10))

Next == \E nn \in NSet : \E wit \in BOOLEAN :
        \E a \in {0, 5, -1} : \E req \in (IF Honest THEN BOOLEAN ELSE {FALSE}) :
        \E x \in (IF br \/ Breach THEN {0, 2 * ((Max(Qspec(nR), C)) \div 10) * dw, QC} ELSE {0}) :
        \E pp \in BOOLEAN : \E brk \in (IF Breach /\ ~br THEN BOOLEAN ELSE {FALSE}) : \E rup \in BOOLEAN :
           Step(nn, wit, a, req, x, pp, brk, rup)
Spec == Init /\ [][Next]_vars

TypeOK == C \in 0..QC /\ cl \in 0..QC /\ fcl \in 0..QC /\ r \in 1..RMAX /\ dw \in 1..3
InvBootDepositCap  == ~badDep
InvBootOutflowRate == ~badPay
InvBootPerCkpt     == ~badCkpt
InvDrainCapacity   == ~lowCap
\* C.7 #44: the quota in use never exceeds the raw quota of ANY of the last NH installed sets (so it rises only after
\* NH consecutive windows and falls in the window n falls); the floor applies only for n-hat >= 10
InvNHatSmoothing   == /\ \A i \in 1..NH : qv <= Qraw(nR[i], FALSE)
                      /\ (MinOf(nR) < 10 => qv < QF)
                      /\ qv = Qspec(nR)
\* total forged payout <= balance at the moment of the breach (4.6.6 section 6 row 3 as written)
InvLossBound       == loss <= b0
\* ... <= the quota Q(n-hat) (the "summary" sentence of section 6); loss is capped at b0 + 1, so this can only fail
\* after a breach at a full vault (b0 = Q)
InvLossQuota       == loss <= Qspec(nR)
\* probes
ProbeNoLoss == loss = 0
=============================================================================

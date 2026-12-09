------------------------------ MODULE CoreV10Grad -----------------------------
(***************************************************************************)
(* ROUND 8 (C.1 B #17; I-72): CoreV9Grad + the v10 cross-check             *)
(*   CrossMode "v10": lastBadW < W_g - (G - 1) \/ lastBadW > W_g, W_g =     *)
(*   window(grad_height) as carried by PV-11 of the installed entry (with  *)
(*   ForgePV the adversary also chooses the grad_height it presents).      *)
(*   TrackBad: ghost set of ALL installed unqualified windows (badW), for  *)
(*   InvGradCross10 (segment form) and the probe InvForgedFlipCleanG.      *)
(* CrossMode "v9" / "nolastbad" and TrackBad = FALSE: CoreV9Grad.           *)
(* ROUND 7.  ES-D11-CORE v9 4.6.6 section 7 (conditional sunset, R-22),    *)
(* I-61 / I-62 / I-63, appendix C.2 #11 (graduation counter) and #12 (the  *)
(* three branches of the deposit gate).  ONE shard, one step = one window  *)
(* slot (about one day).  SCALED constants: G for GRAD_RUN_WINDOWS (183),  *)
(* K of M for 7 of 10, BACK for the 1 096-window backstop, SUNE for        *)
(* BOOT_SUNSET_ETH.                                                        *)
(* L3 (every PRODUCED window; a halted chain produces none):               *)
(*   qualified window = set formed /\ n >= 262 /\ F_CAN_SIGN = 0           *)
(*   run  +1 on a qualified window, reset to 0 otherwise; grad latches at  *)
(*   run >= G (one way); bs = boot_backstop latches at window BACK         *)
(* Registry (sees only the windows whose entry is installed, inst):        *)
(*   rI  classes of the last M installed sets, nR / fR the last NH n / F,  *)
(*   lastBad = window number of the latest installed unqualified set,      *)
(*   gSeen / bSeen = L3 latches carried by the PV of an installed entry,   *)
(*   tier 0 Closed, 1 Cold, 2 Grad.                                        *)
(*   Cold : ~bootEnd (as known) /\ K of the last M installed sets n >= 10  *)
(*   Grad : PV says graduated /\ lastBad + G <= current window /\ K of M   *)
(*          installed sets qualified                                       *)
(* depositGate: graduated: tier >= Cold /\ n-hat >= 262 /\ F-hat = 0;      *)
(*   backstop and not graduated: FALSE; in the window: tier = Cold /\      *)
(*   n-hat >= 10.  Payouts: tier >= Cold, in every branch.                 *)
(* Mutants: GradMode "kofm" | "noreset" | "clock"; CrossMode "nolastbad";  *)
(* GateMut "restart" (after graduation a low n-hat falls back to the Cold  *)
(* branch) | "bsPay" (the backstop also stops payouts) | "eligAlways" (a   *)
(* shard activated after the end of the window gets a window of its own).  *)
(* ForgePV: the L3 graduation bit presented to the registry may be false.  *)
(***************************************************************************)
EXTENDS Integers, Sequences, FiniteSets, TLC
CONSTANTS G, M, K, NH, BACK, SUNE, TMAX, NSet, Elig, HaltOK, GradMode, CrossMode, GateMut, ForgePV, TrackBad
COLD == 10
GRADN == 262
FORM == 4
VARIABLES et, ht, run, grad, gradAt, bs, hist, rI, nR, fR, lastBad, tier, gSeen, bSeen,
          badGrad, badFlip, flipMiss, depBad, restart, bsDep, payBad, lateDep, lagDep, clockGrad, badW, badFlip10, weakFlip, segFlip
vars == <<et, ht, run, grad, gradAt, bs, hist, rI, nR, fR, lastBad, tier, gSeen, bSeen,
          badGrad, badFlip, flipMiss, depBad, restart, bsDep, payBad, lateDep, lagDep, clockGrad, badW, badFlip10, weakFlip, segFlip>>
Shift(s, x) == Append(Tail(s), x)
Cnt(s, c) == Cardinality({i \in 1..Len(s) : s[i] >= c})
MinOf(s) == CHOOSE x \in {s[i] : i \in 1..Len(s)} : \A j \in 1..Len(s) : x <= s[j]
MaxOf(s) == CHOOSE x \in {s[i] : i \in 1..Len(s)} : \A j \in 1..Len(s) : x >= s[j]
Init == /\ et = 0 /\ ht = 0 /\ run = 0 /\ grad = FALSE /\ gradAt = -1 /\ bs = FALSE /\ hist = [i \in 1..G |-> 0]
        /\ rI = [i \in 1..M |-> 0] /\ nR = [i \in 1..NH |-> 0] /\ fR = [i \in 1..NH |-> 0] /\ lastBad = -1
        /\ tier = 0 /\ gSeen = FALSE /\ bSeen = FALSE
        /\ badGrad = FALSE /\ badFlip = FALSE /\ flipMiss = FALSE /\ depBad = FALSE /\ restart = FALSE /\ bsDep = FALSE
        /\ payBad = FALSE /\ lateDep = FALSE /\ lagDep = FALSE /\ clockGrad = FALSE /\ badW = {} /\ badFlip10 = FALSE /\ weakFlip = FALSE /\ segFlip = FALSE
Step(halt, n, f, inst, forge, dep, fgh) ==
  LET prod  == ~halt
      t     == et + 1
      h     == IF prod THEN ht + 1 ELSE ht
      qual  == n >= GRADN /\ f = 0
      run2  == IF ~prod THEN run ELSE IF qual THEN run + 1 ELSE IF GradMode = "noreset" THEN run ELSE 0
      hist2 == IF prod THEN Shift(hist, IF qual THEN 1 ELSE 0) ELSE hist
      gnew  == ~grad /\ (IF GradMode = "clock" THEN t >= G
                         ELSE prod /\ (IF GradMode = "kofm" THEN Cnt(hist2, 1) >= K ELSE run2 >= G))
      grad2 == grad \/ gnew
      bs2   == bs \/ (prod /\ h >= BACK)
      ins   == prod /\ inst /\ n >= FORM
      rI2   == IF ins THEN Shift(rI, IF qual THEN 2 ELSE IF n >= COLD THEN 1 ELSE 0) ELSE rI
      nR2   == IF ins THEN Shift(nR, n) ELSE nR
      fR2   == IF ins THEN Shift(fR, f) ELSE fR
      lb2   == IF ins /\ ~qual THEN h ELSE lastBad
      pvG   == grad2 \/ (forge /\ ForgePV)
      gS2   == gSeen \/ (ins /\ pvG)
      bS2   == bSeen \/ (ins /\ bs2)
      wg    == IF grad2 THEN (IF gnew THEN h ELSE gradAt) ELSE fgh               \* W_g read from the PV of this entry
      bw2   == IF TrackBad /\ ins /\ ~qual THEN badW \cup {h} ELSE badW
      lbOK  == CrossMode = "nolastbad" \/ lb2 = -1
               \/ (IF CrossMode = "v10" THEN lb2 < wg - (G - 1) \/ lb2 > wg ELSE lb2 + G <= h)
      toG   == ins /\ pvG /\ lbOK /\ Cnt(rI2, 2) >= K
      endK  == gS2 \/ bS2 \/ t >= SUNE \/ (~Elig /\ GateMut # "eligAlways")       \* bootEnd as the registry knows it
      toC   == ins /\ tier = 0 /\ ~endK /\ Cnt(rI2, 1) >= K
      tier2 == IF toG THEN 2 ELSE IF toC THEN 1 ELSE tier
      nhat  == MinOf(nR2)
      fhat  == MaxOf(fR2)
      cur   == nhat >= GRADN /\ fhat = 0
      back  == bS2 \/ t >= SUNE
      gate  == IF gS2 THEN tier2 >= 1 /\ (cur \/ (GateMut = "restart" /\ nhat >= COLD))
               ELSE IF endK THEN FALSE
               ELSE tier2 = 1 /\ nhat >= COLD
      pay   == tier2 >= 1 /\ ~(GateMut = "bsPay" /\ back /\ ~gS2)
      acc   == dep /\ gate
  IN /\ et' = t /\ ht' = h /\ run' = run2 /\ hist' = hist2 /\ grad' = grad2 /\ bs' = bs2
     /\ gradAt' = (IF gnew THEN h ELSE gradAt)
     /\ rI' = rI2 /\ nR' = nR2 /\ fR' = fR2 /\ lastBad' = lb2 /\ tier' = tier2 /\ gSeen' = gS2 /\ bSeen' = bS2
     /\ badGrad' = (badGrad \/ (gnew /\ Cnt(hist2, 1) < G))
     /\ clockGrad' = (clockGrad \/ (gnew /\ h < G))
     /\ badFlip' = (badFlip \/ (toG /\ tier < 2 /\ (~grad2 \/ (lb2 # -1 /\ lb2 + G > h))))
     /\ flipMiss' = (flipMiss \/ (ins /\ grad2 /\ tier2 < 2 /\ Cnt(rI2, 2) >= K /\ ~lbOK /\ lb2 > gradAt' /\ gradAt' # -1))
     /\ depBad' = (depBad \/ (acc /\ gS2 /\ ~cur))
     /\ restart' = (restart \/ (acc /\ endK /\ ~cur))
     /\ bsDep' = (bsDep \/ (acc /\ back /\ ~gS2))
     /\ payBad' = (payBad \/ (tier2 >= 1 /\ ~pay))
     /\ lateDep' = (lateDep \/ (acc /\ back /\ gS2))
     /\ lagDep' = (lagDep \/ (acc /\ (grad2 \/ bs2) /\ ~cur))
     /\ badW' = bw2
     /\ badFlip10' = (badFlip10 \/ (toG /\ tier < 2 /\ (~grad2 \/ \E b \in bw2 : wg - (G - 1) <= b /\ b <= wg)))
     /\ segFlip' = (segFlip \/ (toG /\ tier < 2 /\ \E b \in bw2 : wg - (G - 1) <= b /\ b <= wg))
     /\ weakFlip' = (weakFlip \/ (toG /\ tier < 2 /\ ~grad2 /\ \E b \in bw2 : b + G > h))
Next == /\ et < TMAX
        /\ \E halt \in (IF HaltOK THEN BOOLEAN ELSE {FALSE}), n \in NSet, f \in {0, 1}, inst \in BOOLEAN,
              forge \in (IF ForgePV THEN BOOLEAN ELSE {FALSE}), dep \in BOOLEAN,
              fgh \in (IF ForgePV /\ CrossMode # "v9" THEN 0..(ht + 1) ELSE {0}) :
              Step(halt, n, f, inst, forge, dep, fgh)
Spec == Init /\ [][Next]_vars
TypeOK == tier \in 0..2 /\ run >= 0
\* I-61
InvGradMonotone == [][(grad => grad') /\ tier' >= tier]_vars
InvGradNeedsRun == ~badGrad                 \* the L3 latch is set only at the end of G consecutive qualified windows
InvNoClockGrad  == ~clockGrad               \* ... of which at least G were PRODUCED (Ethereum time does not count)
InvGradCross    == ~badFlip                 \* registry flip => L3 bit true /\ no installed unqualified window in the last G
\* (added) a permanently graduated shard is not kept out of Grad by an unqualified window installed AFTER grad_height
InvFlipNotBlockedByLaterBad == ~flipMiss
\* I-72 (segment form): the registry flips to Grad => the L3 bit is true /\ no installed unqualified window inside
\* [W_g - (G - 1), W_g]   (needs TrackBad)
InvGradCross10 == ~badFlip10
\* probe (needs TrackBad, ForgePV): a FORGED graduation bit never flips the tier while an unqualified window was installed
\* in the last G windows (what the v9 form lastBad + G <= current guaranteed)
InvForgedFlipCleanG == ~weakFlip
\* (needs TrackBad) no flip - with a true or a forged graduation bit - while an installed unqualified window lies inside the
\* segment [W_g - (G - 1), W_g] that the presented PV claims
InvGradCrossSeg == ~segFlip
\* I-62 / I-63 / C.2 #12
InvDepositPostGrad == ~depBad               \* deposit after graduation => current n-hat >= 262 /\ F-hat = 0
InvNoRestart == ~restart                    \* after bootEnd (as known to the registry) no deposit on the Cold branch
InvBackstopDepositOnly == ~bsDep /\ ~payBad \* backstop without graduation: no deposit; payouts as before
InvNoColdForNewShard == ~Elig => tier # 1
\* reachability probes (EXPECTED to be violated)
ProbeNoLateGradDeposit == ~lateDep          \* InvLateGradResume: graduation after the backstop re-opens deposits
ProbeNoGrad == tier < 2
ProbeNoLagDeposit == ~lagDep                \* a Cold-branch deposit after the L3 latch, before the registry has seen it
=============================================================================

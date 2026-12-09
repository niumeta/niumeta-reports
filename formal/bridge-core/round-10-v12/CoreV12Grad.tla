------------------------------ MODULE CoreV12Grad -----------------------------
(***************************************************************************)
(* ROUND 10 (C.2 #12, #15; I-72 v12; R11-L4; O9-5 (a)):                    *)
(* CoreV11Grad + the consistency check (iii) by HEIGHT and the off-by-one  *)
(* conventions of W_g.  Heights: the entry (checkpoint) at the end of      *)
(* window h has height 2 h; grad_height = 2 * (window in which grad_run    *)
(* reached G) (block end of that window).  EarlyOn: the graduation window  *)
(* may also have an EARLIER installed entry (height 2 h - 1 < grad_height, *)
(* graduation bit 0, same window number).                                  *)
(*   IiiMode "window" (v11): lastZeroW < W_g <= window(q);                 *)
(*           "height" (v12): lastZeroH < grad_height <= q.c.               *)
(*   WgConv  "last" (v12: W_g = the last qualified window of the run);     *)
(*           "prev" (the other reading of v11: the window before it).      *)
(*   WgLow (ES-D4 candidate, O9-5 (a), NOT the text): the registry also    *)
(*     requires W_g >= activation window + G - 1 (= G here).               *)
(* Ghost stuck: honest PV, the shard has graduated, K of M installed sets  *)
(* qualify, no installed unqualified window lies inside the true run -     *)
(* and the tier still does not flip (InvNoStuck).                          *)
(* IiiMode "window", WgConv "last", EarlyOn = WgLow = FALSE: CoreV11Grad.  *)
(***************************************************************************)
(***************************************************************************)
(* ROUND 9 (C.2 #11; I-72 v11; N8-7): CoreV10Grad + the v11 cross-check    *)
(*   registry also stores pgb = preGradBadW (latest unqualified window of  *)
(*   an installed entry whose graduation bit is 0, or is 1 with the entry  *)
(*   window <= the grad_height window IT carries), lz = lastZeroW (latest  *)
(*   installed entry with bit 0), ghs = gradHSeen (grad_height of the      *)
(*   first installed entry with bit 1; -1 = none).                         *)
(*   CrossMode "v11": flip needs (i) pgb + G <= window(q), (ii) lastBad    *)
(*   outside [W_g - (G-1), W_g] /\ pgb < W_g - (G-1), (iii) lz < W_g <=    *)
(*   window(q) /\ q.grad_height = ghs, (iv) K of M (unchanged).            *)
(*   "v11_no3": without (iii); "v11_noseen": (iii) without the ghs test;   *)
(*   "v11b" (candidate, NOT the text): pgb classifies a bit-1 entry by     *)
(*   gradHSeen instead of the grad_height the entry itself carries.        *)
(*   Ghost zbW: unqualified windows installed with bit 0 (needs TrackBad). *)
(***************************************************************************)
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
CONSTANTS G, M, K, NH, BACK, SUNE, TMAX, NSet, Elig, HaltOK, GradMode, CrossMode, GateMut, ForgePV, TrackBad,
          IiiMode, WgConv, EarlyOn, WgLow
COLD == 10
GRADN == 262
FORM == 4
VARIABLES et, ht, run, grad, gradAt, bs, hist, rI, nR, fR, lastBad, tier, gSeen, bSeen,
          badGrad, badFlip, flipMiss, depBad, restart, bsDep, payBad, lateDep, lagDep, clockGrad, badW, badFlip10, weakFlip, segFlip,
          pgb, lz, ghs, zbW, bad11, weak11, lzH, stuck
vars == <<et, ht, run, grad, gradAt, bs, hist, rI, nR, fR, lastBad, tier, gSeen, bSeen,
          badGrad, badFlip, flipMiss, depBad, restart, bsDep, payBad, lateDep, lagDep, clockGrad, badW, badFlip10, weakFlip, segFlip,
          pgb, lz, ghs, zbW, bad11, weak11, lzH, stuck>>
V11M == CrossMode \in {"v11", "v11_no3", "v11_noseen", "v11b"}
Shift(s, x) == Append(Tail(s), x)
Cnt(s, c) == Cardinality({i \in 1..Len(s) : s[i] >= c})
MinOf(s) == CHOOSE x \in {s[i] : i \in 1..Len(s)} : \A j \in 1..Len(s) : x <= s[j]
MaxOf(s) == CHOOSE x \in {s[i] : i \in 1..Len(s)} : \A j \in 1..Len(s) : x >= s[j]
Init == /\ et = 0 /\ ht = 0 /\ run = 0 /\ grad = FALSE /\ gradAt = -1 /\ bs = FALSE /\ hist = [i \in 1..G |-> 0]
        /\ rI = [i \in 1..M |-> 0] /\ nR = [i \in 1..NH |-> 0] /\ fR = [i \in 1..NH |-> 0] /\ lastBad = -1
        /\ tier = 0 /\ gSeen = FALSE /\ bSeen = FALSE
        /\ badGrad = FALSE /\ badFlip = FALSE /\ flipMiss = FALSE /\ depBad = FALSE /\ restart = FALSE /\ bsDep = FALSE
        /\ payBad = FALSE /\ lateDep = FALSE /\ lagDep = FALSE /\ clockGrad = FALSE /\ badW = {} /\ badFlip10 = FALSE /\ weakFlip = FALSE /\ segFlip = FALSE
        /\ pgb = -1 /\ lz = -1 /\ ghs = -1 /\ zbW = {} /\ bad11 = FALSE /\ weak11 = FALSE /\ lzH = -1 /\ stuck = FALSE
Step(halt, n, f, inst, forge, dep, fgh, early) ==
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
      ghs2  == IF V11M /\ ins /\ pvG /\ ghs = -1 THEN wg ELSE ghs
      \* W_g as the registry numbers it; the early entry of the graduation window (bit 0, height 2 h - 1)
      wgx   == IF WgConv = "prev" THEN wg - 1 ELSE wg
      erl   == EarlyOn /\ early /\ ins /\ gnew
      pre   == ~pvG \/ h <= (IF CrossMode = "v11b" THEN ghs2 ELSE wgx)
      pgb2  == IF V11M /\ ins /\ ~qual /\ pre THEN h ELSE pgb
      lz2   == IF V11M /\ ins /\ (~pvG \/ erl) THEN h ELSE lz
      lzH2  == IF IiiMode # "height" THEN lzH ELSE IF V11M /\ erl THEN 2 * h - 1 ELSE IF V11M /\ ins /\ ~pvG THEN 2 * h ELSE lzH
      iiiOK == IF IiiMode = "height" THEN lzH2 < 2 * wg /\ 2 * wg <= 2 * h ELSE lz2 < wgx /\ wgx <= h
      zb2   == IF V11M /\ TrackBad /\ ins /\ ~qual /\ ~pvG THEN zbW \cup {h} ELSE zbW
      lbOK  == IF V11M
               THEN /\ (pgb2 = -1 \/ pgb2 + G <= h)
                    /\ (lb2 = -1 \/ lb2 < wgx - (G - 1) \/ lb2 > wgx) /\ (pgb2 = -1 \/ pgb2 < wgx - (G - 1))
                    /\ (CrossMode = "v11_no3" \/ iiiOK)
                    /\ (~WgLow \/ wg >= G)
                    /\ (CrossMode \in {"v11_no3", "v11_noseen"} \/ wg = ghs2)
               ELSE CrossMode = "nolastbad" \/ lb2 = -1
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
     /\ pgb' = pgb2 /\ lz' = lz2 /\ ghs' = ghs2 /\ zbW' = zb2 /\ lzH' = lzH2
     /\ stuck' = (stuck \/ (V11M /\ ~ForgePV /\ TrackBad /\ ins /\ grad2 /\ tier2 < 2 /\ Cnt(rI2, 2) >= K
                             /\ (\A b \in bw2 : b < gradAt' - (G - 1) \/ b > gradAt')))
     /\ bad11' = (bad11 \/ (V11M /\ toG /\ tier < 2 /\ (~grad2 \/ (\E b \in bw2 : wg - (G - 1) <= b /\ b <= wg)
                                                          \/ (pgb2 # -1 /\ pgb2 + G > h) \/ ~iiiOK)))
     /\ weak11' = (weak11 \/ (V11M /\ toG /\ tier < 2 /\ ~grad2 /\ \E b \in zb2 : b + G > h))
Next == /\ et < TMAX
        /\ \E halt \in (IF HaltOK THEN BOOLEAN ELSE {FALSE}), n \in NSet, f \in {0, 1}, inst \in BOOLEAN,
              forge \in (IF ForgePV THEN BOOLEAN ELSE {FALSE}), dep \in BOOLEAN,
              fgh \in (IF ForgePV /\ CrossMode # "v9" THEN 0..(ht + 1) ELSE {0}),
              early \in (IF EarlyOn THEN BOOLEAN ELSE {FALSE}) :
              Step(halt, n, f, inst, forge, dep, fgh, early)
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
\* ---------------- round 9 (I-72 v11) ----------------
\* (honest PV, needs TrackBad) flip => L3 bit /\ pgb + G <= window(q) /\ no installed unqualified window in the segment
\* /\ lastZero < W_g <= window(q)
InvGradCross11 == ~bad11
\* (ForgePV, TrackBad) a forged bit never flips while an unqualified window that was installed with bit 0 lies in the last G
InvForgedFlipCleanG11 == ~weak11
\* (ForgePV, TrackBad) no flip while ANY installed unqualified window lies inside the claimed segment (= InvGradCrossSeg)
InvForgedSegCovered == ~segFlip
\* ---------------- round 10 (I-72 v12) ----------------
InvGradCross12 == ~bad11                     \* = InvGradCross11 with (iii) in the form selected by IiiMode
\* (honest PV, TrackBad) a graduated shard whose K of M installed sets qualify always flips: no permanent "cannot flip"
InvNoStuck == ~stuck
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

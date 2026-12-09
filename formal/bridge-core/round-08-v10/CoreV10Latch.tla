---------------------------- MODULE CoreV10Latch ----------------------------
(***************************************************************************)
(* ROUND 8 (C.1 B #16, #24; joint review v10 R10-M5).  ES-D11-CORE v10     *)
(* 4.6.7.2a / I-71: the one-way latch of the guardian recheck layer of ONE *)
(* shard.  One step = one balance window = one balance checkpoint entry.   *)
(* Universe of recheck identities: F0 foundation genesis seats (honest,    *)
(* online), hc honest community guardians, ad adversary identities (open   *)
(* KYC registration); n = F0 + hc + ad <= 12 (scaled; the recheck set is   *)
(* the whole universe), threshold T(n) = BFT quorum, formed <=> n >= 4,    *)
(* GF_CAN_SIGN = 0 <=> F0 < T(n).  Net increase per window <= max(1,       *)
(* ceil(n / DIV)) when CapOn.                                              *)
(* Per window: the expert layer E signs digest "t" (captured, AdvE: "t",   *)
(* "f" or nothing); G: foundation + online honest community sign "t", the  *)
(* adversary identities sign "t", "f" or abstain.                          *)
(*   conflict evidence = a threshold recheck signature on a digest other   *)
(*     than the expert digest (or two threshold recheck signatures):       *)
(*     evidence-type stop (PreConf "stop" = v10 also before the latch;     *)
(*     "warn" = probe: before the latch only a warning).                   *)
(*   matured <=> not stopped /\ E signed d /\ (witG(d) \/ ~latched)        *)
(*   run: at every matured entry: witG /\ n >= LN /\ GF_CAN_SIGN = 0 =>    *)
(*     run + 1, otherwise 0; run >= RUN => latched (never cleared).        *)
(* LatchMode "v10"; "v9" (conjunction from genesis); "size" (latch as soon *)
(*   as n >= LN /\ GF_CAN_SIGN = 0, no signed run); "clear" (latch is      *)
(*   dropped when the run breaks).  Replace = registry replacement         *)
(*   (inheritBA): InheritMode "both" / "drop".                             *)
(***************************************************************************)
EXTENDS Integers
CONSTANTS F0, LN, RUN, HMAX, AMAX, CapOn, DIV, TMAX, AdvE, LatchMode, InheritMode, PreConf, ShrinkMay, OffMay, ReplMay
VARIABLES w, hc, ad, latched, run, qrun, qmet, lq, stopped, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch
vars == <<w, hc, ad, latched, run, qrun, qmet, lq, stopped, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch>>
T(n) == n - ((n - 1) \div 3)
Cap(n) == IF ~CapOn THEN 99 ELSE IF (n + DIV - 1) \div DIV > 1 THEN (n + DIV - 1) \div DIV ELSE 1
Init == /\ w = 0 /\ hc = 0 /\ ad = 0 /\ latched = (LatchMode = "v9") /\ run = 0 /\ qrun = 0 /\ qmet = FALSE /\ lq = -1
        /\ stopped = FALSE /\ forged = FALSE /\ absPre = FALSE /\ postBad = FALSE /\ forgedPostNoG = FALSE /\ advStop = FALSE
        /\ blk = FALSE /\ nAtLatch = 0
Step(h2, a2, eDig, am, off) ==
  LET n    == F0 + h2 + a2
      fm   == n >= 4
      gt   == F0 + (h2 - off) + (IF am = "t" THEN a2 ELSE 0)
      gf   == IF am = "f" THEN a2 ELSE 0
      wGt  == fm /\ gt >= T(n)
      wGf  == fm /\ gf >= T(n)
      wG(d) == IF d = "t" THEN wGt ELSE IF d = "f" THEN wGf ELSE FALSE
      conf == (wGt /\ wGf) \/ (wGt /\ eDig = "f") \/ (wGf /\ eDig = "t")
      stp  == conf /\ (latched \/ PreConf = "stop")
      mat  == ~stp /\ eDig # "none" /\ (wG(eDig) \/ ~latched)
      qual == mat /\ wG(eDig) /\ n >= LN /\ F0 < T(n)
      r2   == IF mat THEN (IF qual THEN run + 1 ELSE 0) ELSE run
      q2   == IF mat THEN (IF qual THEN qrun + 1 ELSE 0) ELSE qrun
      l2   == CASE LatchMode = "v10"  -> latched \/ r2 >= RUN
                [] LatchMode = "size" -> latched \/ (mat /\ n >= LN /\ F0 < T(n))
                [] LatchMode = "clear" -> r2 >= RUN
                [] OTHER -> TRUE
  IN /\ w' = w + 1 /\ hc' = h2 /\ ad' = a2
     /\ stopped' = stp /\ advStop' = (stp /\ ~latched /\ eDig = "t" /\ wGf)
     /\ forged' = (forged \/ (mat /\ eDig = "f"))
     /\ run' = r2 /\ qrun' = q2 /\ qmet' = (qmet \/ q2 >= RUN) /\ latched' = l2
     /\ lq' = (IF l2 /\ ~latched THEN q2 ELSE lq) /\ nAtLatch' = (IF l2 /\ ~latched THEN n ELSE nAtLatch)
     \* a honest expert digest was not consumed although nobody proved a conflict, before the real latch condition was ever met
     /\ absPre' = (absPre \/ (eDig = "t" /\ ~conf /\ ~mat /\ ~qmet))
     /\ blk' = (eDig = "t" /\ ~conf /\ ~mat)
     /\ postBad' = (postBad \/ (mat /\ latched /\ ~wG(eDig)))
     /\ forgedPostNoG' = (forgedPostNoG \/ (mat /\ eDig = "f" /\ latched /\ gf < T(n)))
Grow == w < TMAX /\ ~stopped /\
  \E h2 \in 0..HMAX, a2 \in 0..AMAX, eDig \in (IF AdvE THEN {"t", "f", "none"} ELSE {"t"}), am \in {"t", "f", "abs"}, off \in 0..HMAX :
     /\ off <= h2 /\ (off > 0 => OffMay)
     /\ (h2 + a2) - (hc + ad) <= Cap(F0 + hc + ad)
     /\ (~ShrinkMay => (h2 >= hc /\ a2 >= ad))
     /\ Step(h2, a2, eDig, am, off)
Replace == /\ ReplMay /\ ~stopped /\ w < TMAX
           /\ latched' = (IF InheritMode = "both" THEN latched ELSE FALSE) /\ run' = (IF InheritMode = "both" THEN run ELSE 0)
           /\ UNCHANGED <<w, hc, ad, qrun, qmet, lq, stopped, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch>>
Next == Grow \/ Replace
Spec == Init /\ [][Next]_vars
N == F0 + hc + ad
TypeOK == w \in 0..TMAX /\ run \in 0..TMAX
\* I-71
InvLatchMonotone == [][latched => latched']_vars
InvLatchNeedsRun == latched => (lq >= RUN /\ nAtLatch >= LN)
InvPreLatchNoBlock == ~absPre
InvPostLatchDual == ~postBad
\* I-52 after the latch: a forged digest is consumed only if the adversary identities alone reach the recheck threshold
InvDualGateLatched == ~forgedPostNoG
\* (with a honest expert layer) nothing forged is ever consumed
InvNoForged == ~forged
\* C.1 B #24: the universe cannot be filled to LN (and the latch reached) faster than the net-increase cap allows
InvFillSlow(wmin) == (N >= LN \/ latched) => w >= wmin
\* R10-M5 (a) probe: before the latch the adversary identities alone stop the bridge against a honest expert digest
ProbeNoAdvStopPreLatch == ~advStop
\* R10-M5 (b) probe: after the latch a universe that has shrunk below LN is blocked by abstention alone
ProbeNoPostLatchBlockSmall == ~(latched /\ blk /\ N < LN /\ 3 * ad < N + 3)
ProbeNoLatch == ~latched
ProbeNoBlockRightAfterLatch == ~(latched /\ blk /\ lq = 0)
=============================================================================

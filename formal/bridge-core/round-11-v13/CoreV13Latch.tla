---------------------------- MODULE CoreV13Latch ----------------------------
(***************************************************************************)
(* ROUND 11 (C.2 #9; ES-D11-CORE v13 4.6.7.7 v13; R12-M3): CoreV12Latch +  *)
(* the three non-malicious cases that end in a permanent expulsion.  Per   *)
(* window, among the honest community identities that are online:          *)
(*   kt <= KT   keys are STOLEN: the thief makes them sign the adversary's *)
(*              false digest (the owner still signs the committed one);    *)
(*   dv <= DVB  run an accepted client version whose PV recomputation      *)
(*              DIVERGES: they all sign the same wrong value "g" (and not  *)
(*              the committed one).  PVGate (GBC-31, the PV differential   *)
(*              gate): such a version is never listed, dv = 0;             *)
(*   am2 <= AMB are accused under an AMBIGUOUS stamp (two valid stamp      *)
(*              certificates for the height): they signed the committed    *)
(*              digest; the charge falls if the other certificate is shown *)
(*              inside the response window - Exon "any": anybody may hand  *)
(*              it in (v13), "self": only the accused, and an accused that *)
(*              is offline in that window (aoff of them) misses it.        *)
(* EV-G1 holds for every single false signature (member or aggregate), so  *)
(* with ExpelOn every such identity leaves the universe for good (xh       *)
(* counts honest ones by cause: xkt, xdv, xam).  A conflict STOP needs a   *)
(* threshold on ONE other digest: adversary + stolen keys on "f", or the   *)
(* divergent batch alone on "g".                                           *)
(* Ghosts: hstop (a stop whose false threshold consisted of honest         *)
(* identities only - the divergent batch), reuse as in round 10 (now over  *)
(* honest participants as well).                                           *)
(***************************************************************************)
(***************************************************************************)
(* ROUND 10 (C.2 #13; R11-M3; ES-D11-CORE v12 4.6.7.2a / 4.6.7.7):         *)
(* CoreV11Latch + "EV-G1 / EV-G2 established => the identity leaves the    *)
(* recheck universe for good" and a directed re-pin after a stop.          *)
(*   ExpelOn : every adversary identity that signed the false digest of an *)
(*     established conflict stop is removed (xp counts them; AB = number   *)
(*     of distinct identities the adversary can ever register).            *)
(*   RepinMay: Repin clears the stop (directed re-pin, D1 /\ D2, abstract).*)
(*   pa = identities still in the universe that already took part in an    *)
(*     established conflict stop; reuse = such an identity took part in a  *)
(*     second one (InvConflictStopOnce).                                   *)
(* ExpelOn = RepinMay = FALSE, AB = 99, ConfMin "thr": CoreV11Latch.        *)
(***************************************************************************)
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
(***************************************************************************)
(* ROUND 9 (C.2 #14; R10-M5 / N8-6 kept as the text; R10-L1 / N8-8):       *)
(* CoreV10Latch + ghosts for the two residues that v11 KEEPS:              *)
(*   advStopSmall: a stop before the latch against a honest expert digest  *)
(*     although the adversary identities are fewer than the recheck        *)
(*     threshold (InvConflictStopNeedsQuorum: a pre-latch stop against a   *)
(*     honest digest needs >= T(n) identities that signed a false digest,  *)
(*     each of them open to EV-G1);                                        *)
(*   forgedNoStop: before the latch a forged expert digest matured         *)
(*     although the recheck layer reached its threshold on the committed   *)
(*     digest (InvForgedStops; violated by PreConf = "warn").              *)
(*   leverBad: a honest expert digest did not mature although adversary +  *)
(*     offline identities are fewer than n - T(n) + 1 (InvNoNewLeverG).    *)
(* LatchMode "floor" (mutation, NOT the text): after the latch the recheck *)
(*   conjunct applies only while n >= LN (a head-count floor).             *)
(***************************************************************************)
EXTENDS Integers
CONSTANTS F0, LN, RUN, HMAX, AMAX, CapOn, DIV, TMAX, AdvE, LatchMode, InheritMode, PreConf, ShrinkMay, OffMay, ReplMay,
          ExpelOn, RepinMay, AB, ConfMin, KT, DVB, AMB, PVGate, Exon
VARIABLES w, hc, ad, latched, run, qrun, qmet, lq, stopped, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad,
          xp, pa, reuse, nstop, xkt, xdv, xam, hstop, ph
vars == <<w, hc, ad, latched, run, qrun, qmet, lq, stopped, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad, xp, pa, reuse, nstop, xkt, xdv, xam, hstop, ph>>
TRK == ExpelOn \/ RepinMay
T(n) == n - ((n - 1) \div 3)
Cap(n) == IF ~CapOn THEN 99 ELSE IF (n + DIV - 1) \div DIV > 1 THEN (n + DIV - 1) \div DIV ELSE 1
Init == /\ w = 0 /\ hc = 0 /\ ad = 0 /\ latched = (LatchMode = "v9") /\ run = 0 /\ qrun = 0 /\ qmet = FALSE /\ lq = -1
        /\ stopped = FALSE /\ forged = FALSE /\ absPre = FALSE /\ postBad = FALSE /\ forgedPostNoG = FALSE /\ advStop = FALSE
        /\ blk = FALSE /\ nAtLatch = 0 /\ advStopSmall = FALSE /\ forgedNoStop = FALSE /\ leverBad = FALSE
        /\ xp = 0 /\ pa = 0 /\ reuse = FALSE /\ nstop = 0
        /\ xkt = 0 /\ xdv = 0 /\ xam = 0 /\ hstop = FALSE /\ ph = 0
Step(h2, a2, eDig, am, off, kt, dv, am2, aoff) ==
  LET n    == F0 + h2 + a2
      fm   == n >= 4
      gt   == F0 + (h2 - off - dv) + (IF am = "t" THEN a2 ELSE 0)
      gf   == IF am = "f" THEN a2 + kt ELSE 0            \* stolen keys sign with the adversary
      wGg  == fm /\ dv >= T(n)                          \* the divergent batch alone reaches the threshold on "g"
      wGt  == fm /\ gt >= T(n)
      wGf  == fm /\ gf >= T(n)
      wG(d) == IF d = "t" THEN wGt ELSE IF d = "f" THEN wGf ELSE FALSE
      \* reviewer mutation (C.2 #14) ConfMin "one": ONE recheck signature on another digest already counts as conflict evidence
      cGf  == IF ConfMin = "one" THEN fm /\ gf >= 1 ELSE wGf
      conf == (wGt /\ cGf) \/ (wGt /\ eDig = "f") \/ (cGf /\ eDig = "t") \/ (wGg /\ eDig # "none")
      stp  == conf /\ (latched \/ PreConf = "stop")
      mat  == ~stp /\ eDig # "none" /\ (wG(eDig) \/ ~latched \/ (LatchMode = "floor" /\ n < LN))
      qual == mat /\ wG(eDig) /\ n >= LN /\ F0 < T(n)
      r2   == IF mat THEN (IF qual THEN run + 1 ELSE 0) ELSE run
      q2   == IF mat THEN (IF qual THEN qrun + 1 ELSE 0) ELSE qrun
      l2   == CASE LatchMode = "v10"  -> latched \/ r2 >= RUN
                [] LatchMode = "floor" -> latched \/ r2 >= RUN
                [] LatchMode = "size" -> latched \/ (mat /\ n >= LN /\ F0 < T(n))
                [] LatchMode = "clear" -> r2 >= RUN
                [] OTHER -> TRUE
      \* an established conflict stop caused by >= T(n) recheck identities that signed a false digest (EV-G1 for each)
      advst == stp /\ eDig = "t" /\ wGf
      \* honest identities under established evidence in this window: stolen keys that signed "f" (only if the adversary
      \* used them), the divergent batch, the accused that could not be exonerated
      ktx  == IF am = "f" THEN kt ELSE 0
      amx  == IF Exon = "any" THEN 0 ELSE aoff
      hx   == IF ExpelOn THEN ktx + dv + amx ELSE 0
      dvst == stp /\ wGg /\ ~wGf
  IN /\ w' = w + 1 /\ hc' = h2 - hx /\ ad' = (IF advst /\ ExpelOn THEN 0 ELSE a2)
     /\ xkt' = (IF ExpelOn THEN xkt + ktx ELSE xkt) /\ xdv' = (IF ExpelOn THEN xdv + dv ELSE xdv) /\ xam' = (IF ExpelOn THEN xam + amx ELSE xam)
     /\ hstop' = (hstop \/ dvst)
     \* honest identities still in the universe that took part in an established conflict stop
     /\ ph' = (IF advst \/ dvst THEN (IF ExpelOn THEN 0 ELSE ktx + dv) ELSE IF ph < h2 - hx THEN ph ELSE h2 - hx)
     /\ xp' = (IF advst /\ ExpelOn THEN xp + a2 ELSE xp)
     /\ pa' = (IF ~TRK THEN pa ELSE IF advst THEN (IF ExpelOn THEN 0 ELSE a2) ELSE IF pa < a2 THEN pa ELSE a2)
     /\ reuse' = (reuse \/ (TRK /\ advst /\ pa > 0) \/ ((advst \/ dvst) /\ ph > 0 /\ ktx + dv > 0))
     /\ nstop' = (IF TRK /\ advst /\ nstop < 3 THEN nstop + 1 ELSE nstop)
     /\ stopped' = stp /\ advStop' = (stp /\ ~latched /\ eDig = "t" /\ wGf)
     /\ forged' = (forged \/ (mat /\ eDig = "f"))
     /\ run' = r2 /\ qrun' = q2 /\ qmet' = (qmet \/ q2 >= RUN) /\ latched' = l2
     /\ lq' = (IF l2 /\ ~latched THEN q2 ELSE lq) /\ nAtLatch' = (IF l2 /\ ~latched THEN n ELSE nAtLatch)
     \* a honest expert digest was not consumed although nobody proved a conflict, before the real latch condition was ever met
     /\ absPre' = (absPre \/ (eDig = "t" /\ ~conf /\ ~mat /\ ~qmet))
     /\ blk' = (eDig = "t" /\ ~conf /\ ~mat)
     /\ postBad' = (postBad \/ (mat /\ latched /\ ~wG(eDig)))
     /\ advStopSmall' = (advStopSmall \/ (stp /\ ~latched /\ eDig = "t" /\ a2 + ktx < T(n) /\ dv < T(n)))
     /\ forgedNoStop' = (forgedNoStop \/ (~latched /\ eDig = "f" /\ wGt /\ mat))
     /\ leverBad' = (leverBad \/ (eDig = "t" /\ ~mat /\ a2 + off + dv < n - T(n) + 1))
     /\ forgedPostNoG' = (forgedPostNoG \/ (mat /\ eDig = "f" /\ latched /\ gf < T(n)))
Grow == w < TMAX /\ ~stopped /\
  \E h2 \in 0..HMAX, a2 \in 0..AMAX, eDig \in (IF AdvE THEN {"t", "f", "none"} ELSE {"t"}), am \in {"t", "f", "abs"}, off \in 0..HMAX,
     kt \in 0..KT, dv \in (IF PVGate THEN {0} ELSE 0..DVB), am2 \in 0..AMB, aoff \in 0..AMB :
     /\ off <= h2 /\ (off > 0 => OffMay)
     /\ kt + dv + am2 <= h2 - off /\ aoff <= am2 /\ (aoff > 0 => OffMay)
     /\ (h2 + a2) - (hc + ad) <= Cap(F0 + hc + ad)
     /\ a2 <= AB - xp
     /\ (~ShrinkMay => (h2 >= hc /\ a2 >= ad))
     /\ Step(h2, a2, eDig, am, off, kt, dv, am2, aoff)
Replace == /\ ReplMay /\ ~stopped /\ w < TMAX
           /\ latched' = (IF InheritMode = "both" THEN latched ELSE FALSE) /\ run' = (IF InheritMode = "both" THEN run ELSE 0)
           /\ UNCHANGED <<w, hc, ad, qrun, qmet, lq, stopped, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad, xp, pa, reuse, nstop, xkt, xdv, xam, hstop, ph>>
\* directed re-pin after an evidence-type stop: the stop is cleared, sets and latch are inherited
Repin == /\ RepinMay /\ stopped /\ w < TMAX /\ stopped' = FALSE
         /\ UNCHANGED <<w, hc, ad, latched, run, qrun, qmet, lq, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad, xp, pa, reuse, nstop, xkt, xdv, xam, hstop, ph>>
Next == Grow \/ Replace \/ Repin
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
\* ---------------- round 9 ----------------
InvConflictStopNeedsQuorum == ~advStopSmall
InvForgedStops == ~forgedNoStop
\* GR 9.4 #8: a honest expert digest is kept from maturing only by >= n - T(n) + 1 identities that abstain / sign falsely
InvNoNewLeverG == ~leverBad
ProbeNoLatch == ~latched
\* ---------------- round 10 (R11-M3) ----------------
\* every identity takes part in at most one established conflict stop
InvConflictStopOnce == ~reuse
\* expelled identities never come back: the adversary's identities in the universe + the expelled ones <= AB
InvExpelBudget == ad + xp <= AB
ProbeNoSecondStop == nstop < 2
ProbeNoBlockRightAfterLatch == ~(latched /\ blk /\ lq = 0)
\* ---------------- round 11 (R12-M3) ----------------
\* GBC-31: with the PV differential gate no identity is ever expelled for a version divergence, and no stop is caused by
\* honest identities alone
InvNoDivergenceExpel == xdv = 0 /\ ~hstop
\* v13: exoneration may be handed in by anybody => no honest identity is expelled under an ambiguous stamp
InvAmbigExonerated == xam = 0
\* probes (expected violated = reachable)
ProbeNoTheftExpel == xkt = 0
ProbeNoHonestStop == ~hstop
=============================================================================

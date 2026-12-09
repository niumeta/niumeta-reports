#!/usr/bin/env python3
"""Round 10 (one-off generator, kept for the record): CoreV12Latch / CoreV12Pin / CoreV12Grad from the round-9 modules in
../v11 by exact-once replacements.  With the neutral values of the new constants each module has the state graph of its
round-9 parent (the new variables stay constant)."""
import os
H = os.path.dirname(os.path.abspath(__file__))
def gen(src, dst, reps):
    s = open(f'{H}/../v11/{src}.tla').read()
    for old, new in reps:
        assert s.count(old) == 1, (src, s.count(old), old[:80])
        s = s.replace(old, new)
    open(f'{H}/{dst}.tla', 'w').write(s); print(dst, len(s))

# ---------------------------------------------------------------- Latch (C.2 #13; R11-M3; 4.6.7.7 v12)
gen('CoreV11Latch', 'CoreV12Latch', [
('---------------------------- MODULE CoreV11Latch ----------------------------\n',
 '''---------------------------- MODULE CoreV12Latch ----------------------------
(***************************************************************************)
(* ROUND 10 (C.2 #13; R11-M3; ES-D11-CORE v12 4.6.7.2a / 4.6.7.7):         *)
(* CoreV11Latch + "EV-G1 / EV-G2 established => the identity leaves the    *)
(* recheck universe for good" and a directed re-pin after a stop.          *)
(*   ExpelOn : every adversary identity that signed the false digest of an *)
(*     established conflict stop is removed (xp counts them; AB = number   *)
(*     of distinct identities the adversary can ever register).            *)
(*   RepinMay: Repin clears the stop (directed re-pin, D1 /\\ D2, abstract).*)
(*   pa = identities still in the universe that already took part in an    *)
(*     established conflict stop; reuse = such an identity took part in a  *)
(*     second one (InvConflictStopOnce).                                   *)
(* ExpelOn = RepinMay = FALSE, AB = 99, ConfMin "thr": CoreV11Latch.        *)
(***************************************************************************)
'''),
('CONSTANTS F0, LN, RUN, HMAX, AMAX, CapOn, DIV, TMAX, AdvE, LatchMode, InheritMode, PreConf, ShrinkMay, OffMay, ReplMay\n',
 'CONSTANTS F0, LN, RUN, HMAX, AMAX, CapOn, DIV, TMAX, AdvE, LatchMode, InheritMode, PreConf, ShrinkMay, OffMay, ReplMay,\n          ExpelOn, RepinMay, AB, ConfMin\n'),
('      conf == (wGt /\\ wGf) \\/ (wGt /\\ eDig = "f") \\/ (wGf /\\ eDig = "t")\n',
 '''      \\* reviewer mutation (C.2 #14) ConfMin "one": ONE recheck signature on another digest already counts as conflict evidence
      cGf  == IF ConfMin = "one" THEN fm /\\ gf >= 1 ELSE wGf
      conf == (wGt /\\ cGf) \\/ (wGt /\\ eDig = "f") \\/ (cGf /\\ eDig = "t")
'''),
('advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad\nvars == <<w, hc, ad, latched, run, qrun, qmet, lq, stopped, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad>>\n',
 'advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad,\n          xp, pa, reuse, nstop\nvars == <<w, hc, ad, latched, run, qrun, qmet, lq, stopped, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad, xp, pa, reuse, nstop>>\nTRK == ExpelOn \\/ RepinMay\n'),
('        /\\ blk = FALSE /\\ nAtLatch = 0 /\\ advStopSmall = FALSE /\\ forgedNoStop = FALSE /\\ leverBad = FALSE\n',
 '        /\\ blk = FALSE /\\ nAtLatch = 0 /\\ advStopSmall = FALSE /\\ forgedNoStop = FALSE /\\ leverBad = FALSE\n        /\\ xp = 0 /\\ pa = 0 /\\ reuse = FALSE /\\ nstop = 0\n'),
('  IN /\\ w\' = w + 1 /\\ hc\' = h2 /\\ ad\' = a2\n',
 '''      \\* an established conflict stop caused by >= T(n) recheck identities that signed a false digest (EV-G1 for each)
      advst == stp /\\ eDig = "t" /\\ wGf
  IN /\\ w' = w + 1 /\\ hc' = h2 /\\ ad' = (IF advst /\\ ExpelOn THEN 0 ELSE a2)
     /\\ xp' = (IF advst /\\ ExpelOn THEN xp + a2 ELSE xp)
     /\\ pa' = (IF ~TRK THEN pa ELSE IF advst THEN (IF ExpelOn THEN 0 ELSE a2) ELSE IF pa < a2 THEN pa ELSE a2)
     /\\ reuse' = (reuse \\/ (TRK /\\ advst /\\ pa > 0))
     /\\ nstop' = (IF TRK /\\ advst /\\ nstop < 3 THEN nstop + 1 ELSE nstop)
'''),
('     /\\ (h2 + a2) - (hc + ad) <= Cap(F0 + hc + ad)\n',
 '     /\\ (h2 + a2) - (hc + ad) <= Cap(F0 + hc + ad)\n     /\\ a2 <= AB - xp\n'),
('           /\\ UNCHANGED <<w, hc, ad, qrun, qmet, lq, stopped, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad>>\nNext == Grow \\/ Replace\n',
 '''           /\\ UNCHANGED <<w, hc, ad, qrun, qmet, lq, stopped, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad, xp, pa, reuse, nstop>>
\\* directed re-pin after an evidence-type stop: the stop is cleared, sets and latch are inherited
Repin == /\\ RepinMay /\\ stopped /\\ w < TMAX /\\ stopped' = FALSE
         /\\ UNCHANGED <<w, hc, ad, latched, run, qrun, qmet, lq, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad, xp, pa, reuse, nstop>>
Next == Grow \\/ Replace \\/ Repin
'''),
('ProbeNoLatch == ~latched\n',
 '''ProbeNoLatch == ~latched
\\* ---------------- round 10 (R11-M3) ----------------
\\* every identity takes part in at most one established conflict stop
InvConflictStopOnce == ~reuse
\\* expelled identities never come back: the adversary's identities in the universe + the expelled ones <= AB
InvExpelBudget == ad + xp <= AB
ProbeNoSecondStop == nstop < 2
'''),
])

# ---------------------------------------------------------------- Pin (C.2 #11; beacon v2.10 4.6 (iv), 8.5 item 11)
gen('CoreV11Pin', 'CoreV12Pin', [
('----------------------------- MODULE CoreV11Pin -----------------------------\n',
 '''----------------------------- MODULE CoreV12Pin -----------------------------
(***************************************************************************)
(* ROUND 10 (C.2 #11; beacon v2.10 4.6 (iv), 8.5 item 11; R11-L5, R11-L9): *)
(* CoreV11Pin + the reader of the withhold records (weight-down reader):   *)
(*   CensM / CENSW: the proposer keeps the TbPinShare of the honest        *)
(*     members CensM out of the chain during the windows 1..CENSW; after   *)
(*     that it is still the proposer's order that decides whether their    *)
(*     share lands BEFORE the pin is filled by the others (late = it       *)
(*     arrives after the fill and is an invalid transaction, 6.5 step 1).  *)
(*   wt[i] = window in which i's withhold record was written, shAt[i] =    *)
(*     window in which i's share went on chain, leftAt = window in which   *)
(*     the pin left "pending" (filled / abandoned).                        *)
(*   ReaderMode "v210": the record has weight 0 if within 1 window of      *)
(*     being written the member's share is on chain OR the pin has left    *)
(*     "pending"; "v29": only the first branch.                            *)
(*   pick: (R11-L9 observation) after the abandonment the dealing of the   *)
(*     successor round has started and the adversary holds its majority -  *)
(*     it can choose among candidate group keys.                           *)
(* TrackW = FALSE and CensM = {}: CoreV11Pin (same state count).           *)
(***************************************************************************)
'''),
('          DS2, DS3, DEAL3, FIN3, Fail2, AdvMaj3\n', '          DS2, DS3, DEAL3, FIN3, Fail2, AdvMaj3,\n          CensM, CENSW, ReaderMode, TrackW\n'),
('VARIABLES now, sh, st, wh, stake, succ, knewSucc, exitReq, exitDone, waited, val, late\nvars == <<now, sh, st, wh, stake, succ, knewSucc, exitReq, exitDone, waited, val, late>>\n',
 'VARIABLES now, sh, st, wh, stake, succ, knewSucc, exitReq, exitDone, waited, val, late, wt, shAt, leftAt, pick\nvars == <<now, sh, st, wh, stake, succ, knewSucc, exitReq, exitDone, waited, val, late, wt, shAt, leftAt, pick>>\n'),
('        /\\ exitReq = {} /\\ exitDone = {} /\\ waited = 0 /\\ val = 0 /\\ late = 0\n',
 '        /\\ exitReq = {} /\\ exitDone = {} /\\ waited = 0 /\\ val = 0 /\\ late = 0\n        /\\ wt = [i \\in Mem |-> 0] /\\ shAt = [i \\in Mem |-> 0] /\\ leftAt = 0 /\\ pick = FALSE\n'),
('        /\\ \\E adv \\in SUBSET AdvM, rq \\in SUBSET Mem :\n           LET t    == now + 1\n               sh2  == IF st # "pending" THEN sh ELSE sh \\cup adv \\cup (HonM \\ LostM)\n',
 '''        /\\ \\E adv \\in SUBSET AdvM, rq \\in SUBSET Mem, lateC \\in (IF CensM = {} THEN {FALSE} ELSE BOOLEAN) :
           LET t    == now + 1
               \\* shares of the honest members the proposer does not censor in this window
               base == sh \\cup adv \\cup ((HonM \\ LostM) \\ CensM)
               \\* the censored ones: nothing during 1..CENSW; afterwards before the fill, or (lateC) after the others' shares -
               \\* then invalid if those alone fill the pin
               cens == IF t <= CENSW \\/ (lateC /\\ Cardinality(base) >= TP) THEN {} ELSE CensM \\ LostM
               sh2  == IF st # "pending" THEN sh ELSE base \\cup cens
'''),
('              /\\ stake\' = [i \\in Mem |-> IF WithholdUse = "slash" /\\ i \\in wh2 THEN 0 ELSE stake[i]]\n',
 '''              /\\ stake' = [i \\in Mem |-> IF WithholdUse = "slash" /\\ i \\in wh2 THEN 0 ELSE stake[i]]
              /\\ wt' = (IF ~TrackW THEN wt ELSE [i \\in Mem |-> IF wt[i] = 0 /\\ i \\in wh2 THEN t ELSE wt[i]])
              /\\ shAt' = (IF ~TrackW THEN shAt ELSE [i \\in Mem |-> IF shAt[i] = 0 /\\ i \\in sh2 THEN t ELSE shAt[i]])
              /\\ leftAt' = (IF TrackW /\\ leftAt = 0 /\\ st2 # "pending" THEN t ELSE leftAt)
              /\\ pick' = (pick \\/ (TrackW /\\ st2 = "abandoned"
                                    /\\ LET k == IF ab THEN k2 ELSE succ
                                       IN (k = 2 /\\ AdvMaj2 /\\ ~Fail2 /\\ t >= DS2) \\/ (k = 3 /\\ AdvMaj3 /\\ t >= DS3)))
'''),
('InvPinnedUnique == st = "filled" => val = 1\n',
 '''InvPinnedUnique == st = "filled" => val = 1
\\* ---------------- round 10 (beacon v2.10) ----------------
\\* reader: the withhold record of i counts (non-zero weight) once its window of grace is over
Zero(i) == \\/ (shAt[i] > 0 /\\ shAt[i] <= wt[i] + DUE)
           \\/ (ReaderMode = "v210" /\\ leftAt > 0 /\\ leftAt <= wt[i] + DUE)
NZ(i) == wt[i] > 0 /\\ now >= wt[i] + DUE /\\ ~Zero(i)
\\* a honest member whose share the proposer kept out for one window is never counted with a non-zero weight
InvZeroWeightCensored == \\A i \\in CensM \\ LostM : ~NZ(i)
\\* v2.10 wording of InvRerollUnknown: at the abandon DECISION nobody can compute the successor value
InvRerollUnknownAtShelve == ~knewSucc
\\* R11-L9 (observation, EXPECTED reachable beyond the baseline): once the dealing of the successor round has started a party
\\* holding its majority can choose among candidate group keys
ProbeNoSuccPick == ~pick
'''),
])

# ---------------------------------------------------------------- Grad (C.2 #12, #15; R11-L4; 4.6.6 section 7.2 v12)
gen('CoreV11Grad', 'CoreV12Grad', [
('------------------------------ MODULE CoreV11Grad -----------------------------\n',
 '''------------------------------ MODULE CoreV12Grad -----------------------------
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
'''),
('CONSTANTS G, M, K, NH, BACK, SUNE, TMAX, NSet, Elig, HaltOK, GradMode, CrossMode, GateMut, ForgePV, TrackBad\n',
 'CONSTANTS G, M, K, NH, BACK, SUNE, TMAX, NSet, Elig, HaltOK, GradMode, CrossMode, GateMut, ForgePV, TrackBad,\n          IiiMode, WgConv, EarlyOn, WgLow\n'),
('          pgb, lz, ghs, zbW, bad11, weak11\nvars == <<et,', '          pgb, lz, ghs, zbW, bad11, weak11, lzH, stuck\nvars == <<et,'),
('          pgb, lz, ghs, zbW, bad11, weak11>>\n', '          pgb, lz, ghs, zbW, bad11, weak11, lzH, stuck>>\n'),
('        /\\ pgb = -1 /\\ lz = -1 /\\ ghs = -1 /\\ zbW = {} /\\ bad11 = FALSE /\\ weak11 = FALSE\nStep(halt, n, f, inst, forge, dep, fgh) ==\n',
 '        /\\ pgb = -1 /\\ lz = -1 /\\ ghs = -1 /\\ zbW = {} /\\ bad11 = FALSE /\\ weak11 = FALSE /\\ lzH = -1 /\\ stuck = FALSE\nStep(halt, n, f, inst, forge, dep, fgh, early) ==\n'),
('      pre   == ~pvG \\/ h <= (IF CrossMode = "v11b" THEN ghs2 ELSE wg)\n',
 '''      \\* W_g as the registry numbers it; the early entry of the graduation window (bit 0, height 2 h - 1)
      wgx   == IF WgConv = "prev" THEN wg - 1 ELSE wg
      erl   == EarlyOn /\\ early /\\ ins /\\ gnew
      pre   == ~pvG \\/ h <= (IF CrossMode = "v11b" THEN ghs2 ELSE wgx)
'''),
('      lz2   == IF V11M /\\ ins /\\ ~pvG THEN h ELSE lz\n',
 '''      lz2   == IF V11M /\\ ins /\\ (~pvG \\/ erl) THEN h ELSE lz
      lzH2  == IF IiiMode # "height" THEN lzH ELSE IF V11M /\\ erl THEN 2 * h - 1 ELSE IF V11M /\\ ins /\\ ~pvG THEN 2 * h ELSE lzH
      iiiOK == IF IiiMode = "height" THEN lzH2 < 2 * wg /\\ 2 * wg <= 2 * h ELSE lz2 < wgx /\\ wgx <= h
'''),
('''                    /\\ (lb2 = -1 \\/ lb2 < wg - (G - 1) \\/ lb2 > wg) /\\ (pgb2 = -1 \\/ pgb2 < wg - (G - 1))
                    /\\ (CrossMode = "v11_no3" \\/ (lz2 < wg /\\ wg <= h))
''', '''                    /\\ (lb2 = -1 \\/ lb2 < wgx - (G - 1) \\/ lb2 > wgx) /\\ (pgb2 = -1 \\/ pgb2 < wgx - (G - 1))
                    /\\ (CrossMode = "v11_no3" \\/ iiiOK)
                    /\\ (~WgLow \\/ wg >= G)
'''),
('     /\\ pgb\' = pgb2 /\\ lz\' = lz2 /\\ ghs\' = ghs2 /\\ zbW\' = zb2\n',
 '''     /\\ pgb' = pgb2 /\\ lz' = lz2 /\\ ghs' = ghs2 /\\ zbW' = zb2 /\\ lzH' = lzH2
     /\\ stuck' = (stuck \\/ (V11M /\\ ~ForgePV /\\ TrackBad /\\ ins /\\ grad2 /\\ tier2 < 2 /\\ Cnt(rI2, 2) >= K
                             /\\ (\\A b \\in bw2 : b < gradAt' - (G - 1) \\/ b > gradAt')))
'''),
('~(lz2 < wg /\\ wg <= h))))\n', '~iiiOK)))\n'),
('''              fgh \\in (IF ForgePV /\\ CrossMode # "v9" THEN 0..(ht + 1) ELSE {0}) :
              Step(halt, n, f, inst, forge, dep, fgh)
''', '''              fgh \\in (IF ForgePV /\\ CrossMode # "v9" THEN 0..(ht + 1) ELSE {0}),
              early \\in (IF EarlyOn THEN BOOLEAN ELSE {FALSE}) :
              Step(halt, n, f, inst, forge, dep, fgh, early)
'''),
('InvForgedSegCovered == ~segFlip\n',
 '''InvForgedSegCovered == ~segFlip
\\* ---------------- round 10 (I-72 v12) ----------------
InvGradCross12 == ~bad11                     \\* = InvGradCross11 with (iii) in the form selected by IiiMode
\\* (honest PV, TrackBad) a graduated shard whose K of M installed sets qualify always flips: no permanent "cannot flip"
InvNoStuck == ~stuck
'''),
])

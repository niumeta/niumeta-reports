#!/usr/bin/env python3
"""Round 11 (generator, kept for the record): CoreV13Latch.tla = ../v12/CoreV12Latch.tla + the three NON-MALICIOUS ways of
4.6.7.7 v13 in which a honest recheck identity ends up under established EV-G1 / EV-G2 evidence (appendix C.2 #9; joint
review v12 R12-M3; D3 v15 GBC-31 / gate 74).  Every replacement must match exactly once.  KT = DVB = AMB = 0 is the state
graph of CoreV12Latch (the new variables stay constant)."""
import os
H = os.path.dirname(os.path.abspath(__file__))
s = open(f'{H}/../v12/CoreV12Latch.tla').read()
def rep(old, new, cnt=1):
    global s
    assert s.count(old) == cnt, (s.count(old), old[:90])
    s = s.replace(old, new)
rep('---------------------------- MODULE CoreV12Latch ----------------------------\n(***************************************************************************)\n',
'''---------------------------- MODULE CoreV13Latch ----------------------------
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
''')
rep('          ExpelOn, RepinMay, AB, ConfMin\n', '          ExpelOn, RepinMay, AB, ConfMin, KT, DVB, AMB, PVGate, Exon\n')
rep('          xp, pa, reuse, nstop\nvars ==', '          xp, pa, reuse, nstop, xkt, xdv, xam, hstop, ph\nvars ==')
rep('leverBad, xp, pa, reuse, nstop>>\nTRK', 'leverBad, xp, pa, reuse, nstop, xkt, xdv, xam, hstop, ph>>\nTRK')
rep('        /\\ xp = 0 /\\ pa = 0 /\\ reuse = FALSE /\\ nstop = 0\n',
    '        /\\ xp = 0 /\\ pa = 0 /\\ reuse = FALSE /\\ nstop = 0\n        /\\ xkt = 0 /\\ xdv = 0 /\\ xam = 0 /\\ hstop = FALSE /\\ ph = 0\n')
rep('Step(h2, a2, eDig, am, off) ==\n', 'Step(h2, a2, eDig, am, off, kt, dv, am2, aoff) ==\n')
rep('      gt   == F0 + (h2 - off) + (IF am = "t" THEN a2 ELSE 0)\n      gf   == IF am = "f" THEN a2 ELSE 0\n',
    '      gt   == F0 + (h2 - off - dv) + (IF am = "t" THEN a2 ELSE 0)\n'
    '      gf   == IF am = "f" THEN a2 + kt ELSE 0            \\* stolen keys sign with the adversary\n'
    '      wGg  == fm /\\ dv >= T(n)                          \\* the divergent batch alone reaches the threshold on "g"\n')
rep('      conf == (wGt /\\ cGf) \\/ (wGt /\\ eDig = "f") \\/ (cGf /\\ eDig = "t")\n',
    '      conf == (wGt /\\ cGf) \\/ (wGt /\\ eDig = "f") \\/ (cGf /\\ eDig = "t") \\/ (wGg /\\ eDig # "none")\n')
rep('      advst == stp /\\ eDig = "t" /\\ wGf\n',
    '      advst == stp /\\ eDig = "t" /\\ wGf\n'
    '      \\* honest identities under established evidence in this window: stolen keys that signed "f" (only if the adversary\n'
    '      \\* used them), the divergent batch, the accused that could not be exonerated\n'
    '      ktx  == IF am = "f" THEN kt ELSE 0\n'
    '      amx  == IF Exon = "any" THEN 0 ELSE aoff\n'
    '      hx   == IF ExpelOn THEN ktx + dv + amx ELSE 0\n'
    '      dvst == stp /\\ wGg /\\ ~wGf\n')
rep('  IN /\\ w\' = w + 1 /\\ hc\' = h2 /\\ ad\' = (IF advst /\\ ExpelOn THEN 0 ELSE a2)\n',
    '  IN /\\ w\' = w + 1 /\\ hc\' = h2 - hx /\\ ad\' = (IF advst /\\ ExpelOn THEN 0 ELSE a2)\n'
    '     /\\ xkt\' = (IF ExpelOn THEN xkt + ktx ELSE xkt) /\\ xdv\' = (IF ExpelOn THEN xdv + dv ELSE xdv) /\\ xam\' = (IF ExpelOn THEN xam + amx ELSE xam)\n'
    '     /\\ hstop\' = (hstop \\/ dvst)\n'
    '     \\* honest identities still in the universe that took part in an established conflict stop\n'
    '     /\\ ph\' = (IF advst \\/ dvst THEN (IF ExpelOn THEN 0 ELSE ktx + dv) ELSE IF ph < h2 - hx THEN ph ELSE h2 - hx)\n')
rep('     /\\ reuse\' = (reuse \\/ (TRK /\\ advst /\\ pa > 0))\n',
    '     /\\ reuse\' = (reuse \\/ (TRK /\\ advst /\\ pa > 0) \\/ ((advst \\/ dvst) /\\ ph > 0 /\\ ktx + dv > 0))\n')
rep('''  \\E h2 \\in 0..HMAX, a2 \\in 0..AMAX, eDig \\in (IF AdvE THEN {"t", "f", "none"} ELSE {"t"}), am \\in {"t", "f", "abs"}, off \\in 0..HMAX :
     /\\ off <= h2 /\\ (off > 0 => OffMay)
''', '''  \\E h2 \\in 0..HMAX, a2 \\in 0..AMAX, eDig \\in (IF AdvE THEN {"t", "f", "none"} ELSE {"t"}), am \\in {"t", "f", "abs"}, off \\in 0..HMAX,
     kt \\in 0..KT, dv \\in (IF PVGate THEN {0} ELSE 0..DVB), am2 \\in 0..AMB, aoff \\in 0..AMB :
     /\\ off <= h2 /\\ (off > 0 => OffMay)
     /\\ kt + dv + am2 <= h2 - off /\\ aoff <= am2 /\\ (aoff > 0 => OffMay)
''')
rep('     /\\ advStopSmall\' = (advStopSmall \\/ (stp /\\ ~latched /\\ eDig = "t" /\\ a2 < T(n)))\n',
    '     /\\ advStopSmall\' = (advStopSmall \\/ (stp /\\ ~latched /\\ eDig = "t" /\\ a2 + ktx < T(n) /\\ dv < T(n)))\n')
rep('     /\\ leverBad\' = (leverBad \\/ (eDig = "t" /\\ ~mat /\\ a2 + off < n - T(n) + 1))\n',
    '     /\\ leverBad\' = (leverBad \\/ (eDig = "t" /\\ ~mat /\\ a2 + off + dv < n - T(n) + 1))\n')
rep('     /\\ Step(h2, a2, eDig, am, off)\n', '     /\\ Step(h2, a2, eDig, am, off, kt, dv, am2, aoff)\n')
rep('''           /\\ UNCHANGED <<w, hc, ad, qrun, qmet, lq, stopped, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad, xp, pa, reuse, nstop>>
''', '''           /\\ UNCHANGED <<w, hc, ad, qrun, qmet, lq, stopped, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad, xp, pa, reuse, nstop, xkt, xdv, xam, hstop, ph>>
''')
rep('''         /\\ UNCHANGED <<w, hc, ad, latched, run, qrun, qmet, lq, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad, xp, pa, reuse, nstop>>
''', '''         /\\ UNCHANGED <<w, hc, ad, latched, run, qrun, qmet, lq, forged, absPre, postBad, forgedPostNoG, advStop, blk, nAtLatch, advStopSmall, forgedNoStop, leverBad, xp, pa, reuse, nstop, xkt, xdv, xam, hstop, ph>>
''')
rep('ProbeNoBlockRightAfterLatch == ~(latched /\\ blk /\\ lq = 0)\n',
    'ProbeNoBlockRightAfterLatch == ~(latched /\\ blk /\\ lq = 0)\n'
    '\\* ---------------- round 11 (R12-M3) ----------------\n'
    '\\* GBC-31: with the PV differential gate no identity is ever expelled for a version divergence, and no stop is caused by\n'
    '\\* honest identities alone\n'
    'InvNoDivergenceExpel == xdv = 0 /\\ ~hstop\n'
    '\\* v13: exoneration may be handed in by anybody => no honest identity is expelled under an ambiguous stamp\n'
    'InvAmbigExonerated == xam = 0\n'
    '\\* probes (expected violated = reachable)\n'
    'ProbeNoTheftExpel == xkt = 0\n'
    'ProbeNoHonestStop == ~hstop\n')
open(f'{H}/.CoreV13Latch.tla.tmp', 'w').write(s); os.replace(f'{H}/.CoreV13Latch.tla.tmp', f'{H}/CoreV13Latch.tla')
print('CoreV13Latch.tla', len(s), 'bytes')

#!/usr/bin/env python3
"""Round 9: CoreV11Grad.tla = ../v10/CoreV10Grad.tla + CrossMode "v11" (4.6.6 section 7.2 v11: both forms + consistency).
CrossMode "v9" / "v10" / "nolastbad" give the state graph of CoreV10Grad (the new variables stay constant)."""
import os
H = os.path.dirname(os.path.abspath(__file__)); s = open(f'{H}/../v10/CoreV10Grad.tla').read()
def rep(old, new):
    global s
    assert s.count(old) == 1, (s.count(old), old[:80]); s = s.replace(old, new)
rep('MODULE CoreV10Grad -----------------------------\n(***************************************************************************)\n',
'''MODULE CoreV11Grad -----------------------------
(***************************************************************************)
(* ROUND 9 (C.2 #11; I-72 v11; N8-7): CoreV10Grad + the v11 cross-check    *)
(*   registry also stores pgb = preGradBadW (latest unqualified window of  *)
(*   an installed entry whose graduation bit is 0, or is 1 with the entry  *)
(*   window <= the grad_height window IT carries), lz = lastZeroW (latest  *)
(*   installed entry with bit 0), ghs = gradHSeen (grad_height of the      *)
(*   first installed entry with bit 1; -1 = none).                         *)
(*   CrossMode "v11": flip needs (i) pgb + G <= window(q), (ii) lastBad    *)
(*   outside [W_g - (G-1), W_g] /\\ pgb < W_g - (G-1), (iii) lz < W_g <=    *)
(*   window(q) /\\ q.grad_height = ghs, (iv) K of M (unchanged).            *)
(*   "v11_no3": without (iii); "v11_noseen": (iii) without the ghs test;   *)
(*   "v11b" (candidate, NOT the text): pgb classifies a bit-1 entry by     *)
(*   gradHSeen instead of the grad_height the entry itself carries.        *)
(*   Ghost zbW: unqualified windows installed with bit 0 (needs TrackBad). *)
(***************************************************************************)
(***************************************************************************)
''')
rep('badGrad, badFlip, flipMiss, depBad, restart, bsDep, payBad, lateDep, lagDep, clockGrad, badW, badFlip10, weakFlip, segFlip\nvars ==',
    'badGrad, badFlip, flipMiss, depBad, restart, bsDep, payBad, lateDep, lagDep, clockGrad, badW, badFlip10, weakFlip, segFlip,\n          pgb, lz, ghs, zbW, bad11, weak11\nvars ==')
rep('badGrad, badFlip, flipMiss, depBad, restart, bsDep, payBad, lateDep, lagDep, clockGrad, badW, badFlip10, weakFlip, segFlip>>\nShift',
    'badGrad, badFlip, flipMiss, depBad, restart, bsDep, payBad, lateDep, lagDep, clockGrad, badW, badFlip10, weakFlip, segFlip,\n          pgb, lz, ghs, zbW, bad11, weak11>>\nV11M == CrossMode \\in {"v11", "v11_no3", "v11_noseen", "v11b"}\nShift')
rep('/\\ badW = {} /\\ badFlip10 = FALSE /\\ weakFlip = FALSE /\\ segFlip = FALSE\n',
    '/\\ badW = {} /\\ badFlip10 = FALSE /\\ weakFlip = FALSE /\\ segFlip = FALSE\n        /\\ pgb = -1 /\\ lz = -1 /\\ ghs = -1 /\\ zbW = {} /\\ bad11 = FALSE /\\ weak11 = FALSE\n')
rep('''      lbOK  == CrossMode = "nolastbad" \\/ lb2 = -1
               \\/ (IF CrossMode = "v10" THEN lb2 < wg - (G - 1) \\/ lb2 > wg ELSE lb2 + G <= h)''',
'''      ghs2  == IF V11M /\\ ins /\\ pvG /\\ ghs = -1 THEN wg ELSE ghs
      pre   == ~pvG \\/ h <= (IF CrossMode = "v11b" THEN ghs2 ELSE wg)
      pgb2  == IF V11M /\\ ins /\\ ~qual /\\ pre THEN h ELSE pgb
      lz2   == IF V11M /\\ ins /\\ ~pvG THEN h ELSE lz
      zb2   == IF V11M /\\ TrackBad /\\ ins /\\ ~qual /\\ ~pvG THEN zbW \\cup {h} ELSE zbW
      lbOK  == IF V11M
               THEN /\\ (pgb2 = -1 \\/ pgb2 + G <= h)
                    /\\ (lb2 = -1 \\/ lb2 < wg - (G - 1) \\/ lb2 > wg) /\\ (pgb2 = -1 \\/ pgb2 < wg - (G - 1))
                    /\\ (CrossMode = "v11_no3" \\/ (lz2 < wg /\\ wg <= h))
                    /\\ (CrossMode \\in {"v11_no3", "v11_noseen"} \\/ wg = ghs2)
               ELSE CrossMode = "nolastbad" \\/ lb2 = -1
                    \\/ (IF CrossMode = "v10" THEN lb2 < wg - (G - 1) \\/ lb2 > wg ELSE lb2 + G <= h)''')
rep('''     /\\ weakFlip' = (weakFlip \\/ (toG /\\ tier < 2 /\\ ~grad2 /\\ \\E b \\in bw2 : b + G > h))''',
'''     /\\ weakFlip' = (weakFlip \\/ (toG /\\ tier < 2 /\\ ~grad2 /\\ \\E b \\in bw2 : b + G > h))
     /\\ pgb' = pgb2 /\\ lz' = lz2 /\\ ghs' = ghs2 /\\ zbW' = zb2
     /\\ bad11' = (bad11 \\/ (V11M /\\ toG /\\ tier < 2 /\\ (~grad2 \\/ (\\E b \\in bw2 : wg - (G - 1) <= b /\\ b <= wg)
                                                          \\/ (pgb2 # -1 /\\ pgb2 + G > h) \\/ ~(lz2 < wg /\\ wg <= h))))
     /\\ weak11' = (weak11 \\/ (V11M /\\ toG /\\ tier < 2 /\\ ~grad2 /\\ \\E b \\in zb2 : b + G > h))''')
rep('''InvGradCrossSeg == ~segFlip''', '''InvGradCrossSeg == ~segFlip
\\* ---------------- round 9 (I-72 v11) ----------------
\\* (honest PV, needs TrackBad) flip => L3 bit /\\ pgb + G <= window(q) /\\ no installed unqualified window in the segment
\\* /\\ lastZero < W_g <= window(q)
InvGradCross11 == ~bad11
\\* (ForgePV, TrackBad) a forged bit never flips while an unqualified window that was installed with bit 0 lies in the last G
InvForgedFlipCleanG11 == ~weak11
\\* (ForgePV, TrackBad) no flip while ANY installed unqualified window lies inside the claimed segment (= InvGradCrossSeg)
InvForgedSegCovered == ~segFlip''')
open(f'{H}/CoreV11Grad.tla', 'w').write(s); print('written', len(s))

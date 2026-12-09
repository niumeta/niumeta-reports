#!/usr/bin/env python3
"""Generate CoreV8WdSet2.tla from CoreV8WdSet.tla (round 6, finding on appendix C.2 #24):
  orig / staleVH   InvNoStaleVoidH = InvNoStaleVoid restricted to instances that STARTED while the reason held
  HoldAll          the RESUME-1 hold also for instances whose reason was never true (probe)
  MergeRule "none"  the v8 text
            "sign"  candidate node rule: an honest seat does not SIGN a stop while an instance is in effect for which a
                    honest void signature is still inside its window
            "bind"  candidate contract rule: a stop signature is either "new" (usable only to start an instance) or
                    bound to the stopSeq it merges into; honest seats sign the merge kind only when no honest void
                    signature of that instance is inside its window"""
import os
H = os.path.dirname(os.path.abspath(__file__))
s = open(os.path.join(H, 'CoreV8WdSet.tla')).read()
def rep(a, b, n=1):
    global s
    assert s.count(a) == n, (a, s.count(a)); s = s.replace(a, b)
rep('MODULE CoreV8WdSet -', 'MODULE CoreV8WdSet2 ')
rep('Tol, WdMaj, EmptyWd, Leftover, Hold, CondFalseMax, TrackAdv\n', 'Tol, WdMaj, EmptyWd, Leftover, Hold, CondFalseMax, TrackAdv, HoldAll, MergeRule\n')
rep('wdc, aev, hwdN, advEnd, advEndL, everT, fl\nvars ==', 'wdc, aev, hwdN, advEnd, advEndL, everT, fl, orig, sTgt, staleVH\nvars ==')
rep('wdc, aev, hwdN, advEnd, advEndL, everT, fl>>\nv8u ==', 'wdc, aev, hwdN, advEnd, advEndL, everT, fl, orig, sTgt, staleVH>>\nv8b == <<orig, sTgt, staleVH>>\nv8u ==')
rep('/\\ everT = FALSE /\\ fl = 0\n', '/\\ everT = FALSE /\\ fl = 0\n        /\\ orig = FALSE /\\ sTgt = [m \\in Hon |-> -1] /\\ staleVH = FALSE\n')
rep('ninv, wdc, aev, hwdN, advEnd, advEndL>>', 'ninv, wdc, aev, hwdN, advEnd, advEndL>> /\\ UNCHANGED v8b')
# HSignStop
rep('HSignStop == /\\ cond /\\ (\\E m \\in Hon \\ banned : sSig[m] # now)', 'HSignStop == /\\ cond /\\ (\\E m \\in Hon \\ banned : sSig[m] # now) /\\ (MergeRule = "sign" => ~(InEff /\\ LiveV # {}))')
rep('UNCHANGED <<now, cond, cf, stopSet, since, until, banned, seq, wSig, vSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>> /\\ UNCHANGED v8u',
    'UNCHANGED <<now, cond, cf, stopSet, since, until, banned, seq, wSig, vSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>> /\\ UNCHANGED v8u\n             /\\ sTgt\' = [m \\in Hon |-> IF m \\notin banned THEN (IF MergeRule = "bind" /\\ InEff /\\ LiveV = {} THEN seq ELSE -1) ELSE sTgt[m]]\n             /\\ UNCHANGED <<orig, staleVH>>')
rep('/\\ \\A m \\in S \\cap Hon : sSig[m] = at\n', '/\\ \\A m \\in S \\cap Hon : sSig[m] = at /\\ (MergeRule = "bind" => sTgt[m] = (IF InEff THEN seq ELSE -1))\n')
rep('harm, advEnd, advEndL, fl>>\n', "harm, advEnd, advEndL, fl>>\n  /\\ orig' = (IF ~InEff THEN cond ELSE orig) /\\ UNCHANGED <<sTgt, staleVH>>\n")
rep('rejoin, ninv>> /\\ UNCHANGED v8u\n\n\\* RESUME-1', 'rejoin, ninv>> /\\ UNCHANGED v8u /\\ UNCHANGED v8b\n\n\\* RESUME-1')
rep('rejoin, ninv>> /\\ UNCHANGED v8u\n\n\\* ---- resume', 'rejoin, ninv>> /\\ UNCHANGED v8u /\\ UNCHANGED v8b\n\n\\* ---- resume')
rep('replayV, staleV, aev, everT, fl>>', 'replayV, staleV, aev, everT, fl>> /\\ UNCHANGED v8b')
rep("     /\\ staleV' = (staleV \\/ (cond /\\ stopSet \\cap Hon # {} /\\ R \\cap Hon # {}))", "     /\\ staleV' = (staleV \\/ (cond /\\ stopSet \\cap Hon # {} /\\ R \\cap Hon # {}))\n     /\\ staleVH' = (staleVH \\/ (orig /\\ cond /\\ stopSet \\cap Hon # {} /\\ R \\cap Hon # {})) /\\ UNCHANGED <<orig, sTgt>>")
rep("            /\\ staleV' = (staleV \\/ (cond /\\ stopSet \\cap Hon # {} /\\ Rv \\cap Hon # {}))", "            /\\ staleV' = (staleV \\/ (cond /\\ stopSet \\cap Hon # {} /\\ Rv \\cap Hon # {}))\n            /\\ staleVH' = (staleVH \\/ (orig /\\ cond /\\ stopSet \\cap Hon # {} /\\ Rv \\cap Hon # {})) /\\ UNCHANGED <<orig, sTgt>>")
rep('HoldOK == (Hold > 0 /\\ everT) =>', 'HoldOK == (Hold > 0 /\\ (everT \\/ HoldAll)) =>')
rep('InvNoAdvEnd    == ~advEnd', '\\* C.2 #24: the stale void restricted to instances that started while the reason held (the form L-1 described)\nInvNoStaleVoidH == ~staleVH\nInvNoAdvEnd    == ~advEnd')
open(os.path.join(H, 'CoreV8WdSet2.tla'), 'w').write(s)
print('ok')

#!/usr/bin/env python3
"""Generate CoreV8WdSet.tla from ../v7/CoreV7WdSet.tla (exact-substring patches; every patch must hit exactly once).
v8 switches (all off = the v7 module, state graph identical):
  WdMaj   R7-M2: wdCount; a withdrawal that leaves < T_stop ends the stop only when wdCount > stopCount
  Tol     R7-M1: tolerant evaluation (only InvTolerant reads it: the transition relation over EFFECTIVE sets is the same)
  EmptyWd "revert" (text: effective withdrawers must be non-empty) | "skip" (candidate: empty W is skipped when V is given)
  Leftover  RESUME-4 (a): honest seats holding an unexpired stop signature sign the withdrawal too
  Hold    RESUME-1 (L-1): for a stop whose reason was ever true during the instance the reason must have been false for
          Hold ticks before a withdrawal / void signature is produced;  CondFalseMax: a false period lasts at most that long
  TrackAdv  ghosts for InvNoAdvEnd"""
import os
H = os.path.dirname(os.path.abspath(__file__))
s = open(os.path.join(H, '../v7/CoreV7WdSet.tla')).read()
def rep(a, b, n=1):
    global s
    assert s.count(a) == n, (a, s.count(a)); s = s.replace(a, b)
rep('MODULE CoreV7WdSet', 'MODULE CoreV8WdSet')
rep('CountInv, VoidW, WdW, SignLag, Atomic, CondHold, VoidAtStart\n',
    'CountInv, VoidW, WdW, SignLag, Atomic, CondHold, VoidAtStart,\n          Tol, WdMaj, EmptyWd, Leftover, Hold, CondFalseMax, TrackAdv\n')
rep('replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv\nvars ==', 'replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv,\n          wdc, aev, hwdN, advEnd, advEndL, everT, fl\nvars ==')
rep('replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>>\n\nMin', 'replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv,\n          wdc, aev, hwdN, advEnd, advEndL, everT, fl>>\nv8u == <<wdc, aev, hwdN, advEnd, advEndL, everT, fl>>\nHoldOn == Hold > 0 \\/ CondFalseMax < 99\n\nMin')
rep('/\\ rejoin = FALSE /\\ ninv = 0\n', '/\\ rejoin = FALSE /\\ ninv = 0\n        /\\ wdc = 0 /\\ aev = {} /\\ hwdN = 0 /\\ advEnd = FALSE /\\ advEndL = FALSE /\\ everT = FALSE /\\ fl = 0\n')
# Tick
rep("/\\ cond' \\in (IF ~cond /\\ cf + 1 < CondHold THEN {FALSE} ELSE BOOLEAN)",
    "/\\ cond' \\in (IF ~cond /\\ cf + 1 < CondHold THEN {FALSE} ELSE IF ~cond /\\ HoldOn /\\ fl >= CondFalseMax THEN {TRUE} ELSE BOOLEAN)")
rep("/\\ UNCHANGED <<stopSet, since, until, banned, seq, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>>",
    "/\\ fl' = IF ~HoldOn \\/ cond' THEN 0 ELSE Min(fl + 1, 9)\n        /\\ everT' = (HoldOn /\\ (everT \\/ (until > now /\\ cond')))\n        /\\ UNCHANGED <<stopSet, since, until, banned, seq, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv, wdc, aev, hwdN, advEnd, advEndL>>")
rep("UNCHANGED <<now, cond, cf, stopSet, since, until, banned, seq, wSig, vSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>>",
    "UNCHANGED <<now, cond, cf, stopSet, since, until, banned, seq, wSig, vSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>> /\\ UNCHANGED v8u")
# SubmitStop
rep("  /\\ UNCHANGED <<now, cond, cf, banned, sSig, wSig, vSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm>>\n",
    "         /\\ wdc' = (IF fresh THEN 0 ELSE wdc)\n         /\\ hwdN' = (IF fresh THEN 0 ELSE hwdN)\n"
    "         /\\ aev' = IF ~TrackAdv THEN {} ELSE IF fresh THEN S \\cap Adv ELSE aev \\cup (S \\cap Adv)\n"
    "         /\\ everT' = IF fresh THEN (HoldOn /\\ cond) ELSE everT\n"
    "  /\\ UNCHANGED <<now, cond, cf, banned, sSig, wSig, vSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm, advEnd, advEndL, fl>>\n")
# honest signing
rep("HSignWd == /\\ InEff /\\ ~cond /\\ (SignLag => now > since)\n           /\\ LET new == {[m |-> m, b |-> BW, i |-> seq, at |-> now] : m \\in Hon \\cap stopSet} IN",
    "HoldOK == (Hold > 0 /\\ everT) => fl >= Hold + 1     \\* fl = number of ticks the reason has read false, this one included\nHSignWd == /\\ InEff /\\ ~cond /\\ (SignLag => now > since) /\\ HoldOK\n           /\\ LET new == {[m |-> m, b |-> BW, i |-> seq, at |-> now] : m \\in (Hon \\cap stopSet) \\cup (IF Leftover THEN {h \\in Hon \\ banned : sSig[h] # -1} ELSE {})} IN")
rep("UNCHANGED <<now, cond, cf, stopSet, since, until, banned, seq, sSig, vSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>>",
    "UNCHANGED <<now, cond, cf, stopSet, since, until, banned, seq, sSig, vSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>> /\\ UNCHANGED v8u")
rep("HSignVoid == /\\ InEff /\\ ~cond /\\ (SignLag => now > since) /\\ (VoidAtStart => cf = 0)", "HSignVoid == /\\ InEff /\\ ~cond /\\ (SignLag => now > since) /\\ (VoidAtStart => cf = 0) /\\ HoldOK")
rep("UNCHANGED <<now, cond, cf, stopSet, since, until, banned, seq, sSig, wSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>>",
    "UNCHANGED <<now, cond, cf, stopSet, since, until, banned, seq, sSig, wSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>> /\\ UNCHANGED v8u")
# withdrawal effect
rep("      ends == Cardinality(rest) < T_STOP\n", "      wn   == wdc + Cardinality(R)\n      ends == Cardinality(rest) < T_STOP /\\ (WdMaj => wn > Cardinality(rest))\n")
rep("  IN  [ss |-> IF ends THEN {} ELSE rest, bn |-> bn2, ends |-> ends,", "  IN  [ss |-> IF ends THEN {} ELSE rest, bn |-> bn2, ends |-> ends, wn |-> IF ends \\/ ~WdMaj THEN 0 ELSE wn, rest |-> rest,")
V8WD = ("wdc' = e.wn\n     /\\ hwdN' = (IF e.ends \\/ ~TrackAdv THEN 0 ELSE Min(hwdN + Cardinality(R \\cap Hon), 9))\n"
        "     /\\ advEndL' = (advEndL \\/ (TrackAdv /\\ e.ends /\\ R \\subseteq Adv /\\ e.rest \\cap Hon # {} /\\ Cardinality(e.rest \\cap Hon) >= Cardinality(aev)))\n"
        "     /\\ advEnd' = (advEnd \\/ (TrackAdv /\\ e.ends /\\ R \\subseteq Adv /\\ hwdN = 0 /\\ e.rest \\cap Hon # {} /\\ Cardinality(e.rest \\cap Hon) >= Cardinality(aev)))\n")
rep("     /\\ ninv' = IF CountInv /\\ ~e.ends /\\ Inval(e.ss) THEN Min(ninv + 1, 9) ELSE ninv\n  /\\ UNCHANGED <<now, cond, cf, since, seq, sSig, rejoin, replayV, staleV>>",
    "     /\\ ninv' = IF CountInv /\\ ~e.ends /\\ Inval(e.ss) THEN Min(ninv + 1, 9) ELSE ninv\n     /\\ " + V8WD + "  /\\ UNCHANGED <<now, cond, cf, since, seq, sSig, rejoin, replayV, staleV, aev, everT, fl>>")
rep("  /\\ UNCHANGED <<now, cond, cf, since, seq, sSig, left, replay, staleW, hoard, rejoin, ninv>>",
    "  /\\ wdc' = 0 /\\ hwdN' = 0\n  /\\ UNCHANGED <<now, cond, cf, since, seq, sSig, left, replay, staleW, hoard, rejoin, ninv, aev, advEnd, advEndL, everT, fl>>")
rep("  /\\ UNCHANGED <<now, cond, cf, since, seq, sSig, rejoin, ninv>>",
    "  /\\ wdc' = 0 /\\ hwdN' = 0\n  /\\ UNCHANGED <<now, cond, cf, since, seq, sSig, rejoin, ninv, aev, advEnd, advEndL, everT, fl>>")
rep("TrackInv  ==", r"""\* ---- v8 ----
\* I-49 / C.2 #22: a withdrawal of attacker seats only does not end a stop (and so does not ban its honest signers) when
\* the honest signers still inside are at least as many as the attacker seats that ever signed this instance.
\* InvNoAdvEnd: no honest withdrawal of this instance was used before; InvNoAdvEndLit: the literal text of I-49.
InvNoAdvEnd    == ~advEnd
InvNoAdvEndLit == ~advEndL
\* a stop below T_stop is in effect only as case (i'): 0 < wdCount <= stopCount
InvQuorumV8 == (InEff /\ Cardinality(stopSet) < T_STOP) => (WdMaj /\ wdc > 0 /\ wdc <= Cardinality(stopSet))
\* I-49 / C.2 #23: the canonical honest call resume(W = every honest seat holding a live withdrawal signature of this
\* instance, V = every honest seat holding a live void signature) is accepted whenever SOME honest call built from the
\* same signatures would be accepted in this state (the state is chosen by the adversary: front-running).
CanW == {x.m : x \in LiveW}
CanV == {x.m : x \in LiveV}
Acc(Rw, Rv) ==
  LET Rw1  == IF Tol THEN Rw \cap stopSet ELSE Rw
      wOK  == Rw # {} /\ (IF Tol THEN Rw1 # {} ELSE Rw \subseteq stopSet)
      wSkp == Rw = {} \/ (Tol /\ Rw1 = {} /\ EmptyWd = "skip" /\ Rv # {})
      rest == IF wOK THEN stopSet \ Rw1 ELSE stopSet
      ends == wOK /\ Cardinality(rest) < T_STOP /\ (WdMaj => wdc + Cardinality(Rw1) > Cardinality(rest))
      Rv1  == IF Tol THEN Rv \ rest ELSE Rv
      vOK  == Rv # {} /\ (Tol \/ Rv \cap rest = {}) /\ Cardinality(Rv1) > Cardinality(rest) /\ Cardinality(Rv1) >= MAJ
  IN  (wOK \/ wSkp) /\ (Rw # {} \/ Rv # {}) /\ (ends \/ Rv = {} \/ vOK)
InvTolerant == (InEff /\ ~cond /\ (\E Rw \in SUBSET CanW : \E Rv \in SUBSET CanV : Acc(Rw, Rv))) => Acc(CanW, CanV)
TrackInv  ==""")
rep("(* ES-D11-CORE v7 4.5.3 (resume(c, i, W, V); notes 12 / 14), appendix C.1  *)", "(* ROUND 6: generated by mkset8.py from ../v7/CoreV7WdSet.tla + v8 switches *)\n(* (WdMaj, Tol, EmptyWd, Leftover, Hold, CondFalseMax, TrackAdv; see mkset8.py)*)\n(* ES-D11-CORE v7 4.5.3 (resume(c, i, W, V); notes 12 / 14), appendix C.1  *)")
open(os.path.join(H, 'CoreV8WdSet.tla'), 'w').write(s)
print('ok')

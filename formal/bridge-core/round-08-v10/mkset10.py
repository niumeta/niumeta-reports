#!/usr/bin/env python3
r"""Generate CoreV10WdSet2.tla from CoreV9WdSet2.tla (round 8; CORE v10 4.5.3 `stop` row, note 16 v10, RESUME-7; C.1 A #8).
  JoinRule "v9"     a STOP_JOIN call needs |S| >= T_stop (round 7; with R7 = TRUE this is CoreV9WdSet2, same state graph)
           "v10"    |S| >= 1 /\ |stopSet u S| >= T_stop /\ (|S| >= T_stop \/ S not inside stopSet);
                    stopUntil is extended only if |S| >= T_stop
           "v10ext" negative control: the union threshold, but ANY accepted join extends stopUntil
  R7       TRUE  = RESUME-7 (a honest seat that signed STOP_NEW(seq + 1) and finds the instance opened without it signs
                    STOP_JOIN(seq)) - this is what the round-7 module already did;  FALSE = negative control
  mext     ghost: an accepted join with |S| < T_stop changed stopUntil
New properties: InvNoMinorityExtend, InvJoinReach10 (union form), InvNewNotStrandedQ (quiescent form)."""
import os
H = os.path.dirname(os.path.abspath(__file__))
s = open(os.path.join(H, 'CoreV9WdSet2.tla')).read()
def rep(a, b, n=1):
    global s
    assert s.count(a) == n, (a, s.count(a)); s = s.replace(a, b)
rep('MODULE CoreV9WdSet2 ', 'MODULE CoreV10WdSet2 ')
rep('R5, HoldMode, KeepOld, TrackJoin, InSetJoin, Late\n', 'R5, HoldMode, KeepOld, TrackJoin, InSetJoin, Late, JoinRule, R7\n')
rep('evC, oSig, jb, staleA, sInt\n', 'evC, oSig, jb, staleA, sInt, mext\n')
rep('evC, oSig, jb, staleA, sInt>>\nv9u', 'evC, oSig, jb, staleA, sInt, mext>>\nv9u')
rep('v9u == <<evC, oSig, jb, staleA, sInt>>', 'v9u == <<evC, oSig, jb, staleA, sInt, mext>>')
rep('/\\ jb = FALSE /\\ staleA = FALSE /\\ sInt', '/\\ jb = FALSE /\\ staleA = FALSE /\\ mext = FALSE /\\ sInt')
rep('UNCHANGED <<orig, staleVH, jb, staleA>>', 'UNCHANGED <<orig, staleVH, jb, staleA, mext>>')
rep('UNCHANGED <<orig, staleVH, evC, jb, staleA>>', 'UNCHANGED <<orig, staleVH, evC, jb, staleA, mext>>')
rep('SgnSet(G) == {m \\in G \\ banned : InSetJoin \\/ MergeRule # "v9" \\/ ~(InEff /\\ m \\in stopSet)}',
    'SgnSet(G) == {m \\in G \\ banned : (InSetJoin \\/ MergeRule # "v9" \\/ ~(InEff /\\ m \\in stopSet))\n'
    '                               /\\ (R7 \\/ ~(InEff /\\ sSig[m] # -1 /\\ sTgt[m] = 100 + seq))}')
rep('  /\\ Cardinality(S) >= T_STOP /\\ S \\cap banned = {}\n  /\\ at >= now - ISSUE_W',
    '  /\\ (IF JoinRule # "v9" /\\ MergeRule = "v9" /\\ InEff\n'
    '      THEN Cardinality(S) >= 1 /\\ Cardinality(stopSet \\cup S) >= T_STOP /\\ (Cardinality(S) >= T_STOP \\/ ~(S \\subseteq stopSet))\n'
    '      ELSE Cardinality(S) >= T_STOP) /\\ S \\cap banned = {}\n  /\\ at >= now - ISSUE_W')
rep('u2    == IF fresh THEN at + TTL ELSE (IF at + TTL > until THEN at + TTL ELSE until)',
    'u2    == IF fresh THEN at + TTL ELSE IF JoinRule = "v10" /\\ Cardinality(S) < T_STOP THEN until ELSE (IF at + TTL > until THEN at + TTL ELSE until)')
rep("/\\ stopSet' = ss2 /\\ until' = u2\n", "/\\ stopSet' = ss2 /\\ until' = u2\n         /\\ mext' = (mext \\/ (~fresh /\\ Cardinality(S) < T_STOP /\\ u2 # until))\n")
rep('UNCHANGED <<orig, sTgt, evC, oSig, jb, sInt>>', 'UNCHANGED <<orig, sTgt, evC, oSig, jb, sInt, mext>>', 2)
rep('TrackInv  ==', r'''\* ---- round 8 (v10): C.1 A #8 ----
InvNoMinorityExtend == ~mext
Quiet == \A m \in SgnSet(Hon) : sSig[m] = now /\ sTgt[m] = STgt
\* a honest seat outside the instance that holds a live STOP_JOIN signature can be merged by honest signatures alone
JoinOK(m) == LET S == {h \in JoinSigs : sSig[h] = sSig[m]} IN
             IF JoinRule = "v9" THEN Cardinality(S) >= T_STOP ELSE Cardinality(stopSet \cup S) >= T_STOP
InvJoinReach10 == (MergeRule = "v9" /\ InEff /\ cond /\ Quiet) => \A m \in JoinSigs \ stopSet : JoinOK(m)
\* the same restricted to instances that are still at or above the stop threshold
InvJoinReach10T == (MergeRule = "v9" /\ InEff /\ cond /\ Quiet /\ Cardinality(stopSet) >= T_STOP) => \A m \in JoinSigs \ stopSet : JoinOK(m)
\* with RESUME-7 no honest seat is left (in a quiescent state) holding only a STOP_NEW signature for the instance in effect
InvNewNotStrandedQ == (MergeRule = "v9" /\ InEff /\ cond /\ Quiet) => ~(\E m \in Hon \ (banned \cup stopSet) : sSig[m] # -1 /\ sTgt[m] = 100 + seq)
TrackInv  ==''')
open(os.path.join(H, 'CoreV10WdSet2.tla'), 'w').write(s)
print('ok', len(s))

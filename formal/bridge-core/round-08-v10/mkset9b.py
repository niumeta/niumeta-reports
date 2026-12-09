#!/usr/bin/env python3
"""Generate CoreV9WdSet2.tla from CoreV9WdSet.tla (round 7, second pass; joint review v9 R9-M2):
  InSetJoin FALSE = the v9 text read literally: a seat that is already inside the in-effect instance signed STOP_NEW for
                  it and signs no STOP_JOIN ("one signature per (c, k, number, issuedAt cell)")
            TRUE  = CoreV9WdSet (every honest seat re-signs STOP_JOIN while the reason holds)
  Late      a subset of Hon that signs stop messages in its own step (late signers; RESUME-4 (c)); {} = CoreV9WdSet
  sInt      in "v9" the ghost records the kind actually signed (STgt), so that R5 = "prenew" can be checked for I-65
New properties: InvJoinReach (a late honest STOP_JOIN signature can be merged without the adversary's help),
InvNewNotStranded (no honest STOP_NEW signature is left unusable by an instance that was opened without it).
In both readings a STOP_JOIN call needs >= T_stop STOP_JOIN signatures of its own (4.5.3: |S| >= T_stop)."""
import os
H = os.path.dirname(os.path.abspath(__file__))
s = open(os.path.join(H, 'CoreV9WdSet.tla')).read()
def rep(a, b, n=1):
    global s
    assert s.count(a) == n, (a, s.count(a)); s = s.replace(a, b)
rep('MODULE CoreV9WdSet -', 'MODULE CoreV9WdSet2 ')
rep('          R5, HoldMode, KeepOld, TrackJoin\n', '          R5, HoldMode, KeepOld, TrackJoin, InSetJoin, Late\n')
rep('Sym    == Permutations(Hon) \\cup Permutations(Adv)',
    'Sym    == IF Late = {} THEN Permutations(Hon) \\cup Permutations(Adv) ELSE Permutations(Hon \\ Late) \\cup Permutations(Late) \\cup Permutations(Adv)')
i = s.index('HSignStop == '); j = s.index('\\* does a change of the signer set')
new = r'''SgnSet(G) == {m \in G \ banned : InSetJoin \/ MergeRule # "v9" \/ ~(InEff /\ m \in stopSet)}
HSignStopG(G) ==
             /\ cond /\ (\E m \in SgnSet(G) : sSig[m] # now \/ (MergeRule = "v9" /\ sTgt[m] # STgt)) /\ (MergeRule = "sign" => ~(InEff /\ LiveV # {}))
             /\ ((MergeRule = "v9" /\ R5 = "wait") => ~(InEff /\ LiveV # {}))
             /\ sSig' = [m \in Hon |-> IF m \in SgnSet(G) THEN now ELSE sSig[m]]
             /\ UNCHANGED <<now, cond, cf, stopSet, since, until, banned, seq, wSig, vSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>> /\ UNCHANGED v8u
             /\ sTgt' = [m \in Hon |-> IF m \in SgnSet(G) THEN (IF MergeRule = "v9" THEN STgt ELSE IF MergeRule = "bind" /\ InEff /\ LiveV = {} THEN seq ELSE -1) ELSE sTgt[m]]
             /\ UNCHANGED <<orig, staleVH, evC, jb, staleA>>
             /\ sInt' = [m \in Hon |-> IF m \in SgnSet(G) THEN (IF TrackJoin THEN (IF MergeRule = "v9" THEN STgt ELSE Need) ELSE -1) ELSE sInt[m]]
             /\ oSig' = IF KeepOld THEN oSig \cup {[m |-> m, at |-> sSig[m], tg |-> sTgt[m]] : m \in {h \in SgnSet(G) : sSig[h] # -1 /\ (sSig[h] # now \/ sTgt[h] # STgt)}} ELSE oSig
HSignStop == HSignStopG(Hon \ Late) \/ (Late # {} /\ HSignStopG(Late))

'''
s = s[:i] + new + s[j:]
rep('TrackInv  ==', r'''\* ---- joint review v9, R9-M2 ----
\* live STOP_JOIN signatures of the in-effect instance held by honest seats that are not banned
JoinSigs == {m \in Hon \ banned : sSig[m] # -1 /\ sTgt[m] = seq}
\* RESUME-4 (c): a honest seat outside the instance that holds a STOP_JOIN signature for it can be merged by a call made
\* of honest STOP_JOIN signatures alone (same issuedAt), i.e. at least T_stop of them exist
InvJoinReach == (MergeRule = "v9" /\ InEff /\ cond) =>
                  \A m \in JoinSigs \ stopSet : Cardinality({h \in JoinSigs : sSig[h] = sSig[m]}) >= T_STOP
\* no honest seat is left holding a STOP_NEW signature for the instance number that is now in effect without it
InvNewNotStranded == (MergeRule = "v9" /\ InEff /\ cond) => ~(\E m \in Hon \ (banned \cup stopSet) : sSig[m] # -1 /\ sTgt[m] = 100 + seq)
TrackInv  ==''')
open(os.path.join(H, 'CoreV9WdSet2.tla'), 'w').write(s)
print('ok', len(s))

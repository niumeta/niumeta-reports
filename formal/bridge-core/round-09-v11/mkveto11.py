#!/usr/bin/env python3
"""Round 9: CoreV11VetoCap.tla = ../v10/CoreV10VetoCap.tla + RotGuard (note 26: rotate reverts while vo[last] still carries a
live stop) + ReGuard (negative control: the re-anchors check the three entries they push out as well) + ghosts per entry kind.
RotGuard = ReGuard = Split = FALSE is CoreV10VetoCap (same state count)."""
import os
H = os.path.dirname(os.path.abspath(__file__)); s = open(f'{H}/../v10/CoreV10VetoCap.tla').read()
def rep(old, new):
    global s
    assert s.count(old) == 1, (s.count(old), old[:80]); s = s.replace(old, new)
rep('MODULE CoreV10VetoCap ---------------------------\n(***************************************************************************)\n',
'''MODULE CoreV11VetoCap ---------------------------
(***************************************************************************)
(* ROUND 9 (C.1 #5, #8; I-67 v11 / I-76; note 26): CoreV10VetoCap +        *)
(*   RotGuard: rotate reverts while vo[VoSlots] (the entry it would push   *)
(*     out) still carries a live, un-voided stop.                          *)
(*   ReGuard (negative control only): P-i / P-ii / P-iii revert while any  *)
(*     of the three entries they push out carries a live stop.             *)
(*   Split: ghosts by entry kind - vbRot / vbRe / vbDev (a live stop was   *)
(*     pushed out by a rotation / by P-i or P-iii / by P-ii), voMaxD (most *)
(*     stop days left on an entry pushed out by P-ii), devBlk (days in a   *)
(*     row on which P-ii could execute but for ReGuard).                   *)
(* All three FALSE: CoreV10VetoCap (same state count).                     *)
(***************************************************************************)
(***************************************************************************)
''')
rep('RecoverOn, RecLo, RecHi, RecNewer, DevOn, DevNewer\n', 'RecoverOn, RecLo, RecHi, RecNewer, DevOn, DevNewer, RotGuard, ReGuard, Split\n')
rep('VARIABLES phase, act, vo, cells, voBad, voMax, cd\n', 'VARIABLES phase, act, vo, cells, voBad, voMax, cd, vbRot, vbRe, vbDev, voMaxD, devBlk\n')
rep('vars == <<phase, act, vo, cells, voBad, voMax, cd>>', 'vars == <<phase, act, vo, cells, voBad, voMax, cd, vbRot, vbRe, vbDev, voMaxD, devBlk>>\ngh == <<vbRot, vbRe, vbDev, voMaxD, devBlk>>')
rep('/\\ cells = {} /\\ voBad = FALSE /\\ voMax = 0 /\\ cd = 0', '/\\ cells = {} /\\ voBad = FALSE /\\ voMax = 0 /\\ cd = 0\n        /\\ vbRot = FALSE /\\ vbRe = FALSE /\\ vbDev = FALSE /\\ voMaxD = 0 /\\ devBlk = 0')
rep('''Push(p) == LET all == p \\o vo IN
           /\\ vo' = SubSeq(all, 1, VoSlots)
           /\\ voBad' = (voBad \\/ (\\E i \\in (VoSlots + 1)..Len(all) : all[i].su > 0))
           /\\ voMax' = (LET out == {all[i].su : i \\in (VoSlots + 1)..Len(all)} \\cup {voMax} IN CHOOSE x \\in out : \\A y \\in out : y <= x)''',
'''MaxS(S) == CHOOSE x \\in S : \\A y \\in S : y <= x
Push(p, who) == LET all == p \\o vo
                    bad == \\E i \\in (VoSlots + 1)..Len(all) : all[i].su > 0
                    mo  == MaxS({all[i].su : i \\in (VoSlots + 1)..Len(all)})
                IN
           /\\ vo' = SubSeq(all, 1, VoSlots)
           /\\ voBad' = (voBad \\/ bad)
           /\\ voMax' = MaxS({mo, voMax})
           /\\ vbRot' = (vbRot \\/ (Split /\\ who = "rot" /\\ bad))
           /\\ vbRe'  = (vbRe  \\/ (Split /\\ who = "re" /\\ bad))
           /\\ vbDev' = (vbDev \\/ (Split /\\ who = "dev" /\\ bad))
           /\\ voMaxD' = (IF Split /\\ who = "dev" THEN MaxS({mo, voMaxD}) ELSE voMaxD)
\\* note 26
RotClear == RotGuard => vo[VoSlots].su = 0
ReClear  == ReGuard => \\A i \\in (VoSlots - 2)..VoSlots : vo[i].su = 0
RotWanted  == act[1].a <= MAX_AGE /\\ \\E a \\in 0..MAX_AGE : Committed(a) /\\ a < act[1].a
RotBlocked == RotWanted /\\ ~RotClear''')
rep('''Rotate == /\\ act[1].a <= MAX_AGE
''', '''Rotate == /\\ act[1].a <= MAX_AGE /\\ RotClear
''')
rep('''          /\\ Push(<<act[3]>>)
          /\\ UNCHANGED <<phase, cells, cd>>''', '''          /\\ Push(<<act[3]>>, "rot")
          /\\ UNCHANGED <<phase, cells, cd, devBlk>>''')
rep('''Reanchor == /\\ act[1].a >= ReanchorAt /\\ ((RecoverOn \\/ DevOn) => cd = 0)''', '''Reanchor == /\\ act[1].a >= ReanchorAt /\\ ((RecoverOn \\/ DevOn) => cd = 0) /\\ ReClear''')
rep('''            /\\ Push(<<act[1], act[2], act[3]>>)
            /\\ cd' = (IF RecoverOn \\/ DevOn THEN 21 ELSE cd) /\\ UNCHANGED <<phase, cells>>''',
    '''            /\\ Push(<<act[1], act[2], act[3]>>, "re")
            /\\ cd' = (IF RecoverOn \\/ DevOn THEN 21 ELSE cd) /\\ UNCHANGED <<phase, cells, devBlk>>''')
rep('''Recover == /\\ RecoverOn /\\ cd = 0 /\\ act[1].a >= 0''', '''Recover == /\\ RecoverOn /\\ cd = 0 /\\ act[1].a >= 0 /\\ ReClear''')
rep('''           /\\ Push(<<act[1], act[2], act[3]>>)
           /\\ cd' = 21 /\\ UNCHANGED <<phase, cells>>

Deviate == /\\ DevOn /\\ cd = 0 /\\ act[1].a >= 0 /\\ act[1].a <= MAX_AGE''',
'''           /\\ Push(<<act[1], act[2], act[3]>>, "re")
           /\\ cd' = 21 /\\ UNCHANGED <<phase, cells, devBlk>>

DevWanted  == DevOn /\\ cd = 0 /\\ act[1].a >= 0 /\\ act[1].a <= MAX_AGE /\\ \\E a \\in 0..MaxProofLag : Committed(a) /\\ (DevNewer => a < act[1].a)
DevBlocked == DevWanted /\\ ~ReClear
Deviate == /\\ DevOn /\\ cd = 0 /\\ act[1].a >= 0 /\\ act[1].a <= MAX_AGE /\\ ReClear''')
rep('''           /\\ Push(<<act[1], act[2], act[3]>>)
           /\\ cd' = 21 /\\ UNCHANGED <<phase, cells>>

CanVeto''', '''           /\\ Push(<<act[1], act[2], act[3]>>, "dev")
           /\\ cd' = 21 /\\ UNCHANGED <<phase, cells, devBlk>>

CanVeto''')
rep('''                        /\\ UNCHANGED <<phase, act, vo, voBad, voMax, cd>>''', '''                        /\\ UNCHANGED <<phase, act, vo, voBad, voMax, cd>> /\\ UNCHANGED gh''')
rep('''                        /\\ UNCHANGED <<phase, vo, cells, voBad, voMax, cd>>''', '''                        /\\ UNCHANGED <<phase, vo, cells, voBad, voMax, cd>> /\\ UNCHANGED gh''')
rep('''        /\\ UNCHANGED <<voBad, voMax>> /\\ cd' = (IF cd > 0 THEN cd - 1 ELSE 0)''',
    '''        /\\ UNCHANGED <<voBad, voMax, vbRot, vbRe, vbDev, voMaxD>> /\\ cd' = (IF cd > 0 THEN cd - 1 ELSE 0)
        /\\ devBlk' = (IF Split /\\ ReGuard /\\ DevBlocked THEN (IF devBlk >= 35 THEN 35 ELSE devBlk + 1) ELSE 0)''')
rep('''TrackVo == IF voMax > TLCGet(1) THEN TLCSet(1, voMax) /\\ PrintT(<<"NEWLEFT", voMax>>) ELSE TRUE''',
'''TrackVo == IF voMax > TLCGet(1) THEN TLCSet(1, voMax) /\\ PrintT(<<"NEWLEFT", voMax>>) ELSE TRUE
\\* ---------------- round 9 ----------------
InvVoRot == ~vbRot                 \\* I-76: no rotation pushes out a live stop
InvVoRe  == ~vbRe                  \\* I-67 v11: no P-i / P-iii entry pushes out a live stop (lemma)
InvVoDev == ~vbDev                 \\* (residual, EXPECTED to fail without ReGuard) P-ii entry
\\* I-76 second half: a blocked rotation waits at most the rest of that stop (an entry in vo is never stopped again)
InvRotateEventually == RotBlocked => vo[VoSlots].su <= STOP_TTL
TrackRot == /\\ (IF RotBlocked /\\ vo[VoSlots].su > TLCGet(2) THEN TLCSet(2, vo[VoSlots].su) /\\ PrintT(<<"NEWROTWAIT", vo[VoSlots].su>>) ELSE TRUE)
            /\\ (IF RotBlocked /\\ act[1].a + vo[VoSlots].su > TLCGet(3) THEN TLCSet(3, act[1].a + vo[VoSlots].su) /\\ PrintT(<<"NEWROTAGE", act[1].a + vo[VoSlots].su>>) ELSE TRUE)
            /\\ (IF voMaxD > TLCGet(4) THEN TLCSet(4, voMaxD) /\\ PrintT(<<"NEWLEFTDEV", voMaxD>>) ELSE TRUE)
\\* a blocked rotation never leaves the head aged when it is released
InvRotNoAge == RotBlocked => act[1].a + vo[VoSlots].su <= MAX_AGE
\\* P-ii can execute whenever it is due (FALSE under ReGuard: the party holding act[0] can keep live stops in vo[2..4])
InvDevExec == ~DevBlocked
TrackDevBlk == IF devBlk > TLCGet(5) THEN TLCSet(5, devBlk) /\\ PrintT(<<"NEWDEVBLK", devBlk>>) ELSE TRUE
InvDevBlkShort == devBlk <= 7''')
open(f'{H}/CoreV11VetoCap.tla', 'w').write(s); print('written', len(s))

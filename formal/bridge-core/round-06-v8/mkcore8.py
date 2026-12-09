#!/usr/bin/env python3
"""Generate CoreV8.tla (main model) from ../v7/CoreV7.tla + MixEnd, and mk8.py from ../v7/mk7.py.
MixEnd = TRUE : review v7 R7-M2 at the type level: an honest stop (hk = "H") on an adversary chain carries an attacker
                signature in its quorum and the attacker may end it by withdrawing (v7 rule: 1 seat; v8 rule: only when
                the attacker's signers outnumber the honest ones - the residual of I-49).  Erased inside STOP_GRACE,
                G-8 tail afterwards, like every other withdrawal.
MixEnd = FALSE: v8 under the premise of I-49 (honest signers >= attacker signers); state graph = CoreV7."""
import os
H = os.path.dirname(os.path.abspath(__file__))
s = open(os.path.join(H, '../v7/CoreV7.tla')).read()
def rep(a, b, n=1):
    global s
    assert s.count(a) == n, (a, s.count(a)); s = s.replace(a, b)
rep('MODULE CoreV7 -', 'MODULE CoreV8 -')
rep('    V7Same      \\* v7', '    MixEnd,     \\* v8 round 6: see mkcore8.py\n    V7Same      \\* v7')
rep('WdSet == {cj \\in Chains \\X (1..3) : WdOK(ring[cj[1]][cj[2]])}',
    'MixOK(cj) == MixEnd /\\ SelfWd /\\ cj[1] \\in AdvChains /\\ LET x == ring[cj[1]][cj[2]] IN x.hk = "H" /\\ x.su > 0 /\\ x.sa >= 1\nWdSet == {cj \\in Chains \\X (1..3) : WdOK(ring[cj[1]][cj[2]]) \\/ MixOK(cj)}')
rep('WdE(e) == [e EXCEPT !.su = 0, !.sa = 0, !.ban = (@ \\/ "WD_NOBAN" \\notin Mut), !.hk = "-"]',
    'WdE(e) == [e EXCEPT !.su = 0, !.sa = 0, !.ban = IF e.hk = "H" THEN @ ELSE (@ \\/ "WD_NOBAN" \\notin Mut), !.hk = "-"]')
open(os.path.join(H, 'CoreV8.tla'), 'w').write(s)
m = open(os.path.join(H, '../v7/mk7.py')).read()
def mrep(a, b, n=1):
    global m
    assert m.count(a) == n, (a, m.count(a)); m = m.replace(a, b)
mrep('CoreV7', 'CoreV8', m.count('CoreV7'))
mrep("alivemax='FALSE', v7same='TRUE',", "alivemax='FALSE', v7same='TRUE', mixend='FALSE',")
mrep("AliveMax = %s\\n  V7Same = %s\\n' % (p['hon'], p['hondur'], p['wdrule'], p['honquick'], p['alivemax'], p['v7same']))",
     "AliveMax = %s\\n  V7Same = %s\\n  MixEnd = %s\\n' % (p['hon'], p['hondur'], p['wdrule'], p['honquick'], p['alivemax'], p['v7same'], p['mixend']))")
mrep("os.symlink(os.path.join(HERE, 'CoreV8.tla'), dst)", "import shutil; shutil.copy(os.path.join(HERE, 'CoreV8.tla'), dst)")
open(os.path.join(H, 'mk8.py'), 'w').write(m)
print('ok')

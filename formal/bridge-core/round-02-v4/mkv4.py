#!/usr/bin/env python3
"""usage: mkv4.py <name> nc=1 scen=live|safe|aged honage=26 budget=0 vlat=1 cooprot=FALSE stuckage=26 bond=58 cancellag=0 mut=A,B inv=InvV1,..."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
p = dict(nc='1', staticm='TRUE', withstop='FALSE', scen='live', honage='26', budget='0', vlat='1', cooprot='FALSE',
         stuckage='26', bond='58', cancellag='0', mut='', inv='InvV1,InvV2,InvV3,InvV4')
name = sys.argv[1]
for kv in sys.argv[2:]:
    k, v = kv.split('=', 1); assert k in p, k; p[k] = v
d = os.path.join(HERE, 'runs', name); os.makedirs(d, exist_ok=True)
dst = os.path.join(d, 'CoreV4Veto.tla')
if os.path.lexists(dst): os.remove(dst)
os.symlink(os.path.join(HERE, 'CoreV4Veto.tla'), dst)
mc = 'MC_' + name
open(os.path.join(d, mc + '.tla'), 'w').write('---- MODULE %s ----\nEXTENDS CoreV4Veto\nMC_Mut == {%s}\n====\n' % (mc, ', '.join('"%s"' % m for m in p['mut'].split(',') if m)))
with open(os.path.join(d, mc + '.cfg'), 'w') as f:
    f.write('SPECIFICATION Spec\nCONSTANTS\n  NC = %s\n  StaticM = %s\n  WithStop = %s\n  CoopRot = %s\n' % (p['nc'], p['staticm'], p['withstop'], p['cooprot']))
    f.write('  Scen = "%s"\n  HonAge0 = %s\n  Budget = %s\n  VLAT = %s\n  StuckAge0 = %s\n  Bond = %s\n  CancelLag = %s\n  Mut <- MC_Mut\n' % (p['scen'], p['honage'], p['budget'], p['vlat'], p['stuckage'], p['bond'], p['cancellag']))
    for i in p['inv'].split(','):
        if i: f.write('INVARIANT %s\n' % i)
open(os.path.join(d, 'params.txt'), 'w').write(' '.join(sys.argv[2:]) + '\n')
print(d)

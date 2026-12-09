#!/usr/bin/env python3
"""Generate an Apalache model APA_<name>.tla (EXTENDS CoreV3, constants fixed by CInit) into runs/<name>/.
usage: mka.py <name> key=value ...  (same keys as mk.py; inv=... becomes the conjunction ApaInv)"""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mk
def main():
    name = sys.argv[1]; p = dict(mk.DEFAULTS)
    for kv in sys.argv[2:]:
        k, v = kv.split('=', 1); assert k in p, k; p[k] = v
    n = int(p['shards']); sh = ['"s%d_OF_SHARD"' % i for i in range(1, n + 1)]
    def chains(csv): return '{' + ', '.join('<<"%s_OF_SHARD", %s>>' % tuple(x.split(':')) for x in csv.split(',') if x) + '}'
    d = os.path.join(HERE, 'runs', name); os.makedirs(d, exist_ok=True)
    dst = os.path.join(d, 'CoreV3.tla')
    if os.path.lexists(dst): os.remove(dst)
    os.symlink(os.path.join(HERE, 'CoreV3.tla'), dst)
    with open(os.path.join(d, 'APA_%s.tla' % name), 'w') as f:
        f.write('---- MODULE APA_%s ----\nEXTENDS CoreV3\n\nCInit ==\n' % name)
        f.write('  /\\ Shards = {%s}\n  /\\ AdvChains = %s\n  /\\ OpsFail = %s\n' % (', '.join(sh), chains(p['adv']), chains(p['opsfail'])))
        f.write('  /\\ AllowD1 = %s\n  /\\ AllowD2 = %s\n  /\\ BribeTo = %s\n  /\\ Mut = %s\n' % (mk.sset(p['d1']), mk.sset(p['d2']), mk.sset(p['bribeto']), mk.sset(p['mut'])))
        f.write('  /\\ CanHalt = %s\n  /\\ Budget = %s\n  /\\ VLAT = %s\n  /\\ BackDate = %s\n' % (p['canhalt'], p['budget'], p['vlat'], p['backdate']))
        f.write('  /\\ SIMode = "%s"\n  /\\ Alive3SI = "%s"\n  /\\ Alive3ReCap = %s\n  /\\ ConfHi = %s\n' % (p['simode'], p['alive3si'], p['alive3recap'], p['confhi']))
        f.write('  /\\ ObsOverwrite = %s\n  /\\ RelaySupply = %s\n  /\\ RecoverResets = %s\n' % (p['obsoverwrite'], p['relay'], p['recoverresets']))
        f.write('  /\\ HardHeadOnly = %s\n  /\\ ReanchorOK = %s\n  /\\ NMDeath = %s\n  /\\ WeekOff = %s\n  /\\ StallCap = %s\n  /\\ StallMax = %s\n\n' % (
            p['hardhead'], p['reanchor'], p['nmdeath'], p['weekoff'], p['stallcap'], p['stallmax']))
        f.write('ApaInv == %s\n\n' % ' /\\ '.join(i for i in p['inv'].split(',') if i))
        f.write(r"""\* Over-approximating start: every chain's act[0] is any type the adversary may choose (h on honest
\* chains), with any age 0..47 and no stop / no ban; act[1..2] empty; week phase arbitrary; all clocks fresh.
\* (Entries act[1..2] of type h are inert without bribery, so dropping them loses no behaviour.)
InitAny ==
    /\\ phase \\in 0..6
    /\\ \\E ages \\in [Chains -> 0..47] : \\E tys \\in [Chains -> AdvTypes] :
          /\\ \\A c \\in Chains : tys[c] \\in (IF c \\in AdvChains THEN Allow(c) ELSE {"h"})
          /\\ ring = [c \\in Chains |-> << New(tys[c], ages[c]), EN, EN >>]
    /\\ tail = [c \\in Chains |-> {}]
    /\\ liveAge = 1 /\\ ptAge = 1 /\\ lp = LPOFF
    /\\ aliveAge \\in 0..N_EXIT /\\ wq \\in BOOLEAN
    /\\ si = [st |-> "H", age |-> 0, rec |-> RECCAP, n |-> 0]
    /\\ coldRem = 0 /\\ streakRem = 0
    /\\ hotFull = FALSE /\\ stall = 0
    /\\ budget = Budget
    /\\ exited = FALSE /\\ nmDead = FALSE /\\ badConf = FALSE
====
""".replace('\\\\','\\'))
    open(os.path.join(d, 'params_apa.txt'), 'w').write(' '.join(sys.argv[2:]) + '\n')
    print(d)
if __name__ == '__main__': main()

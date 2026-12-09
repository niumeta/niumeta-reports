#!/usr/bin/env python3
"""Generate a TLC model (MC_<name>.tla + .cfg) for CoreV3 into runs/<name>/.
usage: mk.py <name> key=value ...   (see DEFAULTS; adv=s1:1,s1:2  shards=2  sym=1)"""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULTS = dict(shards='1', adv='', opsfail='', d1='h', d2='h', canhalt='FALSE', budget='0', bribeto='',
                vlat='1', backdate='TRUE', mut='', simode='none', alive3si='gate', alive3recap='0', confhi='6',
                reanchor='TRUE', nmdeath='FALSE', hardhead='FALSE', obsoverwrite='TRUE', relay='FALSE', recoverresets='FALSE', weekoff='0', stallcap='120', stallmax='119',
                inv='TypeOK,InvStall,InvConfirm', prop='ExitLatch', sym='', spec='Spec', track='1')
def sset(csv): return '{' + ', '.join('"%s"' % x for x in csv.split(',') if x) + '}'
def chains(csv): return '{' + ', '.join('<<%s, %s>>' % tuple(x.split(':')) for x in csv.split(',') if x) + '}'
def main():
    name = sys.argv[1]; p = dict(DEFAULTS)
    for kv in sys.argv[2:]:
        k, v = kv.split('=', 1); assert k in p, k; p[k] = v
    n = int(p['shards']); sh = ['s%d' % i for i in range(1, n + 1)]
    d = os.path.join(HERE, 'runs', name); os.makedirs(d, exist_ok=True)
    for f in ('CoreV3.tla',):
        dst = os.path.join(d, f)
        if os.path.lexists(dst): os.remove(dst)
        os.symlink(os.path.join(HERE, f), dst)
    mc = 'MC_' + name
    sym = ''
    if p['sym']:
        groups = [g.split(',') for g in p['sym'].split('/')]
        sym = 'Sym == ' + ' \\cup '.join('Permutations({%s})' % ', '.join(g) for g in groups)
    with open(os.path.join(d, mc + '.tla'), 'w') as f:
        f.write('---- MODULE %s ----\nEXTENDS CoreV3, TLC\nCONSTANTS %s\n' % (mc, ', '.join(sh)))
        f.write('MC_Shards == {%s}\nMC_Adv == %s\nMC_OpsFail == %s\n' % (', '.join(sh), chains(p['adv']), chains(p['opsfail'])))
        f.write('MC_D1 == %s\nMC_D2 == %s\nMC_BribeTo == %s\nMC_Mut == %s\n' % (sset(p['d1']), sset(p['d2']), sset(p['bribeto']), sset(p['mut'])))
        if p['track'] == '1':
            f.write('ASSUME TLCSet(1, 0)\n\\* always TRUE; every worker prints each new maximum of stall it sees (max over the log = global max)\nTrackStall == IF stall > TLCGet(1) THEN TLCSet(1, stall) /\\ PrintT(<<"NEWMAX", stall>>) ELSE TRUE\nASSUME TLCSet(2, 0)\nTrackLive == IF liveAge > TLCGet(2) THEN TLCSet(2, liveAge) /\\ PrintT(<<"NEWLIVE", liveAge>>) ELSE TRUE\n')
        f.write(sym + '\n====\n')
    with open(os.path.join(d, mc + '.cfg'), 'w') as f:
        f.write('SPECIFICATION %s\nCONSTANTS\n' % p['spec'])
        for s in sh: f.write('  %s = %s\n' % (s, s))
        f.write('  Shards <- MC_Shards\n  AdvChains <- MC_Adv\n  OpsFail <- MC_OpsFail\n  AllowD1 <- MC_D1\n  AllowD2 <- MC_D2\n')
        f.write('  BribeTo <- MC_BribeTo\n  Mut <- MC_Mut\n')
        f.write('  CanHalt = %s\n  Budget = %s\n  VLAT = %s\n  BackDate = %s\n' % (p['canhalt'], p['budget'], p['vlat'], p['backdate']))
        f.write('  SIMode = "%s"\n  Alive3SI = "%s"\n  Alive3ReCap = %s\n  ConfHi = %s\n' % (p['simode'], p['alive3si'], p['alive3recap'], p['confhi']))
        f.write('  HardHeadOnly = %s\n  ObsOverwrite = %s\n  RelaySupply = %s\n  RecoverResets = %s\n' % (p['hardhead'], p['obsoverwrite'], p['relay'], p['recoverresets']))
        f.write('  ReanchorOK = %s\n  NMDeath = %s\n  WeekOff = %s\n  StallCap = %s\n  StallMax = %s\n' % (p['reanchor'], p['nmdeath'], p['weekoff'], p['stallcap'], p['stallmax']))
        for i in p['inv'].split(','):
            if i: f.write('INVARIANT %s\n' % i)
        if p['track'] == '1': f.write('INVARIANT TrackStall\nINVARIANT TrackLive\n')
        for i in p['prop'].split(','):
            if i: f.write('PROPERTY %s\n' % i)
        if sym: f.write('SYMMETRY Sym\n')
    with open(os.path.join(d, 'params.txt'), 'w') as f:
        f.write(' '.join(sys.argv[2:]) + '\n')
    print(d)
if __name__ == '__main__': main()

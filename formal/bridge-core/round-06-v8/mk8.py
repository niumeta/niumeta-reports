#!/usr/bin/env python3
"""Generate a TLC model (MC_<name>.tla + .cfg) for CoreV8 into runs/<name>/.  Round 3: defaults = v5 rules; "v4" / "v3" restore the older text.
usage: mk4.py <name> key=value ...   (see DEFAULTS; defaults = v4 rules)
v3 text:  obsoverwrite=TRUE confhi=6 alive3si=gate alive3recap=0 alive2=global selfwd=FALSE"""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULTS = dict(shards='1', adv='', advalive='', opsfail='', d1='h', d2='h', halt='', budget='0', bribeto='',
                vlat='1', backdate='TRUE', mut='', simode='none', alive3si='window', alive3recap='14', alive2='both', confhi='5',
                reanchor='TRUE', nmdeath='FALSE', hardhead='FALSE', obsoverwrite='FALSE', relay='FALSE', selfwd='TRUE',
                cooprot='FALSE', coopalive='FALSE', shardexit='FALSE', weekoff='0', stallcap='120', stallmax='119',
                reclen='0', svcmax='0', trackrec='TRUE', rateweeks='0',
                wdtail='TRUE', confblk='TRUE', pvlag='0', haltfence='0', ghosttw='TRUE', hon='0', hontypes='h,m', hondur='1', wdrule='PARTIAL', honquick='FALSE', alivemax='FALSE', v7same='TRUE', mixend='FALSE',
                inv='TypeOK,InvStall,InvConfirm,InvConfirmP', prop='ExitLatch', sym='', spec='Spec', track='1')
V5 = dict(wdrule='REMAIN')
V6 = dict(v7same='FALSE')
V4 = dict(wdtail='FALSE', confblk='FALSE', ghosttw='FALSE')
V3 = dict(wdtail='FALSE', confblk='FALSE', ghosttw='FALSE', obsoverwrite='TRUE', confhi='6', alive3si='gate', alive3recap='0', alive2='global', selfwd='FALSE')
def sset(csv): return '{' + ', '.join('"%s"' % x for x in csv.split(',') if x) + '}'
def chains(csv): return '{' + ', '.join('<<%s, %s>>' % tuple(x.split(':')) for x in csv.split(',') if x) + '}'
def main():
    name = sys.argv[1]; p = dict(DEFAULTS)
    for kv in sys.argv[2:]:
        if kv == 'v3': p.update(V3); continue
        if kv == 'v4': p.update(V4); continue
        if kv == 'v5': p.update(V5); continue
        if kv == 'v6': p.update(V6); continue
        k, v = kv.split('=', 1); assert k in p, k; p[k] = v
    n = int(p['shards']); sh = ['s%d' % i for i in range(1, n + 1)]
    d = os.path.join(HERE, 'runs', name); os.makedirs(d, exist_ok=True)
    dst = os.path.join(d, 'CoreV8.tla')
    if os.path.lexists(dst): os.remove(dst)
    import shutil; shutil.copy(os.path.join(HERE, 'CoreV8.tla'), dst)
    mc = 'MC_' + name
    sym = ''
    if p['sym']:
        groups = [g.split(',') for g in p['sym'].split('/')]
        sym = 'Sym == ' + ' \\cup '.join('Permutations({%s})' % ', '.join(g) for g in groups)
    with open(os.path.join(d, mc + '.tla'), 'w') as f:
        f.write('---- MODULE %s ----\nEXTENDS CoreV8\nCONSTANTS %s\n' % (mc, ', '.join(sh)))
        f.write('MC_Shards == {%s}\nMC_Adv == %s\nMC_OpsFail == %s\nMC_Halt == {%s}\n' % (', '.join(sh), chains(p['adv']), chains(p['opsfail']), ', '.join(x for x in p['halt'].split(',') if x)))
        f.write('MC_AdvAlive == %s\n' % chains(p['advalive']))
        f.write('MC_D1 == %s\nMC_D2 == %s\nMC_BribeTo == %s\nMC_Mut == %s\n' % (sset(p['d1']), sset(p['d2']), sset(p['bribeto']), sset(p['mut'])))
        f.write('MC_HonTypes == %s\n' % sset(p['hontypes']))
        f.write('ASSUME TLCSet(3, 0)\n')
        if p['track'] == '1':
            f.write('ASSUME TLCSet(1, 0)\nTrackStall == IF stall > TLCGet(1) THEN TLCSet(1, stall) /\\ PrintT(<<"NEWMAX", stall>>) ELSE TRUE\nASSUME TLCSet(2, 0)\nTrackLive == IF liveAge > TLCGet(2) THEN TLCSet(2, liveAge) /\\ PrintT(<<"NEWLIVE", liveAge>>) ELSE TRUE\n')
            f.write('ASSUME TLCSet(4, 0)\nTrackShard == LET m == CHOOSE x \\in {stallS[s] : s \\in Shards} : \\A y \\in {stallS[s] : s \\in Shards} : x >= y IN IF m > TLCGet(4) THEN TLCSet(4, m) /\\ PrintT(<<"NEWSHARD", m>>) ELSE TRUE\n')
        f.write(sym + '\n====\n')
    with open(os.path.join(d, mc + '.cfg'), 'w') as f:
        f.write('SPECIFICATION %s\nCONSTANTS\n' % p['spec'])
        for s in sh: f.write('  %s = %s\n' % (s, s))
        f.write('  Shards <- MC_Shards\n  AdvChains <- MC_Adv\n  OpsFail <- MC_OpsFail\n  HaltShards <- MC_Halt\n  AdvAlive <- MC_AdvAlive\n  AllowD1 <- MC_D1\n  AllowD2 <- MC_D2\n')
        f.write('  BribeTo <- MC_BribeTo\n  Mut <- MC_Mut\n')
        f.write('  Budget = %s\n  VLAT = %s\n  BackDate = %s\n' % (p['budget'], p['vlat'], p['backdate']))
        f.write('  SIMode = "%s"\n  Alive3SI = "%s"\n  Alive3ReCap = %s\n  Alive2 = "%s"\n  ConfHi = %s\n' % (p['simode'], p['alive3si'], p['alive3recap'], p['alive2'], p['confhi']))
        f.write('  HardHeadOnly = %s\n  ObsOverwrite = %s\n  RelaySupply = %s\n  SelfWd = %s\n  CoopRot = %s\n  CoopAlive = %s\n  ShardExitOn = %s\n' % (p['hardhead'], p['obsoverwrite'], p['relay'], p['selfwd'], p['cooprot'], p['coopalive'], p['shardexit']))
        f.write('  ReanchorOK = %s\n  NMDeath = %s\n  WeekOff = %s\n  StallCap = %s\n  StallMax = %s\n  RecLen = %s\n  SvcMax = %s\n  TrackRec = %s\n  RateWeeks = %s\n' % (p['reanchor'], p['nmdeath'], p['weekoff'], p['stallcap'], p['stallmax'], p['reclen'], p['svcmax'], p['trackrec'], p['rateweeks']))
        f.write('  HonBudget = %s\n  HonDur = %s\n  WdRule = "%s"\n  HonTypes <- MC_HonTypes\n  HonQuick = %s\n  AliveMax = %s\n  V7Same = %s\n  MixEnd = %s\n' % (p['hon'], p['hondur'], p['wdrule'], p['honquick'], p['alivemax'], p['v7same'], p['mixend']))
        f.write('  WdTail = %s\n  ConfBlk = %s\n  PvLag = %s\n  HaltFence = %s\n  GhostTw = %s\n' % (p['wdtail'], p['confblk'], p['pvlag'], p['haltfence'], p['ghosttw']))
        for i in p['inv'].split(','):
            if i: f.write('INVARIANT %s\n' % i)
        if p['track'] == '1': f.write('INVARIANT TrackStall\nINVARIANT TrackLive\nINVARIANT TrackShard\n')
        for i in p['prop'].split(','):
            if i: f.write('PROPERTY %s\n' % i)
        if sym: f.write('SYMMETRY Sym\n')
    with open(os.path.join(d, 'params.txt'), 'w') as f:
        f.write(' '.join(sys.argv[2:]) + '\n')
    print(d)
if __name__ == '__main__': main()

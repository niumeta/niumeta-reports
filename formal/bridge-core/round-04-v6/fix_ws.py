p='CoreV6WdSet.tla'; s=open(p).read()
def rep(a,b,n=1):
    global s; assert s.count(a)==n,(s.count(a),a); s=s.replace(a,b)
rep("CONSTANTS NS, Adv, T_STOP, MAJ, TMAX, TTL, ISSUE_W, GRACE, MaxInst, Ban, BindWd, BindVoid",
    "CONSTANTS NS, Adv, T_STOP, MAJ, TMAX, TTL, ISSUE_W, GRACE, MaxInst, Ban, BindWd, BindVoid,\n          SignLag   \\* TRUE: honest seats sign a withdrawal / void only for a stop created in an EARLIER block\n                    \\* (they act on confirmed state); FALSE also covers a re-organised block with the same timestamp")
rep("          left,      \\* ghost: seats that left by withdrawal in the current instance or earlier in this epoch\n          replay, rejoin, ninv, nextra\nvars == <<now, cond, stopSet, since, until, banned, seq, sSig, wSig, vSig, left, replay, rejoin, ninv, nextra>>",
    "          left,      \\* ghost: seats that left by withdrawal in the current instance or earlier in this epoch\n          usedW,     \\* ghost: withdraw signatures that already took effect once\n          replay, harm, rejoin, ninv, nextra\nvars == <<now, cond, stopSet, since, until, banned, seq, sSig, wSig, vSig, left, usedW, replay, harm, rejoin, ninv, nextra>>")
rep("/\\ replay = FALSE /\\ rejoin = FALSE", "/\\ usedW = {} /\\ replay = FALSE /\\ harm = FALSE /\\ rejoin = FALSE")
s = s.replace("left, replay, rejoin, ninv, nextra>>", "left, usedW, replay, harm, rejoin, ninv, nextra>>")
rep("  /\\ UNCHANGED <<now, cond, banned, sSig, wSig, vSig, left, replay>>", "  /\\ UNCHANGED <<now, cond, banned, sSig, wSig, vSig, left, usedW, replay, harm>>")
rep("HSignWd(m) == /\\ InEff /\\ ~cond /\\ m \\in Hon \\cap stopSet", "HSignWd(m) == /\\ InEff /\\ ~cond /\\ m \\in Hon \\cap stopSet /\\ (SignLag => now > since)")
rep("HSignVoid(m) == /\\ InEff /\\ ~cond /\\ m \\in Hon \\ stopSet", "HSignVoid(m) == /\\ InEff /\\ ~cond /\\ m \\in Hon \\ stopSet /\\ (SignLag => now > since)")
rep("         /\\ replay' = (replay \\/ (\\E m \\in R \\cap Hon : ~(\\E x \\in wSig : x.m = m /\\ x.b = BW /\\ x.i = seq)))\n",
    "         /\\ LET rp == \\E m \\in R \\cap Hon : ~(\\E x \\in wSig \\ usedW : x.m = m /\\ x.b = BW /\\ x.i = seq)\n            IN  /\\ replay' = (replay \\/ rp)\n                /\\ harm' = (harm \\/ (rp /\\ cond))          \\* an honest signer is removed against its present will\n         /\\ usedW' = usedW \\cup {x \\in wSig : x.m \\in R /\\ x.b = BW /\\ x.i = seq}\n")
rep("  /\\ UNCHANGED <<now, cond, since, seq, sSig, wSig, vSig, rejoin>>", "  /\\ UNCHANGED <<now, cond, since, seq, sSig, wSig, vSig, rejoin>>")
rep("  /\\ replay' = (replay \\/ (\\E m \\in R \\cap Hon : ~(\\E x \\in vSig : x.m = m /\\ x.b = BV /\\ x.i = seq)))\n  /\\ UNCHANGED <<now, cond, since, seq, sSig, wSig, vSig, left, rejoin, ninv, nextra>>",
    "  /\\ LET rp == \\E m \\in R \\cap Hon : ~(\\E x \\in vSig : x.m = m /\\ x.b = BV /\\ x.i = seq)\n     IN  /\\ replay' = (replay \\/ rp) /\\ harm' = (harm \\/ (rp /\\ cond))\n  /\\ UNCHANGED <<now, cond, since, seq, sSig, wSig, vSig, left, usedW, rejoin, ninv, nextra>>")
rep("InvNoReplay == ~replay", "InvNoReplay == ~replay\nInvNoHarm   == ~harm")
open(p,'w').write(s); print('ok')

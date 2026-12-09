p='CoreV6Wd.tla'; s=open(p).read()
def rep(a,b,n=1):
    global s; assert s.count(a)==n,(s.count(a),a); s=s.replace(a,b)
rep("          Quick     \\*", "          CondOnce, \\* TRUE: the honest condition never holds on two consecutive days (\"gone after minutes\")\n          CountChg, \\* TRUE: count the adversary's set-changing calls after the honest signers left (C.1 #4)\n          Quick     \\*")
rep("tailRem, nst, uf, bl, brakeLost, brakeWeak\nvars ==", "tailRem, nst, qf, nchg, uf, bl, brakeLost, brakeWeak\nvars ==")
rep("tailRem, nst, uf, bl, brakeLost, brakeWeak>>", "tailRem, nst, qf, nchg, uf, bl, brakeLost, brakeWeak>>")
rep("/\\ tailRem = 0 /\\ nst = 0 /\\ uf = 0 /\\ bl = 0", "/\\ tailRem = 0 /\\ nst = 0 /\\ qf = FALSE /\\ nchg = 0 /\\ uf = 0 /\\ bl = 0")
rep("      newQ  == kk > 0 /\\ ain < T_STOP /\\ ainA >= T_STOP      \\* the attacker's quorum enters a stop instance",
    "      newQ  == onA /\\ ainA >= T_STOP /\\ ~(on /\\ qf)          \\* the attacker's quorum enters a (new) stop instance")
rep("  /\\ nst' = IF c1 THEN 0 ELSE IF newQ THEN Min(nst + 1, 3) ELSE nst",
    "  /\\ nst' = IF c1 THEN 0 ELSE IF newQ THEN Min(nst + 1, 3) ELSE nst\n  /\\ qf' = (on2 /\\ ((on /\\ qf) \\/ ainA >= T_STOP))\n  \\* C.1 #4: calls of the adversary that change stopSet (hence stopSetHash) after the honest signers left it\n  /\\ nchg' = IF ~CountChg \\/ ~on2 THEN 0\n            ELSE nchg + (IF on /\\ hin = 0 /\\ hbn > 0 /\\ kk > 0 THEN 1 ELSE 0)\n                      + (IF on /\\ hin = 0 /\\ hbn > 0 /\\ rr > 0 /\\ ~endB THEN 1 ELSE 0)")
rep("Next == \\E c1 \\in BOOLEAN :", "Next == \\E c1 \\in (IF CondOnce /\\ cond THEN {FALSE} ELSE BOOLEAN) :")
rep("TrackBlk  == IF bl > TLCGet(2)", "TrackChg  == IF nchg > TLCGet(3) THEN TLCSet(3, nchg) /\\ PrintT(<<\"NEWCHG\", nchg>>) ELSE TRUE\nTrackBlk  == IF bl > TLCGet(2)")
open(p,'w').write(s); print('ok')

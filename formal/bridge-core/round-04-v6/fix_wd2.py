p='CoreV6Wd.tla'; s=open(p).read()
def rep(a,b,n=1):
    global s; assert s.count(a)==n,(s.count(a),a); s=s.replace(a,b)
rep("CONSTANTS N, T_STOP, MAJ, A, HS, Rule, TailOn, HoldMax, VL, AdvWd, Fine, HonBatch",
    "CONSTANTS N, T_STOP, MAJ, A, HS, Rule, TailOn, HoldMax, VL, AdvWd, Fine, HonBatch,\n          Quick     \\* TRUE: the honest withdrawal of day 1 lands inside STOP_GRACE (condition gone after minutes,\n                    \\* RESUME-4 hold 1 h): a stop has stood >= STOP_GRACE from its day 2 on (FALSE: from day 1 on,\n                    \\* the pessimistic rounding of the main model)")
rep("VARIABLES cond, fd, on, su, sa, hin, hbn, ain, abn, hfd, ve, tailRem, nst, brakeLost, brakeWeak\nvars == <<cond, fd, on, su, sa, hin, hbn, ain, abn, hfd, ve, tailRem, nst, brakeLost, brakeWeak>>",
    "VARIABLES cond, fd, on, su, sa, hin, hbn, ain, abn, hfd, ve, tailRem, nst, uf, bl, brakeLost, brakeWeak\nvars == <<cond, fd, on, su, sa, hin, hbn, ain, abn, hfd, ve, tailRem, nst, uf, bl, brakeLost, brakeWeak>>")
rep("Min(a, b) == IF a < b THEN a ELSE b", "Min(a, b) == IF a < b THEN a ELSE b\nGR == IF Quick THEN 2 ELSE 1          \\* sa value from which a stop has stood >= STOP_GRACE\nUFCAP == HoldMax + 1")
rep("/\\ tailRem = 0 /\\ nst = 0", "/\\ tailRem = 0 /\\ nst = 0 /\\ uf = 0 /\\ bl = 0")
rep("      tail1 == IF (ended /\\ ~void /\\ TailOn /\\ saD >= 1) \\/ (onG /\\ suD = 1) THEN STREAK",
    "      tail1 == IF (ended /\\ ~void /\\ TailOn /\\ saD >= GR) \\/ (onG /\\ suD = 1) THEN STREAK")
rep("  /\\ nst' = IF newQ THEN Min(nst + 1, 3) ELSE nst",
    "  \\* attacker-quorum entries into a stop since the condition was last true\n  /\\ nst' = IF c1 THEN 0 ELSE IF newQ THEN Min(nst + 1, 3) ELSE nst\n  \\* consecutive days in effect with the condition false (same instance)\n  /\\ uf' = IF on2 /\\ ~c1 THEN Min(uf + 1, UFCAP) ELSE 0\n  \\* consecutive days with the condition false on which observe() is blocked (stood stop or LIVE_STREAK tail)\n  /\\ bl' = IF ~c1 /\\ ((on2 /\\ Min(saD + 1, 2) >= GR) \\/ tail1 > 0) THEN Min(bl + 1, 40) ELSE 0")
rep("\\* an honest stop whose condition has been gone for 2 + VL days is no longer in effect\nInvRelease == ~(on /\\ fd >= 2 + VL)\nInvHold    == ~(on /\\ fd >= HoldMax)",
    "\\* a stop is not in effect for more than 1 + VL consecutive days on which the honest condition is false\n\\* (covers an honest stop whose condition went, with or without attacker members inside, and the attacker's own)\nInvRelease == uf <= 1 + VL\nInvHold    == uf < HoldMax")
rep("\\* \"at most one effective action per epoch\": the attacker's quorum enters at most one stop instance\nInvOnce    == nst <= 1",
    "\\* \"at most one effective action per epoch\": while the condition stays false the attacker's quorum enters at\n\\* most one stop instance (a withdrawal or a void bans it; a stop that ran to its natural end under a true\n\\* condition does not count)\nInvOnce    == nst <= 1")
rep("TrackHold == IF on /\\ fd < FDCAP /\\ fd > TLCGet(1) THEN TLCSet(1, fd) /\\ PrintT(<<\"NEWHOLD\", fd>>) ELSE TRUE\nTrackBlk  == IF ((on /\\ sa >= 1) \\/ tailRem > 0) /\\ fd < FDCAP /\\ fd > TLCGet(2)\n             THEN TLCSet(2, fd) /\\ PrintT(<<\"NEWBLK\", fd>>) ELSE TRUE",
    "TrackHold == IF uf > TLCGet(1) THEN TLCSet(1, uf) /\\ PrintT(<<\"NEWHOLD\", uf>>) ELSE TRUE\nTrackBlk  == IF bl > TLCGet(2) THEN TLCSet(2, bl) /\\ PrintT(<<\"NEWBLK\", bl>>) ELSE TRUE")
rep("\\* metrics for InvNoNewLever (compare AdvWd = TRUE against FALSE): register 1 = longest \"in effect after the\n\\* condition went\", register 2 = longest \"stop stood >= STOP_GRACE or tail pending after the condition went\"",
    "\\* metrics for InvNoNewLever (compare AdvWd = TRUE against FALSE): register 1 = longest run of days \"in effect,\n\\* condition false\"; register 2 = longest run of days \"condition false, observe() blocked (stood stop or tail)\"")
open(p,'w').write(s); print('ok')

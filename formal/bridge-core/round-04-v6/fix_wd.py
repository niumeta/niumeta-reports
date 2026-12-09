p='CoreV6Wd.tla'; s=open(p).read()
def rep(a,b):
    global s; assert s.count(a)==1,a; s=s.replace(a,b)
rep("      rOK   == AdvWd /\\ onA /\\ r >= 1 /\\ r <= ainA /\\\n               (Rule = \"REMAIN\" => hin + ainA - r < T_STOP)\n      rr    == IF rOK THEN r ELSE 0",
    "      rv    == IF r = -1 THEN ainA ELSE r                      \\* -1 = all of its signers\n      rOK   == AdvWd /\\ onA /\\ rv >= 1 /\\ rv <= ainA /\\\n               (Rule = \"REMAIN\" => hin + ainA - rv < T_STOP)\n      rr    == IF rOK THEN rv ELSE 0")
rep("      wCan  == onD /\\ hinD > 0 /\\ ~c1 /\\ fd1 >= 1 /\\ w >= 1 /\\ w <= hinD",
    "      wv    == IF w = -1 THEN hinD ELSE w                      \\* -1 = all honest signers\n      wCan  == onD /\\ hinD > 0 /\\ ~c1 /\\ fd1 >= 1 /\\ wv >= 1 /\\ wv <= hinD")
rep("      wOK   == wCan /\\ (Rule = \"REMAIN\" => hinD + ainC - w - coA < T_STOP)\n      ww    == IF wOK THEN w ELSE 0",
    "      wOK   == wCan /\\ (Rule = \"REMAIN\" => hinD + ainC - wv - coA < T_STOP)\n      ww    == IF wOK THEN wv ELSE 0")
rep("Rs == {0} \\cup (IF AdvWd THEN {A} \\cup (IF Fine THEN {1} ELSE {}) ELSE {})\nWs == {N} \\cup (IF HonBatch THEN {1} ELSE {})",
    "Rs == {0} \\cup (IF AdvWd THEN {-1} \\cup (IF Fine THEN {1} ELSE {}) ELSE {})\nWs == {-1} \\cup (IF HonBatch THEN {1} ELSE {})")
rep("           Day(c1, Min(k, A - ain - abn), renew, Min(r, ain + Min(k, A - ain - abn)), coS, Min(w, N - A))",
    "           Day(c1, Min(k, A - ain - abn), renew, r, coS, w)")
open(p,'w').write(s); print('fixed')

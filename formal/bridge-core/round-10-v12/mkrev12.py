#!/usr/bin/env python3
"""Round 10, C.2 #14 (second-person review of the round-9 small models).  One-off generator, kept for the record:
CoreV12Dual / Adv / GrSet / GrBond / Quota = the round-9 modules + ONE reviewer mutation switch each (and two extra
invariants in GrSet).  With the neutral value of the switch the state graph is that of the round-9 module."""
import os
H = os.path.dirname(os.path.abspath(__file__))
def gen(src, dst, reps):
    s = open(f'{H}/../v11/{src}.tla').read()
    for old, new in reps:
        assert s.count(old) == 1, (src, s.count(old), old[:80])
        s = s.replace(old, new)
    open(f'{H}/{dst}.tla', 'w').write(s); print(dst, len(s))
HDR = '(* ROUND 10 reviewer switch (C.2 #14): %s\n(***************************************************************************)\n'
gen('CoreV11Dual', 'CoreV12Dual', [
('MODULE CoreV11Dual -', 'MODULE CoreV12Dual -'),
('(***************************************************************************)\n(* ROUND 9 (C.2 #15 = TLA-8 B #18).', '(***************************************************************************)\n' +
 HDR % 'ConfLazy = TRUE: a conflict may go unreported (rep).  FALSE: CoreV11Dual. *)' + '(* ROUND 9 (C.2 #15 = TLA-8 B #18).'),
('GOff, OldKeys, ConfOn, ConfTTL, Custody\n', 'GOff, OldKeys, ConfOn, ConfTTL, Custody, ConfLazy\n'),
('Step(sE, sG, pick, rp, off, old, lt) ==\n', 'Step(sE, sG, pick, rp, off, old, lt, rep) ==\n'),
('      conf == ConfOn /\\ ((\\E a', '      conf == ConfOn /\\ (rep \\/ ~ConfLazy) /\\ ((\\E a'),
('                       lt \\in (IF LatchMay THEN BOOLEAN ELSE {FALSE}) : Step(sE, sG, pick, rp, off, old, lt)\n',
 '                       lt \\in (IF LatchMay THEN BOOLEAN ELSE {FALSE}),\n                       rep \\in (IF ConfLazy THEN BOOLEAN ELSE {TRUE}) : Step(sE, sG, pick, rp, off, old, lt, rep)\n'),
])
gen('CoreV11Adv', 'CoreV12Adv', [
('MODULE CoreV11Adv -', 'MODULE CoreV12Adv -'),
('(***************************************************************************)\n(* ROUND 9 (C.2 #15; GR 9.4 #10;', '(***************************************************************************)\n' +
 HDR % 'AdvMode "skip": a catch-up call moves both sets to the latest  *)\n(* matured entry but shifts at most ADVMAX windows into the rings.         *)' + '(* ROUND 9 (C.2 #15; GR 9.4 #10;'),
('Next == Mature \\/ Advance\n', '''AdvSkip == /\\ AdvMode = "skip" /\\ eSet < mat
           /\\ LET hi == Min(mat, eSet + ADVMAX)
              IN eSet' = mat /\\ gSet' = mat /\\ ringE' = ringE \\o Upto(eSet + 1, hi) /\\ ringG' = ringG \\o Upto(gSet + 1, hi)
           /\\ UNCHANGED mat
Next == Mature \\/ Advance \\/ AdvSkip
'''),
('=============================================================================\n', '''\\* round 10, a per-step form of InvAdvanceOrder (not a transcription of the state invariant): every call moves both
\\* sets by the same amount, appends exactly that many windows to both rings and never passes the matured entries
PAdvStep == [][(eSet' # eSet \\/ gSet' # gSet) =>
                 (/\\ eSet' = gSet' /\\ eSet' > eSet /\\ eSet' <= mat
                  /\\ Len(ringE') - Len(ringE) = eSet' - eSet /\\ Len(ringG') - Len(ringG) = gSet' - gSet
                  /\\ \\A i \\in 1..Len(ringE') : ringE'[i] = i /\\ ringG'[i] = i)]_vars
=============================================================================
'''),
])
gen('CoreV11GrSet', 'CoreV12GrSet', [
('MODULE CoreV11GrSet -', 'MODULE CoreV12GrSet -'),
('(***************************************************************************)\n(* ROUND 9 (C.2 #15; GR 9.4 #9;', '(***************************************************************************)\n' +
 HDR % 'DrawMode "stale": eligibility as of the snapshot (a cell blanked  *)\n(* after the snapshot is still drawn).                                     *)' + '(* ROUND 9 (C.2 #15; GR 9.4 #9;'),
('      okNow == {i \\in 1..L : bl2[i] = 0}\n', '      okNow == {i \\in 1..L : IF DrawMode = "stale" THEN (bl2[i] = 0 \\/ bl2[i] > snapW) ELSE bl2[i] = 0}\n'),
('ProbeNoDraw == Cardinality(mem) < SETMAX\n', '''ProbeNoDraw == Cardinality(mem) < SETMAX
\\* round 10: no blanked (exited / Draining) cell is a member of the drawn set
InvNoBlankMember == \\A i \\in mem : blankW[i] = 0
\\* round 10, a form of "append only, never reused" that does not use the ghost: every cell counted in a past length
\\* snapshot was registered no later than that snapshot
InvSnapCells == \\A q \\in 1..Len(slen) : \\A i \\in 1..slen[q] : regW[i] <= q
'''),
])
gen('CoreV11GrBond', 'CoreV12GrBond', [
('MODULE CoreV11GrBond -', 'MODULE CoreV12GrBond -'),
('(***************************************************************************)\n(* ROUND 9 (C.2 #15; GR 9.4 #5 / #6;', '(***************************************************************************)\n' +
 HDR % 'UnbClock "time": the unbonding period is counted in header time   *)\n(* only (not "blocks AND header time").  "both": CoreV11GrBond.            *)' + '(* ROUND 9 (C.2 #15; GR 9.4 #5 / #6;'),
('HonM, ExOrder, SigTTL, Freeze\n', 'HonM, ExOrder, SigTTL, Freeze, UnbClock\n'),
('h2 - base >= UNB /\\ b2 - baseB >= UNB\n', 'h2 - base >= UNB /\\ (UnbClock = "time" \\/ b2 - baseB >= UNB)\n'),
])
gen('CoreV11Quota', 'CoreV12Quota', [
('MODULE CoreV11Quota -', 'MODULE CoreV12Quota -'),
('(***************************************************************************)\n(* ROUND 9 (C.2 #16 = TLA-8 B #21).', '(***************************************************************************)\n' +
 HDR % 'SumMode "exited": the deposit gate also counts the quota of an    *)\n(* exited shard (the ghost capBad keeps the text formula SumQ).            *)' + '(* ROUND 9 (C.2 #16 = TLA-8 B #21).'),
('LiftMode, G2Mode, EligMode, TightMode, PerShard, RegLie, ForgePV, ExitMay\n', 'LiftMode, G2Mode, EligMode, TightMode, PerShard, RegLie, ForgePV, ExitMay, SumMode\n'),
('Init == /\\ et = 0 /\\ ht = 0 /\\ bs = FALSE /\\ firstEnd = FALSE\n', '''GSumQ == IF SumMode = "exited" THEN (LET q(s) == IF act[s] /\\ tier[s] < 3 THEN Q(NHat(s)) ELSE 0 IN q(1) + q(2)) ELSE SumQ
Init == /\\ et = 0 /\\ ht = 0 /\\ bs = FALSE /\\ firstEnd = FALSE
'''),
('     /\\ (tier[s] < 3 => (bal + a <= SumQ /\\ (PerShard', '     /\\ (tier[s] < 3 => (bal + a <= GSumQ /\\ (PerShard'),
])

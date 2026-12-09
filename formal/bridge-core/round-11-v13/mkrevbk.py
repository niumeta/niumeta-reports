#!/usr/bin/env python3
"""Round 11, C.2 #10 (second-person review of CoreV12BKey; generator kept for the record): CoreV12BKeyR.tla =
../v12/CoreV12BKey.tla + ONE reviewer mutation switch and two properties written by the reviewer.
LiMode "last" (neutral: the round-10 module, same state graph) | "first" (the unbonding clock of a seat that keeps being
selected is NOT restarted by a later selection: 'last entry' read as 'first entry').
InvSoldOut: the adversary-side form of I-79 (no bought key belongs to act[0]'s roster while the contract accepts an
authorisation-class signature of act[0]) - written without Unbonded / Start.
InvStartLate: the start of a seat's unbonding is never before its exit request nor before its last selection (D2-15 v12)."""
import os
H = os.path.dirname(os.path.abspath(__file__))
s = open(f'{H}/../v12/CoreV12BKey.tla').read()
def rep(old, new, cnt=1):
    global s
    assert s.count(old) == cnt, (s.count(old), old[:90])
    s = s.replace(old, new)
rep('MODULE CoreV12BKey -', 'MODULE CoreV12BKeyR -')
rep('          HonSwap, EXITD, ALIVE2\n', '          HonSwap, EXITD, ALIVE2, LiMode\n')
rep('              /\\ li\' = [i \\in Seats |-> IF bd /\\ i \\in sel THEN H(t) ELSE li[i]]\n',
    '              /\\ li\' = [i \\in Seats |-> IF bd /\\ i \\in sel /\\ LiMode = "last" THEN H(t) ELSE li[i]]\n')
rep('ProbeNoExitAtExec == ~(hexec /\\ exitAtExec)\n',
    'ProbeNoExitAtExec == ~(hexec /\\ exitAtExec)\n'
    '\\* ---- second-person review (round 11) ----\n'
    'InvSoldOut == (CanApprove(now) \\/ (Pure /\\ CanRotate(now))) => sold \\cap ros = {}\n'
    'InvStartLate == \\A i \\in Seats : Unbonded(i, now) => (xr[i] >= 0 /\\ H(now) >= xr[i] + UE /\\ H(now) >= li[i] + UE)\n')
open(f'{H}/CoreV12BKeyR.tla', 'w').write(s)
print('CoreV12BKeyR.tla', len(s), 'bytes')

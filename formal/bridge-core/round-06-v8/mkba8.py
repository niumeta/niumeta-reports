#!/usr/bin/env python3
"""Generate CoreV8BA.tla from ../v7/CoreV7BA.tla: + RpPropMax / RpExecMax (v8 4.6 item 13 (b), TLA-5 L-6: proposeRepin needs
the old matured state age <= 18 d, executeRepin <= 39 d; 99 = off = v7) and UNBM (bound of InvUnbondM; v7: 32)."""
import os
H = os.path.dirname(os.path.abspath(__file__))
s = open(os.path.join(H, '../v7/CoreV7BA.tla')).read()
def rep(a, b, n=1):
    global s
    assert s.count(a) == n, (a, s.count(a)); s = s.replace(a, b)
rep('MODULE CoreV7BA', 'MODULE CoreV8BA')
rep('    D2Fence, Repin, RpLag, AutoInst,', '    RpPropMax, RpExecMax, UNBM,\n    D2Fence, Repin, RpLag, AutoInst,')
rep('um |-> (r.um \\/ r.pv >= UNBOND)', 'um |-> (r.um \\/ r.pv >= UNBM)')
rep('    rinst == rexec /\\ rpS.age < saS\n', '    rinst == rexec /\\ rpS.age < saS /\\ pv0 <= RpExecMax\n')
rep('(IF RpAt < 99 THEN {stall = RpAt /\\ ~rpd} ELSE BOOLEAN)', '(IF pv > RpPropMax THEN {FALSE} ELSE IF RpAt < 99 THEN {stall = RpAt /\\ ~rpd} ELSE BOOLEAN)')
open(os.path.join(H, 'CoreV8BA.tla'), 'w').write(s)
print('ok')

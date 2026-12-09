#!/usr/bin/env python3
"""Round 9: CoreV11Pin.tla = ../v10/CoreV10Pin.tla + beacon v2.9 8.5 item 11 (successor key round by deal-window START).
ShelveMode "v28" / "none" / "final" with DS3, DEAL3, FIN3 > TMAX and Fail2 = FALSE is CoreV10Pin."""
import os
H = os.path.dirname(os.path.abspath(__file__)); s = open(f'{H}/../v10/CoreV10Pin.tla').read()
def rep(old, new):
    global s
    assert s.count(old) == 1, (s.count(old), old[:80]); s = s.replace(old, new)
rep('MODULE CoreV10Pin -----------------------------\n(***************************************************************************)\n',
'''MODULE CoreV11Pin -----------------------------
(***************************************************************************)
(* ROUND 9 (C.2 #12; beacon v2.9 8.5 item 11; R10-L2 / O8-4).              *)
(* Key round r (2, 3): dealing window opens at DSr, is closed at DEALr,    *)
(* the round is final at FINr; round 4 lies after TMAX.  Fail2: round 2    *)
(* fails (failed / skipped): its epoch carries the key of round 1.         *)
(* ShelveMode "v29": successor k' = first round with dealStart > abandon   *)
(*   height that finalises ITSELF (carry = 0).                             *)
(* "v29carry" (mutation): first round with dealStart > abandon height,     *)
(*   also when it failed - the reader then reads the carried copy of the   *)
(*   old key round.                                                        *)
(* Known(r, t): can somebody compute the first value of round r at window  *)
(*   t?  final => everybody; a party with >= threshold shares of r as soon *)
(*   as dealing has STARTED (it sees the honest dealings and deals last);  *)
(*   the carried copy of round 1: a party with >= threshold shares of 1.   *)
(***************************************************************************)
(***************************************************************************)
''')
rep('CONSTANTS NM, AdvM, LostM, DUE, SHELVE, EXITMAX, DEAL2, FIN2, TMAX, ShelveMode, ExitMode, WithholdUse, AdvMaj2\n',
    'CONSTANTS NM, AdvM, LostM, DUE, SHELVE, EXITMAX, DEAL2, FIN2, TMAX, ShelveMode, ExitMode, WithholdUse, AdvMaj2,\n          DS2, DS3, DEAL3, FIN3, Fail2, AdvMaj3\n')
rep('VARIABLES now, sh, st, wh, stake, succ, knewSucc, exitReq, exitDone, waited, val\n', 'VARIABLES now, sh, st, wh, stake, succ, knewSucc, exitReq, exitDone, waited, val, late\n')
rep('vars == <<now, sh, st, wh, stake, succ, knewSucc, exitReq, exitDone, waited, val>>', 'vars == <<now, sh, st, wh, stake, succ, knewSucc, exitReq, exitDone, waited, val, late>>\nV29 == ShelveMode \\in {"v29", "v29carry"}')
rep('/\\ exitReq = {} /\\ exitDone = {} /\\ waited = 0 /\\ val = 0', '/\\ exitReq = {} /\\ exitDone = {} /\\ waited = 0 /\\ val = 0 /\\ late = 0')
rep('''Known(r, t) == IF r = 2 THEN (t >= FIN2 \\/ (AdvMaj2 /\\ t >= DEAL2)) ELSE FALSE''',
'''AdvMaj1 == Cardinality(AdvM) >= TP
Known(r, t) == IF r = 2 THEN (IF Fail2 THEN V29 /\\ AdvMaj1
                              ELSE t >= FIN2 \\/ (AdvMaj2 /\\ t >= (IF V29 THEN DS2 ELSE DEAL2)))
               ELSE IF r = 3 THEN (t >= FIN3 \\/ (AdvMaj3 /\\ t >= DS3)) ELSE FALSE
K28(t) == IF FIN2 > t THEN 2 ELSE IF FIN3 > t THEN 3 ELSE 4
K29(t) == IF DS2 > t /\\ (~Fail2 \\/ ShelveMode = "v29carry") THEN 2 ELSE IF DS3 > t THEN 3 ELSE 4''')
rep('''               k2   == IF ShelveMode = "final" THEN (IF t >= FIN2 THEN 2 ELSE 1) ELSE (IF FIN2 > t THEN 2 ELSE 3)''',
    '''               k2   == IF ShelveMode = "final" THEN (IF t >= FIN2 THEN 2 ELSE 1) ELSE IF V29 THEN K29(t) ELSE (IF FIN2 > t THEN 2 ELSE 3)''')
rep('''              /\\ succ' = (IF ab THEN k2 ELSE succ)''', '''              /\\ succ' = (IF ab THEN k2 ELSE succ)
              /\\ late' = (IF ab /\\ V29 /\\ ~Fail2 THEN K29(t) - K28(t) ELSE late)''')
rep('''InvRerollUnknown == ~knewSucc''', '''InvRerollUnknown == ~knewSucc
\\* v2.9 cost: the successor is at most one key round later than under v2.8
InvSuccLate1 == late <= 1''')
open(f'{H}/CoreV11Pin.tla', 'w').write(s); print('written', len(s))

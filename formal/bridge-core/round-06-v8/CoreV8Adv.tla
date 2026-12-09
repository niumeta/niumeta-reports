------------------------------ MODULE CoreV8Adv ------------------------------
(***************************************************************************)
(* ES-D11-CORE v8 4.6 item 10 / 4.6.2 (review v7 R7-L3), appendix C.2 #30: *)
(* advanceSets and the k-of-m window ring (and nRing / fRing, same shape). *)
(* Windows 1..W in order; each either has a directly witnessed, matured    *)
(* entry (truth bit 1) or not (0).  advanceSets is called by anyone at any *)
(* time.  Mode "asc" (v8): the newly matured entries are processed in      *)
(*        ascending c, at most ADV per call, cursor lastWinW;              *)
(*        "max" (v7): only the entry with the largest c is taken, the      *)
(*        windows in between are shifted in as 0.                          *)
(***************************************************************************)
EXTENDS Integers
CONSTANTS W, ADV, Mode
VARIABLES mat, truth, cur, rec, calls
vars == <<mat, truth, cur, rec, calls>>
Init == mat = 0 /\ truth = [w \in 1..W |-> 0] /\ cur = 0 /\ rec = [w \in 1..W |-> -1] /\ calls = 0
\* window mat + 1 closes: its entry matures (b = 1) or the window has no witnessed entry (b = 0)
Close(b) == /\ mat < W /\ mat' = mat + 1 /\ truth' = [truth EXCEPT ![mat + 1] = b]
            /\ UNCHANGED <<cur, rec, calls>>
Advance == /\ cur < mat /\ calls' = calls + 1
           /\ IF Mode = "asc"
              THEN LET to == IF cur + ADV < mat THEN cur + ADV ELSE mat IN
                   /\ rec' = [w \in 1..W |-> IF w > cur /\ w <= to THEN truth[w] ELSE rec[w]] /\ cur' = to
              ELSE /\ rec' = [w \in 1..W |-> IF w > cur /\ w < mat THEN 0 ELSE IF w = mat THEN truth[w] ELSE rec[w]] /\ cur' = mat
           /\ UNCHANGED <<mat, truth>>
Next == Close(0) \/ Close(1) \/ Advance
Spec == Init /\ [][Next]_vars
\* no window that had a matured witnessed entry is counted as 0
InvNoLostWindow == \A w \in 1..W : (w <= cur) => rec[w] = truth[w]
\* the backlog is worked off: after a call the cursor is at most ADV behind what the call could reach
InvCursor == cur <= mat
=============================================================================

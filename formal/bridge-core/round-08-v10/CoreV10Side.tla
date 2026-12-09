---------------------------- MODULE CoreV10Side ----------------------------
(***************************************************************************)
(* ROUND 8 (C.1 B #22; I-73; CORE v10 4.6.7.5 v10 paragraph).  Anonymous   *)
(* plaintext side tree: window-scoped keys, per-window ABSOLUTE recheck,   *)
(* per-window self-audit.  Two windows, accounts Hon (honest owners) and   *)
(* one adversary account "z", buckets Tags.                                *)
(* True state of window w: tb[w][a][g] (0..AMAX); between the windows any  *)
(* honest balances may change (Move).  For each window the adversary (a    *)
(* captured expert layer / supplier) presents: the side-tree leaves        *)
(* sd[a][g] for every account, one extra leaf x[g] under a key nobody      *)
(* owns (amount XLo..AMAX; 0 = no extra leaf) and the PV-3 bucket totals   *)
(* pv[g].  The rechecker (GRB-3 v10) signs iff for every bucket            *)
(* Sum(leaves) = pv /\ (DecodeChk => every amount >= 0).                   *)
(* Self-audit: every honest owner compares its own leaf with its own       *)
(* balance: AuditMode "window" (v10: every window) | "onchange" (v9: only  *)
(* in a window in which its own balance changed).                          *)
(* KeyMode "window": leaf key = (account, tag, window); "perm": (account,  *)
(* tag) (v9).                                                              *)
(***************************************************************************)
EXTENDS Integers, FiniteSets
CONSTANTS Hon, Tags, AMAX, XNeg, DecodeChk, AuditMode, KeyMode, MoveMay
Accts == Hon \cup {"z"}
XLo == IF XNeg THEN -1 ELSE 0        \* (a TLC configuration file cannot hold a negative number)
VARIABLES w, tb, prevtb, sd, x, pv, signed, alarm, keys1, keys2
vars == <<w, tb, prevtb, sd, x, pv, signed, alarm, keys1, keys2>>
Bal == [Accts -> [Tags -> 0..AMAX]]
RECURSIVE SumA(_, _, _)
SumA(f, S, g) == IF S = {} THEN 0 ELSE LET a == CHOOSE q \in S : TRUE IN f[a][g] + SumA(f, S \ {a}, g)
Key(a, g, ww) == IF KeyMode = "window" THEN <<a, g, ww>> ELSE <<a, g, 0>>
KeysOf(ww, b) == {Key(a, g, ww) : a \in {q \in Accts : TRUE}, g \in Tags}
Init == /\ w = 0 /\ tb \in Bal /\ prevtb = tb /\ sd = tb /\ x = [g \in Tags |-> 0] /\ pv = [g \in Tags |-> SumA(tb, Accts, g)]
        /\ signed = FALSE /\ alarm = FALSE /\ keys1 = {} /\ keys2 = {}
\* one window: (honest transfers), then the adversary's presentation, the recheck verdict and the self-audits
Window == /\ w < 2
          /\ \E tb2 \in (IF MoveMay /\ w = 1 THEN Bal ELSE {tb}),
                sd2 \in [Accts -> [Tags -> XLo..AMAX]], x2 \in [Tags -> XLo..AMAX], pv2 \in [Tags -> 0..(AMAX * Cardinality(Accts))] :
               LET ok == \A g \in Tags : /\ SumA(sd2, Accts, g) + x2[g] = pv2[g]
                                         /\ (DecodeChk => (x2[g] >= 0 /\ \A a \in Accts : sd2[a][g] >= 0))
                   aud(a) == AuditMode = "window" \/ tb2[a] # tb[a]
                   al == \E a \in Hon : aud(a) /\ sd2[a] # tb2[a]
               IN /\ w' = w + 1 /\ prevtb' = tb /\ tb' = tb2 /\ sd' = sd2 /\ x' = x2 /\ pv' = pv2
                  /\ signed' = ok /\ alarm' = al
                  /\ keys1' = (IF w = 0 THEN KeysOf(1, sd2) ELSE keys1) /\ keys2' = (IF w = 1 THEN KeysOf(2, sd2) ELSE keys2)
Spec == Init /\ [][Window]_vars
TrueTot(g) == SumA(tb, Accts, g)
\* the absolute per-window check stops every forgery that changes a total, unless it is a redistribution (some honest
\* owner's leaf differs from its balance):  signed /\ every honest leaf = its balance  =>  no bucket total of the PV is
\* BELOW the true honest total (the adversary's own leaf may only lower its own amount)
InvSideTotal == (w > 0 /\ signed /\ \A a \in Hon : sd[a] = tb[a]) => \A g \in Tags : pv[g] >= SumA(tb, Hon, g)
\* a redistribution that passes the recheck is found by the self-audit of the window
InvSelfAuditCatches == (w > 0 /\ signed /\ \E a \in Hon : sd[a] # tb[a]) => alarm
\* I-73: no leaf key lives in two windows
InvKeyOneWindow == keys1 \cap keys2 = {}
TypeOK == w \in 0..2
=============================================================================

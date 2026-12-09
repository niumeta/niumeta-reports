---------------------------- MODULE CoreV8D1Win ----------------------------
(***************************************************************************)
(* ES-D11-CORE v8 4.5.3 note 15 / 4.5.4 (R-20, review v7 R7-H1), I-48,     *)
(* appendix C.2 #18: the D1 genesis trust window of ONE D1 chain.          *)
(* Time in days.  NiuMeta side: Working size w at each epoch boundary      *)
(* (every EPOCH days), guest bit d1Boot(k) = d1Boot(k-1) /\ n_k < 129 /\   *)
(* H_k < bootstrap_expiry_height (day SunH); a record is committed when    *)
(* the roster is admissible (window: 7..128, else 129).  CRV side: act[0], *)
(* windowClosed, "aged" (26 d, or small act[0] at now >= BOOT_SUNSET_ETH = *)
(* day SunE), rotate / approve / signAlive / aged re-anchor (21 d).        *)
(* All signers are available (the question is what the CONTRACT allows).   *)
(* Mode "v8"      the text                                                 *)
(*      "extend"  negative control: an action that moves BOOT_SUNSET_ETH   *)
(*      "postact" negative control: a small act[0] is not aged at sunset   *)
(*      "genesis" negative control: d1Boot = roster within the genesis list*)
(*      "fix99"   negative control: small epochs keep T_act = 99           *)
(* WithExit: ALIVE-2 (signAlive only while the proven state is <= 14 d     *)
(* old) and the two exit clocks (EXITD) for "no freeze without exit".      *)
(***************************************************************************)
EXTENDS Integers
CONSTANTS EPOCH, MAXAGE, TLOCK, SunH, SunE, TMAX, NVals, Mode, WithExit, EXITD, ALIVE2
VARIABLES now, w, mk, gBoot, head, act0, wc, op, sunE, aliveAge, stall,
          bad, postAct, firstAct, rej, reopened, moved, approved, exitOK
vars == <<now, w, mk, gBoot, head, act0, wc, op, sunE, aliveAge, stall, bad, postAct, firstAct, rej, reopened, moved, approved, exitOK>>
Min(x, y) == IF x < y THEN x ELSE y
Tact(n) == IF Mode = "fix99" \/ n = 129 THEN 99 ELSE n - ((n - 1) \div 3)
Rec(k, n, b, s) == [k |-> k, n |-> n, boot |-> b, snap |-> s]
Aged(t)  == t - act0.snap > MAXAGE \/ (Mode # "postact" /\ act0.n < 129 /\ t >= sunE)
Compl(r, t, closed) == IF ~closed /\ r.boot = 1 /\ t < sunE THEN 7 <= r.n /\ r.n <= 128 ELSE r.n = 129
CanSign == Tact(act0.n) <= act0.n          \* the action threshold is reachable at all
\* what I-48 allows for an accepted record (against the ORIGINAL immutable sunset SunE)
I48(r, t, closed) == IF closed THEN r.n = 129 ELSE (r.n = 129 \/ (7 <= r.n /\ r.n <= 128 /\ r.boot = 1 /\ t < SunE))

Init == /\ now = 0 /\ w \in NVals \ {129} /\ w >= 7 /\ mk = FALSE /\ gBoot = 1
        /\ head = Rec(0, w, 1, 0) /\ act0 = head /\ wc = FALSE /\ op = 0 /\ sunE = SunE
        /\ aliveAge = 0 /\ stall = 0 /\ bad = FALSE /\ postAct = FALSE /\ firstAct = FALSE /\ rej = FALSE
        /\ reopened = FALSE /\ moved = FALSE /\ approved = FALSE /\ exitOK = FALSE

\* one day passes; at an epoch boundary NiuMeta commits (or not) the record of the new epoch
Tick == /\ now < TMAX /\ now' = now + 1
        /\ LET bd == (now + 1) % EPOCH = 0
               k  == (now + 1) \div EPOCH
           IN \E w2 \in (IF bd THEN NVals ELSE {w}) : \E mk2 \in (IF bd /\ Mode = "genesis" THEN BOOLEAN ELSE {mk}) :
              LET gb2 == IF ~bd THEN gBoot
                         ELSE IF Mode = "genesis" THEN (IF gBoot = 1 /\ ~mk2 THEN 1 ELSE 0)
                         ELSE (IF gBoot = 1 /\ w2 < 129 /\ now + 1 < SunH THEN 1 ELSE 0)
                  formed == bd /\ (IF Mode = "genesis" THEN 7 <= w2 /\ w2 <= 129
                                   ELSE (gb2 = 1 /\ 7 <= w2 /\ w2 <= 128) \/ w2 = 129)
                  h2 == IF formed THEN Rec(k, w2, gb2, now + 1) ELSE head
              IN /\ w' = w2 /\ mk' = mk2 /\ gBoot' = gb2 /\ head' = h2
                 \* an honest in-window roster (7..128, before both sunsets, CRV window open) must be acceptable
                 /\ rej' = (rej \/ (formed /\ w2 < 129 /\ ~wc /\ now + 1 < SunE /\ now + 1 < SunH /\ ~Compl(h2, now + 1, wc)))
        /\ aliveAge' = IF WithExit THEN Min(aliveAge + 1, EXITD + 1) ELSE 0
        /\ \E st \in (IF WithExit THEN (IF stall > 0 THEN {stall + 1} ELSE {0, 1}) ELSE {0}) : stall' = Min(st, ALIVE2 + EXITD + 1)
        /\ exitOK' = (WithExit /\ stall' >= EXITD /\ aliveAge' >= EXITD)
        /\ UNCHANGED <<act0, wc, op, sunE, bad, postAct, firstAct, reopened, moved, approved>>

Accept(r) == /\ act0' = r /\ wc' = (wc \/ r.boot = 0)
             /\ bad' = (bad \/ ~I48(r, now, wc) \/ (wc /\ r.n # 129))
Rotate == /\ ~Aged(now) /\ CanSign /\ head.k > act0.k /\ Compl(head, now, wc)
          /\ Accept(head)
          /\ postAct' = (postAct \/ (act0.n < 129 /\ now >= SunE))
          /\ UNCHANGED <<now, w, mk, gBoot, head, op, sunE, aliveAge, stall, firstAct, rej, reopened, moved, approved, exitOK>>
\* approve (any governance action) / signAlive by act[0]
Approve == /\ ~Aged(now) /\ CanSign /\ ~approved
           /\ approved' = TRUE
           /\ postAct' = (postAct \/ (act0.n < 129 /\ now >= SunE))
           /\ firstAct' = (firstAct \/ (act0.n < 129 /\ now >= Min(SunH, SunE)))
           /\ UNCHANGED <<now, w, mk, gBoot, head, act0, wc, op, sunE, aliveAge, stall, bad, rej, reopened, moved, exitOK>>
SignAlive == /\ WithExit /\ ~Aged(now) /\ CanSign /\ stall <= ALIVE2 /\ aliveAge > 0
             /\ aliveAge' = 0 /\ exitOK' = FALSE
             /\ postAct' = (postAct \/ (act0.n < 129 /\ now >= SunE))
             /\ UNCHANGED <<now, w, mk, gBoot, head, act0, wc, op, sunE, stall, bad, firstAct, rej, reopened, moved, approved>>
Propose == /\ Aged(now) /\ op = 0 /\ op' = now + TLOCK
           /\ UNCHANGED <<now, w, mk, gBoot, head, act0, wc, sunE, aliveAge, stall, bad, postAct, firstAct, rej, reopened, moved, approved, exitOK>>
Reanchor == /\ op # 0 /\ now >= op /\ head.k >= act0.k /\ head # act0 /\ now - head.snap <= MAXAGE /\ Compl(head, now, wc)
            /\ Accept(head) /\ op' = 0
            /\ UNCHANGED <<now, w, mk, gBoot, head, sunE, aliveAge, stall, postAct, firstAct, rej, reopened, moved, approved, exitOK>>
Extend == /\ Mode = "extend" /\ sunE = SunE /\ sunE' = sunE + EPOCH /\ moved' = TRUE
          /\ UNCHANGED <<now, w, mk, gBoot, head, act0, wc, op, aliveAge, stall, bad, postAct, firstAct, rej, reopened, approved, exitOK>>
Forget == /\ approved /\ approved' = FALSE      \* (the approve flag is only a witness; clear it so that approve can recur)
          /\ UNCHANGED <<now, w, mk, gBoot, head, act0, wc, op, sunE, aliveAge, stall, bad, postAct, firstAct, rej, reopened, moved, exitOK>>
Next == Tick \/ Rotate \/ Approve \/ SignAlive \/ Propose \/ Reanchor \/ Extend \/ Forget
Spec == Init /\ [][Next]_vars

TypeOK == wc \in BOOLEAN /\ gBoot \in {0, 1} /\ act0.n \in NVals /\ head.n \in NVals
\* I-48: accepted in-window records have 7 <= n <= 128, d1Boot = 1, now < BOOT_SUNSET_ETH; a d1Boot = 0 record closes the
\* window in the same call; after closing only 129; the window bit only goes 0 -> 1; the sunset never moves
InvD1Window == ~bad /\ ~moved /\ (wc => act0.n = 129) /\ (act0.boot = 0 => wc)
WindowLatch == [][wc => wc']_vars
\* from BOOT_SUNSET_ETH on a small act[0] cannot approve / signAlive / rotate
InvNoPostSunsetAct == ~postAct
\* ... and governance is unreachable until a 129-seat record is anchored
InvGovDead == (now >= SunE /\ act0.n < 129) => Aged(now)
\* CRV never rejects an honest in-window record before the sunsets (genesis control: stuck as soon as a market expert sits)
InvNoHonestReject == ~rej
\* small epochs can sign at all (fix99 control)
InvCanSign == CanSign
\* no freeze without exit: once the proven state has stalled ALIVE2 + EXITD days, enterExit's two clocks are both stale
InvNoFreeze == (WithExit /\ stall >= ALIVE2 + EXITD) => exitOK
\* PROBES (expected to fail; reported, not requirements of the text)
\* P-a "whichever branch comes first": no approve by a small act[0] from min(height sunset, BOOT_SUNSET_ETH) on
ProbeFirstBranch == ~firstAct
\* P-b reachability of governance by a small epoch before the sunset / of a 129 record after it
ProbeNoSmallApprove == ~(approved /\ act0.n < 129)
ProbeNo129AfterSunset == ~(now >= SunE /\ act0.n = 129 /\ approved)
\* P-c after one 129-seat epoch the guest bit is 0 for good: a later roster < 129 commits no record (before any sunset)
ProbeNoDropStuck == ~(gBoot = 0 /\ w < 129 /\ now < SunH /\ now < SunE /\ Aged(now) /\ now - head.snap > MAXAGE)
=============================================================================

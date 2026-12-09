------------------------------ MODULE CoreV8BA ------------------------------
(***************************************************************************)
(* ES-D11-CORE v7 4.6 items 8 - 16, 4.3.3 note 12: the balance-witness     *)
(* gate on the anchor registry of ONE shard, v7 form, COMPOSED with the    *)
(* open latch (k-of-m windows), the first-deposit precondition of          *)
(* enterExit and the per-checkpoint cap D4-10 (g) (appendix C.4 #25: the   *)
(* registry side of the synthesis; what is NOT in it: ForceQueue / D4-9    *)
(* (CoreV6LQ), stop / veto / rotation of the main model, a second shard,   *)
(* the quota arithmetic (CoreV7Quota)).  Successor of ../v6/CoreV6BA.tla:  *)
(* with D2Fence = 0, Repin = "off", ExitRule = "v6", KK = 0, CapG = FALSE, *)
(* KeysLost = FALSE, PoolFix = 0, AutoInst = FALSE, NoRelent = FALSE it    *)
(* has the same state graph (regression runs R7_B6_ttl, R7_B13_fences).    *)
(* New in v7:                                                              *)
(*   D2Fence   D4-10 (d2): tm(q) - t_anchor <= N + T_PEND + DAY, t_anchor  *)
(*             = max(header time of the previous matured checkpoint entry, *)
(*             tau* of the last effective re-pin); 0 = off (v6)            *)
(*   Repin     "on": proposeRepin / executeRepin inside the SAME registry  *)
(*             (item 13 (b)): 21 d time lock; pin = (c*, tau*, its set);   *)
(*             recomputed by the co-signers from committed data; installed *)
(*             only if c* is newer than the installed set's origin; the    *)
(*             queue stays; nothing matures by it.  "free": mutant, the    *)
(*             action body may carry any set digest.  "off".               *)
(*   AutoInst  mutant (C.3 #17): a change of the pool composition installs *)
(*             the newly derived set without any witnessed entry           *)
(*   PoolFix   with Lucky >= 99 (every derived set is blocked): from day   *)
(*             PoolFix on the derived sets are "ok" again (0 = never)      *)
(*   NoRelent  the blocking adversary never releases its signatures        *)
(*   KM / KK   open latch: KK of the last KM windows have a directly       *)
(*             witnessed, matured checkpoint (KK = 0: open from the start) *)
(*   ExitRule  "v7": a first deposit must exist (deposits need the open    *)
(*             latch and a matured state younger than N1) and both exit    *)
(*             clocks start at max(., firstDepositAt); "v6": no such rule  *)
(*   CapG      D4-10 (g): an entry whose new sealed outflow exceeds I is   *)
(*             skipped ("big" forged entries)                              *)
(*   KeysLost  section 6 row 3: >= T* witness keys are the adversary's     *)
(*             (real sets sign forged entries)                             *)
(* Everything else as in CoreV6BA (one step = one window = one day).       *)
(***************************************************************************)
EXTENDS Integers, Sequences, FiniteSets, TLC

CONSTANTS
    Mat, SetUpd, TTL, WinCap, AccFence, MatFence, TauBase, Strict, FenceAt, Forge, Lucky, TBud, TRun, HaltMax, WLag,
    Alive3BA, Swap, ExecLag, N1, RecMax, StallMax,
    RpPropMax, RpExecMax, UNBM,
    D2Fence, Repin, RpLag, AutoInst, PoolFix, NoRelent, KM, KK, ExitRule, CapG, KeysLost,
    RpAt        \* < 99: the re-pin is proposed exactly when the stall counter equals RpAt (once); 99: at any time

VARIABLES q, pv, hb, sTyp, sAge, sIns, aliveAge, exited, fg, lucky, tbud, trun, wl, out, lastOut, post, postMat,
          swapT, snap, swapped, stall, badPay, badSet, badUnbL, badUnbT, badUnbM, flip,
          ap, rpT, rpS, rpd, gW, open, fda, dc, badUnbA, badCap, autoRec, preExit
vars == <<q, pv, hb, sTyp, sAge, sIns, aliveAge, exited, fg, lucky, tbud, trun, wl, out, lastOut, post, postMat,
          swapT, snap, swapped, stall, badPay, badSet, badUnbL, badUnbT, badUnbM, flip,
          ap, rpT, rpS, rpd, gW, open, fda, dc, badUnbA, badCap, autoRec, preExit>>

N_EXIT    == 35
ALIVE_POL == 14
UNBOND    == 32
TL        == 21
HCAP      == 60
QMAX      == 56
Min(a, b) == IF a < b THEN a ELSE b
Max(a, b) == IF a > b THEN a ELSE b
Sat(a)    == Min(a + 1, HCAP)
NOSNAP    == [pv |-> 0, sAge |-> 0, sTyp |-> "ok", sIns |-> 0]
NORP      == [age |-> 0, typ |-> "ok"]
Ones      == [i \in 1..KM |-> 1]
Cnt(s)    == Cardinality({i \in 1..Len(s) : s[i] = 1})
LastM(s)  == IF Len(s) <= KM THEN s ELSE SubSeq(s, Len(s) - KM + 1, Len(s))

Init == /\ q = << >> /\ pv = 1 /\ hb = 1 /\ sTyp = (IF Lucky >= 99 THEN "blk" ELSE "ok") /\ sAge = 1 /\ sIns = 0 /\ aliveAge = 0 /\ exited = FALSE
        /\ fg = Forge /\ lucky = Lucky /\ tbud = TBud /\ trun = 0 /\ wl = WLag /\ out = 0 /\ lastOut = 0
        /\ post = 0 /\ postMat = TRUE /\ swapT = -1 /\ snap = NOSNAP /\ swapped = FALSE /\ stall = 0
        /\ badPay = FALSE /\ badSet = FALSE /\ badUnbL = FALSE /\ badUnbT = FALSE /\ badUnbM = FALSE /\ flip = FALSE
        /\ ap = HCAP /\ rpT = -1 /\ rpS = NORP /\ rpd = FALSE
        /\ gW = (IF KK = 0 THEN Ones ELSE [i \in 1..KM |-> 0]) /\ open = (KK = 0) /\ fda = -1 /\ dc = 0
        /\ badUnbA = FALSE /\ badCap = FALSE /\ autoRec = FALSE /\ preExit = FALSE

---------------------------------------------------------------------------
LastClaimed(qq, p) == IF qq = << >> THEN p ELSE qq[Len(qq)].hage
RECURSIVE LastTrue(_, _)
LastTrue(qq, p) == IF qq = << >> THEN p
                   ELSE IF ~qq[Len(qq)].fo THEN qq[Len(qq)].hage ELSE LastTrue(SubSeq(qq, 1, Len(qq) - 1), p)
\* the set that the newest TRUE accepted checkpoint brings out (what the co-signers recompute for a re-pin at c*)
RECURSIVE LastTrueNx(_, _)
LastTrueNx(qq, st) == IF qq = << >> THEN st
                      ELSE IF ~qq[Len(qq)].fo /\ qq[Len(qq)].ck THEN qq[Len(qq)].nx ELSE LastTrueNx(SubSeq(qq, 1, Len(qq) - 1), st)
PredReal(qq) == qq = << >> \/ ~qq[Len(qq)].fo \/ qq[Len(qq)].real

BaseOf(qq, p) == IF TauBase = "matured" THEN p ELSE LastClaimed(qq, p)

TrueE(qq, p, nxa, tbb) ==
    [acc |-> 0, hage |-> 0, bage |-> BaseOf(qq, p), tage |-> LastTrue(qq, p), mage |-> p, ck |-> TRUE, wit |-> FALSE,
     fo |-> FALSE, real |-> TRUE, nx |-> nxa, big |-> FALSE,
     tb |-> (tbb \/ (TauBase = "pv2" /\ ~PredReal(qq)))]
ForgedE(qq, p, isCk, isReal, running, isBig) ==
    [acc |-> 0, hage |-> IF isReal /\ ~running THEN LastTrue(qq, p) ELSE 0, bage |-> BaseOf(qq, p),
     tage |-> LastTrue(qq, p), mage |-> p, ck |-> isCk, wit |-> FALSE, fo |-> TRUE, real |-> isReal, nx |-> "adv",
     big |-> isBig, tb |-> FALSE]

SetValid(sa, si) == (TTL = 0 \/ sa <= TTL) /\ (WinCap = 0 \/ si <= WinCap)

\* ---- witness: every pending checkpoint the installed set can sign ----
Witness(qq, st, sa, si, relent, wnow) ==
    [i \in 1..Len(qq) |->
        LET e == qq[i] IN
        IF e.ck /\ ~e.wit /\ SetValid(sa, si)
           /\ CASE st = "adv" -> TRUE
                [] st = "ok"  -> IF e.fo THEN KeysLost ELSE (~e.tb /\ wnow)
                [] OTHER      -> IF e.fo THEN KeysLost ELSE (~e.tb /\ relent)
        THEN [e EXCEPT !.wit = TRUE] ELSE e]

\* ---- maturity ----
FenceOK(e) == MatFence = 0 \/ e.bage <= MatFence
Covered(qq, i) == \E j \in (i + 1)..Len(qq) : qq[j].wit
Ripe(qq, i) == /\ qq[i].acc >= 1 /\ FenceOK(qq[i]) /\ ~(CapG /\ qq[i].big)
               /\ CASE Mat = "direct" -> qq[i].ck /\ qq[i].wit
                    [] Mat = "cover"  -> (qq[i].ck /\ qq[i].wit) \/ Covered(qq, i)
                    [] OTHER          -> TRUE
\* D4-10 (d2): age of the anchor at tm(q)
AnchOK(r) == D2Fence = 0 \/ Min(r.pv, r.ap) <= D2Fence

RECURSIVE MatLoop(_, _, _)
MatLoop(qq, i, r) ==
    IF i > Len(qq) \/ r.blocked THEN r
    ELSE LET e == qq[i] IN
         IF Ripe(qq, i) /\ AnchOK(r)
         THEN LET inst == e.wit \/ SetUpd = "cover" IN
              MatLoop(qq, i + 1,
                      [k |-> i, pv |-> e.hage, hb |-> e.bage,
                       st |-> IF inst THEN e.nx ELSE r.st, sa |-> IF inst THEN e.hage ELSE r.sa,
                       si |-> IF inst THEN 0 ELSE r.si,
                       n |-> r.n + 1, mh |-> Min(r.mh, e.hage), bp |-> (r.bp \/ e.fo), bs |-> (r.bs \/ (inst /\ e.nx = "adv")),
                       ul |-> (r.ul \/ e.bage >= UNBOND), ut |-> (r.ut \/ e.tage >= UNBOND),
                       um |-> (r.um \/ r.pv >= UNBM), blocked |-> FALSE,
                       ap |-> r.ap, ua |-> (r.ua \/ Min(r.pv, r.ap) >= UNBOND), bc |-> (r.bc \/ e.big),
                       bits |-> r.bits \o r.pend \o <<1>>, pend |-> << >>, mxp |-> Max(r.mxp, r.pv)])
         ELSE MatLoop(qq, i + 1, [r EXCEPT !.blocked = Strict, !.pend = IF e.ck THEN Append(@, 0) ELSE @])

---------------------------------------------------------------------------
Fin(q3, r, halt, tbb, nxa, forged, wnow, prop, swapNow, snapNow, ap0, rprop, rexec, rpNew, dep, repinned, relent) ==
  LET
    q4 == [i \in 1..(Len(q3) - r.k) |-> q3[r.k + i]]
    witMiss == \E i \in 1..Len(q) : q[i].acc >= 1 /\ q[i].ck /\ ~q[i].wit
    signs == pv <= ALIVE_POL \/ (Alive3BA /\ witMiss)
    alive1 == IF signs THEN 0 ELSE aliveAge
    gW1   == IF open THEN gW ELSE LastM(gW \o r.bits)
    open1 == open \/ (r.n > 0 /\ Cnt(gW1) >= KK)
    depOK == ExitRule = "v7" /\ dep /\ fda < 0 /\ open1 /\ r.pv < N1
    fda1  == IF depOK THEN 0 ELSE fda
    exitNow == IF ExitRule = "v7" THEN fda1 >= 0 /\ Min(r.pv, fda1) >= N_EXIT /\ Min(alive1, fda1) >= N_EXIT
               ELSE r.pv >= N_EXIT /\ alive1 >= N_EXIT
    ended == out > 0 /\ ~halt
    counted == ExitRule = "v6" \/ fda1 >= 0
  IN
  IF exitNow
  THEN /\ exited' = TRUE /\ q' = << >> /\ pv' = 0 /\ hb' = 0 /\ sTyp' = "ok" /\ sAge' = 0 /\ sIns' = 0 /\ aliveAge' = 0
       /\ fg' = 0 /\ lucky' = 0 /\ tbud' = 0 /\ trun' = 0 /\ wl' = 0 /\ out' = 0 /\ lastOut' = 0 /\ post' = 0
       /\ postMat' = TRUE /\ swapT' = -1 /\ snap' = NOSNAP /\ swapped' = FALSE /\ stall' = 0
       /\ badPay' = (badPay \/ r.bp) /\ badSet' = (badSet \/ r.bs \/ (repinned /\ Repin = "free")) /\ badUnbL' = (badUnbL \/ r.ul)
       /\ badUnbT' = (badUnbT \/ r.ut) /\ badUnbM' = (badUnbM \/ r.um) /\ flip' = flip
       /\ ap' = HCAP /\ rpT' = -1 /\ rpS' = NORP /\ rpd' = FALSE /\ gW' = Ones /\ open' = TRUE /\ fda' = 0 /\ dc' = 0
       /\ badUnbA' = (badUnbA \/ r.ua) /\ badCap' = (badCap \/ r.bc) /\ autoRec' = autoRec
       /\ preExit' = (preExit \/ (IF ExitRule = "v7" THEN fda1 < N_EXIT ELSE ~open1))
  ELSE /\ (IF r.n > 0 /\ r.mh <= post /\ ~postMat /\ lastOut > TLCGet(1) THEN TLCSet(1, lastOut) /\ PrintT(<<"NEWREC", lastOut>>) ELSE TRUE)
       /\ (IF r.n > 0 /\ r.mxp > TLCGet(4) THEN TLCSet(4, r.mxp) /\ PrintT(<<"NEWANCH", r.mxp>>) ELSE TRUE)
       /\ exited' = FALSE
       /\ q' = [i \in 1..Len(q4) |-> [q4[i] EXCEPT !.acc = 1, !.hage = Sat(@), !.bage = Sat(@), !.tage = Sat(@), !.mage = Sat(@)]]
       /\ pv' = Sat(r.pv) /\ hb' = Sat(r.hb)
       /\ sTyp' = r.st /\ sAge' = Sat(r.sa) /\ sIns' = Sat(r.si)
       /\ aliveAge' = Min(alive1 + 1, N_EXIT)
       /\ fg' = fg - forged
       /\ lucky' = IF Lucky >= 99 \/ halt \/ nxa # "blk" THEN lucky ELSE lucky - 1
       /\ tbud' = IF tbb THEN tbud - 1 ELSE tbud
       /\ trun' = IF halt THEN trun ELSE IF tbb THEN trun + 1 ELSE 0
       /\ wl' = IF wnow THEN wl ELSE wl - 1
       /\ out' = IF halt THEN out + 1 ELSE 0
       /\ lastOut' = IF ended THEN out ELSE lastOut
       /\ post' = IF ended THEN 1 ELSE IF post > 0 THEN Min(post + 1, 9) ELSE 0
       /\ postMat' = IF halt THEN FALSE ELSE (postMat \/ (r.n > 0 /\ r.mh <= post))
       /\ swapT' = IF prop THEN TL + ExecLag ELSE IF swapNow THEN -1 ELSE IF swapT > 0 THEN swapT - 1 ELSE swapT
       /\ snap' = IF prop THEN snapNow
                  ELSE IF swapT >= 0 /\ ~swapNow
                  THEN [snap EXCEPT !.pv = Sat(@), !.sAge = Sat(@), !.sIns = Sat(@)] ELSE NOSNAP
       /\ swapped' = (swapped \/ swapNow)
       /\ stall' = IF r.n > 0 \/ ~counted THEN 0 ELSE Min(stall + 1, StallMax + 1)
       /\ badPay' = (badPay \/ r.bp) /\ badSet' = (badSet \/ r.bs \/ (repinned /\ Repin = "free")) /\ badUnbL' = (badUnbL \/ r.ul)
       /\ badUnbT' = (badUnbT \/ r.ut) /\ badUnbM' = (badUnbM \/ r.um)
       /\ flip' = (flip \/ (FenceAt = "call" /\ MatFence > 0 /\ r.hb > MatFence))
       \* ---- v7 ----
       /\ ap' = IF ap0 >= HCAP THEN HCAP ELSE Sat(ap0)
       /\ rpT' = IF rprop THEN TL + RpLag ELSE IF rexec THEN -1 ELSE IF rpT > 0 THEN rpT - 1 ELSE rpT
       /\ rpS' = IF rprop THEN rpNew ELSE IF rpT >= 0 /\ ~rexec THEN [rpS EXCEPT !.age = Sat(@)] ELSE NORP
       /\ rpd' = (rpd \/ repinned)
       /\ gW' = IF open1 THEN Ones ELSE gW1
       /\ open' = open1
       /\ fda' = IF fda1 >= 0 THEN Sat(fda1) ELSE -1
       /\ dc' = IF PoolFix > 0 THEN Min(dc + 1, PoolFix) ELSE 0
       /\ badUnbA' = (badUnbA \/ r.ua) /\ badCap' = (badCap \/ r.bc)
       \* something matures under persistent blocking without a release and without a re-pin (C.3 #17)
       /\ autoRec' = (autoRec \/ (r.n > 0 /\ Lucky >= 99 /\ NoRelent /\ ~rpd /\ ~repinned /\ ~relent /\ ~KeysLost))
       /\ preExit' = preExit

Step(halt, nxa, tbb, fk, freal, fbig, relent, wnow, prop, exec, rprop, rexec, dep) ==
  LET
    swapNow == exec
    pv0  == IF swapNow /\ Swap = "deploy" THEN snap.pv ELSE pv
    stS  == IF swapNow /\ Swap = "deploy" THEN snap.sTyp ELSE sTyp
    saS  == IF swapNow /\ Swap = "deploy" THEN snap.sAge ELSE sAge
    siS  == IF swapNow /\ Swap = "deploy" THEN snap.sIns ELSE sIns
    \* executeRepin: the pinned set is installed only if c* is newer than the origin of the installed set
    rinst == rexec /\ rpS.age < saS /\ pv0 <= RpExecMax
    stR  == IF rinst THEN (IF Repin = "free" THEN "adv" ELSE rpS.typ) ELSE stS
    saR  == IF rinst THEN rpS.age ELSE saS
    siR  == IF rinst THEN 0 ELSE siS
    ap0  == IF rinst THEN rpS.age ELSE ap
    \* mutant: a change of the pool composition installs the newly derived set
    auto == AutoInst /\ ~halt /\ nxa # stR
    st0  == IF auto THEN nxa ELSE stR
    sa0  == IF auto THEN 0 ELSE saR
    si0  == IF auto THEN 0 ELSE siR
    q0   == IF swapNow THEN << >> ELSE q
    accOK(qq) == AccFence = 0 \/ LastClaimed(qq, pv0) <= AccFence
    qF   == IF fk = "int" /\ accOK(q0) /\ Len(q0) < QMAX
            THEN Append(q0, ForgedE(q0, pv0, FALSE, freal, ~halt, fbig)) ELSE q0
    q1   == IF fk = "ck" /\ accOK(qF) /\ Len(qF) < QMAX THEN Append(qF, ForgedE(qF, pv0, TRUE, freal, ~halt, fbig))
            ELSE IF ~halt /\ fk # "ck" /\ accOK(qF) /\ Len(qF) < QMAX THEN Append(qF, TrueE(qF, pv0, nxa, tbb))
            ELSE qF
    forged == IF Len(q1) > Len(q0) /\ fk # "none" /\ (\E i \in (Len(q0) + 1)..Len(q1) : q1[i].fo) THEN 1 ELSE 0
    q2   == Witness(q1, st0, sa0, si0, relent, wnow)
    r    == MatLoop(q2, 1, [k |-> 0, pv |-> pv0, hb |-> hb, st |-> st0, sa |-> sa0, si |-> si0, n |-> 0, mh |-> HCAP,
                            bp |-> FALSE, bs |-> FALSE, ul |-> FALSE, ut |-> FALSE, um |-> FALSE, blocked |-> FALSE,
                            ap |-> ap0, ua |-> FALSE, bc |-> FALSE, bits |-> << >>, pend |-> << >>, mxp |-> 0])
    \* proposeRepin: c* = newest true accepted checkpoint (tau* = its header time), set = what it brings out
    rpNew == [age |-> Sat(LastTrue(q1, pv0)), typ |-> LastTrueNx(q1, st0)]
  IN Fin(q2, r, halt, tbb /\ ~halt /\ fk # "ck", nxa, forged, wnow, prop, swapNow,
         [pv |-> Sat(pv), sAge |-> Sat(sAge), sTyp |-> sTyp, sIns |-> Sat(sIns)],
         ap0, rprop, rexec, rpNew, dep, rinst, relent)

Next ==
    \/ exited /\ UNCHANGED vars
    \/ /\ ~exited
       /\ \E halt \in (IF HaltMax > 0 /\ lastOut = 0 /\ out < HaltMax THEN BOOLEAN ELSE {FALSE}) :
          \E nxa \in (IF Lucky >= 99 THEN (IF PoolFix > 0 /\ dc >= PoolFix THEN {"ok"} ELSE {"blk"})
                      ELSE IF lucky > 0 THEN {"ok", "blk"} ELSE {"ok"}) :
          \E tbb \in (IF tbud > 0 /\ trun < TRun THEN BOOLEAN ELSE {FALSE}) :
          \E fk \in (IF fg > 0 THEN {"none", "int", "ck"} ELSE {"none"}) :
          \E freal \in (IF fk # "none" THEN BOOLEAN ELSE {TRUE}) :
          \E fbig \in (IF fk # "none" /\ KeysLost THEN BOOLEAN ELSE {FALSE}) :
          \E relent \in (IF sTyp = "blk" /\ ~NoRelent THEN BOOLEAN ELSE {FALSE}) :
          \E wnow \in (IF wl > 0 THEN BOOLEAN ELSE {TRUE}) :
          \E prop \in (IF Swap # "off" /\ swapT = -1 /\ ~swapped THEN BOOLEAN ELSE {FALSE}) :
          \E exec \in (IF swapT >= 0 /\ swapT <= ExecLag THEN (IF swapT = 0 THEN {TRUE} ELSE BOOLEAN) ELSE {FALSE}) :
          \E rprop \in (IF Repin # "off" /\ rpT = -1 THEN (IF pv > RpPropMax THEN {FALSE} ELSE IF RpAt < 99 THEN {stall = RpAt /\ ~rpd} ELSE BOOLEAN) ELSE {FALSE}) :
          \E rexec \in (IF rpT >= 0 /\ rpT <= RpLag THEN (IF rpT = 0 THEN {TRUE} ELSE BOOLEAN) ELSE {FALSE}) :
          \E dep \in (IF ExitRule = "v7" /\ fda < 0 THEN BOOLEAN ELSE {FALSE}) :
             Step(halt, nxa, tbb, fk, freal, fbig, relent, wnow, prop, exec, rprop, rexec, dep)
Spec == Init /\ [][Next]_vars

---------------------------------------------------------------------------
TypeOK == /\ Len(q) <= QMAX /\ pv \in 0..HCAP /\ sAge \in 0..HCAP /\ aliveAge \in 0..N_EXIT
          /\ sTyp \in {"ok", "blk", "adv"} /\ stall \in 0..(StallMax + 1) /\ fda \in -1..HCAP
InvConsumeWitnessed == ~badPay
InvBASetsFromWitnessed == ~badSet /\ sTyp # "adv"
InvBAStall  == stall <= StallMax
InvNoExit   == ~exited
InvUnbondM  == ~badUnbM
InvUnbond   == ~badUnbL
InvUnbondT  == ~badUnbT
InvLatch    == ~flip
InvRecover  == ~(post >= 5 /\ ~postMat /\ lastOut <= RecMax /\ lastOut > 0)
InvInheritLive == ~(swapped /\ stall >= 4)
InvN1       == pv < N1
\* C.3 #16 (K-3): whenever something matures, the anchor (previous matured checkpoint or the last effective re-pin)
\* is younger than the unbonding period
InvAnchorAge == ~badUnbA
\* C.3 #17
InvNoAutoRecover == ~autoRec
\* C.3 #19 in the composed model: the exit is not entered before a first deposit is 35 days old
InvNoPreOpenExit == ~preExit
\* I-37 in the composed model: a first deposit exists only when the latch is open (a matured state < N1 old at that time)
InvNoOneWay == fda >= 0 => open
\* C.7 #34 in the composed model: no consumed entry adds more than I
InvBootPerCkpt == ~badCap
\* probes
ProbeNoOpen == ~open
ProbeNoDeposit == fda < 0
ProbeNoRepinMat == ~(rpd /\ stall = 0 /\ pv <= 2)
TrackPv     == IF pv > TLCGet(2) THEN TLCSet(2, pv) /\ PrintT(<<"NEWPV", pv>>) ELSE TRUE
TrackStall  == IF stall > TLCGet(3) THEN TLCSet(3, stall) /\ PrintT(<<"NEWSTALL", stall>>) ELSE TRUE
=============================================================================

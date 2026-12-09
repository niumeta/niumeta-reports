------------------------------ MODULE CoreV6BA ------------------------------
(***************************************************************************)
(* ES-D11-CORE v6 4.6 items 8 - 13 (D4-10 .. D4-16), 4.6.1, 4.6.2: the     *)
(* balance-witness gate (feature 248, v6 form) on the anchor registry of   *)
(* ONE shard, with the two exit clocks.  Written from scratch for round 4  *)
(* (../v5/CoreV5BA.tla modelled the v5 form: cover-maturity, three-window  *)
(* overstay).  BOUNDED / SMALL model: see README R4-6 for what it leaves   *)
(* out (no ForceQueue, no second shard, one-day steps).                    *)
(*                                                                         *)
(* One step = one balance window = one day = T_PEND.  A running chain      *)
(* produces one balance checkpoint a day; the advance ending at it is      *)
(* accepted the same day (acceptance fence N on the header time of the     *)
(* last ACCEPTED state, as the contract reads it).                         *)
(* q = accepted advances that have not matured, oldest first:              *)
(*   acc   days since accepted (0 / 1)                                     *)
(*   hage  now - header time of the segment end as stored by the registry  *)
(*   bage  now - tau_base as D4-10(d) reads it (constant TauBase)          *)
(*   tage  ghost: now - header time of the newest TRUE accepted state the  *)
(*         segment starts from                                             *)
(*   mage  ghost: now - header time of the state that was matured when the *)
(*         advance was accepted                                            *)
(*   ck    balance-checkpoint entry (FALSE: intermediate advance)          *)
(*   wit   directly witnessed by attestBalance                             *)
(*   fo    forged (state not on the true chain; needs both proof systems   *)
(*         broken)                                                         *)
(*   real  (forged only) its claimed (height, header time) is a real block *)
(*   nx    who controls the set this state brings out (baNextSets):        *)
(*         "ok" honest members reach T(n); "blk" the adversary holds       *)
(*         >= n - T(n) + 1 seats (< T(n)); "adv" a set made up by a forger *)
(*   tb    honest members cannot witness this checkpoint (transient, or    *)
(*         its PV-2 base is not a stamped block)                           *)
(* Installed set: sTyp, sAge = now - tau_origin, sIns = days installed.    *)
(* Only the installed set may witness (v6); it may witness every pending   *)
(* checkpoint (c > baHead.c) while now <= tau_origin + TTL.                *)
(* Inside a day: chain / acceptance -> forged advance -> registry swap ->  *)
(* witness -> maturity in order (v6: a non-ripe entry is skipped) ->       *)
(* alive co-signature, exit -> clocks.                                     *)
(***************************************************************************)
EXTENDS Integers, Sequences, TLC

CONSTANTS
    Mat,        \* "direct" v6 D4-10(a): only a directly witnessed checkpoint entry matures
                \* "cover"  v5: an entry also matures once a LATER checkpoint has been witnessed
                \* "none"   mutant: "witnessed" dropped from (a)
    SetUpd,     \* "direct" v6 D4-12(b): baSets only from a directly witnessed entry that matures
                \* "cover"  mutant: the baNextSets of a covered entry is installed too
    TTL,        \* BA_SET_TTL = 30 d; 0 = no expiry
    WinCap,     \* 0 = v6; k > 0 = v5 mutant "overstay by windows": the set witnesses for k days after its own only
    AccFence,   \* 28; 0 = off
    MatFence,   \* 30 = N + T_PEND + DAY; 0 = off
    TauBase,    \* "pv2"     v6: header time of the predecessor segment end, checked by the witnesses (PV-2)
                \* "matured" other reading: header time of the state that was matured at acceptance
                \* "claimed" mutant: the predecessor's public value, never witnessed
    Strict,     \* TRUE = mutant: maturity strictly in queue order (a non-ripe head blocks)
    FenceAt,    \* "latch" v6: D4-10(d) is evaluated once, at the entry's maturity time tm(q)
                \* "call"  mutant: evaluated at every read (now - tau_base)
    Forge,      \* forged advances the adversary may get accepted (both proof systems broken)
    Lucky,      \* checkpoints whose set may be "blk" (99 = every set is "blk": persistent blocking)
    TBud, TRun, \* transient un-witnessable checkpoints: total / longest run
    HaltMax,    \* one outage of the chain of at most HaltMax days
    WLag,       \* days by which the honest witness of one checkpoint may be late (total budget)
    Alive3BA,   \* mutant: "witness missing" is an ALIVE-3 reason
    Swap,       \* "off" | "live" (v6 inheritBA: values read at executeHot) | "deploy" (mutant: copied at proposal)
    ExecLag,    \* executeHot lands up to ExecLag days after the 21 d time lock (PENDING_EXPIRY = 30)
    N1,         \* deposit gate: 5 d
    RecMax,     \* InvRecover: an outage of <= RecMax days is recoverable
    StallMax

VARIABLES q, pv, hb, sTyp, sAge, sIns, aliveAge, exited, fg, lucky, tbud, trun, wl, out, lastOut, post, postMat,
          swapT, snap, swapped, stall, badPay, badSet, badUnbL, badUnbT, badUnbM, flip
vars == <<q, pv, hb, sTyp, sAge, sIns, aliveAge, exited, fg, lucky, tbud, trun, wl, out, lastOut, post, postMat,
          swapT, snap, swapped, stall, badPay, badSet, badUnbL, badUnbT, badUnbM, flip>>

N_EXIT    == 35
ALIVE_POL == 14
UNBOND    == 32
TL        == 21
HCAP      == 60
QMAX      == 56
Min(a, b) == IF a < b THEN a ELSE b
Sat(a)    == Min(a + 1, HCAP)
NOSNAP    == [pv |-> 0, sAge |-> 0, sTyp |-> "ok", sIns |-> 0]

Init == /\ q = << >> /\ pv = 1 /\ hb = 1 /\ sTyp = (IF Lucky >= 99 THEN "blk" ELSE "ok") /\ sAge = 1 /\ sIns = 0 /\ aliveAge = 0 /\ exited = FALSE
        /\ fg = Forge /\ lucky = Lucky /\ tbud = TBud /\ trun = 0 /\ wl = WLag /\ out = 0 /\ lastOut = 0
        /\ post = 0 /\ postMat = TRUE /\ swapT = -1 /\ snap = NOSNAP /\ swapped = FALSE /\ stall = 0
        /\ badPay = FALSE /\ badSet = FALSE /\ badUnbL = FALSE /\ badUnbT = FALSE /\ badUnbM = FALSE /\ flip = FALSE

---------------------------------------------------------------------------
\* header-time age of the last accepted state as the contract has it / of the newest true accepted state
LastClaimed(qq, p) == IF qq = << >> THEN p ELSE qq[Len(qq)].hage
RECURSIVE LastTrue(_, _)
LastTrue(qq, p) == IF qq = << >> THEN p
                   ELSE IF ~qq[Len(qq)].fo THEN qq[Len(qq)].hage ELSE LastTrue(SubSeq(qq, 1, Len(qq) - 1), p)
\* is the predecessor's end a real (stamped) block?
PredReal(qq) == qq = << >> \/ ~qq[Len(qq)].fo \/ qq[Len(qq)].real

BaseOf(qq, p) == IF TauBase = "matured" THEN p ELSE LastClaimed(qq, p)

TrueE(qq, p, nxa, tbb) ==
    [acc |-> 0, hage |-> 0, bage |-> BaseOf(qq, p), tage |-> LastTrue(qq, p), mage |-> p, ck |-> TRUE, wit |-> FALSE,
     fo |-> FALSE, real |-> TRUE, nx |-> nxa,
     \* PV-2 is checked by the witnesses against the stamped header of the base height: a base that is not a real
     \* block cannot be witnessed (reading "pv2"; the other readings do not put tau_base under the witness)
     tb |-> (tbb \/ (TauBase = "pv2" /\ ~PredReal(qq)))]
\* forged advance: fake state; claims a fresh header time; "real": its claimed end is a real block (only possible
\* with the claimed time = that block's time, i.e. fresh only while the chain runs)
ForgedE(qq, p, isCk, isReal, running) ==
    [acc |-> 0, hage |-> IF isReal /\ ~running THEN LastTrue(qq, p) ELSE 0, bage |-> BaseOf(qq, p),
     tage |-> LastTrue(qq, p), mage |-> p, ck |-> isCk, wit |-> FALSE, fo |-> TRUE, real |-> isReal, nx |-> "adv", tb |-> FALSE]

SetValid(sa, si) == (TTL = 0 \/ sa <= TTL) /\ (WinCap = 0 \/ si <= WinCap)

\* ---- witness: every pending checkpoint the installed set can sign ----
Witness(qq, st, sa, si, relent, wnow) ==
    [i \in 1..Len(qq) |->
        LET e == qq[i] IN
        IF e.ck /\ ~e.wit /\ SetValid(sa, si)
           /\ CASE st = "adv" -> TRUE
                [] st = "ok"  -> ~e.fo /\ ~e.tb /\ wnow
                [] OTHER      -> ~e.fo /\ ~e.tb /\ relent
        THEN [e EXCEPT !.wit = TRUE] ELSE e]

\* ---- maturity ----
FenceOK(e) == MatFence = 0 \/ e.bage <= MatFence
Covered(qq, i) == \E j \in (i + 1)..Len(qq) : qq[j].wit
Ripe(qq, i) == /\ qq[i].acc >= 1 /\ FenceOK(qq[i])
               /\ CASE Mat = "direct" -> qq[i].ck /\ qq[i].wit
                    [] Mat = "cover"  -> (qq[i].ck /\ qq[i].wit) \/ Covered(qq, i)
                    [] OTHER          -> TRUE                       \* "none": v4 maturity (T_PEND only)

\* r = [k (index of the last matured entry), pv, hb, st, sa, si, n, mh (youngest matured), bp, bs, ul, ut, um, blocked]
RECURSIVE MatLoop(_, _, _)
MatLoop(qq, i, r) ==
    IF i > Len(qq) \/ r.blocked THEN r
    ELSE LET e == qq[i] IN
         IF Ripe(qq, i)
         THEN LET inst == e.wit \/ SetUpd = "cover" IN
              MatLoop(qq, i + 1,
                      [k |-> i, pv |-> e.hage, hb |-> e.bage,
                       st |-> IF inst THEN e.nx ELSE r.st, sa |-> IF inst THEN e.hage ELSE r.sa,
                       si |-> IF inst THEN 0 ELSE r.si,
                       n |-> r.n + 1, mh |-> Min(r.mh, e.hage), bp |-> (r.bp \/ e.fo), bs |-> (r.bs \/ (inst /\ e.nx = "adv")),
                       ul |-> (r.ul \/ e.bage >= UNBOND), ut |-> (r.ut \/ e.tage >= UNBOND),
                       um |-> (r.um \/ r.pv >= UNBOND), blocked |-> FALSE])
         ELSE MatLoop(qq, i + 1, [r EXCEPT !.blocked = Strict])

---------------------------------------------------------------------------
Fin(q3, r, halt, tbb, nxa, forged, wnow, prop, swapNow, snapNow) ==
  LET
    \* entries behind the newest matured one are dead (c <= baHead.c); a witnessed entry that is fenced off is dead
    q4 == [i \in 1..(Len(q3) - r.k) |-> q3[r.k + i]]
    witMiss == \E i \in 1..Len(q) : q[i].acc >= 1 /\ q[i].ck /\ ~q[i].wit
    signs == pv <= ALIVE_POL \/ (Alive3BA /\ witMiss)
    alive1 == IF signs THEN 0 ELSE aliveAge
    exitNow == r.pv >= N_EXIT /\ alive1 >= N_EXIT
    ended == out > 0 /\ ~halt
  IN
  IF exitNow
  THEN /\ exited' = TRUE /\ q' = << >> /\ pv' = 0 /\ hb' = 0 /\ sTyp' = "ok" /\ sAge' = 0 /\ sIns' = 0 /\ aliveAge' = 0
       /\ fg' = 0 /\ lucky' = 0 /\ tbud' = 0 /\ trun' = 0 /\ wl' = 0 /\ out' = 0 /\ lastOut' = 0 /\ post' = 0
       /\ postMat' = TRUE /\ swapT' = -1 /\ snap' = NOSNAP /\ swapped' = FALSE /\ stall' = 0
       /\ badPay' = (badPay \/ r.bp) /\ badSet' = (badSet \/ r.bs) /\ badUnbL' = (badUnbL \/ r.ul)
       /\ badUnbT' = (badUnbT \/ r.ut) /\ badUnbM' = (badUnbM \/ r.um) /\ flip' = flip
  ELSE /\ (IF r.n > 0 /\ r.mh <= post /\ ~postMat /\ lastOut > TLCGet(1) THEN TLCSet(1, lastOut) /\ PrintT(<<"NEWREC", lastOut>>) ELSE TRUE)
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
       \* recovery = an advance accepted AFTER the outage matures (its header is younger than the outage's end)
       /\ postMat' = IF halt THEN FALSE ELSE (postMat \/ (r.n > 0 /\ r.mh <= post))
       /\ swapT' = IF prop THEN TL + ExecLag ELSE IF swapNow THEN -1 ELSE IF swapT > 0 THEN swapT - 1 ELSE swapT
       /\ snap' = IF prop THEN snapNow
                  ELSE IF swapT >= 0 /\ ~swapNow
                  THEN [snap EXCEPT !.pv = Sat(@), !.sAge = Sat(@), !.sIns = Sat(@)] ELSE NOSNAP
       /\ swapped' = (swapped \/ swapNow)
       /\ stall' = IF r.n > 0 THEN 0 ELSE Min(stall + 1, StallMax + 1)
       /\ badPay' = (badPay \/ r.bp) /\ badSet' = (badSet \/ r.bs) /\ badUnbL' = (badUnbL \/ r.ul)
       /\ badUnbT' = (badUnbT \/ r.ut) /\ badUnbM' = (badUnbM \/ r.um)
       \* mutant FenceAt = "call": the consumed head stops being "matured" when time passes its fence
       /\ flip' = (flip \/ (FenceAt = "call" /\ MatFence > 0 /\ r.hb > MatFence))

Step(halt, nxa, tbb, fk, freal, relent, wnow, prop, exec) ==
  LET
    \* registry swap (all-domain authorisation + 21 d): the new instance has no pending advances; they are
    \* submitted again (acceptance fence against the inherited matured state) and wait T_PEND again
    swapNow == exec
    pv0  == IF swapNow /\ Swap = "deploy" THEN snap.pv ELSE pv
    st0  == IF swapNow /\ Swap = "deploy" THEN snap.sTyp ELSE sTyp
    sa0  == IF swapNow /\ Swap = "deploy" THEN snap.sAge ELSE sAge
    si0  == IF swapNow /\ Swap = "deploy" THEN snap.sIns ELSE sIns
    q0   == IF swapNow THEN << >> ELSE q
    accOK(qq) == AccFence = 0 \/ LastClaimed(qq, pv0) <= AccFence
    qF   == IF fk = "int" /\ accOK(q0) /\ Len(q0) < QMAX
            THEN Append(q0, ForgedE(q0, pv0, FALSE, freal, ~halt)) ELSE q0
    q1   == IF fk = "ck" /\ accOK(qF) /\ Len(qF) < QMAX THEN Append(qF, ForgedE(qF, pv0, TRUE, freal, ~halt))
            ELSE IF ~halt /\ fk # "ck" /\ accOK(qF) /\ Len(qF) < QMAX THEN Append(qF, TrueE(qF, pv0, nxa, tbb))
            ELSE qF
    forged == IF Len(q1) > Len(q0) /\ fk # "none" /\ (\E i \in (Len(q0) + 1)..Len(q1) : q1[i].fo) THEN 1 ELSE 0
    q2   == Witness(q1, st0, sa0, si0, relent, wnow)
    r    == MatLoop(q2, 1, [k |-> 0, pv |-> pv0, hb |-> hb, st |-> st0, sa |-> sa0, si |-> si0, n |-> 0, mh |-> HCAP,
                            bp |-> FALSE, bs |-> FALSE, ul |-> FALSE, ut |-> FALSE, um |-> FALSE, blocked |-> FALSE])
  IN Fin(q2, r, halt, tbb /\ ~halt /\ fk # "ck", nxa, forged, wnow, prop, swapNow,
         [pv |-> Sat(pv), sAge |-> Sat(sAge), sTyp |-> sTyp, sIns |-> Sat(sIns)])

Next ==
    \/ exited /\ UNCHANGED vars
    \/ /\ ~exited
       /\ \E halt \in (IF HaltMax > 0 /\ lastOut = 0 /\ out < HaltMax THEN BOOLEAN ELSE {FALSE}) :
          \* Lucky >= 99: the pool composition stays in the blocking region (every set is "blk")
          \E nxa \in (IF Lucky >= 99 THEN {"blk"} ELSE IF lucky > 0 THEN {"ok", "blk"} ELSE {"ok"}) :
          \E tbb \in (IF tbud > 0 /\ trun < TRun THEN BOOLEAN ELSE {FALSE}) :
          \E fk \in (IF fg > 0 THEN {"none", "int", "ck"} ELSE {"none"}) :
          \E freal \in (IF fk # "none" THEN BOOLEAN ELSE {TRUE}) :
          \E relent \in (IF sTyp = "blk" THEN BOOLEAN ELSE {FALSE}) :
          \E wnow \in (IF wl > 0 THEN BOOLEAN ELSE {TRUE}) :
          \E prop \in (IF Swap # "off" /\ swapT = -1 /\ ~swapped THEN BOOLEAN ELSE {FALSE}) :
          \E exec \in (IF swapT >= 0 /\ swapT <= ExecLag THEN (IF swapT = 0 THEN {TRUE} ELSE BOOLEAN) ELSE {FALSE}) :
             Step(halt, nxa, tbb, fk, freal, relent, wnow, prop, exec)
Spec == Init /\ [][Next]_vars

---------------------------------------------------------------------------
TypeOK == /\ Len(q) <= QMAX /\ pv \in 0..HCAP /\ sAge \in 0..HCAP /\ aliveAge \in 0..N_EXIT
          /\ sTyp \in {"ok", "blk", "adv"} /\ stall \in 0..(StallMax + 1)
\* C.3 #1 / #4  every consumed (matured) entry is a true-chain state (the adversary holds < T(n) of every real set)
InvConsumeWitnessed == ~badPay
\* C.3 #3  no witness set made up by a forger is ever installed
InvBASetsFromWitnessed == ~badSet /\ sTyp # "adv"
\* C.3 #5  no "frozen without exit": the shard is never stalled longer than StallMax (exit by the two clocks)
InvBAStall  == stall <= StallMax
InvNoExit   == ~exited
\* C.3 #6  the anchor (latest matured state) is younger than the unbonding period whenever something matures
InvUnbondM  == ~badUnbM
\* C.3 #21 / #22  InvUnbond as written: nothing matures with tau_base (as D4-10(d) reads it) >= 32 d old ...
InvUnbond   == ~badUnbL
\* ... and the same with the TRUE header time of the base the segment started from
InvUnbondT  == ~badUnbT
\* C.3 #21  tm(q) latched: a consumed entry never stops being matured
InvLatch    == ~flip
\* C.3 #13 / #14 / #21  an outage of <= RecMax days is recoverable: something matures within 4 days after it
InvRecover  == ~(post >= 5 /\ ~postMat /\ lastOut <= RecMax /\ lastOut > 0)
\* C.3 #14  after a registry swap the shard keeps maturing
InvInheritLive == ~(swapped /\ stall >= 4)
\* C.3 #18  deposits are not closed by age (latestMatured at its daily peak)
InvN1       == pv < N1
TrackPv     == IF pv > TLCGet(2) THEN TLCSet(2, pv) /\ PrintT(<<"NEWPV", pv>>) ELSE TRUE
TrackStall  == IF stall > TLCGet(3) THEN TLCSet(3, stall) /\ PrintT(<<"NEWSTALL", stall>>) ELSE TRUE
=============================================================================

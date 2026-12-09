------------------------------ MODULE CoreV5BA ------------------------------
(***************************************************************************)
(* ES-D11-CORE v5 4.6 items 8-12 (D4-10 .. D4-14), 4.6.1, 4.6.2: the       *)
(* balance-witness gate (feature 248) on the anchor registry, together     *)
(* with the two exit clocks (ALIVE-2, N_EXIT) and the per-shard exit.      *)
(*                                                                         *)
(* One step = one balance window = one day (BAL_WINDOW_BLOCKS = 14 400 at  *)
(* 6 s; T_PEND = 24 h = one step).  A shard that is not halted produces    *)
(* one balance checkpoint a day; the advance ending at it is accepted the  *)
(* same day (D4-11: segments are cut at every checkpoint).                 *)
(*                                                                         *)
(* Queue q[s] = accepted, not yet matured advances, oldest first.          *)
(*   acc   days since accepted (0 / 1; T_PEND)                             *)
(*   hage  now - header time of the segment end                            *)
(*   bage  now - tauBase (header time of the base state = the previously   *)
(*         accepted state; README: reading "base = predecessor in queue")  *)
(*   cv    baHead[s].c >= this checkpoint (covered by a witness)           *)
(*   tb    this checkpoint cannot be witnessed by honest members           *)
(*         (transient, checkpoint-specific: data not available, replay     *)
(*         mismatch ...; "one window blocked")                             *)
(*   nx    control of the witness sets that this state brings out          *)
(*         (baNextSets): "ok" honest members reach T(n); "blk" the         *)
(*         adversary holds > n - T(n) seats of EVERY set of that window    *)
(*         (structural: lasts as long as that set is the installed one);   *)
(*         "adv" a set made up by a forger; "none" no set formed           *)
(*   xin   the segment credits an inflow from the other shard that the     *)
(*         other shard's matured state does not cover yet                  *)
(* Installed set sset[s] = <<a1 .. a4>>: who controls the set that may     *)
(* witness queue position 1 .. 4.  By D4-12 the installed window is always *)
(* window(latest matured) + 1 = the window of the queue head, so "overstay *)
(* <= 3 windows" = queue positions 1 .. 1 + Overstay.  v5 text: the SAME   *)
(* set overstays (a1 = .. = a4).  FreshOver (exploratory, see R3-4.8): every    *)
(* witnessed state brings out the sets of the next four windows, drawn     *)
(* independently, and position k is witnessed by the k-th of them.         *)
(*                                                                         *)
(* Order inside a day: chain / acceptance (fence N on the base) -> forged  *)
(* advance -> registry swap -> [mature -> witness] x 3 -> mature ->        *)
(* observe, alive co-signature, exits -> clocks.                           *)
(***************************************************************************)
EXTENDS Integers, Sequences, FiniteSets, TLC

CONSTANTS
    Shards,
    S1,         \* the shard on which everything adversarial / unlucky happens
    GateC,      \* D4-10(c)  (FALSE = v4 maturity: T_PEND only)
    Fence,      \* D4-10(d): N + T_PEND + 1 d = 30; 0 = no maturity fence
    AccFence,   \* D3 v7 5.6 item 1: an advance whose base is older than N = 28 d is rejected; 0 = off
    Overstay,   \* BA_OVERSTAY_WINDOWS = 3; 0 = no overstay; 40 = unbounded
    FreshOver,
    SetSrc,     \* "matured" (D4-12) | "accepted" (mutant: baSets follows the newest accepted advance)
    PerWindow,  \* mutant: a witness covers only its own checkpoint and is given in its own window only
    Alive3BA,   \* mutant: "witness missing" is an ALIVE-3 reason (not capped)
    N1,         \* deposit gate (5; v4: 3)
    Strict,     \* TRUE: maturity strictly in queue order; FALSE: a fenced-off entry is skipped
    Swap,       \* "off" | "inherit" | "fresh" | "none": registry replacement (21 d) and what the new one starts with
    SwapFrom,   \* the replacement may be queued only when some checkpoint has been un-witnessed for >= SwapFrom days
    XsMode,     \* "off" | "accepted" | "matured" | "amount" | "sync"
    PinMode,    \* "matured" | "accepted": state pinned by an exit
    Lucky,      \* number of structurally blocked draws the adversary may get on S1 ("blk")
    TBud, TRun, \* transient blocked checkpoints on S1: total / longest run
    HaltMax,    \* one outage of the chain of S1 of at most HaltMax days
    Forge,      \* a forger (both proof systems broken) may enqueue one forged advance on S1
    PoolDrop,   \* "off" | "noform" | "degraded": from day DropDay on the pool of S1 is below the opening floor
    DropDay,
    StallMax, PvMax

VARIABLES
    q, sset, pv, dead,
    fg,         \* forged advance on S1: 0 none, 1 accepted today, 2 pending >= T_PEND, 3 matured
    fgcv,       \* a witness covers the forged advance
    trans,      \* per shard: transition regime of a registry that did not inherit (D4-10 "(c) does not apply")
    swapT,      \* -1 none; else days until the queued registry replacement executes
    swapped,
    liveAge, aliveAge, wq, phase,
    shAl, wqS, shEx,
    stall, out, outDone, lucky, tbud, trun, day,
    exited, badForge, badPin, badUnb

vars == <<q, sset, pv, dead, fg, fgcv, trans, swapT, swapped, liveAge, aliveAge, wq, phase, shAl, wqS, shEx,
          stall, out, outDone, lucky, tbud, trun, day, exited, badForge, badPin, badUnb>>

N_EXIT     == 35
ALIVE_POL  == 14
SHARD_EXIT == 35
TL         == 21
UNBOND     == 32
HCAP       == 40
QMAX       == 34
DAYCAP     == 12
Min(a, b) == IF a < b THEN a ELSE b
Max(a, b) == IF a > b THEN a ELSE b
MaxSet(S) == CHOOSE x \in S : \A y \in S : x >= y
MinSet(S) == CHOOSE x \in S : \A y \in S : x <= y
Force(f)  == IF f = f THEN f ELSE f
Other(s)  == CHOOSE t \in Shards : t # s
OK4       == <<"ok", "ok", "ok", "ok">>
All4(a)   == <<a, a, a, a>>
\* installed set by queue position; positions beyond the overstay bound cannot be witnessed
Inst(nx)  == [k \in 1..4 |-> IF k <= 1 + Overstay THEN nx[k] ELSE "none"]
Shift(ss) == <<ss[2], ss[3], ss[4], IF Overstay > 3 THEN ss[4] ELSE "none">>

Init ==
    /\ q = [s \in Shards |-> << >>]
    /\ sset = [s \in Shards |-> Inst(OK4)]
    /\ pv = [s \in Shards |-> 1]
    /\ dead = [s \in Shards |-> FALSE]
    /\ fg = 0 /\ fgcv = FALSE /\ trans = [s \in Shards |-> FALSE] /\ swapT = -1 /\ swapped = FALSE
    /\ liveAge = 1 /\ aliveAge = 0 /\ wq = FALSE /\ phase = 0
    /\ shAl = [s \in Shards |-> 0] /\ wqS = [s \in Shards |-> FALSE] /\ shEx = [s \in Shards |-> FALSE]
    /\ stall = [s \in Shards |-> 0] /\ out = 0 /\ outDone = FALSE
    /\ lucky = Lucky /\ tbud = TBud /\ trun = 0 /\ day = 0
    /\ exited = FALSE /\ badForge = FALSE /\ badPin = FALSE /\ badUnb = FALSE

---------------------------------------------------------------------------
\* ---- maturity: D4-10 for the head of the queue.  pvo = header age of the other shard's matured state ----
XsOK(e, pvo) == CASE XsMode = "matured" -> (e.xin => pvo <= e.hage)
                  [] XsMode = "sync"    -> pvo <= e.hage
                  [] OTHER              -> TRUE
Ripe(e, tr, pvo) == /\ e.acc >= 1
                    /\ (GateC /\ ~tr => e.cv)
                    /\ (Fence = 0 \/ e.bage <= Fence)
                    /\ XsOK(e, pvo)
FencedOff(e) == Fence > 0 /\ e.bage > Fence

\* registry side of one shard: [q, ss, pv, tr, n (matured today), ub (ghost InvUnbond)]
RECURSIVE Mature(_, _)
Mature(r, pvo) ==
    IF r.q = << >> THEN r
    ELSE LET e == Head(r.q) IN
         IF Ripe(e, r.tr, pvo)
         THEN Mature([q |-> Tail(r.q),
                      \* D4-12: baSets := (window(c) + 1, baNextSets) when the advance matures; if no set was
                      \* formed for the next window the installed one overstays (positions shift by one)
                      ss |-> IF SetSrc # "matured" THEN r.ss
                             ELSE IF e.nx[1] = "none" THEN Shift(r.ss) ELSE Inst(e.nx),
                      pv |-> e.hage, tr |-> FALSE,
                      n |-> r.n + 1, ub |-> (r.ub \/ e.bage >= UNBOND)], pvo)
         ELSE IF FencedOff(e) /\ ~Strict
         THEN Mature([r EXCEPT !.q = Tail(r.q)], pvo)
         ELSE r

\* ---- witness: positions 1 .. 4 (1 .. Len when the overstay is unbounded); honest members sign every
\*      eligible checkpoint (the newest one is what matters); a "blk" set signs only if the adversary
\*      relents; a witness covers everything before it (D4-10(c): baHead[s].c >= x) ----
Lim(r) == IF Overstay > 3 THEN Len(r.q) ELSE Min(Len(r.q), 4)
WitSet(r, relent) ==
    {i \in 1..Lim(r) : /\ ~r.q[i].cv
                       /\ LET a == r.ss[Min(i, 4)] IN
                          \/ (a = "ok" /\ ~r.q[i].tb)
                          \/ (a = "blk" /\ relent)}
Witness(r, relent) ==
    IF PerWindow
    THEN [r EXCEPT !.q = [i \in 1..Len(r.q) |-> IF r.q[i].acc = 0 /\ ~r.q[i].tb
                                                THEN [r.q[i] EXCEPT !.cv = TRUE] ELSE r.q[i]]]
    ELSE LET W == WitSet(r, relent) IN
         IF W = {} THEN r
         ELSE LET m == MaxSet(W) IN
              [r EXCEPT !.q = [i \in 1..Len(r.q) |-> IF i <= m THEN [r.q[i] EXCEPT !.cv = TRUE] ELSE r.q[i]]]

Round(r, relent, pvo) == Mature(Witness(r, relent), pvo)
Reg(r0, relent, pvo) == Round(Round(Round(Mature(r0, pvo), relent, pvo), relent, pvo), relent, pvo)

---------------------------------------------------------------------------
LiveSh == {s \in Shards : ~shEx[s]}
BaseAge(s) == IF q[s] = << >> THEN pv[s] ELSE q[s][Len(q[s])].hage
AccOK(s) == AccFence = 0 \/ BaseAge(s) <= AccFence
Dropped == PoolDrop # "off" /\ day >= DropDay

\* what the sets brought out by today's checkpoint of S1 may be
NxChoices ==
    IF Dropped THEN (IF PoolDrop = "noform" THEN {All4("none")} ELSE {OK4, All4("blk")})
    ELSE IF lucky > 0
    THEN (IF FreshOver THEN {<<a, b, c, d>> : a \in {"ok", "blk"}, b \in {"ok", "blk"}, c \in {"ok", "blk"}, d \in {"ok", "blk"}}
          ELSE {OK4, All4("blk")})
    ELSE {OK4}
LuckyCost(nxa) == IF Dropped THEN 0
                  ELSE IF FreshOver THEN Cardinality({i \in 1..4 : nxa[i] = "blk"})
                  ELSE (IF nxa[1] = "blk" THEN 1 ELSE 0)

\* keepers and clocks, given today's registry state RR of every shard
Fin(RR, prodS, halt, tbb, nxa, forge, prop, swapNow, tr2, fg1) ==
  LET
    fgcv1 == fgcv \/ (fg1 \in {1, 2} /\ RR[S1].ss[1] = "adv")
             \/ (forge /\ SetSrc = "accepted")           \* the forger's own set is installed and signs at once
    fgRipe == fg = 2 /\ (~GateC \/ trans[S1] \/ tr2 \/ fgcv1)
    ptMin == MinSet({RR[s].pv : s \in LiveSh})
    liveO == Min(liveAge, ptMin)
    witMiss(s) == \E i \in 1..Len(q[s]) : q[s][i].acc >= 1 /\ ~q[s][i].cv
    signs(s) == \/ (liveAge <= ALIVE_POL /\ pv[s] <= ALIVE_POL)
                \/ (Alive3BA /\ witMiss(s))
    both == {s \in LiveSh : signs(s)}
    wq1 == (IF phase = 0 THEN FALSE ELSE wq) \/ (2 * Cardinality(both) > Cardinality(LiveSh))
    alive1 == IF wq1 THEN 0 ELSE aliveAge
    wqS1 == [s \in Shards |-> ~shEx[s] /\ ((phase # 0 /\ wqS[s]) \/ s \in both)]
    shAl1 == [s \in Shards |-> IF wqS1[s] THEN 0 ELSE shAl[s]]
    exitNow == liveO >= N_EXIT /\ alive1 >= N_EXIT
    exS0 == IF Cardinality(LiveSh) >= 2 THEN {s \in LiveSh : RR[s].pv >= SHARD_EXIT /\ shAl1[s] >= SHARD_EXIT} ELSE {}
    exS == IF exS0 = LiveSh THEN exS0 \ {S1} ELSE exS0
    \* a head that can never mature any more (fenced off, strict order): nothing behind it matures either
    deadN(s) == dead[s] \/ (RR[s].q # << >> /\ FencedOff(Head(RR[s].q)) /\ Strict)
    gone(s) == s \in exS \/ shEx[s]
  IN
  IF exitNow
  THEN /\ exited' = TRUE
       /\ badPin' = (badPin \/ (PinMode = "accepted" /\ fg1 \in {1, 2}))
       /\ badForge' = (badForge \/ fgRipe) /\ badUnb' = badUnb
       /\ q' = [s \in Shards |-> << >>] /\ sset' = [s \in Shards |-> Inst(OK4)] /\ pv' = [s \in Shards |-> 0]
       /\ dead' = [s \in Shards |-> FALSE] /\ fg' = 0 /\ fgcv' = FALSE /\ trans' = [s \in Shards |-> FALSE]
       /\ swapT' = -1 /\ swapped' = FALSE
       /\ liveAge' = 0 /\ aliveAge' = 0 /\ wq' = FALSE /\ phase' = 0
       /\ shAl' = [s \in Shards |-> 0] /\ wqS' = [s \in Shards |-> FALSE] /\ shEx' = [s \in Shards |-> FALSE]
       /\ stall' = [s \in Shards |-> 0] /\ out' = 0 /\ outDone' = FALSE /\ lucky' = 0 /\ tbud' = 0 /\ trun' = 0
       /\ day' = day
  ELSE /\ exited' = FALSE
       /\ badPin' = (badPin \/ (PinMode = "accepted" /\ S1 \in exS /\ fg1 \in {1, 2}))
       /\ badForge' = (badForge \/ fgRipe)
       /\ badUnb' = (badUnb \/ \E s \in Shards : RR[s].ub)
       /\ q' = [s \in Shards |-> IF gone(s) \/ deadN(s) THEN << >>
                                 ELSE [i \in 1..Len(RR[s].q) |->
                                        [RR[s].q[i] EXCEPT !.acc = 1, !.hage = Min(@ + 1, HCAP), !.bage = Min(@ + 1, HCAP)]]]
       /\ sset' = [s \in Shards |-> RR[s].ss]
       /\ pv' = [s \in Shards |-> IF gone(s) THEN 0 ELSE Min(RR[s].pv + 1, HCAP)]
       /\ dead' = [s \in Shards |-> ~gone(s) /\ deadN(s)]
       /\ fg' = IF gone(S1) THEN 0 ELSE IF fgRipe THEN 3 ELSE IF fg1 = 1 THEN 2 ELSE fg1
       /\ fgcv' = (~gone(S1) /\ fgcv1)
       /\ trans' = [s \in Shards |-> RR[s].tr]
       /\ swapT' = IF prop THEN TL ELSE IF swapT > 0 THEN swapT - 1 ELSE -1
       /\ swapped' = (swapped \/ swapNow)
       /\ liveAge' = Min(liveO + 1, N_EXIT)
       /\ aliveAge' = Min(alive1 + 1, N_EXIT)
       /\ wq' = wq1 /\ phase' = (phase + 1) % 7
       /\ shAl' = [s \in Shards |-> IF gone(s) THEN 0 ELSE Min(shAl1[s] + 1, SHARD_EXIT)]
       /\ wqS' = [s \in Shards |-> wqS1[s] /\ s \notin exS]
       /\ shEx' = [s \in Shards |-> gone(s)]
       /\ stall' = [s \in Shards |-> IF gone(s) \/ RR[s].n > 0 THEN 0 ELSE Min(stall[s] + 1, StallMax + 1)]
       /\ out' = IF halt THEN out + 1 ELSE 0
       /\ outDone' = (outDone \/ (out > 0 /\ ~halt))
       /\ lucky' = lucky - (IF S1 \in prodS THEN LuckyCost(nxa) ELSE 0)
       /\ tbud' = tbud - (IF S1 \in prodS /\ tbb THEN 1 ELSE 0)
       /\ trun' = IF S1 \in prodS THEN (IF tbb THEN trun + 1 ELSE 0) ELSE trun
       /\ day' = Min(day + 1, DAYCAP)

NewE(s, nxa, tbb, xinb) ==
    [acc |-> 0, hage |-> 0, bage |-> BaseAge(s), cv |-> FALSE, tb |-> tbb, nx |-> nxa, xin |-> xinb]

Step(halt, nxa, tbb, xinb, relent, forge, prop) ==
  LET
    prodS == {s \in Shards : ~shEx[s] /\ ~dead[s] /\ ~(s = S1 /\ halt) /\ Len(q[s]) < QMAX /\ AccOK(s)}
    q1(s) == IF s \in prodS
             THEN Append(q[s], IF s = S1 THEN NewE(s, nxa, tbb, FALSE) ELSE NewE(s, OK4, FALSE, xinb))
             ELSE q[s]
    \* mutant SetSrc = "accepted": the registry takes its witness sets from the newest accepted advance
    ssA(s) == IF SetSrc = "accepted"
              THEN (IF s = S1 /\ (forge \/ fg \in {1, 2}) THEN All4("adv")
                    ELSE IF s \in prodS THEN (IF s = S1 THEN Inst(nxa) ELSE Inst(OK4)) ELSE sset[s])
              ELSE sset[s]
    \* registry replacement (Vault: all-domain authorisation + 21 d): the new registry starts from the same
    \* matured state; pending advances are submitted again (acceptance fence on the matured base) and wait
    \* T_PEND again.  "inherit": baHead / baSets copied; "fresh": baHead copied, a new trusted set is
    \* brought in; "none" (mutant): nothing copied => D4-10 transition regime
    swapNow == swapT = 0
    reDead(s) == swapNow /\ AccFence > 0 /\ q1(s) # << >> /\ pv[s] > AccFence
    q2(s) == IF reDead(s) THEN << >>
             ELSE IF swapNow THEN [i \in 1..Len(q1(s)) |-> [q1(s)[i] EXCEPT !.acc = 0,
                                                           !.cv = (IF Swap = "none" THEN FALSE ELSE @)]]
             ELSE q1(s)
    ss2(s) == IF swapNow /\ Swap = "fresh" THEN Inst(OK4) ELSE ssA(s)
    tr2(s) == IF swapNow /\ Swap = "none" THEN TRUE ELSE trans[s]
    r0(s) == [q |-> q2(s), ss |-> ss2(s), pv |-> pv[s], tr |-> tr2(s), n |-> 0, ub |-> FALSE]
    \* XS coupling: the healthy shard reads S1's matured state after S1's maturity of the day
    RS1 == IF shEx[S1] THEN r0(S1) ELSE Reg(r0(S1), relent, IF Cardinality(Shards) = 1 THEN 0 ELSE pv[Other(S1)])
  IN
  /\ Fin(Force([s \in Shards |-> IF s = S1 THEN RS1
                                 ELSE IF shEx[s] THEN r0(s) ELSE Reg(r0(s), FALSE, RS1.pv)]),
         prodS, halt, tbb, nxa, forge, prop, swapNow, tr2(S1), IF forge THEN 1 ELSE fg)

Next ==
    \/ exited /\ UNCHANGED vars
    \/ /\ ~exited
       /\ \E halt \in (IF HaltMax > 0 /\ ~outDone /\ out < HaltMax THEN BOOLEAN ELSE {FALSE}) :
          \E nxa \in NxChoices :
          \E tbb \in (IF tbud > 0 /\ trun < TRun THEN BOOLEAN ELSE {FALSE}) :
          \E xinb \in (IF XsMode \in {"matured", "amount", "accepted"} /\ Cardinality(Shards) > 1 THEN BOOLEAN ELSE {FALSE}) :
          \E relent \in (IF \E i \in 1..4 : sset[S1][i] = "blk" THEN BOOLEAN ELSE {FALSE}) :
          \E forge \in (IF Forge /\ fg = 0 /\ ~shEx[S1] THEN BOOLEAN ELSE {FALSE}) :
          \E prop \in (IF Swap # "off" /\ swapT = -1 /\ ~swapped
                          /\ (\E s \in Shards : \E i \in 1..Len(q[s]) : ~q[s][i].cv /\ q[s][i].hage >= SwapFrom)
                       THEN BOOLEAN ELSE {FALSE}) :
            /\ LuckyCost(nxa) <= lucky
            /\ Step(halt, nxa, tbb, xinb, relent, forge, prop)

Spec == Init /\ [][Next]_vars

---------------------------------------------------------------------------
ASSUME TLCSet(1, 0) /\ TLCSet(2, 0)
TrackStall == LET m == MaxSet({stall[s] : s \in Shards}) IN
              IF m > TLCGet(1) THEN TLCSet(1, m) /\ PrintT(<<"NEWMAX", m>>) ELSE TRUE
TrackPv    == LET m == MaxSet({pv[s] : s \in Shards}) IN
              IF m > TLCGet(2) THEN TLCSet(2, m) /\ PrintT(<<"NEWPV", m>>) ELSE TRUE

TypeOK ==
    /\ \A s \in Shards : Len(q[s]) <= QMAX /\ pv[s] \in 0..HCAP /\ stall[s] \in 0..(StallMax + 1)
    /\ liveAge \in 0..N_EXIT /\ aliveAge \in 0..N_EXIT /\ fg \in 0..3 /\ swapT \in -1..TL
    /\ lucky \in 0..Lucky /\ tbud \in 0..TBud

\* C.1 #1 / #5  no forged state matures (hence no leaf of it is paid; its sets are never installed): I-31 / I-32
InvBalGate  == ~badForge
\* C.1 #2 / C.2 #9  no shard is stalled longer than StallMax without an exit or a shard exit (I-33)
InvBAStall  == \A s \in Shards : stall[s] <= StallMax
InvNoExit   == ~exited
InvNoShardExit == \A s \in Shards : ~shEx[s]
\* the shard can still be served: its head is not fenced off for ever, its base is not older than N
Doomed(s)   == dead[s] \/ (AccFence > 0 /\ ~shEx[s] /\ ~exited /\ BaseAge(s) > AccFence)
InvNoDoom   == \A s \in Shards : ~Doomed(s)
\* C.1 #3 / #4 / #6 / C.2 #14  the matured state at its daily peak (pv = k means between k and k + 1 days
\* minus the T_PEND / proving slack): PvMax = 2 is "one window + T_PEND"; deposits stay open iff pv < N1
InvPv       == \A s \in Shards : pv[s] <= PvMax
InvN1       == \A s \in Shards : shEx[s] \/ pv[s] < N1
\* C.2 #10  nothing matures on a base as old as the unbonding period
InvUnbond   == ~badUnb
\* C.2 #13  an exit pins a witnessed state
InvPin      == ~badPin
\* C.1 #8   the healthy shard keeps maturing
InvXs       == \A s \in Shards \ {S1} : stall[s] <= 1
\* probe: after the witness chain broke, a registry replacement brought the shard back
InvNoRecover == ~(swapped /\ ~exited /\ ~shEx[S1] /\ ~dead[S1] /\ stall[S1] = 0 /\ pv[S1] <= 3)
=============================================================================

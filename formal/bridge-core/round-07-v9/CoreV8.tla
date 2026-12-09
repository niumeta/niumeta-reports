------------------------------- MODULE CoreV8 -------------------------------
(***************************************************************************)
(* ES-D11-CORE v6 bridge core = ../v5/CoreV5.tla + J-1 (appendix C.1 #1):   *)
(*   HonBudget  number of HONEST stops the environment may raise (0 = v5   *)
(*            model: every stop is the adversary's)                        *)
(*   HonTypes   epoch types on which an honest stop may be raised          *)
(*   HonDur     days the honest condition lasts (>= 1); the honest signers *)
(*            sign the withdrawal on the first day sa >= HonDur            *)
(*   HonQuick   TRUE: the honest withdrawal of day HonDur lands inside     *)
(*            STOP_GRACE (erased, no tail); a J stop has stood the grace   *)
(*            one day later.  FALSE: every honest withdrawal leaves the    *)
(*            G-8 tail (pessimistic rounding of one-day steps)             *)
(*   WdRule     "PARTIAL" (v6 4.5.3 note 12: a withdrawer always leaves    *)
(*            stopSet and is banned; what is left < T_stop ends the stop;  *)
(*            those who left may sign the same-epoch void)                 *)
(*            "REMAIN" (v5: "what is left < T_stop" is a precondition)     *)
(* entry field hk: "-" adversary-only stop (or none), "H" honest signers   *)
(*   only (attacker members inside < T_stop), "J" honest stop that >=      *)
(*   T_stop attacker members joined (stop() on an in-effect stop merges:   *)
(*   stopSet \cup= S; the attacker then renews alone)                      *)
(*   H: ends by the honest withdrawal at sa >= HonDur (G-8 tail)           *)
(*   J, PARTIAL: honest leave at sa >= HonDur, same-epoch void (honest     *)
(*      majority, h / m epochs) lands VLAT days later (erased, banned)     *)
(*   J, REMAIN : cannot be withdrawn by the honest signers, cannot be      *)
(*      voided; the attacker renews it up to the epoch age limit           *)
(*   J, both   : the attacker may end it together with the honest          *)
(*      withdrawal (R = whole stopSet) once sa >= HonDur: G-8 tail         *)
(* The text below is the v5 header.                                        *)
(* ES-D11-CORE v5 bridge core = ../v4/CoreV4.tla + the v5 rules of 4.10:   *)
(*   WdTail   G-8: a self-withdrawn stop that stood >= STOP_GRACE ends     *)
(*            "now" (72 h replenish wait, 7 d LIVE_STREAK) instead of      *)
(*            being erased          (FALSE = v4; was Mut WD_TAIL in v4)    *)
(*   ConfBlk  confirmLive() voids the provisional refresh also when        *)
(*            CRV.observeBlocked()                     (FALSE = v4)        *)
(*   PvLag    T_PEND = 24 h: the matured state is PvLag days old at best   *)
(*            (0 = v4 abstraction)                                         *)
(*   HaltFence  D3 5.6 item 1 / D4-10(d): a shard whose matured state is   *)
(*            older than this can never advance again (0 = not modelled,   *)
(*            as in rounds 1-2: the adversary may resume after any halt)   *)
(*   GhostTw  ghost for InvConfirmP (C.2 #12); FALSE only for state-count  *)
(*            regressions against round 2                                  *)
(* The text below is the v4 header.                                        *)
(* ES-D11-CORE v4 bridge core (successor of ../CoreV3.tla; same time       *)
(* abstraction: one step of Next = one DAY, relative saturated clocks, no  *)
(* horizon).  Fixed order inside a day:                                    *)
(*   adversary (self-withdraw, bribe, stop) -> honest (void, rotate,       *)
(*   alive) -> keepers (re-anchor, SI poke, [enterExit front-run],         *)
(*   confirmLive, observe, markAlive, observeShard, markShardAlive,        *)
(*   enterExit, replenish, pay, arm/enterShardExit) -> clocks advance.     *)
(*                                                                         *)
(* v4 rules modelled here (design 4.10 / 9.6), each with a switch that     *)
(* restores the v3 text so that the v3 counterexamples stay reproducible:  *)
(*   observe keeps a pending provisional refresh   ObsOverwrite = FALSE    *)
(*   confirmLive window upper bound 5 d            ConfHi = 5              *)
(*   resume() self-withdraw branch (R == stopSet)  SelfWd = TRUE           *)
(*   ALIVE-2 per chain, two clocks                 Alive2 = "both"         *)
(*   ALIVE-3 (ii) bounded by 14 d                  Alive3ReCap = 14        *)
(*   ALIVE-3 (i) SI reason = normal window         Alive3SI = "window"     *)
(*   per-shard provenAt / aliveAt, shard exit      ShardExitOn             *)
(* Added adversary options that ../CoreV3.tla did not have:                *)
(*   CoopRot   : attacker members of an m / M head may co-sign rotate()    *)
(*               (v3 model: such heads never rotate, abstraction A-3)      *)
(*   CoopAlive : attacker members of an m / M head may co-sign signAlive() *)
(*               when the honest members sign (v3 model: they never do)    *)
(*   HaltShards: per-shard withholding of the proven-state advance         *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC

CONSTANTS
    Shards,
    AdvChains,      \* chains whose epochs the adversary may compose (others always h)
    OpsFail,        \* chains whose honest operators never rotate / never sign alive
    AllowD1,        \* types the adversary may pick for a new D1 epoch on an AdvChain
    AllowD2,
    HaltShards,     \* shards whose proven-state advance the adversary may withhold on any day
    AdvAlive,       \* chains whose alive signature the adversary controls regardless of ALIVE-2 / 3 and of the
                    \* head's type (a domain captured to the action threshold, modelled without its stop powers)
    Budget,         \* total adaptive-corruption budget (never replenished)
    BribeTo,        \* subset of {"m","M"}; cost h->m 1, h->M 2, m->M 1
    VLAT,           \* honest void latency in days
    BackDate,       \* stop may be issued with issuedAt = now - STOP_ISSUE_WINDOW
    Mut,            \* FREE_UNTIL, GRACE_IMMEDIATE, SI_UNBOUNDED, NO_SI_GATE, NO_RECOVER_W,
                    \* LAZY_CONFIRM, WD_NOBAN, WD_TAIL (candidate fix, see Fin5)
    SIMode,         \* "none" | "window" | "forever"
    Alive3SI,       \* "window" (v4) | "gate" (v3 text)
    Alive3ReCap,    \* 14 (v4) | 0 = unbounded (v3 text)
    Alive2,         \* "both" (v4: lastLiveAt OR provenAt[s] stale) | "global" (v3) | "shard" (review v4 M-1 as written)
    ConfHi,         \* 5 (v4) | 6 (v3 text)
    ReanchorOK,
    NMDeath,
    ObsOverwrite,   \* FALSE (v4) | TRUE (v3 text)
    RelaySupply,    \* once a day a fresh un-banned minority stop from outside the modelled rings
    HardHeadOnly,   \* reduction R-3 of the v3 README (NOT sound together with SelfWd; see README)
    SelfWd,         \* TRUE (v4): the signers of a stop may withdraw it (erased, signers banned)
    CoopRot,
    CoopAlive,
    ShardExitOn,    \* armShardExit / enterShardExit (needs >= 2 live shards)
    WeekOff,
    StallCap,
    StallMax,
    RecLen,         \* 0 = off; else length of a "long freeze that ended without exit" for InvDuty
    SvcMax,
    TrackRec,       \* print the longest stall that ended with a payment (TLC register 3)
    RateWeeks,      \* 0 = off; else InvRate asserts: never RateWeeks consecutive epoch weeks each with a non-payment day
    WdTail, ConfBlk, PvLag, HaltFence, GhostTw,
    HonBudget, HonTypes, HonDur, WdRule, HonQuick, AliveMax,
    MixEnd,     \* v8 round 6: see mkcore8.py
    V7Same      \* v7 (K-1 / K-2): the same-epoch void of a merged stop (J) lands together with the honest withdrawal
                \* (resume(c, i, W, V), signatures bound to stopSeq: no re-collection), i.e. at sa >= HonDur; FALSE = v6

VARIABLES
    phase,          \* day inside the 7-day epoch period
    ring,           \* <<act[0], act[1], act[2]>> per chain: [typ, age, su, sa, ban]
    tail,           \* vo zone: in-effect stops of entries that left act: [typ, su, sa]
    liveAge,        \* now - Vault.lastLiveAt
    pvAge,          \* per shard: now - matured proven time of the shard (= now - CRV.provenAt[s], eager observeShard)
    lp,             \* provisional refresh [on, pt, at, tn]; tn = ghost
    aliveAge,       \* now - CRV.lastAliveAt
    wq,             \* alive quorum already reached this week
    shAl,           \* per shard: now - CRV.aliveAt[s]            (only when ShardExitOn)
    wqS,            \* per shard: both chains signed this week    (only when ShardExitOn)
    shEx,           \* CRV.shardExited
    si,
    coldRem,
    streakRem,
    hotFull,
    stall,          \* days since the last payment of any shard
    stallS,         \* per shard: days since the shard was last served
    budget,
    exited,
    nmDead,
    badConf,        \* ghost: I-18(b') broken
    badConf2,       \* ghost: a refresh recorded under a stop that was later self-withdrawn after the grace is confirmed
    recs, svc,      \* ghosts for InvDuty
    hbud,           \* honest stops still available to the environment
    wkS, wkRun      \* ghosts for InvRate: a non-payment day in the current week; consecutive such weeks

vars == <<phase, ring, tail, liveAge, pvAge, lp, aliveAge, wq, shAl, wqS, shEx, si, coldRem, streakRem,
          hotFull, stall, stallS, budget, exited, nmDead, badConf, badConf2, recs, svc, wkS, wkRun, hbud>>

---------------------------------------------------------------------------
T_COLD        == 3
STOP_TTL      == 7
ISSUE_W       == 1
GRACE         == 1
STREAK        == 7
N_EXIT        == 35
MAX_AGE       == 26
UNBOND        == 30
TL_RE         == 21
AGED_STOP_MAX == 51
EPOCH         == 7
ALIVE_POL     == 14
SI_GAP        == 3
PROV_FIN      == 30
RECOVER_W     == 2
SHARD_EXIT    == 35    \* SHARD_EXIT_N 28 d + SHARD_EXIT_ARM 7 d (eager arm; any refresh clears the arm)
REANCHOR_AT   == MAX_AGE + 1 + TL_RE

Force(f) == IF f = f THEN f ELSE f
Min(a, b) == IF a < b THEN a ELSE b
Max(a, b) == IF a > b THEN a ELSE b
MinSet(S) == CHOOSE x \in S : \A y \in S : x <= y

Chains  == Shards \X {1, 2}
AGECAP  == AGED_STOP_MAX + 1
SACAP   == Max(Max(Max(GRACE, VLAT), IF "LAZY_CONFIRM" \in Mut THEN ConfHi + 1 ELSE 0),
               IF HonBudget > 0 THEN HonDur + VLAT + 1 ELSE 0)
ASSUME HonDur >= 1 /\ WdRule \in {"PARTIAL", "REMAIN"}
SICAP   == PROV_FIN + N_EXIT
LIVECAP == Max(N_EXIT, Alive3ReCap + 1)

EN        == [typ |-> "-", age |-> 0, su |-> 0, sa |-> 0, ban |-> FALSE, hk |-> "-"]
New(T, a) == [typ |-> T, age |-> a, su |-> 0, sa |-> 0, ban |-> FALSE, hk |-> "-"]
LPOFF     == [on |-> FALSE, pt |-> 0, at |-> 0, tn |-> FALSE, tw |-> FALSE]

AdvTypes == AllowD1 \cup AllowD2 \cup {"h"}
Allow(c) == IF c[2] = 1 THEN AllowD1 ELSE AllowD2

CanStop(e, j) == /\ e.typ \in {"m", "M", "A"}
                 /\ ~e.ban
                 /\ e.age <= (IF j = 1 THEN AGED_STOP_MAX ELSE UNBOND)

Cost(from, to) == IF from = "h" /\ to = "m" THEN 1
                  ELSE IF from = "h" /\ to = "M" THEN 2
                  ELSE IF from = "m" /\ to = "M" THEN 1 ELSE 1000

\* resume(c, i, R = stopSet): only the signers themselves; in the model every stop is the adversary's.
\* A stop withdrawn on the day it was issued is a no-op that only burns the epoch, so sa >= 1 is required;
\* a type-m stop is erased by the honest majority at sa >= VLAT anyway.
\* v6: a J stop can be ended by its attacker members only together with the honest withdrawal (sa >= HonDur);
\* under PARTIAL an earlier attacker-only withdrawal just bans the attacker members and leaves an H stop
\* (never better for the adversary; not modelled).  An H stop is never the adversary's to withdraw (InvBrake).
WdOK(x) == /\ SelfWd /\ x.su > 0 /\ x.sa >= 1
           /\ IF x.hk = "-" THEN (x.typ \in {"M", "A"} \/ (x.typ = "m" /\ VLAT > 1))
              ELSE x.hk = "J" /\ x.sa >= HonDur + (IF HonQuick THEN 1 ELSE 0)
MixOK(cj) == MixEnd /\ SelfWd /\ cj[1] \in AdvChains /\ LET x == ring[cj[1]][cj[2]] IN x.hk = "H" /\ x.su > 0 /\ x.sa >= 1
WdSet == {cj \in Chains \X (1..3) : WdOK(ring[cj[1]][cj[2]]) \/ MixOK(cj)}
WdE(e) == [e EXCEPT !.su = 0, !.sa = 0, !.ban = IF e.hk = "H" THEN @ ELSE (@ \/ "WD_NOBAN" \notin Mut), !.hk = "-"]

BribeOK(bOn, bc, bj, bT, wd) ==
    bOn => LET e == ring[bc][bj] IN
           /\ e.typ \in {"h", "m"} /\ ~e.ban /\ <<bc, bj>> \notin wd
           /\ Cost(e.typ, bT) <= budget
           /\ (bj = 1 \/ e.age <= UNBOND)

\* entry (c, j) as the adversary's stop sees it (after today's withdrawal and bribe)
EB(c, j, wd, bOn, bc, bj, bT) ==
    LET e == IF <<c, j>> \in wd THEN WdE(ring[c][j]) ELSE ring[c][j]
    IN  IF bOn /\ c = bc /\ j = bj THEN [e EXCEPT !.typ = bT] ELSE e

StopOK(sK, sc, sj, sbd, wd, bOn, bc, bj, bT) ==
    IF sK = "none" THEN TRUE
    ELSE IF sK = "stop" THEN
        LET e == EB(sc, sj, wd, bOn, bc, bj, bT) IN
        /\ CanStop(e, sj)
        /\ e.su < STOP_TTL - sbd
        /\ ((HardHeadOnly /\ sj > 1 /\ e.typ \in {"M", "A"}) =>
               ~(LET h == EB(sc, 1, wd, bOn, bc, bj, bT) IN h.typ \in {"M", "A"} /\ CanStop(h, 1)))
        /\ (sbd = 1 => (BackDate /\ (e.typ # "m" \/ VLAT > GRACE)))
    ELSE IF sK = "relay" THEN RelaySupply /\ VLAT >= 1
    ELSE /\ "FREE_UNTIL" \in Mut
         /\ (\E c \in Chains : \E j \in 1..3 : CanStop(EB(c, j, wd, bOn, bc, bj, bT), j))

Voidable(x) == /\ x.su > 0
               /\ IF x.hk = "-" THEN x.typ = "m" /\ x.sa >= VLAT
                  ELSE x.hk = "J" /\ WdRule = "PARTIAL" /\ x.typ \in {"h", "m"} /\ x.sa >= HonDur + (IF V7Same THEN 0 ELSE VLAT)
\* the honest withdrawal ends an honest stop that no attacker quorum joined (both rules); G-8 tail
HonEnds(x) == x.hk = "H" /\ x.su > 0 /\ x.sa >= HonDur
\* honest stop event at an act entry (after today's withdrawal / bribe)
HonOK(hOn, hc, hj, wd, bOn, bc, bj, bT) ==
    hOn => LET e == EB(hc, hj, wd, bOn, bc, bj, bT) IN
           /\ e.typ \in HonTypes /\ e.hk = "-"
           /\ e.age <= (IF hj = 1 THEN AGED_STOP_MAX ELSE UNBOND)

\* one entry through: self-withdraw -> bribe -> stop -> honest void
E3(e0, isW, isB, bT, isS, sbd, isH) ==
    LET e == IF isW THEN WdE(e0) ELSE e0
        a == IF isB THEN [e EXCEPT !.typ = bT] ELSE e
        \* an adversary stop() on an in-effect honest stop merges into it (J) and renews it
        b == IF isS THEN [a EXCEPT !.su = STOP_TTL - sbd, !.sa = IF a.su > 0 THEN a.sa ELSE 0,
                                   !.hk = IF a.su > 0 /\ a.hk # "-" THEN "J" ELSE "-"] ELSE a
        \* an honest stop on an in-effect adversary stop merges too (J)
        h == IF isH THEN (IF b.su > 0 THEN [b EXCEPT !.su = STOP_TTL, !.hk = "J"]
                          ELSE [b EXCEPT !.su = STOP_TTL, !.sa = 0, !.hk = "H"]) ELSE b
    IN  IF Voidable(h) THEN [h EXCEPT !.su = 0, !.sa = 0, !.ban = TRUE, !.hk = "-"]
        ELSE IF HonEnds(h) THEN [h EXCEPT !.su = 0, !.sa = 0, !.hk = "-"] ELSE h

R3C(c, wd, bOn, bc, bj, bT, sK, sc, sj, sbd, hOn, hc, hj) ==
    LET isw(j) == <<c, j>> \in wd
        isb(j) == bOn /\ c = bc /\ j = bj
        iss(j) == sK = "stop" /\ c = sc /\ j = sj
        ish(j) == hOn /\ c = hc /\ j = hj
    IN  << E3(ring[c][1], isw(1), isb(1), bT, iss(1), sbd, ish(1)),
           E3(ring[c][2], isw(2), isb(2), bT, iss(2), sbd, ish(2)),
           E3(ring[c][3], isw(3), isb(3), bT, iss(3), sbd, ish(3)) >>

ReC(h, nmD) == ReanchorOK /\ ~nmD /\ h.age >= REANCHOR_AT
\* rotate(c, new) needs T_act signers of act[0]: an h head alone; an m / M head only together with its
\* attacker members (CoopRot, c \in cr); an A head by itself (always, unless CoopRot makes it a choice)
RotC(h, c, nmD, cr) ==
    /\ phase = 0 /\ ~nmD /\ c \notin OpsFail /\ h.age <= MAX_AGE /\ h.age >= EPOCH
    /\ \/ h.typ = "h"
       \/ (h.typ = "A" /\ (~CoopRot \/ c \in cr))
       \/ (h.typ \in {"m", "M"} /\ CoopRot /\ c \in cr)

R4C(rc, c, T, nmD, cr) ==
    IF ReC(rc[1], nmD) THEN << New(T, phase), EN, EN >>
    ELSE IF RotC(rc[1], c, nmD, cr) THEN << New(T, 0), rc[1], rc[2] >>
    ELSE rc

TR(e) == [typ |-> e.typ, su |-> e.su, sa |-> e.sa, hk |-> e.hk]

T4C(rc, c, nmD, cr, wt) ==
    LET keep == {x \in tail[c] : ~Voidable(x) /\ ~(wt /\ WdOK(x)) /\ ~HonEnds(x)}
        psh  == IF ReC(rc[1], nmD) THEN {rc[1], rc[2], rc[3]}
                ELSE IF RotC(rc[1], c, nmD, cr) THEN {rc[3]} ELSE {}
    IN  {x : x \in keep \cup {TR(e) : e \in {y \in psh : y.su > 0}}}

StopsOf(r4, t4) ==
    {x : x \in UNION {t4[c] \cup {TR(r4[c][j]) : j \in {k \in 1..3 : r4[c][k].su > 0}} : c \in Chains}}

SIEvOK(ev) ==
    IF ev = "none" THEN TRUE
    ELSE IF ev = "bad" THEN SIMode # "none" /\ si.st = "H" /\ si.n < 1
    ELSE SIMode = "window" /\ si.st \in {"W", "P"}

SI1(siEv) ==
    IF siEv = "bad" THEN [st |-> "W", age |-> 0, rec |-> si.rec, n |-> si.n + 1]
    ELSE IF siEv = "rec" THEN [st |-> "H", age |-> 0, rec |-> 0, n |-> si.n]
    ELSE IF si.st = "W" /\ si.age >= SI_GAP THEN [si EXCEPT !.st = "P", !.age = 0]
    ELSE IF si.st = "P" /\ si.age >= PROV_FIN /\ SIMode = "window"
         THEN [st |-> "H", age |-> 0, rec |-> 0, n |-> si.n]
    ELSE si

SIReason(s1) ==
    IF "SI_UNBOUNDED" \in Mut THEN s1.st # "H"
    ELSE IF Alive3SI = "gate"
         THEN \/ (s1.st = "W" /\ s1.age < SI_GAP + N_EXIT)
              \/ (s1.st = "P" /\ s1.age < PROV_FIN + N_EXIT)
    ELSE \/ s1.st = "W"
         \/ (s1.st = "P" /\ s1.age < PROV_FIN)

SIGate(s1) ==
    /\ IF "NO_SI_GATE" \in Mut THEN TRUE
       ELSE IF "SI_UNBOUNDED" \in Mut THEN s1.st = "H"
       ELSE /\ (s1.st = "W" => s1.age >= SI_GAP + N_EXIT)
            /\ (s1.st = "P" => s1.age >= PROV_FIN + N_EXIT)
    /\ ("NO_RECOVER_W" \in Mut \/ s1.rec >= RECOVER_W)

AgeE(e, j) ==
    IF e.typ = "-" THEN e
    ELSE [e EXCEPT !.age = Min(e.age + 1, IF j = 1 THEN AGECAP ELSE UNBOND + 1),
                   !.su  = Max(e.su - 1, 0),
                   !.sa  = IF e.su > 1 THEN Min(e.sa + 1, SACAP) ELSE 0]

---------------------------------------------------------------------------
TypeOK ==
    /\ phase \in 0..6
    /\ \A c \in Chains : \A j \in 1..3 :
          /\ ring[c][j].typ \in {"-", "h", "m", "M", "A"}
          /\ ring[c][j].age \in 0..AGECAP
          /\ ring[c][j].su \in 0..STOP_TTL
          /\ ring[c][j].sa \in 0..SACAP
          /\ ring[c][j].hk \in {"-", "H", "J"}
    /\ \A c \in Chains : \A x \in tail[c] : x.su \in 1..STOP_TTL /\ x.sa \in 0..SACAP /\ x.hk \in {"-", "H", "J"}
    /\ hbud \in 0..HonBudget
    /\ liveAge \in 0..LIVECAP /\ aliveAge \in 0..N_EXIT
    /\ \A s \in Shards : pvAge[s] \in 0..LIVECAP /\ shAl[s] \in 0..SHARD_EXIT /\ stallS[s] \in 0..StallCap
    /\ lp.pt \in 0..LIVECAP /\ lp.at \in 0..(ConfHi + 1)
    /\ si.st \in {"H", "W", "P"} /\ si.age \in 0..SICAP /\ si.rec \in 0..RECOVER_W /\ si.n \in 0..1
    /\ coldRem \in 0..T_COLD /\ streakRem \in 0..STREAK
    /\ stall \in 0..StallCap /\ budget \in 0..Budget
    /\ recs \in 0..2 /\ svc \in 0..(SvcMax + 1)
    /\ wkS \in BOOLEAN /\ wkRun \in 0..RateWeeks

Init ==
    /\ phase = 0
    /\ ring = [c \in Chains |-> << New("h", 0), New("h", 7), New("h", 14) >>]
    /\ tail = [c \in Chains |-> {}]
    /\ liveAge = PvLag /\ lp = LPOFF
    /\ pvAge = [s \in Shards |-> PvLag]
    /\ aliveAge = 0 /\ wq = FALSE
    /\ shAl = [s \in Shards |-> 0] /\ wqS = [s \in Shards |-> FALSE]
    /\ shEx = [s \in Shards |-> FALSE]
    /\ si = [st |-> "H", age |-> 0, rec |-> RECOVER_W, n |-> 0]
    /\ coldRem = 0 /\ streakRem = 0
    /\ hotFull = FALSE /\ stall = 0
    /\ stallS = [s \in Shards |-> 0]
    /\ budget = Budget
    /\ exited = FALSE /\ nmDead = FALSE /\ badConf = FALSE /\ badConf2 = FALSE
    /\ recs = 0 /\ svc = 0
    /\ wkS = FALSE /\ wkRun = 0
    /\ hbud = HonBudget

---------------------------------------------------------------------------
\* ---- performance note ---------------------------------------------------------------------------------
\* TLC caches operator ARGUMENTS but re-evaluates LET definitions on every reference while it enumerates
\* next states.  Values that are used many times (rings, alive quorum, per-shard clocks) are therefore
\* computed once and handed down as arguments through a chain of top-level operators.  Semantics: none.
\* -------------------------------------------------------------------------------------------------------
LiveSh == {s \in Shards : ~shEx[s]}

\* per-shard proven-state age after today's observeShard
PV1(halt, nmD) == Force([s \in Shards |-> IF s \in halt \/ nmD \/ (HaltFence > 0 /\ pvAge[s] > HaltFence)
                                           THEN pvAge[s] ELSE PvLag])

\* alive co-signature: ALIVE-2 (per chain in v4) / ALIVE-3, start-of-day clocks; set of shards both of whose
\* chains sign today
BothSet(r4, s1, nmD, ca) ==
  LET pendRe == ReanchorOK /\ ~nmD /\ (\E c \in Chains : r4[c][1].age > MAX_AGE)
      sir    == SIReason(s1)
      fresh(s, k) == IF Alive2 = "global" THEN liveAge <= k
                     ELSE IF Alive2 = "shard" THEN pvAge[s] <= k
                     ELSE liveAge <= k /\ pvAge[s] <= k
      policy(s) == \/ fresh(s, ALIVE_POL)
                   \/ sir
                   \/ (pendRe /\ (Alive3ReCap = 0 \/ fresh(s, Alive3ReCap)))
      signs(c) == LET e == r4[c][1] IN
                  /\ e.typ # "-" /\ e.age <= MAX_AGE /\ ~nmD /\ c \notin OpsFail
                  /\ \/ (e.typ = "h" /\ policy(c[1]))
                     \/ (e.typ \in {"m", "M"} /\ CoopAlive /\ c \in ca /\ policy(c[1]))
                     \/ (e.typ = "A" /\ c \in ca)
                     \/ (c \in AdvAlive /\ c \in ca)
  IN  {s \in LiveSh : signs(<<s, 1>>) /\ signs(<<s, 2>>)}

WQ1(both)   == (IF phase = WeekOff THEN FALSE ELSE wq) \/ (2 * Cardinality(both) > Cardinality(LiveSh))
WQS1(both)  == Force([s \in Shards |-> ShardExitOn /\ ~shEx[s] /\ ((phase # WeekOff /\ wqS[s]) \/ s \in both)])
SHAL1(wqS1) == Force([s \in Shards |-> IF wqS1[s] THEN 0 ELSE shAl[s]])
\* per-shard exit (4.5.6): both signals stale 28 d, armed 7 d (eager arm; any refresh clears the arm)
EXS0(pv1, shAl1) == IF ShardExitOn /\ Cardinality(LiveSh) >= 2
                    THEN {s \in LiveSh : pv1[s] >= SHARD_EXIT /\ shAl1[s] >= SHARD_EXIT} ELSE {}

\* keepers + clocks, given today's ring r4 / vo zone t4 / in-effect stops S
Fin5(r4, t4, S, s1, nmD, cold1, bud1, conf, early, ovw, pv1, pt1, wq1, wqS1, shAl1, exS) ==
  LET
    hb1    == cold1 \div 100                   \* v6: honest-stop budget after today (packed into cold1)
    \* candidate fix WD_TAIL (README G-8): a self-withdrawn stop that had already stood >= STOP_GRACE is treated
    \* as ended now (72 h replenish wait, 7 d LIVE_STREAK) instead of being erased; signalled by cold1 > T_COLD
    wdHit  == (cold1 % 100) >= 10                       \* v5 ghost: today's self-withdrawal hit the pending refresh
    coldX  == IF wdHit THEN (cold1 % 100) - 10 ELSE (cold1 % 100)
    wdT    == coldX > T_COLD
    coldE  == IF wdT THEN T_COLD ELSE coldX
    strE   == IF wdT THEN STREAK ELSE streakRem
    \* ---- Vault ----
    inEff  == S # {}
    stood1 == \E x \in S : x.sa >= GRACE
    siH    == s1.st = "H"
    alive1 == IF wq1 THEN 0 ELSE aliveAge
    hard   == \E x \in S : x.typ \in {"M", "A"}
    ovwOK  == /\ ObsOverwrite /\ ovw /\ lp.on /\ siH /\ strE = 0 /\ ~stood1 /\ inEff
              /\ "GRACE_IMMEDIATE" \notin Mut /\ pt1 < liveAge /\ pt1 < lp.pt
    \* confirmLive: window [liveProvAt + 24 h, liveProvAt + ConfHi]; void iff inEffectSinceMin() <= liveProvAt
    doConf == ~ovwOK /\ lp.on /\ lp.at >= GRACE /\ lp.at <= ConfHi /\ conf
    \* v5: ... \/ CRV.observeBlocked()  (a stood stop in effect, or ended / withdrawn-after-grace < LIVE_STREAK ago)
    confOK == doConf /\ ~(\E x \in S : x.sa >= lp.at) /\ (ConfBlk => (strE = 0 /\ ~stood1))
    liveC  == IF confOK THEN Min(liveAge, lp.pt) ELSE liveAge
    lpC    == IF ovwOK THEN [on |-> TRUE, pt |-> pt1, at |-> 0, tn |-> FALSE, tw |-> FALSE]
              ELSE IF doConf THEN LPOFF
              \* v3 model: an unconfirmed provisional is dropped at ConfHi; v4 text: observe may replace it
              \* only when now > liveProvAt + CONFIRM_HI (confirmLive is no longer callable then)
              ELSE IF lp.on /\ (IF ObsOverwrite THEN lp.at >= ConfHi ELSE lp.at > ConfHi) THEN LPOFF
              ELSE lp
    canObs == /\ siH /\ strE = 0 /\ ~stood1
              /\ pt1 < liveC /\ (lpC.on => pt1 < lpC.pt)
    prov   == canObs /\ inEff /\ "GRACE_IMMEDIATE" \notin Mut
    newRec == ovwOK \/ (prov /\ (ObsOverwrite \/ ~lpC.on))
    liveO  == IF canObs /\ ~prov THEN pt1 ELSE liveC
    lpO    == IF prov /\ (ObsOverwrite \/ ~lpC.on) THEN [on |-> TRUE, pt |-> pt1, at |-> 0, tn |-> FALSE, tw |-> FALSE]
              ELSE lpC
    \* ghost (I-18(b')): a stop that was in effect when the pending refresh was recorded ends un-erased
    expNat == \E x \in S : x.su = 1 /\ x.sa >= lp.at
    lpN    == IF lpO.on /\ ~newRec THEN [lpO EXCEPT !.tn = (lp.tn \/ expNat), !.tw = (lp.tw \/ wdHit)] ELSE lpO
    bad1   == badConf \/ (confOK /\ lp.tn) \/ (canObs /\ ~prov /\ hard)
    bad2   == badConf2 \/ (confOK /\ (lp.tw \/ wdHit))
    exitNow == \/ (early /\ liveAge >= N_EXIT /\ aliveAge >= N_EXIT /\ SIGate(s1))
               \/ (liveO >= N_EXIT /\ alive1 >= N_EXIT /\ SIGate(s1))
    \* ---- replenish, pay ----
    hot1   == hotFull \/ (~inEff /\ coldE = 0)
    payG   == hot1 /\ ~inEff /\ siH /\ ~nmD
    payS(s) == payG /\ ~shEx[s] /\ pv1[s] <= PvLag + 1
    pay    == payG /\ pt1 <= PvLag + 1
    expiring == \E x \in S : x.su = 1
    gone(c) == c[1] \in exS
    longRec == RecLen > 0 /\ pay /\ stall >= RecLen
  IN
  IF exitNow
  THEN /\ exited' = TRUE
       /\ phase' = 0
       /\ ring' = [c \in Chains |-> << EN, EN, EN >>]
       /\ tail' = [c \in Chains |-> {}]
       /\ liveAge' = 0 /\ lp' = LPOFF /\ aliveAge' = 0 /\ wq' = FALSE
       /\ pvAge' = [s \in Shards |-> 0] /\ shAl' = [s \in Shards |-> 0] /\ wqS' = [s \in Shards |-> FALSE]
       /\ shEx' = [s \in Shards |-> FALSE] /\ stallS' = [s \in Shards |-> 0]
       /\ si' = [st |-> "H", age |-> 0, rec |-> RECOVER_W, n |-> 0]
       /\ coldRem' = 0 /\ streakRem' = 0 /\ hotFull' = FALSE /\ stall' = 0 /\ budget' = 0
       /\ nmDead' = FALSE /\ recs' = 0 /\ svc' = 0 /\ wkS' = FALSE /\ wkRun' = 0 /\ hbud' = 0
       /\ badConf' = bad1 /\ badConf2' = bad2
  ELSE /\ (IF TrackRec /\ pay /\ stall > TLCGet(3) THEN TLCSet(3, stall) /\ PrintT(<<"NEWREC", stall>>) ELSE TRUE)
       /\ exited' = FALSE
       /\ phase' = (phase + 1) % EPOCH
       /\ ring' = [c \in Chains |-> IF gone(c) THEN << EN, EN, EN >>
                                    ELSE << AgeE(r4[c][1], 1), AgeE(r4[c][2], 2), AgeE(r4[c][3], 3) >>]
       /\ tail' = [c \in Chains |-> IF gone(c) THEN {} ELSE
                     {[typ |-> x.typ, su |-> x.su - 1, sa |-> Min(x.sa + 1, SACAP), hk |-> x.hk] :
                          x \in {y \in t4[c] : y.su > 1}}]
       /\ liveAge' = Min(liveO + 1, LIVECAP)
       /\ pvAge' = [s \in Shards |-> IF s \in exS \/ shEx[s] THEN 0 ELSE Min(pv1[s] + 1, LIVECAP)]
       /\ lp' = IF lpN.on THEN [lpN EXCEPT !.pt = Min(lpN.pt + 1, LIVECAP), !.at = lpN.at + 1] ELSE LPOFF
       /\ aliveAge' = Min(alive1 + 1, N_EXIT)
       /\ wq' = wq1
       /\ shAl' = [s \in Shards |-> IF ~ShardExitOn \/ s \in exS \/ shEx[s] THEN 0 ELSE Min(shAl1[s] + 1, SHARD_EXIT)]
       /\ wqS' = [s \in Shards |-> wqS1[s] /\ s \notin exS]
       /\ shEx' = [s \in Shards |-> shEx[s] \/ s \in exS]
       /\ si' = IF siH THEN [s1 EXCEPT !.age = 0, !.rec = Min(s1.rec + 1, RECOVER_W)]
                ELSE [s1 EXCEPT !.age = Min(s1.age + 1, SICAP), !.rec = Min(s1.rec + 1, RECOVER_W)]
       /\ coldRem' = IF expiring THEN T_COLD ELSE Max(coldE - 1, 0)
       /\ streakRem' = IF expiring THEN STREAK ELSE Max(strE - 1, 0)
       /\ hotFull' = (hot1 /\ ~pay)
       /\ stall' = IF pay THEN 0 ELSE Min(stall + 1, StallCap)
       /\ stallS' = [s \in Shards |-> IF s \in exS \/ shEx[s] \/ payS(s) THEN 0 ELSE Min(stallS[s] + 1, StallCap)]
       /\ budget' = bud1
       /\ nmDead' = nmD /\ hbud' = hb1
       /\ badConf' = bad1 /\ badConf2' = bad2
       /\ recs' = IF longRec THEN Min(recs + 1, 2) ELSE recs
       /\ svc' = IF recs = 1 /\ pay /\ ~longRec THEN Min(svc + 1, SvcMax + 1) ELSE svc
       /\ wkS' = (RateWeeks > 0 /\ phase # EPOCH - 1 /\ (wkS \/ ~pay))
       /\ wkRun' = IF RateWeeks = 0 \/ phase # EPOCH - 1 THEN wkRun
                    ELSE IF wkS \/ ~pay THEN Min(wkRun + 1, RateWeeks) ELSE 0

\* enterShardExit needs shardCount >= 2 at entry: if every live shard qualifies on the same day, one stays
Fin4(r4, t4, S, s1, nmD, cold1, bud1, conf, early, ovw, pv1, pt1, wq1, wqS1, shAl1, exS0) ==
    \E keep \in (IF exS0 # {} /\ exS0 = LiveSh THEN {{s} : s \in exS0} ELSE {{}}) :
       Fin5(r4, t4, S, s1, nmD, cold1, bud1, conf, early, ovw, pv1, pt1, wq1, wqS1, shAl1, exS0 \ keep)
Fin3(r4, t4, S, s1, nmD, cold1, bud1, conf, early, ovw, pv1, wq1, wqS1, shAl1) ==
    Fin4(r4, t4, S, s1, nmD, cold1, bud1, conf, early, ovw, pv1,
         MinSet({pv1[s] : s \in LiveSh}),        \* latestMatured().t = max over live shards
         wq1, wqS1, shAl1, EXS0(pv1, shAl1))
Fin2(r4, t4, S, s1, nmD, cold1, bud1, conf, early, ovw, pv1, wq1, wqS1) ==
    Fin3(r4, t4, S, s1, nmD, cold1, bud1, conf, early, ovw, pv1, wq1, wqS1, SHAL1(wqS1))
Fin1(r4, t4, S, s1, nmD, cold1, bud1, conf, early, ovw, pv1, both) ==
    Fin2(r4, t4, S, s1, nmD, cold1, bud1, conf, early, ovw, pv1, WQ1(both), WQS1(both))
Fin(r4, t4, S, s1, nmD, cold1, bud1, ca, halt, conf, early, ovw) ==
    Fin1(r4, t4, S, s1, nmD, cold1, bud1, conf, early, ovw, PV1(halt, nmD), BothSet(r4, s1, nmD, ca))

\* v5 ghost: one of today's self-withdrawn stops was in effect when the pending provisional refresh was recorded
\* (WdOK: it had stood >= STOP_GRACE)
\* v6: an honest stop ended today by the honest withdrawal (sa >= HonDur >= STOP_GRACE: G-8 tail) unless the
\* adversary joins it today
HonEndSet(sK, sc, sj) == {cj \in Chains \X (1..3) : HonEnds(ring[cj[1]][cj[2]]) /\ ~(sK = "stop" /\ cj = <<sc, sj>>)}
HonEndT == \E c \in Chains : \E x \in tail[c] : HonEnds(x)
WdHit(wd, wt, he) == /\ GhostTw /\ lp.on
                 /\ \/ \E cj \in wd \cup he : ring[cj[1]][cj[2]].sa >= lp.at
                    \/ (wt /\ \E c \in Chains : \E x \in tail[c] : WdOK(x) /\ x.sa >= lp.at)
                    \/ (~HonQuick /\ \E c \in Chains : \E x \in tail[c] : HonEnds(x) /\ x.sa >= lp.at)

AnyChain == CHOOSE c \in Chains : TRUE
AnyBribe == CHOOSE t \in BribeTo \cup {"m"} : TRUE

\* today's ring after the adversary and the honest void (r3), after installs (r4), and the vo zone (t4)
R3(wd, bOn, bc, bj, bT, sK, sc, sj, sbd, hOn, hc, hj) ==
    Force([c \in Chains |-> R3C(c, wd, bOn, bc, bj, bT, sK, sc, sj, sbd, hOn, hc, hj)])
R4(r3, ty, nmD, cr) ==
    Force([c \in Chains |-> R4C(r3[c], c, IF c \in AdvChains THEN ty[c] ELSE "h", nmD, cr)])
T4(r3, nmD, cr, wt, relay) ==
    Force([c \in Chains |->
       IF relay /\ c = AnyChain
       THEN {x : x \in T4C(r3[c], c, nmD, cr, wt) \cup {[typ |-> "m", su |-> STOP_TTL, sa |-> 0, hk |-> "-"]}}
       ELSE T4C(r3[c], c, nmD, cr, wt)])

\* chains whose attacker members may co-sign a rotation today
RotEl(r3, nmD) ==
    IF CoopRot /\ phase = 0 /\ ~nmD
    THEN {c \in Chains : /\ c \notin OpsFail /\ r3[c][1].typ \in {"m", "M", "A"}
                         /\ r3[c][1].age <= MAX_AGE /\ r3[c][1].age >= EPOCH /\ ~ReC(r3[c][1], nmD)}
    ELSE {}
Installs(h, c, nmD, cr) == ReC(h, nmD) \/ RotC(h, c, nmD, cr)
\* chains whose attacker members' alive signature is a choice today
AlEl(r4) == {c \in Chains : r4[c][1].typ = "A" \/ (CoopAlive /\ r4[c][1].typ \in {"m", "M"})
                           \/ (c \in AdvAlive /\ r4[c][1].typ # "-")}

Stage3(r4, t4, nmD, cold1, bud1) ==
    \* round 4 reduction "maxalive" (README R4-2): every chain whose alive signature is the adversary's choice signs
    \E ca \in (IF AliveMax THEN {AlEl(r4)} ELSE SUBSET AlEl(r4)) :
    \E halt \in SUBSET (HaltShards \cap LiveSh) :
    \E siEv \in {"none", "bad", "rec"} :
    \E conf \in (IF "LAZY_CONFIRM" \in Mut /\ lp.on THEN BOOLEAN ELSE {TRUE}) :
    \E early \in (IF liveAge >= N_EXIT /\ aliveAge >= N_EXIT THEN BOOLEAN ELSE {FALSE}) :
    \E ovw \in (IF ObsOverwrite /\ lp.on THEN BOOLEAN ELSE {FALSE}) :
      /\ SIEvOK(siEv)
      /\ Fin(r4, t4, StopsOf(r4, t4), SI1(siEv), nmD, cold1, bud1, ca, halt, conf, early, ovw)

Stage2b(r3, wt, relay, nmD, cold1, bud1, cr, inst) ==
    \E ty \in {f \in [AdvChains -> AdvTypes] :
                 \A c \in AdvChains : IF c \in inst THEN f[c] \in Allow(c) ELSE f[c] = "h"} :
      Stage3(R4(r3, ty, nmD, cr), T4(r3, nmD, cr, wt, relay), nmD, cold1, bud1)

Stage2(r3, wt, relay, nmD, cold1, bud1) ==
    \E cr \in SUBSET RotEl(r3, nmD) :
      Stage2b(r3, wt, relay, nmD, cold1, bud1, cr, {c \in AdvChains : Installs(r3[c][1], c, nmD, cr)})

Next ==
    \/ exited /\ UNCHANGED vars
    \/ /\ ~exited
       /\ \E wd \in SUBSET WdSet :
          \E wt \in (IF \E c \in Chains : \E x \in tail[c] : WdOK(x) THEN BOOLEAN ELSE {FALSE}) :
          \E bOn \in (IF budget > 0 /\ BribeTo # {} THEN BOOLEAN ELSE {FALSE}) :
          \E bc \in (IF bOn THEN Chains ELSE {AnyChain}) :
          \E bj \in (IF bOn THEN 1..3 ELSE {1}) :
          \E bT \in (IF bOn THEN BribeTo ELSE {AnyBribe}) :
            /\ BribeOK(bOn, bc, bj, bT, wd)
            /\ \E sK \in ({"none", "stop"} \cup (IF "FREE_UNTIL" \in Mut THEN {"flash"} ELSE {})
                                          \cup (IF RelaySupply THEN {"relay"} ELSE {})) :
               \E sc \in (IF sK = "stop" THEN Chains ELSE {AnyChain}) :
               \E sj \in (IF sK = "stop" THEN 1..3 ELSE {1}) :
               \E sbd \in (IF sK = "stop" /\ BackDate THEN {0, 1} ELSE {0}) :
                 /\ StopOK(sK, sc, sj, sbd, wd, bOn, bc, bj, bT)
                 /\ \E hOn \in (IF hbud > 0 THEN BOOLEAN ELSE {FALSE}) :
                    \E hc \in (IF hOn THEN Chains ELSE {AnyChain}) :
                    \E hj \in (IF hOn THEN 1..3 ELSE {1}) :
                    /\ HonOK(hOn, hc, hj, wd, bOn, bc, bj, bT)
                    /\ \E kill \in (IF NMDeath /\ ~nmDead THEN BOOLEAN ELSE {FALSE}) :
                      Stage2(R3(wd, bOn, bc, bj, bT, sK, sc, sj, sbd, hOn, hc, hj), wt, sK = "relay", nmDead \/ kill,
                             (IF (WdTail \/ "WD_TAIL" \in Mut)
                                 /\ (wd # {} \/ wt \/ (~HonQuick /\ (HonEndSet(sK, sc, sj) # {} \/ HonEndT))) THEN T_COLD + 1
                              ELSE IF sK = "flash" THEN T_COLD ELSE coldRem)
                             + (IF WdHit(wd, wt, IF HonQuick THEN {} ELSE HonEndSet(sK, sc, sj)) THEN 10 ELSE 0)
                             + 100 * (IF hOn THEN hbud - 1 ELSE hbud),
                             IF bOn THEN budget - Cost(ring[bc][bj].typ, bT) ELSE budget)

Spec == Init /\ [][Next]_vars
FairSpec == Spec /\ WF_vars(Next)

---------------------------------------------------------------------------
InvNoExit      == ~exited
InvStall       == stall <= StallMax
InvShardStall  == \A s \in Shards : stallS[s] <= StallMax     \* no shard "frozen but neither exited nor shard-exited"
InvNoShardExit == \A s \in Shards : ~shEx[s]
InvConfirm     == ~badConf
InvConfirmP    == ~badConf2     \* C.2 #12
InvDuty        == ~(recs >= 2 /\ svc <= SvcMax)
InvRate        == RateWeeks = 0 \/ wkRun < RateWeeks
ExitLatch      == [][exited => exited']_vars
ShardExitLatch == [][\A s \in Shards : (shEx[s] /\ ~exited') => shEx'[s]]_vars
LiveService    == []<>(stall = 0 \/ exited)
\* C.1 #1: an honest-origin stop (H or J) is no longer in effect VLAT + 1 days after its condition went
\* (reachable sa of such a stop under PARTIAL: <= HonDur + VLAT, the morning of the void)
InvHold        == /\ \A c \in Chains : \A j \in 1..3 :
                        (ring[c][j].hk # "-" /\ ring[c][j].su > 0) => ring[c][j].sa <= HonDur + VLAT
                  /\ \A c \in Chains : \A x \in tail[c] : x.hk # "-" => x.sa <= HonDur + VLAT
\* round 4 reduction "noalive" (README R4-2): with CoopAlive = FALSE the alive clock is passive; exit needs liveAge >= 35
InvLive10      == liveAge <= 10
InvLive20      == liveAge <= 20
=============================================================================

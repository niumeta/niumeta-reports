------------------------------- MODULE CoreV3 -------------------------------
(***************************************************************************)
(* ES-D11-CORE v3 bridge core: stop / void / ban, epoch ring ageing and    *)
(* aged re-anchor, observe / confirmLive, replenish / pay, alive           *)
(* co-signature, SI exit gate with upper bounds, irreversible exit latch.  *)
(*                                                                         *)
(* TIME ABSTRACTION.  One step of Next is one DAY.  Every v3 constant that *)
(* this module uses is an integral number of days (24 h, 72 h, 7 d, 26 d,  *)
(* 30 d, 35 d, 51 d ...), so thresholds are represented exactly.  What is  *)
(* abstracted is the order of events inside one day; the fixed order is    *)
(*   adversary (bribe, stop) -> honest (void, rotate, alive) -> keepers    *)
(*   (re-anchor, SI poke, [enterExit front-run, optional], confirmLive,    *)
(*    observe, markAlive, enterExit, replenish, pay) -> clocks advance.    *)
(* All clocks are RELATIVE (ages / remaining days, saturated at the first  *)
(* value above the largest threshold they are compared with), so the       *)
(* reachable state space is finite WITHOUT a horizon: an invariant that    *)
(* holds here holds for runs of any length.                                *)
(*                                                                         *)
(* Epoch composition types (design 1.3):                                   *)
(*   h : honest can act, attacker cannot stop                              *)
(*   m : attacker >= T_stop, < majority  (stop is voidable by the epoch)   *)
(*   M : attacker >= majority, < T_act   (stop cannot be voided; no action)*)
(*   A : attacker >= T_act               (captured at action threshold)    *)
(* Type b (nobody can act, no stop) is behaviourally contained in m.       *)
(***************************************************************************)
EXTENDS Integers, FiniteSets

CONSTANTS
    \* @type: Set(SHARD);
    Shards,
    \* @type: Set(<<SHARD, Int>>);
    AdvChains,      \* chains whose epochs the adversary may compose (others always h)
    \* @type: Set(<<SHARD, Int>>);
    OpsFail,        \* chains whose honest operators never rotate / never sign alive (L17)
    \* @type: Set(Str);
    AllowD1,        \* types the adversary may pick for a new D1 epoch on an AdvChain
    \* @type: Set(Str);
    AllowD2,
    \* @type: Bool;
    CanHalt,        \* adversary may withhold NiuMeta proven-time advance (D1 captured)
    \* @type: Int;
    Budget,         \* total adaptive-corruption budget (never replenished)
    \* @type: Set(Str);
    BribeTo,        \* target types of a bribe: subset of {"m","M"}; cost h->m 1, h->M 2, m->M 1
    \* @type: Int;
    VLAT,           \* honest void latency in days (design hard limit: < STOP_GRACE)
    \* @type: Bool;
    BackDate,       \* stop may be issued with issuedAt = now - STOP_ISSUE_WINDOW
    \* @type: Set(Str);
    Mut,            \* mutants: FREE_UNTIL, GRACE_IMMEDIATE, SI_UNBOUNDED, NO_SI_GATE,
                    \*          NO_RECOVER_W, LAZY_CONFIRM
    \* @type: Str;
    SIMode,         \* "none" | "window" (episode ends inside 72 h + 30 d) | "forever"
    \* @type: Str;
    Alive3SI,       \* ALIVE-3 SI reason bound: "gate" (v3 text 9.6: same bound as the
                    \* contract gate) | "window" (72 h / 30 d only: what the v3 Python model does)
    \* @type: Int;
    Alive3ReCap,    \* 0 = v3 text (pending aged re-anchor is always an ALIVE-3 reason);
                    \* k > 0 = proposed fix: reason valid only while lastLiveAt is <= k days stale
    \* @type: Int;
    ConfHi,         \* confirmLive window upper bound in days after liveProvAt
                    \* (v3 text: STOP_TTL - STOP_ISSUE_WINDOW = 6; proposed fix: 5)
    \* @type: Bool;
    ReanchorOK,     \* aged re-anchor can be carried out (FALSE: e.g. D1 roster < 129, L-2)
    \* @type: Bool;
    NMDeath,        \* NiuMeta may halt for good at any time (L16)
    \* @type: Bool;
    ObsOverwrite,   \* TRUE = v3 text: observe() under a young stop overwrites a pending provisional
                    \* refresh (liveProvisional, liveProvAt); FALSE = proposed fix: it keeps the pending one
    \* @type: Bool;
    RecoverResets,  \* FALSE = v3 text (enterExit needs now - SI.recoveredAt >= 2 d);
                    \* TRUE = proposed fix: exit clock (a) is measured from max(lastLiveAt, SI.recoveredAt)
    \* @type: Bool;
    RelaySupply,    \* environment abstraction of "many shards": once a day the adversary may issue a
                    \* fresh, un-banned minority (type m) stop from some epoch outside the modelled rings
    \* @type: Bool;
    HardHeadOnly,   \* state-space reduction for profiles with un-voidable epochs (M / A): an un-voidable
                    \* entry act[1..2] may stop only if act[0] of its chain cannot (see README, reduction R-3)
    \* @type: Int;
    WeekOff,        \* phase (day of the epoch week) at which the Ethereum alive-week starts
    \* @type: Int;
    StallCap,       \* saturation of the stall counter
    \* @type: Int;
    StallMax        \* bound asserted by InvStall

VARIABLES
    \* @type: Int;
    phase,          \* day inside the 7-day epoch period; a new epoch is committed at 0
    \* @type: <<SHARD, Int>> -> Seq({ typ: Str, age: Int, su: Int, sa: Int, ban: Bool });
    ring,           \* <<act[0], act[1], act[2]>> of each chain
    \* @type: <<SHARD, Int>> -> Set({ typ: Str, su: Int, sa: Int });
    tail,           \* vo zone: in-effect stops of entries that left act
    \* @type: Int;
    liveAge,        \* now - Vault.lastLiveAt
    \* @type: Int;
    ptAge,          \* now - latestMatured().t
    \* @type: { on: Bool, pt: Int, at: Int, tn: Bool };
    lp,             \* provisional refresh: age of liveProvisional, age of liveProvAt, ghost taint
    \* @type: Int;
    aliveAge,       \* now - CRV.lastAliveAt
    \* @type: Bool;
    wq,             \* alive quorum already reached in the current week
    \* @type: { st: Str, age: Int, rec: Int, n: Int };
    si,             \* SI: H / W (badSince) / P (provisionalSince); rec = now - recoveredAt
    \* @type: Int;
    coldRem,        \* days left of "un-voided stop ended < T_COLD ago" (replenish gate)
    \* @type: Int;
    streakRem,      \* days left of "stood stop ended < LIVE_STREAK ago" (observe gate)
    \* @type: Bool;
    hotFull,        \* hot vault holds the daily allowance
    \* @type: Int;
    stall,          \* days since the last payment (0 = paid today)
    \* @type: Int;
    budget,
    \* @type: Bool;
    exited,         \* Vault.exitAt != 0
    \* @type: Bool;
    nmDead,
    \* @type: Bool;
    badConf         \* ghost: lastLiveAt advanced on a refresh taken while an un-voidable stop was in effect
                    \* (confirmed provisional refresh, or - only possible under GRACE_IMMEDIATE - a direct one)

vars == <<phase, ring, tail, liveAge, ptAge, lp, aliveAge, wq, si, coldRem, streakRem,
          hotFull, stall, budget, exited, nmDead, badConf>>

---------------------------------------------------------------------------
(* v3 constants, in days *)
T_COLD        == 3     \* 72 h
STOP_TTL      == 7
ISSUE_W       == 1     \* STOP_ISSUE_WINDOW
GRACE         == 1     \* STOP_GRACE 24 h
STREAK        == 7     \* LIVE_STREAK
N_EXIT        == 35
MAX_AGE       == 26    \* CRV_MAX_AGE
UNBOND        == 30    \* CRV_UNBOND
TL_RE         == 21    \* CHAINOP_TIMELOCK
AGED_STOP_MAX == 51
EPOCH         == 7
ALIVE_POL     == 14    \* ALIVE-2
SI_GAP        == 3     \* SOLVENCY_CONFIRM_GAP
PROV_FIN      == 30    \* PROVISIONAL_FINALIZE
RECOVER_W     == 2     \* enterExit: now - SI.recoveredAt >= 2 d
REANCHOR_AT   == MAX_AGE + 1 + TL_RE   \* aged at 27, proposed at once, ready 21 d later

\* TLC evaluates [x \in S |-> e] lazily and re-evaluates e on every application; comparing the
\* function with itself makes TLC materialise it once.  Force(f) = f (pure performance device).
Force(f) == IF f = f THEN f ELSE f

Min(a, b) == IF a < b THEN a ELSE b
Max(a, b) == IF a > b THEN a ELSE b

Chains  == Shards \X {1, 2}
AGECAP  == AGED_STOP_MAX + 1
SACAP   == Max(Max(GRACE, VLAT), IF "LAZY_CONFIRM" \in Mut THEN ConfHi + 1 ELSE 0)
SICAP   == PROV_FIN + N_EXIT
LIVECAP == Max(N_EXIT, Alive3ReCap + 1)   \* saturation of liveAge / ptAge
RECCAP  == IF RecoverResets THEN N_EXIT ELSE RECOVER_W   \* saturation of now - SI.recoveredAt

\* @typeAlias: entry = { typ: Str, age: Int, su: Int, sa: Int, ban: Bool };
\* @typeAlias: stoprec = { typ: Str, su: Int, sa: Int };
\* @typeAlias: chain = <<SHARD, Int>>;
\* @typeAlias: sirec = { st: Str, age: Int, rec: Int, n: Int };
CoreV3_aliases == TRUE

\* @type: $entry;
EN        == [typ |-> "-", age |-> 0, su |-> 0, sa |-> 0, ban |-> FALSE]
\* @type: (Str, Int) => $entry;
New(T, a) == [typ |-> T, age |-> a, su |-> 0, sa |-> 0, ban |-> FALSE]
LPOFF     == [on |-> FALSE, pt |-> 0, at |-> 0, tn |-> FALSE]

AdvTypes == AllowD1 \cup AllowD2 \cup {"h"}
\* @type: $chain => Set(Str);
Allow(c) == IF c[2] = 1 THEN AllowD1 ELSE AllowD2

\* ring[c] is the tuple <<act[0], act[1], act[2]>>; index 1 is the newest epoch.
\* stop(c, j, issuedAt, S): |S| >= T_stop, S not banned, age limits (v3 4.5.3, L-2)
\* @type: ($entry, Int) => Bool;
CanStop(e, j) == /\ e.typ \in {"m", "M", "A"}
                 /\ ~e.ban
                 /\ e.age <= (IF j = 1 THEN AGED_STOP_MAX ELSE UNBOND)

Cost(from, to) == IF from = "h" /\ to = "m" THEN 1
                  ELSE IF from = "h" /\ to = "M" THEN 2
                  ELSE IF from = "m" /\ to = "M" THEN 1 ELSE 1000

BribeOK(bOn, bc, bj, bT) ==
    bOn => LET e == ring[bc][bj] IN
           /\ e.typ \in {"h", "m"} /\ ~e.ban
           /\ Cost(e.typ, bT) <= budget
           /\ (bj = 1 \/ e.age <= UNBOND)

\* entry (c, j) as the adversary's stop sees it (after today's bribe)
\* @type: ($chain, Int, Bool, $chain, Int, Str) => $entry;
EB(c, j, bOn, bc, bj, bT) ==
    IF bOn /\ c = bc /\ j = bj THEN [ring[c][j] EXCEPT !.typ = bT] ELSE ring[c][j]

StopOK(sK, sc, sj, sbd, bOn, bc, bj, bT) ==
    IF sK = "none" THEN TRUE
    ELSE IF sK = "stop" THEN
        LET e == EB(sc, sj, bOn, bc, bj, bT) IN
        /\ CanStop(e, sj)
        /\ e.su < STOP_TTL - sbd
        /\ ((HardHeadOnly /\ sj > 1 /\ e.typ \in {"M", "A"}) =>
               ~(LET h == EB(sc, 1, bOn, bc, bj, bT) IN h.typ \in {"M", "A"} /\ CanStop(h, 1)))
        /\ (sbd = 1 => (BackDate /\ (e.typ # "m" \/ VLAT > GRACE)))
    ELSE IF sK = "relay" THEN RelaySupply /\ VLAT >= 1
    ELSE \* "flash": v2 caller-chosen until (B-1); needs any eligible signer set
        /\ "FREE_UNTIL" \in Mut
        /\ (\E c \in Chains : \E j \in 1..3 : CanStop(EB(c, j, bOn, bc, bj, bT), j))

\* resume(c, i, R): same epoch, |R| > stopCount, >= majority: only type m has such an R
\* @type: { typ: Str, su: Int, sa: Int, a } => Bool;
Voidable(x) == x.typ = "m" /\ x.su > 0 /\ x.sa >= VLAT

\* one entry through: bribe -> stop -> honest void
\* @type: ($entry, Bool, Str, Bool, Int) => $entry;
E3(e, isB, bT, isS, sbd) ==
    LET a == IF isB THEN [e EXCEPT !.typ = bT] ELSE e
        b == IF isS THEN [a EXCEPT !.su = STOP_TTL - sbd, !.sa = IF a.su > 0 THEN a.sa ELSE 0] ELSE a
    IN  IF Voidable(b) THEN [b EXCEPT !.su = 0, !.sa = 0, !.ban = TRUE] ELSE b

\* @type: ($chain, Bool, $chain, Int, Str, Str, $chain, Int, Int) => Seq($entry);
R3C(c, bOn, bc, bj, bT, sK, sc, sj, sbd) ==
    LET isb(j) == bOn /\ c = bc /\ j = bj
        iss(j) == sK = "stop" /\ c = sc /\ j = sj
    IN  << E3(ring[c][1], isb(1), bT, iss(1), sbd),
           E3(ring[c][2], isb(2), bT, iss(2), sbd),
           E3(ring[c][3], isb(3), bT, iss(3), sbd) >>

\* new heads: aged re-anchor (no co-signature, no veto, value = latest committed epoch) / rotation
\* @type: ($entry, Bool) => Bool;
ReC(h, nmD)     == ReanchorOK /\ ~nmD /\ h.age >= REANCHOR_AT
\* @type: ($entry, $chain, Bool) => Bool;
RotC(h, c, nmD) == /\ phase = 0 /\ ~nmD /\ c \notin OpsFail
                   /\ h.typ \in {"h", "A"} /\ h.age <= MAX_AGE /\ h.age >= EPOCH

\* @type: (Seq($entry), $chain, Str, Bool) => Seq($entry);
R4C(rc, c, T, nmD) ==
    IF ReC(rc[1], nmD) THEN << New(T, phase), EN, EN >>
    ELSE IF RotC(rc[1], c, nmD) THEN << New(T, 0), rc[1], rc[2] >>
    ELSE rc

\* @type: $entry => $stoprec;
TR(e) == [typ |-> e.typ, su |-> e.su, sa |-> e.sa]

\* @type: (Seq($entry), $chain, Bool) => Set($stoprec);
T4C(rc, c, nmD) ==
    LET keep == {x \in tail[c] : ~Voidable(x)}
        psh  == IF ReC(rc[1], nmD) THEN {rc[1], rc[2], rc[3]}
                ELSE IF RotC(rc[1], c, nmD) THEN {rc[3]} ELSE {}
    IN  {x : x \in keep \cup {TR(e) : e \in {y \in psh : y.su > 0}}}

\* every in-effect, un-voided stop (CRV: act entries and vo zone of all non-retired chains)
\* @type: ($chain -> Seq($entry), $chain -> Set($stoprec)) => Set($stoprec);
StopsOf(r4, t4) ==
    {x : x \in UNION {t4[c] \cup {TR(r4[c][j]) : j \in {k \in 1..3 : r4[c][k].su > 0}} : c \in Chains}}

SIEvOK(ev) ==
    IF ev = "none" THEN TRUE
    ELSE IF ev = "bad" THEN SIMode # "none" /\ si.st = "H" /\ si.n < 1
    ELSE SIMode = "window" /\ si.st \in {"W", "P"}

\* SI state machine, poke is eager
\* @type: Str => $sirec;
SI1(siEv) ==
    IF siEv = "bad" THEN [st |-> "W", age |-> 0, rec |-> si.rec, n |-> si.n + 1]
    ELSE IF siEv = "rec" THEN [st |-> "H", age |-> 0, rec |-> 0, n |-> si.n]
    ELSE IF si.st = "W" /\ si.age >= SI_GAP THEN [si EXCEPT !.st = "P", !.age = 0]
    ELSE IF si.st = "P" /\ si.age >= PROV_FIN /\ SIMode = "window"
         THEN [st |-> "H", age |-> 0, rec |-> 0, n |-> si.n]
    ELSE si

\* ALIVE-3 SI reason
\* @type: $sirec => Bool;
SIReason(s1) ==
    IF "SI_UNBOUNDED" \in Mut THEN s1.st # "H"
    ELSE IF Alive3SI = "gate"
         THEN \/ (s1.st = "W" /\ s1.age < SI_GAP + N_EXIT)
              \/ (s1.st = "P" /\ s1.age < PROV_FIN + N_EXIT)
    ELSE \/ s1.st = "W"
         \/ (s1.st = "P" /\ s1.age < PROV_FIN)

\* honest alive co-signature (ALIVE-2 / ALIVE-3) + adversary's A heads; TRUE iff quorum today
\* @type: ($chain -> Seq($entry), $sirec, Bool, Bool) => Bool;
Quorum(r4, s1, nmD, aSign) ==
    LET pendRe == ReanchorOK /\ ~nmD /\ (\E c \in Chains : r4[c][1].age > MAX_AGE)
        policy == \/ liveAge <= ALIVE_POL
                  \/ SIReason(s1)
                  \/ (pendRe /\ (Alive3ReCap = 0 \/ liveAge <= Alive3ReCap))
        signs(c) == LET e == r4[c][1] IN
                    /\ e.age <= MAX_AGE /\ ~nmD /\ c \notin OpsFail
                    /\ \/ (e.typ = "h" /\ policy)
                       \/ (e.typ = "A" /\ aSign)
    IN  2 * Cardinality({s \in Shards : signs(<<s, 1>>) /\ signs(<<s, 2>>)}) > Cardinality(Shards)

\* @type: $sirec => Bool;
SIGate(s1) ==
    /\ IF "NO_SI_GATE" \in Mut THEN TRUE
       ELSE IF "SI_UNBOUNDED" \in Mut THEN s1.st = "H"
       ELSE /\ (s1.st = "W" => s1.age >= SI_GAP + N_EXIT)
            /\ (s1.st = "P" => s1.age >= PROV_FIN + N_EXIT)
    /\ ("NO_RECOVER_W" \in Mut \/ s1.rec >= RECCAP)

\* @type: ($entry, Int) => $entry;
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
    /\ \A c \in Chains : \A x \in tail[c] : x.su \in 1..STOP_TTL /\ x.sa \in 0..SACAP
    /\ liveAge \in 0..LIVECAP /\ ptAge \in 0..LIVECAP /\ aliveAge \in 0..N_EXIT
    /\ lp.pt \in 0..LIVECAP /\ lp.at \in 0..(ConfHi + 1)
    /\ si.st \in {"H", "W", "P"} /\ si.age \in 0..SICAP /\ si.rec \in 0..RECCAP /\ si.n \in 0..1
    /\ coldRem \in 0..T_COLD /\ streakRem \in 0..STREAK
    /\ stall \in 0..StallCap /\ budget \in 0..Budget

Init ==
    /\ phase = 0
    /\ ring = [c \in Chains |-> << New("h", 0), New("h", 7), New("h", 14) >>]
    /\ tail = [c \in Chains |-> {}]
    /\ liveAge = 0 /\ ptAge = 0 /\ lp = LPOFF
    /\ aliveAge = 0 /\ wq = FALSE
    /\ si = [st |-> "H", age |-> 0, rec |-> RECCAP, n |-> 0]
    /\ coldRem = 0 /\ streakRem = 0
    /\ hotFull = FALSE /\ stall = 0
    /\ budget = Budget
    /\ exited = FALSE /\ nmDead = FALSE /\ badConf = FALSE

---------------------------------------------------------------------------
\* keepers + clocks, given today's ring r4 / vo zone t4 / in-effect stops S
\* @type: ($chain -> Seq($entry), $chain -> Set($stoprec), Set($stoprec), $sirec, Bool, Int, Int, Bool, Bool, Bool, Bool, Bool) => Bool;
Fin(r4, t4, S, s1, nmD, cold1, bud1, wq1, halt, conf, early, ovw) ==
  LET
    inEff  == S # {}
    stood1 == \E x \in S : x.sa >= GRACE
    siH    == s1.st = "H"
    alive1 == IF wq1 THEN 0 ELSE aliveAge
    pt1    == IF halt \/ nmD THEN ptAge ELSE 0
    hard   == \E x \in S : x.typ \in {"M", "A"}
    \* v3 text: observe() under a young stop replaces a pending provisional refresh and restarts its
    \* 24 h clock; anybody may do that just before confirmLive becomes callable
    ovwOK  == /\ ovw /\ lp.on /\ siH /\ streakRem = 0 /\ ~stood1 /\ inEff
              /\ "GRACE_IMMEDIATE" \notin Mut /\ pt1 < liveAge /\ pt1 < lp.pt
    \* confirmLive: discard iff CRV.inEffectSinceMin() <= liveProvAt
    doConf == ~ovwOK /\ lp.on /\ lp.at >= GRACE /\ lp.at <= ConfHi /\ conf
    confOK == doConf /\ ~(\E x \in S : x.sa >= lp.at)
    liveC  == IF confOK THEN Min(liveAge, lp.pt) ELSE liveAge
    lpC    == IF ovwOK THEN [on |-> TRUE, pt |-> pt1, at |-> 0, tn |-> hard]
              ELSE IF doConf \/ (lp.on /\ lp.at >= ConfHi) THEN LPOFF ELSE lp
    \* observe: CRV.observeBlocked() = stood stop in effect, or one ended < LIVE_STREAK ago
    canObs == /\ siH /\ streakRem = 0 /\ ~stood1
              /\ pt1 < liveC /\ (lpC.on => pt1 < lpC.pt)
    prov   == canObs /\ inEff /\ "GRACE_IMMEDIATE" \notin Mut
    liveO  == IF canObs /\ ~prov THEN pt1 ELSE liveC
    lpO    == IF prov /\ (ObsOverwrite \/ ~lpC.on) THEN [on |-> TRUE, pt |-> pt1, at |-> 0, tn |-> hard]
              ELSE lpC
    \* enterExit is permissionless: besides the eager call after the other keepers, anybody may
    \* front-run today's confirmLive / observe / markAlive with it (start-of-day clocks)
    exitNow == \/ (early /\ liveAge >= N_EXIT /\ aliveAge >= N_EXIT /\ SIGate(s1))
               \/ (liveO >= N_EXIT /\ alive1 >= N_EXIT /\ SIGate(s1))
    \* replenish, pay
    hot1   == hotFull \/ (~inEff /\ cold1 = 0)
    pay    == hot1 /\ ~inEff /\ siH /\ pt1 <= 1 /\ ~nmD
    expiring == \E x \in S : x.su = 1
  IN
  IF exitNow
  THEN /\ exited' = TRUE
       /\ phase' = 0
       /\ ring' = [c \in Chains |-> << EN, EN, EN >>]
       /\ tail' = [c \in Chains |-> {}]
       /\ liveAge' = 0 /\ ptAge' = 0 /\ lp' = LPOFF /\ aliveAge' = 0 /\ wq' = FALSE
       /\ si' = [st |-> "H", age |-> 0, rec |-> RECCAP, n |-> 0]
       /\ coldRem' = 0 /\ streakRem' = 0 /\ hotFull' = FALSE /\ stall' = 0 /\ budget' = 0
       /\ nmDead' = FALSE
       /\ badConf' = (badConf \/ (confOK /\ lp.tn) \/ (canObs /\ ~prov /\ hard))
  ELSE /\ exited' = FALSE
       /\ phase' = (phase + 1) % EPOCH
       /\ ring' = [c \in Chains |-> << AgeE(r4[c][1], 1), AgeE(r4[c][2], 2), AgeE(r4[c][3], 3) >>]
       /\ tail' = [c \in Chains |->
                     {[typ |-> x.typ, su |-> x.su - 1, sa |-> Min(x.sa + 1, SACAP)] :
                          x \in {y \in t4[c] : y.su > 1}}]
       /\ liveAge' = Min(liveO + 1, LIVECAP)
       /\ ptAge' = Min(pt1 + 1, LIVECAP)
       /\ lp' = IF lpO.on THEN [lpO EXCEPT !.pt = Min(lpO.pt + 1, LIVECAP), !.at = lpO.at + 1] ELSE LPOFF
       /\ aliveAge' = Min(alive1 + 1, N_EXIT)
       /\ wq' = wq1
       /\ si' = IF siH THEN [s1 EXCEPT !.age = 0, !.rec = Min(s1.rec + 1, RECCAP)]
                ELSE [s1 EXCEPT !.age = Min(s1.age + 1, SICAP), !.rec = Min(s1.rec + 1, RECCAP)]
       /\ coldRem' = IF expiring THEN T_COLD ELSE Max(cold1 - 1, 0)
       /\ streakRem' = IF expiring THEN STREAK ELSE Max(streakRem - 1, 0)
       /\ hotFull' = (hot1 /\ ~pay)
       /\ stall' = IF pay THEN 0 ELSE Min(stall + 1, StallCap)
       /\ budget' = bud1
       /\ nmDead' = nmD
       /\ badConf' = (badConf \/ (confOK /\ lp.tn) \/ (canObs /\ ~prov /\ hard))

\* canonical dummy values keep the choice space free of duplicates
AnyChain == CHOOSE c \in Chains : TRUE
AnyBribe == CHOOSE t \in BribeTo \cup {"m"} : TRUE

\* installs + alive, given r3 (ring after adversary and honest void)
\* @type: ($chain -> Seq($entry), $chain -> Str, Bool, Int, Int, Bool, Bool, Str, Bool, Bool, Bool, Bool) => Bool;
Mid(r3, ty, nmD, cold1, bud1, aSign, halt, siEv, conf, early, ovw, relay) ==
  LET r4  == Force([c \in Chains |-> R4C(r3[c], c, IF c \in AdvChains THEN ty[c] ELSE "h", nmD)])
      t4  == Force([c \in Chains |->
                 IF relay /\ c = AnyChain
                 THEN {x : x \in T4C(r3[c], c, nmD) \cup {[typ |-> "m", su |-> STOP_TTL, sa |-> 0]}}
                 ELSE T4C(r3[c], c, nmD)])
      s1  == SI1(siEv)
      wq1 == (IF phase = WeekOff THEN FALSE ELSE wq) \/ Quorum(r4, s1, nmD, aSign)
  IN  Fin(r4, t4, StopsOf(r4, t4), s1, nmD, cold1, bud1, wq1, halt, conf, early, ovw)

Day(bOn, bc, bj, bT, sK, sc, sj, sbd, ty, aSign, halt, siEv, kill, conf, early, ovw) ==
    Mid(Force([c \in Chains |-> R3C(c, bOn, bc, bj, bT, sK, sc, sj, sbd)]),
        ty, nmDead \/ kill,
        IF sK = "flash" THEN T_COLD ELSE coldRem,
        IF bOn THEN budget - Cost(ring[bc][bj].typ, bT) ELSE budget,
        aSign, halt, siEv, conf, early, ovw, sK = "relay")


\* does chain c get a new head today (so that the adversary's type choice matters)?
\* @type: ($entry, $chain) => Bool;
Installs(h, c) == \/ (ReanchorOK /\ h.age >= REANCHOR_AT)
                  \/ (phase = 0 /\ c \notin OpsFail /\ h.typ \in {"h", "A"} /\ h.age <= MAX_AGE /\ h.age >= EPOCH)

Next ==
    \/ exited /\ UNCHANGED vars
    \/ /\ ~exited
       /\ \E bOn \in (IF budget > 0 /\ BribeTo # {} THEN BOOLEAN ELSE {FALSE}) :
          \E bc \in (IF bOn THEN Chains ELSE {AnyChain}) :
          \E bj \in (IF bOn THEN 1..3 ELSE {1}) :
          \E bT \in (IF bOn THEN BribeTo ELSE {AnyBribe}) :
            /\ BribeOK(bOn, bc, bj, bT)
            /\ \E sK \in ({"none", "stop"} \cup (IF "FREE_UNTIL" \in Mut THEN {"flash"} ELSE {})
                                          \cup (IF RelaySupply THEN {"relay"} ELSE {})) :
               \E sc \in (IF sK = "stop" THEN Chains ELSE {AnyChain}) :
               \E sj \in (IF sK = "stop" THEN 1..3 ELSE {1}) :
               \E sbd \in (IF sK = "stop" /\ BackDate THEN {0, 1} ELSE {0}) :
                 /\ StopOK(sK, sc, sj, sbd, bOn, bc, bj, bT)
                 /\ \E ty \in {f \in [AdvChains -> AdvTypes] :
                                 \A c \in AdvChains :
                                    IF Installs(EB(c, 1, bOn, bc, bj, bT), c)
                                    THEN f[c] \in Allow(c)
                                    ELSE f[c] = "h"} :
                    \E aSign \in (IF "A" \in AdvTypes THEN BOOLEAN ELSE {FALSE}) :
                    \E halt \in (IF CanHalt THEN BOOLEAN ELSE {FALSE}) :
                    \E siEv \in {"none", "bad", "rec"} :
                    \E kill \in (IF NMDeath /\ ~nmDead THEN BOOLEAN ELSE {FALSE}) :
                    \E conf \in (IF "LAZY_CONFIRM" \in Mut /\ lp.on THEN BOOLEAN ELSE {TRUE}) :
                    \E early \in (IF liveAge >= N_EXIT /\ aliveAge >= N_EXIT THEN BOOLEAN ELSE {FALSE}) :
                    \E ovw \in (IF ObsOverwrite /\ lp.on THEN BOOLEAN ELSE {FALSE}) :
                      /\ SIEvOK(siEv)
                      /\ Day(bOn, bc, bj, bT, sK, sc, sj, sbd, ty, aSign, halt, siEv, kill, conf, early, ovw)

Spec == Init /\ [][Next]_vars
\* a day always passes (used only for the temporal property LiveService)
FairSpec == Spec /\ WF_vars(Next)

---------------------------------------------------------------------------
(* Properties *)
InvNoExit     == ~exited                    \* minorities cannot force exit (I-30)
InvStall      == stall <= StallMax          \* no "frozen but not exited" beyond StallMax days
InvConfirm    == ~badConf                   \* I-18(b'): a refresh under a stop that stood is never confirmed
ExitLatch     == [][exited => exited']_vars \* exitAt is irreversible
\* unbounded liveness: on every run, payment recurs or the vault exits
LiveService   == []<>(stall = 0 \/ exited)
=============================================================================

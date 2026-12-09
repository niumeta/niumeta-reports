----------------------------- MODULE CoreV3Veto -----------------------------
(***************************************************************************)
(* ES-D11-CORE v3 4.5.3 (H-1 / R-18): veto, same-epoch voidVeto, cancel    *)
(* and execute race on ONE queued proposal on ONE chain, plus the ban      *)
(* table shared between stop and veto.  One step = one day; the proposal   *)
(* lives at most HOT_TIMELOCK + PENDING_EXPIRY = 51 days, so absolute time *)
(* 0..H is a natural (not an artificial) horizon.                          *)
(*                                                                         *)
(*   issue  : act[j], >= T_stop un-banned signers; j = 0 or age <= 27 d    *)
(*   valid  : not voided and (epoch is act[0] or now <= max(snap + 30 d,   *)
(*            since + 72 h))                                               *)
(*   void   : same epoch, majority, only while the veto is valid; signers  *)
(*            banned (shared with stop); lastVoidAt = now                  *)
(*   cancel : some valid veto has stood VETO_GRACE = 72 h                  *)
(*   exec   : timelock over, not expired, no valid veto,                   *)
(*            now >= lastVoidAt + VOID_DELAY (72 h)                        *)
(***************************************************************************)
EXTENDS Integers, Sequences, FiniteSets

CONSTANTS
    NC,         \* number of chains whose epochs may veto (Phase 0: 2 = D1 + D2 of the one shard)
    Scen,       \* "live" : honest proposal, adversary holds epoch minorities (types h / m)
                \* "safe" : malicious authorised proposal (two newest epochs A), honest old epoch vetoes
    HonAge0,    \* "safe": age in days of the honest old epoch at t = 0
    Budget,     \* "live": number of older, still bonded epochs the adversary may corrupt to >= T_stop
    StaticM,    \* "live": may the adversary pick type m for a newly committed epoch (static minority)?
    WithStop,   \* "live": minority epochs may also issue a stop (only needed for the shared-ban property V4)
    VLAT,       \* honest void latency (days)
    Mut         \* CANCEL_ANY, NO_ISSUE_LIMIT, NO_LAPSE, VOID_BONDED, NO_AGE, NO_VOID_DELAY, SEPARATE_BAN

VARIABLES t, eps, vetoes, lastVoid, st, budget, stopAt, voidedE, lateAct

vars == <<t, eps, vetoes, lastVoid, st, budget, stopAt, voidedE, lateAct>>

EPOCH  == 7
UNBOND == 30      \* CRV_UNBOND
VG     == 3       \* VETO_GRACE
VD     == 3       \* VOID_DELAY
TL     == 21      \* HOT_TIMELOCK
EXPIRY == 30      \* PENDING_EXPIRY
H      == TL + EXPIRY + 1
NEVER  == -1000
CH     == 1..NC

Max(a, b) == IF a > b THEN a ELSE b
ActOf(e)  == {i \in 1..Len(e) : i > Len(e) - 3}

\* e is the epoch sequence of the veto's chain
Valid(v, e) == /\ ~v.voided
               /\ \/ v.i = Len(e)
                  \/ "NO_LAPSE" \in Mut
                  \/ t <= Max(e[v.i].snap + UNBOND, v.since + VG)

CanIssue(i, e) == /\ i \in ActOf(e)
                  /\ \/ i = Len(e)
                     \/ t - e[i].snap <= (IF "NO_ISSUE_LIMIT" \in Mut THEN UNBOND ELSE UNBOND - VG)

CanVoid(v, e) == /\ ~v.voided
                 /\ IF "NO_AGE" \in Mut THEN TRUE
                    ELSE IF "VOID_BONDED" \in Mut THEN (v.i = Len(e) \/ t - e[v.i].snap <= UNBOND)
                    ELSE Valid(v, e)

Init ==
    /\ t = 0
    /\ eps = [c \in CH |->
                IF Scen = "live" THEN << [typ |-> "h", snap |-> -14, ban |-> FALSE],
                                         [typ |-> "h", snap |-> -7, ban |-> FALSE],
                                         [typ |-> "h", snap |-> 0, ban |-> FALSE] >>
                ELSE << [typ |-> "h", snap |-> -HonAge0, ban |-> FALSE],
                        [typ |-> "A", snap |-> -7, ban |-> FALSE],
                        [typ |-> "A", snap |-> 0, ban |-> FALSE] >>]
    /\ vetoes = {}
    /\ lastVoid = NEVER
    /\ st = "pend"
    /\ budget = Budget
    /\ stopAt = [c \in CH |-> [i \in 1..12 |-> NEVER]]   \* day of the epoch's attacker stop (NEVER = none)
    /\ voidedE = {}                         \* ghost: <<chain, epoch>> one of whose attacker actions was voided
    /\ lateAct = FALSE                      \* ghost: an attacker stop / veto issued after such a void

\* adversary move of the day (at most one), against the rings e (after today's rotation)
VetoOK(e, c, j) == /\ j \in ActOf(e[c]) /\ e[c][j].typ = "m" /\ ~e[c][j].ban /\ CanIssue(j, e[c])
                   /\ ~(\E v \in vetoes : v.c = c /\ v.i = j /\ ~v.voided)
StopOK(e, c, j) == /\ WithStop /\ j \in ActOf(e[c]) /\ e[c][j].typ = "m" /\ stopAt[c][j] = NEVER
                   /\ (j = Len(e[c]) \/ t - e[c][j].snap <= UNBOND)
                   /\ (e[c][j].ban => "SEPARATE_BAN" \in Mut)
\* adaptive corruption: >= T_stop members of an older, still bonded honest epoch are bought and veto at once
\* (buying earlier than the veto gives the adversary nothing, so the two are one move)
BribeOK(e, c, j) == /\ budget > 0 /\ j \in ActOf(e[c]) /\ e[c][j].typ = "h" /\ ~e[c][j].ban
                    /\ j # Len(e[c]) /\ t - e[c][j].snap <= UNBOND /\ CanIssue(j, e[c])
                    /\ ~(\E v \in vetoes : v.c = c /\ v.i = j /\ ~v.voided)
\* bought, unbonded keys of the honest veto's own epoch ("safe")
BuyVoidOK(e, c, j) == \E w \in vetoes : /\ w.c = c /\ w.i = j /\ w.by = "h" /\ ~w.voided
                                        /\ e[c][j].typ # "A" /\ t - e[c][j].snap > UNBOND
                                        /\ CanVoid(w, e[c])

MoveOK(e, kind, c, j) ==
    IF kind = "none" THEN c = 1 /\ j = 1
    ELSE IF kind = "veto" THEN Scen = "live" /\ VetoOK(e, c, j)
    ELSE IF kind = "stop" THEN Scen = "live" /\ StopOK(e, c, j)
    ELSE IF kind = "bribe" THEN Scen = "live" /\ BribeOK(e, c, j)
    ELSE Scen = "safe" /\ BuyVoidOK(e, c, j)

Step(eps0, kind, kc, k) ==
  LET eps1 == IF kind = "bribe" THEN [eps0 EXCEPT ![kc][k].typ = "m"] ELSE eps0
      vet1 == IF kind \in {"veto", "bribe"} THEN vetoes \cup {[c |-> kc, i |-> k, since |-> t, by |-> "a", voided |-> FALSE]}
              ELSE IF kind = "void" THEN {IF v.c = kc /\ v.i = k /\ v.by = "h" THEN [v EXCEPT !.voided = TRUE] ELSE v : v \in vetoes}
              ELSE vetoes
      lv1  == IF kind = "void" THEN t ELSE lastVoid
      sa1  == IF kind = "stop" THEN [stopAt EXCEPT ![kc][k] = t] ELSE stopAt
      late1 == lateAct \/ (kind \in {"veto", "stop", "bribe"} /\ <<kc, k>> \in voidedE)
      \* honest: veto a malicious proposal from every eligible honest epoch ("safe")
      honV == IF Scen = "live" THEN {}
              ELSE {[c |-> x[1], i |-> x[2], since |-> t, by |-> "h", voided |-> FALSE] :
                       x \in {y \in CH \X (1..12) : /\ y[2] \in ActOf(eps1[y[1]])
                                                     /\ eps1[y[1]][y[2]].typ = "h" /\ CanIssue(y[2], eps1[y[1]])
                                                     /\ ~(\E v \in vet1 : v.c = y[1] /\ v.i = y[2])}}
      vet2 == vet1 \cup honV
      \* honest: the epoch's own majority voids attacker vetoes / stops after VLAT ("live")
      toVoid == IF Scen = "live" THEN {v \in vet2 : v.by = "a" /\ t >= v.since + VLAT /\ CanVoid(v, eps1[v.c])} ELSE {}
      stopVoided == {y \in CH \X (1..12) : sa1[y[1]][y[2]] # NEVER /\ t >= sa1[y[1]][y[2]] + VLAT}
      vet3 == vet2 \ toVoid       \* a voided attacker veto is erased (its epoch is banned below)
      banV == {<<v.c, v.i>> : v \in toVoid}
      eps2 == [c \in CH |-> [i \in 1..Len(eps1[c]) |->
                  IF <<c, i>> \in banV \/ (<<c, i>> \in stopVoided /\ "SEPARATE_BAN" \notin Mut)
                  THEN [eps1[c][i] EXCEPT !.ban = TRUE] ELSE eps1[c][i]]]
      lv2  == IF toVoid # {} THEN t ELSE lv1
      liveV == {v \in vet3 : Valid(v, eps2[v.c])}
      cancelable == IF "CANCEL_ANY" \in Mut THEN liveV # {} ELSE \E v \in liveV : t >= v.since + VG
      delayOK == "NO_VOID_DELAY" \in Mut \/ t >= lv2 + VD
      execable == t >= TL /\ t <= TL + EXPIRY /\ liveV = {} /\ delayOK
  IN
  /\ eps' = eps2 /\ vetoes' = vet3 /\ lastVoid' = lv2
  /\ budget' = IF kind = "bribe" THEN budget - 1 ELSE budget
  /\ stopAt' = sa1 /\ lateAct' = late1
  /\ voidedE' = voidedE \cup banV \cup stopVoided
  /\ st' = IF cancelable THEN "cancel" ELSE IF execable THEN "exec"
           ELSE IF t + 1 > TL + EXPIRY THEN "expired" ELSE "pend"
  /\ t' = t + 1

\* (an epoch bought by "bribe" is of type m from then on)
\* types of the epochs committed today: a chain installs one iff its newest epoch can sign rotation
NewTypes(c) == IF t > 0 /\ t % EPOCH = 0 /\ eps[c][Len(eps[c])].typ \in {"h", "A"}
               THEN (IF Scen = "live" THEN (IF StaticM THEN {"h", "m"} ELSE {"h"}) ELSE {"A"})
               ELSE {"-"}

Next == \/ st # "pend" /\ UNCHANGED vars
        \/ /\ st = "pend"
           /\ \E nt \in {f \in [CH -> {"h", "m", "A", "-"}] : \A c \in CH : f[c] \in NewTypes(c)} :
                LET eps0 == [c \in CH |-> IF nt[c] = "-" THEN eps[c]
                                          ELSE Append(eps[c], [typ |-> nt[c], snap |-> t, ban |-> FALSE])]
                IN  \E kind \in {"none", "veto", "stop", "bribe", "void"} : \E c \in CH : \E j \in 1..12 :
                       /\ MoveOK(eps0, kind, c, j)
                       /\ Step(eps0, kind, c, j)

Spec == Init /\ [][Next]_vars

---------------------------------------------------------------------------
\* V1: a minority can never get an honest proposal cancelled
InvV1 == ~(Scen = "live" /\ st = "cancel")
\* V2: a malicious proposal that an honest, still eligible old epoch can veto never executes
InvV2 == ~(Scen = "safe" /\ st = "exec")
\* V3: no execution inside VOID_DELAY after a void (the day counter t already advanced by one)
InvV3 == st = "exec" => (lastVoid = NEVER \/ (t - 1) >= lastVoid + VD)
\* V4: shared ban table: once an epoch's stop or veto has been voided, it never acts again
InvV4 == ~lateAct
\* disclosure probe (expected to be violated with Budget > 0): an honest proposal can be delayed past expiry
InvNoExpiry == ~(Scen = "live" /\ st = "expired")
\* liveness-as-safety: without corruption an honest proposal is executed
InvExecByEnd == (Scen = "live" /\ t = H) => st = "exec"
=============================================================================

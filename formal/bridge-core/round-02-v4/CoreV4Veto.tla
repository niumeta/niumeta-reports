----------------------------- MODULE CoreV4Veto -----------------------------
(***************************************************************************)
(* ES-D11-CORE v4 4.5.3: veto / voidVeto / cancel / execute race on ONE    *)
(* queued action (pendingHot, pendingCap, or a chain operation: the rule   *)
(* "cancel needs vetoCancelable, execute needs lastVoidAt + VOID_DELAY" is *)
(* the same for Vault and for cancelChainOp / executeChainOp in v4, and    *)
(* HOT_TIMELOCK = CHAINOP_TIMELOCK = 21 d, PENDING_EXPIRY = 30 d).         *)
(* Successor of ../CoreV3Veto.tla.  One step = one day, absolute time      *)
(* 0..52 (natural horizon: timelock + expiry).                             *)
(*                                                                         *)
(* v4 changes modelled:                                                    *)
(*   issue : act[0] not aged: no limit; aged act[0]: age <= 47 d (M-4);    *)
(*           act[1..2]: age <= 26 d (L-2; v3 27 d)                         *)
(*   valid : not voided and ( (a) epoch is act[0] and (not aged or age     *)
(*           <= 51 d)  or (b) now <= max(snap + 30 d, since + 72 h + 24 h))*)
(*   resume() self-withdraw of a stop bans the signers (shared ban table)  *)
(* Scenarios:                                                              *)
(*   "live": honest proposal, attacker epoch minorities (static and/or     *)
(*           bought), optionally co-signing rotations (CoopRot)            *)
(*   "safe": malicious authorised proposal, honest old epoch vetoes        *)
(*   "aged": honest proposal; chain 1 is stuck on an old head (cannot      *)
(*           rotate, cannot be re-anchored); the attacker can buy T_stop   *)
(*           keys of that head once its members are unbonded (age > Bond)  *)
(***************************************************************************)
EXTENDS Integers, Sequences, FiniteSets

CONSTANTS
    NC, Scen, HonAge0, Budget, StaticM, WithStop, VLAT,
    CoopRot,    \* "live": attacker members of an m head may co-sign its rotation
    StuckAge0,  \* "aged": age of the stuck head of chain 1 at t = 0
    Bond,       \* days after its snapshot during which a stuck head's members are still bonded / able to
                \* voidVeto (D2-5(c) in v4: >= 51 + 7; v3 / D3 v5: 30)
    CancelLag,  \* 0: cancel lands the instant a veto becomes cancelable; 1: only if it is still valid one day
                \* later (the cancel transaction needs a window of positive length, review v4 L-2)
    Mut         \* CANCEL_ANY, NO_ISSUE_LIMIT, NO_LAPSE, VOID_BONDED, NO_AGE, NO_VOID_DELAY, SEPARATE_BAN (v3 set)
                \* NO_AGED_LIMIT (M-4 as in v3), NO_CANCEL_MIN (L-2 as in v3: issue <= 27 d, valid (b) + 72 h),
                \* WD_NOBAN (self-withdraw does not ban)

VARIABLES t, eps, vetoes, lastVoid, st, budget, stopAt, voidedE, lateAct, narrow

vars == <<t, eps, vetoes, lastVoid, st, budget, stopAt, voidedE, lateAct, narrow>>

EPOCH    == 7
MAX_AGE  == 26     \* CRV_MAX_AGE: act[0] older than this is "aged"
UNBOND   == 30     \* CRV_UNBOND
VG       == 3      \* VETO_GRACE
VCM      == IF "NO_CANCEL_MIN" \in Mut THEN 0 ELSE 1     \* VETO_CANCEL_MIN
VIM      == IF "NO_ISSUE_LIMIT" \in Mut THEN UNBOND ELSE UNBOND - VG - VCM   \* VETO_ISSUE_MAX: 26 (v3: 27)
AGED_VAL == 51     \* AGED_STOP_MAX
AGED_ISS == AGED_VAL - VG - VCM                           \* AGED_VETO_ISSUE_MAX: 47
VD       == 3      \* VOID_DELAY
TL       == 21
EXPIRY   == 30
H        == TL + EXPIRY + 1
NEVER    == -1000
CH       == 1..NC

Max(a, b) == IF a > b THEN a ELSE b
ActOf(e)  == {i \in 1..Len(e) : i > Len(e) - 3}
Age(e, i) == t - e[i].snap

Valid(v, e) == /\ ~v.voided
               /\ \/ (v.i = Len(e) /\ ("NO_AGED_LIMIT" \in Mut \/ Age(e, v.i) <= AGED_VAL))
                  \/ "NO_LAPSE" \in Mut
                  \/ t <= Max(e[v.i].snap + UNBOND, v.since + VG + VCM)

CanIssue(i, e) == /\ i \in ActOf(e)
                  /\ IF i = Len(e)
                     THEN "NO_AGED_LIMIT" \in Mut \/ Age(e, i) <= MAX_AGE \/ Age(e, i) <= AGED_ISS
                     ELSE Age(e, i) <= VIM

CanVoid(v, e) == /\ ~v.voided
                 /\ IF "NO_AGE" \in Mut THEN TRUE
                    ELSE IF "VOID_BONDED" \in Mut THEN (v.i = Len(e) \/ Age(e, v.i) <= UNBOND)
                    ELSE Valid(v, e)

Init ==
    /\ t = 0
    /\ eps = [c \in CH |->
                IF Scen = "safe" THEN << [typ |-> "h", snap |-> -HonAge0, ban |-> FALSE],
                                         [typ |-> "A", snap |-> -7, ban |-> FALSE],
                                         [typ |-> "A", snap |-> 0, ban |-> FALSE] >>
                ELSE IF Scen = "aged" /\ c = 1
                     THEN << [typ |-> "h", snap |-> -StuckAge0 - 14, ban |-> FALSE],
                             [typ |-> "h", snap |-> -StuckAge0 - 7, ban |-> FALSE],
                             [typ |-> "h", snap |-> -StuckAge0, ban |-> FALSE] >>
                ELSE << [typ |-> "h", snap |-> -14, ban |-> FALSE],
                        [typ |-> "h", snap |-> -7, ban |-> FALSE],
                        [typ |-> "h", snap |-> 0, ban |-> FALSE] >>]
    /\ vetoes = {}
    /\ lastVoid = NEVER
    /\ st = "pend"
    /\ budget = Budget
    /\ stopAt = [c \in CH |-> [i \in 1..12 |-> NEVER]]
    /\ voidedE = {}
    /\ lateAct = FALSE
    /\ narrow = FALSE       \* ghost: a veto lapsed un-voided without ever having had a >= 1 d cancel window

NoCell(c, j) == ~(\E v \in vetoes : v.c = c /\ v.i = j /\ ~v.voided)
VetoOK(e, c, j) == /\ j \in ActOf(e[c]) /\ e[c][j].typ = "m" /\ ~e[c][j].ban /\ CanIssue(j, e[c]) /\ NoCell(c, j)
StopOK(e, c, j) == /\ WithStop /\ j \in ActOf(e[c]) /\ e[c][j].typ = "m" /\ stopAt[c][j] = NEVER
                   /\ (j = Len(e[c]) \/ t - e[c][j].snap <= UNBOND)
                   /\ (e[c][j].ban => "SEPARATE_BAN" \in Mut)
\* self-withdraw of the epoch's own stop before the honest majority voids it
WdOK(e, c, j) == WithStop /\ j \in 1..Len(e[c]) /\ stopAt[c][j] # NEVER /\ t < stopAt[c][j] + VLAT
BribeOK(e, c, j) == /\ budget > 0 /\ j \in ActOf(e[c]) /\ e[c][j].typ = "h" /\ ~e[c][j].ban
                    /\ j # Len(e[c]) /\ t - e[c][j].snap <= UNBOND /\ CanIssue(j, e[c]) /\ NoCell(c, j)
BuyVoidOK(e, c, j) == \E w \in vetoes : /\ w.c = c /\ w.i = j /\ w.by = "h" /\ ~w.voided
                                        /\ e[c][j].typ # "A" /\ t - e[c][j].snap > UNBOND
                                        /\ CanVoid(w, e[c])
\* "aged": bought keys of the stuck head, available only after its members are unbonded
OldKeyOK(e, c, j) == /\ c = 1 /\ j = Len(e[c]) /\ t - e[c][j].snap > Bond
                     /\ CanIssue(j, e[c]) /\ NoCell(c, j)

MoveOK(e, kind, c, j) ==
    IF kind = "none" THEN c = 1 /\ j = 1
    ELSE IF kind = "veto" THEN Scen \in {"live", "aged"} /\ VetoOK(e, c, j)
    ELSE IF kind = "stop" THEN Scen = "live" /\ StopOK(e, c, j)
    ELSE IF kind = "wd" THEN Scen = "live" /\ WdOK(e, c, j)
    ELSE IF kind = "bribe" THEN Scen = "live" /\ BribeOK(e, c, j)
    ELSE IF kind = "oldkey" THEN Scen = "aged" /\ OldKeyOK(e, c, j)
    ELSE Scen = "safe" /\ BuyVoidOK(e, c, j)

Step(eps0, kind, kc, k) ==
  LET eps1 == IF kind = "bribe" THEN [eps0 EXCEPT ![kc][k].typ = "m"]
              ELSE IF kind = "wd" /\ "WD_NOBAN" \notin Mut THEN [eps0 EXCEPT ![kc][k].ban = TRUE]
              ELSE eps0
      vet1 == IF kind \in {"veto", "bribe"} THEN vetoes \cup {[c |-> kc, i |-> k, since |-> t, by |-> "a", voided |-> FALSE, cd |-> 0]}
              ELSE IF kind = "oldkey" THEN vetoes \cup {[c |-> kc, i |-> k, since |-> t, by |-> "o", voided |-> FALSE, cd |-> 0]}
              ELSE IF kind = "void" THEN {IF v.c = kc /\ v.i = k /\ v.by = "h" THEN [v EXCEPT !.voided = TRUE] ELSE v : v \in vetoes}
              ELSE vetoes
      lv1  == IF kind = "void" THEN t ELSE lastVoid
      sa1  == IF kind = "stop" THEN [stopAt EXCEPT ![kc][k] = t]
              ELSE IF kind = "wd" THEN [stopAt EXCEPT ![kc][k] = NEVER] ELSE stopAt
      late1 == lateAct \/ (kind \in {"veto", "stop", "bribe"} /\ <<kc, k>> \in voidedE)
      honV == IF Scen # "safe" THEN {}
              ELSE {[c |-> x[1], i |-> x[2], since |-> t, by |-> "h", voided |-> FALSE, cd |-> 0] :
                       x \in {y \in CH \X (1..12) : /\ y[2] \in ActOf(eps1[y[1]])
                                                     /\ eps1[y[1]][y[2]].typ = "h" /\ CanIssue(y[2], eps1[y[1]])
                                                     /\ ~(\E v \in vet1 : v.c = y[1] /\ v.i = y[2])}}
      vet2 == vet1 \cup honV
      \* honest: the epoch's own majority voids attacker vetoes / stops after VLAT (while its members are bonded)
      toVoid == IF Scen = "safe" THEN {}
                ELSE {v \in vet2 : v.by = "a" /\ t >= v.since + VLAT /\ CanVoid(v, eps1[v.c])}
      stopVoided == {y \in CH \X (1..12) : sa1[y[1]][y[2]] # NEVER /\ t >= sa1[y[1]][y[2]] + VLAT}
      vet3 == vet2 \ toVoid
      banV == {<<v.c, v.i>> : v \in toVoid}
      eps2 == [c \in CH |-> [i \in 1..Len(eps1[c]) |->
                  IF <<c, i>> \in banV \/ (<<c, i>> \in stopVoided /\ "SEPARATE_BAN" \notin Mut)
                  THEN [eps1[c][i] EXCEPT !.ban = TRUE] ELSE eps1[c][i]]]
      lv2  == IF toVoid # {} THEN t ELSE lv1
      liveV == {v \in vet3 : Valid(v, eps2[v.c])}
      canc(v) == v \in liveV /\ t >= v.since + VG
      cancelable == IF "CANCEL_ANY" \in Mut THEN liveV # {} ELSE \E v \in liveV : t >= v.since + VG + CancelLag
      delayOK == "NO_VOID_DELAY" \in Mut \/ t >= lv2 + VD
      execable == t >= TL /\ t <= TL + EXPIRY /\ liveV = {} /\ delayOK
  IN
  /\ eps' = eps2
  /\ vetoes' = {[v EXCEPT !.cd = IF canc(v) /\ v.cd < 2 THEN v.cd + 1 ELSE v.cd] : v \in vet3}
  /\ narrow' = (narrow \/ (\E v \in vet3 : ~v.voided /\ v \notin liveV /\ v.cd < 2))
  /\ lastVoid' = lv2
  /\ budget' = IF kind = "bribe" THEN budget - 1 ELSE budget
  /\ stopAt' = sa1 /\ lateAct' = late1
  /\ voidedE' = voidedE \cup banV \cup stopVoided \cup (IF kind = "wd" THEN {<<kc, k>>} ELSE {})
  /\ st' = IF cancelable THEN "cancel" ELSE IF execable THEN "exec"
           ELSE IF t + 1 > TL + EXPIRY THEN "expired" ELSE "pend"
  /\ t' = t + 1

\* a chain installs a new epoch iff its newest epoch can (or, CoopRot, chooses to) sign the rotation and is not aged
NewTypes(c) ==
    LET hd == eps[c][Len(eps[c])] IN
    IF t > 0 /\ t % EPOCH = 0 /\ ~(Scen = "aged" /\ c = 1) /\ t - hd.snap <= MAX_AGE
    THEN IF hd.typ \in {"h", "A"}
         THEN (IF Scen = "safe" THEN {"A"} ELSE IF StaticM THEN {"h", "m"} ELSE {"h"})
         ELSE IF hd.typ = "m" /\ CoopRot THEN (IF StaticM THEN {"h", "m", "-"} ELSE {"h", "-"})
         ELSE {"-"}
    ELSE {"-"}

Next == \/ st # "pend" /\ UNCHANGED vars
        \/ /\ st = "pend"
           /\ \E nt \in {f \in [CH -> {"h", "m", "A", "-"}] : \A c \in CH : f[c] \in NewTypes(c)} :
                LET eps0 == [c \in CH |-> IF nt[c] = "-" THEN eps[c]
                                          ELSE Append(eps[c], [typ |-> nt[c], snap |-> t, ban |-> FALSE])]
                IN  \E kind \in {"none", "veto", "stop", "wd", "bribe", "void", "oldkey"} : \E c \in CH : \E j \in 1..12 :
                       /\ MoveOK(eps0, kind, c, j)
                       /\ Step(eps0, kind, c, j)

Spec == Init /\ [][Next]_vars

---------------------------------------------------------------------------
\* V1: an honest proposal is never cancelled by attacker-held vetoes (minority, or bought unbonded keys)
InvV1 == ~(Scen \in {"live", "aged"} /\ st = "cancel")
\* V2: a malicious proposal that an honest, still eligible old epoch can veto never executes
InvV2 == ~(Scen = "safe" /\ st = "exec")
\* V3: no execution inside VOID_DELAY after a void
InvV3 == st = "exec" => (lastVoid = NEVER \/ (t - 1) >= lastVoid + VD)
\* V4: shared ban table: once an epoch's stop or veto was voided or self-withdrawn, it never acts again
InvV4 == ~lateAct
\* I-14c(e): every veto that lapses un-voided was cancelable (and valid) at two consecutive daily instants
InvCancelWin == ~narrow
InvNoExpiry == ~(Scen = "live" /\ st = "expired")
=============================================================================

------------------------------ MODULE CoreV12Quota ------------------------------
(***************************************************************************)
(* ROUND 10 reviewer switch (C.2 #14): SumMode "exited": the deposit gate also counts the quota of an    *)
(* exited shard (the ghost capBad keeps the text formula SumQ).            *)
(***************************************************************************)
(* ROUND 9 (C.2 #16 = TLA-8 B #21).  ES-D11-CORE v11 4.6 items 14 / 15,    *)
(* 4.6.6 sections 5 and 7, 4.3.3 note 13 (liftBoot), I-6 / I-41 / I-62:    *)
(* quota arithmetic, tiers Closed -> Cold -> Grad -> G2, liftBoot and TWO  *)
(* shards (shard 1 from genesis; shard 2 activated on a day in             *)
(* Act2Lo..Act2Hi, possibly after the first graduation / the backstop).    *)
(* One Window step = one balance window of every active shard; Deposit,    *)
(* Pay, Lift, RaiseCap, Activate2, Exit are separate steps.                *)
(* SCALED: G for GRAD_RUN_WINDOWS (183), K of M for 7 of 10, NH for the 7  *)
(* n-hat windows, BACK for the 1 096-window backstop (L3 height), SUNE for *)
(* BOOT_SUNSET_ETH; money in units of 10 M USDC: Q_FLOOR = 1, Q_CEIL = 5 = *)
(* TVL_CAP_INITIAL, Q(n) = max(1, floor(5 min(n, 232) / 232)) for n >= 10. *)
(* L3 (per shard, every produced window): qualified = n >= 262 /\ F = 0;   *)
(*   run / boot_graduated (latch at run >= G); boot_backstop (height);     *)
(*   firstEnd = some shard graduated or the backstop hit; a shard          *)
(*   activated after firstEnd has no trust window (elig = FALSE);          *)
(*   bridge_open_ready = at least 2 active shards /\ all active graduated. *)
(* Registry (per shard, only installed entries): rI (classes of the last M *)
(*   installed sets), nR / fR (last NH n / F), gSeen / bSeen, tier.        *)
(*   Cold: ~bootEnd(known) /\ K of M >= 10;  Grad: PV graduated /\ K of M  *)
(*   qualified (the cross-check of I-72 is in CoreV11Grad);  G2: Grad /\   *)
(*   PV bridge_open_ready /\ every recorded active, non-exited shard at    *)
(*   tier >= Grad.                                                         *)
(* depositGate(s, a): section 7.3 three branches /\ (tier < G2: C + a <=   *)
(*   sum of Q over the shards not at G2 /\ - PerShard - C_s + a <= Q_s);   *)
(*   Intake G7: balance + a <= tvlCap.  liftBoot: CRV.shardCount() >= 2 /\ *)
(*   bridgeFinalAll() (all active non-exited shards G2, at least one).     *)
(* Adversary: ForgePV (both proof systems + T* signatures: the L3 bits and *)
(*   the n / F of an installed entry are whatever the forger writes),      *)
(*   RegLie (the replaceable registry answers bridgeFinalAll() = TRUE).    *)
(* Mutations: LiftMode "nocount" (liftBoot without the shard count), G2Mode*)
(*   "self" (G2 does not need the other active shards), EligMode "always"  *)
(*   (a late shard gets a trust window of its own), TightMode "nof" (the   *)
(*   graduated branch ignores F-hat).                                      *)
(***************************************************************************)
EXTENDS Integers, Sequences, FiniteSets, TLC
CONSTANTS G, M, K, NH, BACK, SUNE, TMAX, NSet, Fast, Act2Lo, Act2Hi, AMAX, HaltOK,
          LiftMode, G2Mode, EligMode, TightMode, PerShard, RegLie, ForgePV, ExitMay, SumMode
S == {1, 2}
COLD == 10
GRADN == 262
FORM == 4
CEIL0 == 5
Min(a, b) == IF a < b THEN a ELSE b
Q(n) == IF n < COLD THEN 0 ELSE LET x == (5 * Min(n, 232)) \div 232 IN IF x > 1 THEN x ELSE 1
VARIABLES et, ht, bs, firstEnd, act, actAt, elig, late, ex, run, grad, rI, nR, fR, tier, gSeen, bSeen,
          bal, c, cap, lifted, liftCnt, capBad, g2Bad, coldNew, earlyNew, tightBad, shardOver, openAt
vars == <<et, ht, bs, firstEnd, act, actAt, elig, late, ex, run, grad, rI, nR, fR, tier, gSeen, bSeen,
          bal, c, cap, lifted, liftCnt, capBad, g2Bad, coldNew, earlyNew, tightBad, shardOver, openAt>>
ledger == <<bal, c, cap, lifted, liftCnt, capBad, tightBad, shardOver, earlyNew>>
l3reg  == <<et, ht, bs, firstEnd, run, grad, rI, nR, fR, tier, gSeen, bSeen, g2Bad, coldNew, openAt>>
Shift(s, x) == Append(Tail(s), x)
Cnt(s, v) == Cardinality({i \in 1..Len(s) : s[i] >= v})
MinOf(s) == CHOOSE x \in {s[i] : i \in 1..Len(s)} : \A j \in 1..Len(s) : x <= s[j]
MaxOf(s) == CHOOSE x \in {s[i] : i \in 1..Len(s)} : \A j \in 1..Len(s) : x >= s[j]
Live == {s \in S : act[s] /\ ~ex[s]}
NHat(s) == MinOf(nR[s])
FHat(s) == MaxOf(fR[s])
SumQ == LET q(s) == IF s \in Live /\ tier[s] < 3 THEN Q(NHat(s)) ELSE 0 IN q(1) + q(2)
GSumQ == IF SumMode = "exited" THEN (LET q(s) == IF act[s] /\ tier[s] < 3 THEN Q(NHat(s)) ELSE 0 IN q(1) + q(2)) ELSE SumQ
Init == /\ et = 0 /\ ht = 0 /\ bs = FALSE /\ firstEnd = FALSE
        /\ act = [s \in S |-> s = 1] /\ actAt = [s \in S |-> IF s = 1 THEN 0 ELSE -1] /\ elig = [s \in S |-> TRUE] /\ late = [s \in S |-> FALSE]
        /\ ex = [s \in S |-> FALSE] /\ run = [s \in S |-> 0] /\ grad = [s \in S |-> FALSE]
        /\ rI = [s \in S |-> [i \in 1..M |-> 0]] /\ nR = [s \in S |-> [i \in 1..NH |-> 0]] /\ fR = [s \in S |-> [i \in 1..NH |-> 0]]
        /\ tier = [s \in S |-> 0] /\ gSeen = [s \in S |-> FALSE] /\ bSeen = [s \in S |-> FALSE]
        /\ bal = 0 /\ c = [s \in S |-> 0] /\ cap = CEIL0 /\ lifted = FALSE /\ liftCnt = 0
        /\ capBad = FALSE /\ g2Bad = FALSE /\ coldNew = FALSE /\ earlyNew = FALSE /\ tightBad = FALSE /\ shardOver = FALSE
        /\ openAt = [s \in S |-> -1]
\* one balance window; ch[s] = <<produced, n, F, installed, forged L3 bits>>
Window(fast, ch) ==
  LET t     == et + 1
      h     == Min(ht + (IF fast THEN 2 ELSE 1), BACK + 2)
      prod(s) == act[s] /\ ~ex[s] /\ ch[s][1]
      n(s)  == ch[s][2]
      f(s)  == ch[s][3]
      qual(s) == n(s) >= GRADN /\ f(s) = 0
      run2  == [s \in S |-> IF ~prod(s) THEN run[s] ELSE IF qual(s) THEN Min(run[s] + 1, G) ELSE 0]
      grad2 == [s \in S |-> grad[s] \/ (prod(s) /\ run2[s] >= G)]
      bs2   == bs \/ h >= BACK
      lv    == {s \in S : act[s] /\ ~ex[s]}
      orr   == Cardinality(lv) >= 2 /\ \A s \in lv : grad2[s]
      ins(s) == prod(s) /\ ch[s][4] /\ n(s) >= FORM
      fg(s) == ForgePV /\ ch[s][5]
      rI2   == [s \in S |-> IF ins(s) THEN Shift(rI[s], IF qual(s) THEN 2 ELSE IF n(s) >= COLD THEN 1 ELSE 0) ELSE rI[s]]
      nR2   == [s \in S |-> IF ins(s) THEN Shift(nR[s], n(s)) ELSE nR[s]]
      fR2   == [s \in S |-> IF ins(s) THEN Shift(fR[s], f(s)) ELSE fR[s]]
      pvG(s) == grad2[s] \/ fg(s)
      gS2   == [s \in S |-> gSeen[s] \/ (ins(s) /\ pvG(s))]
      bS2   == [s \in S |-> bSeen[s] \/ (ins(s) /\ bs2)]
      endK(s) == gS2[s] \/ bS2[s] \/ t >= SUNE \/ ~elig[s]
      toG(s) == ins(s) /\ tier[s] < 2 /\ pvG(s) /\ Cnt(rI2[s], 2) >= K
      toC(s) == ins(s) /\ tier[s] = 0 /\ ~endK(s) /\ Cnt(rI2[s], 1) >= K
      tA    == [s \in S |-> IF toG(s) THEN 2 ELSE IF toC(s) THEN 1 ELSE tier[s]]
      pvO(s) == IF G2Mode = "self" THEN (grad2[s] \/ fg(s)) /\ Cardinality(lv) >= 2 ELSE orr \/ fg(s)
      allG  == G2Mode = "self" \/ \A x \in lv : tA[x] >= 2
      toF(s) == ins(s) /\ tA[s] = 2 /\ pvO(s) /\ allG
      tB    == [s \in S |-> IF toF(s) THEN 3 ELSE tA[s]]
  IN /\ et' = t /\ ht' = h /\ bs' = bs2 /\ run' = run2 /\ grad' = grad2
     /\ firstEnd' = (firstEnd \/ bs2 \/ \E s \in S : grad2[s])
     /\ rI' = rI2 /\ nR' = nR2 /\ fR' = fR2 /\ gSeen' = gS2 /\ bSeen' = bS2 /\ tier' = tB
     /\ g2Bad' = (g2Bad \/ \E s \in S : tB[s] = 3 /\ tier[s] < 3 /\
                               (Cardinality(lv) < 2 \/ (\E x \in lv : tA[x] < 2) \/ (~ForgePV /\ \E x \in lv : ~grad2[x])))
     /\ coldNew' = (coldNew \/ \E s \in S : tB[s] = 1 /\ tier[s] = 0 /\ late[s])
     /\ openAt' = [s \in S |-> IF openAt[s] = -1 /\ tB[s] >= 1 THEN t ELSE openAt[s]]
     /\ UNCHANGED <<act, actAt, elig, late, ex>> /\ UNCHANGED ledger
Gate(s, a) ==
  LET endK == gSeen[s] \/ bSeen[s] \/ et >= SUNE \/ ~elig[s]
      br   == IF gSeen[s] THEN NHat(s) >= GRADN /\ (TightMode = "nof" \/ FHat(s) = 0)
              ELSE IF endK THEN FALSE ELSE tier[s] = 1 /\ NHat(s) >= COLD
  IN s \in Live /\ tier[s] >= 1 /\ br
     /\ (tier[s] < 3 => (bal + a <= GSumQ /\ (PerShard => c[s] + a <= Q(NHat(s)))))
Deposit(s, a) == /\ Gate(s, a) /\ bal + a <= cap
                 /\ bal' = bal + a /\ c' = [c EXCEPT ![s] = @ + a]
                 /\ capBad' = (capBad \/ (tier[s] < 3 /\ bal + a > SumQ))
                 /\ tightBad' = (tightBad \/ (gSeen[s] /\ ~(NHat(s) >= GRADN /\ FHat(s) = 0)))
                 /\ shardOver' = (shardOver \/ (tier[s] < 3 /\ c[s] + a > Q(NHat(s))))
                 /\ earlyNew' = (earlyNew \/ (~ForgePV /\ late[s] /\ et - actAt[s] < G))
                 /\ UNCHANGED <<cap, lifted, liftCnt>> /\ UNCHANGED l3reg /\ UNCHANGED <<act, actAt, elig, late, ex>>
Pay(s, a) == /\ s \in Live /\ tier[s] >= 1 /\ c[s] >= a
             /\ bal' = bal - a /\ c' = [c EXCEPT ![s] = @ - a]
             /\ UNCHANGED <<cap, lifted, liftCnt, capBad, tightBad, shardOver, earlyNew>> /\ UNCHANGED l3reg /\ UNCHANGED <<act, actAt, elig, late, ex>>
FinalAll == RegLie \/ (Live # {} /\ \A s \in Live : tier[s] = 3)
Lift == /\ ~lifted /\ (LiftMode = "nocount" \/ Cardinality(Live) >= 2) /\ FinalAll
        /\ lifted' = TRUE /\ liftCnt' = Cardinality(Live)
        /\ UNCHANGED <<bal, c, cap, capBad, tightBad, shardOver, earlyNew>> /\ UNCHANGED l3reg /\ UNCHANGED <<act, actAt, elig, late, ex>>
RaiseCap == /\ lifted /\ cap < 2 * CEIL0 /\ cap' = 2 * cap
            /\ UNCHANGED <<bal, c, lifted, liftCnt, capBad, tightBad, shardOver, earlyNew>> /\ UNCHANGED l3reg /\ UNCHANGED <<act, actAt, elig, late, ex>>
Activate2 == /\ ~act[2] /\ et >= Act2Lo /\ et <= Act2Hi
             /\ act' = [act EXCEPT ![2] = TRUE] /\ actAt' = [actAt EXCEPT ![2] = et]
             /\ elig' = [elig EXCEPT ![2] = (EligMode = "always" \/ ~firstEnd)] /\ late' = [late EXCEPT ![2] = firstEnd]
             /\ UNCHANGED ex /\ UNCHANGED ledger /\ UNCHANGED l3reg
Exit(s) == /\ ExitMay /\ act[s] /\ ~ex[s] /\ ex' = [ex EXCEPT ![s] = TRUE]
           /\ UNCHANGED <<act, actAt, elig, late>> /\ UNCHANGED ledger /\ UNCHANGED l3reg
Choices == [S -> (IF HaltOK THEN BOOLEAN ELSE {TRUE}) \X NSet \X {0, 1} \X BOOLEAN \X (IF ForgePV THEN BOOLEAN ELSE {FALSE})]
ChOK(ch) == \A s \in S : /\ (ch[s][2] < GRADN => ch[s][3] = 1)
                         /\ ((~act[s] \/ ex[s]) => ch[s] = <<TRUE, CHOOSE x \in NSet : TRUE, 1, FALSE, FALSE>>)
Next == \/ /\ et < TMAX
           /\ \E fast \in (IF Fast THEN BOOLEAN ELSE {FALSE}), ch \in Choices : ChOK(ch) /\ Window(fast, ch)
        \/ \E s \in S, a \in 1..AMAX : Deposit(s, a) \/ Pay(s, a)
        \/ Lift \/ RaiseCap \/ Activate2 \/ \E s \in S : Exit(s)
Spec == Init /\ [][Next]_vars
TypeOK == /\ tier \in [S -> 0..3] /\ bal \in 0..(2 * CEIL0) /\ cap \in {CEIL0, 2 * CEIL0}
          /\ bal = c[1] + c[2]
\* I-41 / I-6: before liftBoot the vault never holds more than TVL_CAP_INITIAL; a deposit into a shard below G2 keeps the
\* liabilities inside the sum of the quotas; with one shard only the ceiling is never lifted
InvCapBound == /\ bal <= cap /\ (~lifted => cap = CEIL0) /\ ~capBad
               /\ (~act[2] => (cap = CEIL0 /\ bal <= CEIL0))
\* I-6: bootLiftedAt is written only with CRV.shardCount() >= 2
InvLiftNeedsTwo == lifted => liftCnt >= 2
\* 4.6.6 section 7.1: G2 only with >= 2 active shards, all of them at tier >= Grad (and, honest PV, all graduated on L3)
InvG2NeedsAll == ~g2Bad
\* a shard activated after the first graduation / the backstop never enters Cold and takes no deposit before G windows of
\* its own (R9-L5)
InvNoColdForNewShard == ~coldNew /\ ~earlyNew
\* I-62 / I-46: after graduation a deposit needs the CURRENT n-hat >= 262 and F-hat = 0
InvTightenF == ~tightBad
\* observation (multi-shard): exposure of one shard below G2 stays inside its own quota
InvShardWithinOwnQuota == ~shardOver
TierMonotone == [][\A s \in S : tier'[s] >= tier[s]]_vars
LiftOnce == [][(lifted => lifted') /\ cap' >= cap]_vars
\* R9-L5 measured: a late shard opens (tier >= Cold) no earlier than G windows after its activation (honest PV)
InvNewShardWaitsG == (late[2] /\ openAt[2] # -1 /\ ~ForgePV) => openAt[2] - actAt[2] >= G
ProbeNewShardWaitsG1 == (late[2] /\ openAt[2] # -1) => openAt[2] - actAt[2] >= G + 1
ProbeNoLift == ~lifted
ProbeNoG2 == \A s \in S : tier[s] < 3
ProbeNoNewOpen == ~(late[2] /\ tier[2] >= 2)
ProbeBalLe5 == bal <= CEIL0
=============================================================================

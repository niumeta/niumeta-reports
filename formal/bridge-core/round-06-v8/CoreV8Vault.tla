----------------------------- MODULE CoreV8Vault -----------------------------
(***************************************************************************)
(* ES-D11-CORE v8 4.3.3 / 4.2.3 / 4.10 (review v7 R7-H3 fixes 3 and 5),    *)
(* I-41 / I-50, appendix C.2 #20, #21.  One step = one day.                *)
(* #20  Vault.liftBoot(): require bootLiftedAt == 0, exitAt == 0,          *)
(*      CRV.shardCount() >= 2 (v8) and currentReg.bridgeFinalAll().  The   *)
(*      registry is a replaceable part: with a forged PV (forgeable proof +*)
(*      T* witness keys + D2 lost) it answers "all G2" at will (RegLie).   *)
(*      shardCount only grows by ADD(s): authorized (needs D1 too) + 21 d. *)
(* #21  Intake G2b: require Vault.pendingHot() == 0.  proposeHot needs the *)
(*      full co-signature (in the cold-start window: one party); the swap  *)
(*      executes TLOCK days later; the new hot vault may be malicious and  *)
(*      takes what the cold vault releases to it (here: everything that    *)
(*      was deposited; the R(d) rate is in CoreV8Quota).                   *)
(* Units: tvl in units of TVL_CAP_INITIAL / CAPU.                          *)
(* LiftCheck / G2b = FALSE: the v7 contracts (negative controls).          *)
(***************************************************************************)
EXTENDS Integers
CONSTANTS TLOCK, TMAX, CAPU, LiftCheck, G2b, RegLie, D1Cap, MultiOK
VARIABLES day, shards, addAt, fin, boot, liftShards, liftDay, addDay, cap, tvl, pend, hotBad,
          depPend, newPend, lostNew
vars == <<day, shards, addAt, fin, boot, liftShards, liftDay, addDay, cap, tvl, pend, hotBad, depPend, newPend, lostNew>>
Init == /\ day = 0 /\ shards = 1 /\ addAt = -1 /\ fin = FALSE /\ boot = FALSE /\ liftShards = 0 /\ liftDay = -1 /\ addDay = -1
        /\ cap = 1 /\ tvl = 0 /\ pend = -1 /\ hotBad = FALSE /\ depPend = FALSE /\ newPend = 0 /\ lostNew = 0
Tick == /\ day < TMAX /\ day' = day + 1
        /\ UNCHANGED <<shards, addAt, fin, boot, liftShards, liftDay, addDay, cap, tvl, pend, hotBad, depPend, newPend, lostNew>>
\* the registry's answer: honestly true only when >= 2 shards are all G2 (MultiOK); with RegLie at any time
FinUp == /\ ~fin /\ (RegLie \/ (MultiOK /\ shards >= 2)) /\ fin' = TRUE
         /\ UNCHANGED <<day, shards, addAt, boot, liftShards, liftDay, addDay, cap, tvl, pend, hotBad, depPend, newPend, lostNew>>
\* ADD(s): needs authorized(h) = both domains of a majority of the shards: D1 must sign (honest D1 signs only for a
\* really activated shard: MultiOK)
ProposeAdd == /\ addAt = -1 /\ shards = 1 /\ (D1Cap \/ MultiOK) /\ addAt' = day
              /\ UNCHANGED <<day, shards, fin, boot, liftShards, liftDay, addDay, cap, tvl, pend, hotBad, depPend, newPend, lostNew>>
ExecAdd == /\ addAt >= 0 /\ shards = 1 /\ day >= addAt + TLOCK /\ shards' = 2 /\ addDay' = day
           /\ UNCHANGED <<day, addAt, fin, boot, liftShards, liftDay, cap, tvl, pend, hotBad, depPend, newPend, lostNew>>
LiftBoot == /\ ~boot /\ fin /\ (LiftCheck => shards >= 2)
            /\ boot' = TRUE /\ liftShards' = shards /\ liftDay' = day
            /\ UNCHANGED <<day, shards, addAt, fin, addDay, cap, tvl, pend, hotBad, depPend, newPend, lostNew>>
ProposeCap == /\ boot /\ cap < 4 /\ cap' = cap * 2
              /\ UNCHANGED <<day, shards, addAt, fin, boot, liftShards, liftDay, addDay, tvl, pend, hotBad, depPend, newPend, lostNew>>
\* hot-vault swap (public for TLOCK days); bad = the new instance is malicious
ProposeHot == /\ pend = -1 /\ ~hotBad /\ pend' = day /\ newPend' = 0
              /\ UNCHANGED <<day, shards, addAt, fin, boot, liftShards, liftDay, addDay, cap, tvl, hotBad, depPend, lostNew>>
ExecHot(bad) == /\ pend >= 0 /\ day >= pend + TLOCK /\ pend' = -1 /\ hotBad' = bad
                /\ lostNew' = IF bad THEN newPend ELSE lostNew
                /\ UNCHANGED <<day, shards, addAt, fin, boot, liftShards, liftDay, addDay, cap, tvl, depPend, newPend>>
CancelHot == /\ pend >= 0 /\ pend' = -1 /\ newPend' = 0
             /\ UNCHANGED <<day, shards, addAt, fin, boot, liftShards, liftDay, addDay, cap, tvl, hotBad, depPend, lostNew>>
Deposit == /\ tvl + 1 <= cap * CAPU /\ ~hotBad /\ (G2b => pend = -1)
           /\ tvl' = tvl + 1 /\ depPend' = (depPend \/ pend >= 0) /\ newPend' = IF pend >= 0 THEN newPend + 1 ELSE newPend
           /\ UNCHANGED <<day, shards, addAt, fin, boot, liftShards, liftDay, addDay, cap, pend, hotBad, lostNew>>
Next == Tick \/ FinUp \/ ProposeAdd \/ ExecAdd \/ LiftBoot \/ ProposeCap \/ ProposeHot \/ ExecHot(TRUE) \/ ExecHot(FALSE) \/ CancelHot \/ Deposit
Spec == Init /\ [][Next]_vars
TypeOK == shards \in 1..2 /\ cap \in {1, 2, 4} /\ tvl \in 0..(4 * CAPU)
\* #20: the ceiling is lifted only with >= 2 registered shards, i.e. not before an ADD that was public for TLOCK days
InvLiftNeedsShards == boot => (liftShards >= 2 /\ addDay >= 0 /\ liftDay >= addAt + TLOCK)
\* single shard and D1 not captured (the forged-PV scenario): liftBoot unreachable, tvlCap stays at TVL_CAP_INITIAL
InvNoLiftForged == (~D1Cap /\ ~MultiOK) => (~boot /\ cap = 1 /\ tvl <= CAPU)
InvBootDepositCap == (~boot => (cap = 1 /\ tvl <= CAPU)) /\ tvl <= cap * CAPU
BootLatched == [][boot => boot']_vars
\* #21: no deposit while a hot-vault swap is pending; nothing deposited during the public period is ever taken
InvNoDepositPendingHot == ~depPend
InvNoPublicPeriodLoss  == lostNew = 0
\* probes
ProbeNoLift == ~boot
ProbeNoBadHot == ~hotBad
=============================================================================

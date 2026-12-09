------------------------------ MODULE CoreV7Tier ------------------------------
(***************************************************************************)
(* ES-D11-CORE v7 4.6 items 14 / 16 (D4-17, D4-19), 4.6.6 section 7:       *)
(* tiers Closed -> Cold -> G1 -> G2 of ONE shard, the k-of-m window        *)
(* counters, the hard sunset (height on L3 / mirrored Ethereum time,       *)
(* whichever comes first), run-off, the deposit gate and the exit line.    *)
(* Appendix C.7 #36 #37 #38 #39 #41 #45, C.3 #18.  SMALL model: one step = *)
(* one balance window = one day; T_PEND and the set validity are in        *)
(* CoreV7BA; the quota arithmetic is in CoreV7Quota.                       *)
(*   lW   L3: classes of the last M DERIVED sets (0: n < COLD, 1, 2: >=    *)
(*        GRAD) -> latches cr (bridge_cold_ready), gr (witness_graduated), *)
(*        orr (bridge_open_ready), l3ro (boot_runoff)                      *)
(*   gW   registry, v7 rule: per window "a directly witnessed, matured     *)
(*        checkpoint exists and the set used had n >= COLD (1) / GRAD (2)";*)
(*        a skipped window shifts in 0                                     *)
(*   sW / cs / gs  what a mutant registry counts instead (CountMode)       *)
(*   nR   the last NH INSTALLED sets' n (n-hat = their minimum); a derived *)
(*        set with n < FORM is not installed (the current set stays)       *)
(* Flips happen only inside advanceSets of a directly witnessed entry and  *)
(* read only the L3 latches carried in its PV and the registry counters.   *)
(* Mutants (negative controls): CountMode "consec" (v6: K consecutive      *)
(* windows, a missing window resets), "sigrate" (v6: a window counts only  *)
(* if the adversary signed too); SunsetMode "height" (no Ethereum mirror); *)
(* Mut: GovExtend (a governance action writes the sunset), GovSet (someone *)
(* may set the tier), FSkip (F_CAN_SIGN skips the window count),           *)
(* DegradeBack (degradation moves the tier back to Closed),                *)
(* RunoffStopsPay (run-off also stops payouts).                            *)
(***************************************************************************)
EXTENDS Integers, Sequences, FiniteSets, TLC

CONSTANTS M, K, NH, SUN, EX, NSet, HaltOK, SkipBud, CountMode, SunsetMode, Mut, MultiShard, FastChain

FORM == 4
COLD == 10
GRAD == 262
HCAP == SUN + 2
VARIABLES et, ht, sunE, sunH, lW, gW, sW, cs, gs, nR, tier, runoff, cr, gr, orr, mu, l3ro, seen, skb,
          depv, stall, nopay, exited, badFlip, missOpen, lateDep, hgtDep
vars == <<et, ht, sunE, sunH, lW, gW, sW, cs, gs, nR, tier, runoff, cr, gr, orr, mu, l3ro, seen, skb,
          depv, stall, nopay, exited, badFlip, missOpen, lateDep, hgtDep>>

Min(a, b) == IF a < b THEN a ELSE b
Cls(n) == IF n >= GRAD THEN 2 ELSE IF n >= COLD THEN 1 ELSE 0
Shift(s, x) == Append(Tail(s), x)
Cnt(s, c) == Cardinality({i \in 1..Len(s) : s[i] >= c})
MinOf(s) == CHOOSE x \in {s[i] : i \in 1..Len(s)} : \A j \in 1..Len(s) : x <= s[j]
Zeros(n) == [i \in 1..n |-> 0]

Init == /\ et = 0 /\ ht = 0 /\ sunE = SUN /\ sunH = SUN
        /\ lW = Zeros(M) /\ gW = Zeros(M) /\ sW = Zeros(M) /\ cs = 0 /\ gs = 0
        /\ nR \in {[i \in 1..NH |-> IF i = NH THEN n ELSE 0] : n \in {x \in NSet : x >= FORM}}   \* the pin installs the first set
        /\ tier = 0 /\ runoff = FALSE /\ cr = FALSE /\ gr = FALSE /\ orr = FALSE /\ mu = FALSE /\ l3ro = FALSE /\ seen = FALSE
        /\ skb = SkipBud /\ depv = FALSE /\ stall = 0 /\ nopay = 0 /\ exited = FALSE
        /\ badFlip = FALSE /\ missOpen = FALSE /\ lateDep = FALSE /\ hgtDep = FALSE

Step(halt, fast, nn, skip, sign, fs, multi, gext, gset) ==
  LET produced == ~halt
      ht1   == IF produced THEN Min(ht + (IF fast THEN 2 ELSE 1), HCAP) ELSE ht
      et1   == Min(et + 1, HCAP)
      sunE1 == IF gext THEN sunE + 1 ELSE sunE
      sunH1 == IF gext THEN sunH + 1 ELSE sunH
      \* ---- L3 block-end latches (pure functions of committed state) ----
      sunL3 == ht1 >= sunH1
      lW1   == IF produced THEN Shift(lW, Cls(nn)) ELSE lW
      cr1   == cr \/ (produced /\ Cnt(lW1, 1) >= K /\ ~sunL3)
      gr1   == gr \/ (produced /\ Cnt(lW1, 2) >= K)
      mu1   == mu \/ multi
      or1   == orr \/ (gr1 /\ mu1)
      ro1   == IF gr1 THEN FALSE ELSE (l3ro \/ (produced /\ sunL3))
      \* ---- registry: witness of this window's checkpoint, advanceSets ----
      cur   == nR[NH]
      wit   == produced /\ cur >= FORM /\ ~skip
      bit   == IF wit THEN Cls(cur) ELSE 0
      gW1   == IF produced THEN Shift(gW, bit) ELSE gW
      sW1   == IF produced THEN Shift(sW, IF CountMode = "sigrate" /\ ~sign THEN 0 ELSE bit) ELSE sW
      cs1   == IF ~produced THEN cs ELSE IF bit >= 1 /\ (CountMode # "sigrate" \/ sign) THEN Min(cs + 1, K) ELSE 0
      gs1   == IF ~produced THEN gs ELSE IF bit >= 2 /\ (CountMode # "sigrate" \/ sign) THEN Min(gs + 1, K) ELSE 0
      cntC  == IF CountMode = "consec" THEN cs1 >= K ELSE Cnt(sW1, 1) >= K
      cntG  == IF CountMode = "consec" THEN gs1 >= K ELSE Cnt(sW1, 2) >= K
      seen1 == seen \/ (wit /\ ro1)
      sunHit == (SunsetMode = "both" /\ et1 >= sunE1) \/ seen1
      t1    == IF wit /\ tier = 0 /\ cr1 /\ ~sunHit /\ (cntC \/ ("FSkip" \in Mut /\ fs)) THEN 1 ELSE tier
      t2    == IF wit /\ t1 = 1 /\ gr1 /\ cntG THEN 2 ELSE t1
      t3    == IF wit /\ t2 = 2 /\ or1 THEN 3 ELSE t2
      nR1   == IF wit /\ nn >= FORM THEN Shift(nR, nn) ELSE nR
      nhat  == MinOf(nR1)
      t4    == IF "DegradeBack" \in Mut /\ t3 >= 1 /\ nhat < COLD THEN 0
               ELSE IF "GovSet" \in Mut /\ gset /\ t3 = 0 THEN 1 ELSE t3
      roff1 == IF tier < 2 /\ t4 >= 2 THEN FALSE ELSE (runoff \/ (wit /\ sunHit /\ t4 < 2))
      dep   == t4 >= 1 /\ ~roff1 /\ ~(sunHit /\ t4 < 2) /\ (IF t4 = 3 THEN nhat >= GRAD ELSE nhat >= COLD)
      pay   == t4 >= 1 /\ wit /\ ~("RunoffStopsPay" \in Mut /\ (roff1 \/ (sunHit /\ t4 < 2)))
      stall1 == IF wit THEN 0 ELSE Min(stall + 1, EX)
      \* v7 predicates written independently of the registry's counters (ghost ring gW1; original sunset SUN)
      okC   == wit /\ cr1 /\ Cnt(gW1, 1) >= K /\ ~(et1 >= SUN \/ seen1)
      okG   == wit /\ gr1 /\ Cnt(gW1, 2) >= K
      okF   == wit /\ or1
      want1 == IF tier = 0 /\ okC THEN 1 ELSE tier
      want2 == IF want1 = 1 /\ okG THEN 2 ELSE want1
      want3 == IF want2 = 2 /\ okF THEN 3 ELSE want2
  IN
  /\ et' = et1 /\ ht' = ht1 /\ sunE' = sunE1 /\ sunH' = sunH1
  /\ lW' = lW1 /\ gW' = gW1 /\ sW' = sW1 /\ cs' = cs1 /\ gs' = gs1 /\ nR' = nR1
  /\ tier' = t4 /\ runoff' = roff1 /\ cr' = cr1 /\ gr' = gr1 /\ orr' = or1 /\ mu' = mu1 /\ l3ro' = ro1 /\ seen' = seen1
  /\ skb' = IF skip /\ skb < 99 THEN skb - 1 ELSE skb
  /\ depv' = dep
  /\ stall' = stall1
  /\ nopay' = IF t4 = 0 \/ pay THEN 0 ELSE Min(nopay + 1, EX + 2)
  /\ exited' = (t4 >= 1 /\ stall1 >= EX)
  \* a tier change that the v7 predicates do not produce (C.7 #39 / #45), or a move backwards (#38)
  /\ badFlip' = (badFlip \/ (t4 > tier /\ t4 > want3) \/ t4 < tier)
  \* C.3 #18: the v7 predicate holds at this advanceSets and the tier does not follow
  /\ missOpen' = (missOpen \/ t4 < want3)
  \* C.7 #36 / #37: the deposit gate is open at or after the ORIGINAL Ethereum sunset for a shard below G1
  /\ lateDep' = (lateDep \/ (dep /\ t4 < 2 /\ et1 >= SUN))
  \* observation: ... or after the L3 height sunset (possible only if the chain runs ahead of 6 s blocks)
  /\ hgtDep' = (hgtDep \/ (dep /\ t4 < 2 /\ ht1 >= SUN))

Next == \/ exited /\ UNCHANGED vars
        \/ /\ ~exited
           /\ \E halt \in (IF HaltOK THEN BOOLEAN ELSE {FALSE}) :
              \E fast \in (IF FastChain THEN BOOLEAN ELSE {FALSE}) :
              \E nn \in NSet :
              \E skip \in (IF skb > 0 THEN BOOLEAN ELSE {FALSE}) :
              \E sign \in (IF CountMode = "sigrate" THEN BOOLEAN ELSE {TRUE}) :
              \E fs \in (IF "FSkip" \in Mut THEN BOOLEAN ELSE {FALSE}) :
              \E multi \in (IF MultiShard /\ ~mu THEN BOOLEAN ELSE {FALSE}) :
              \E gext \in (IF "GovExtend" \in Mut THEN BOOLEAN ELSE {FALSE}) :
              \E gset \in (IF "GovSet" \in Mut THEN BOOLEAN ELSE {FALSE}) :
                 Step(halt, fast, nn, skip, sign, fs, multi, gext, gset)
Spec == Init /\ [][Next]_vars

TypeOK == tier \in 0..3 /\ et \in 0..HCAP /\ ht \in 0..HCAP /\ stall \in 0..EX
\* C.7 #36: no transition moves the sunset; no deposit at cold-start terms after it for a shard below G1
InvSunsetNoExtend == sunE = SUN /\ sunH = SUN /\ ~lateDep
\* C.7 #37: Ethereum mirror or L3 run-off seen, whichever is first, closes the gate
InvSunsetEitherFirst == ~lateDep /\ (depv /\ tier < 2 => ~seen)
InvNoDepAfterHeight == ~hgtDep
\* C.7 #38
TierMonotone == [][tier' >= tier /\ (runoff /\ ~runoff' => tier < 2 /\ tier' >= 2)]_vars
\* C.7 #39 / #45
InvTierDeterministic == ~badFlip
\* C.3 #18
InvOpenKofM == ~missOpen
\* C.7 #41: once open, payouts are never off for longer than the exit line without the exit being entered
InvRunoffExitReachable == ~exited => nopay < EX
\* I-37: an open deposit gate implies an open payout side (tier >= Cold, set formed)
InvNoOneWay == depv => (tier >= 1 /\ nR[NH] >= FORM)
InvNoG2Single == ~MultiShard => tier < 3
\* C.3 #18 (liveness as an invariant; only for configurations where every set has n >= COLD and no window can be
\* skipped: adversary + offline <= n - T*): the shard is open after K windows whatever the adversary signs or not
InvOpenLive == ht >= K => tier >= 1
\* reachability probes (expected to be violated)
ProbeNoCold == tier < 1
ProbeNoG1 == tier < 2
ProbeNoG2 == tier < 3
ProbeNoRunoffCleared == ~(seen /\ tier >= 2 /\ depv)
ProbeNoRunoff == ~runoff
ProbeNoExit == ~exited
=============================================================================

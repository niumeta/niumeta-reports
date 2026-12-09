------------------------------ MODULE CoreV7LQ ------------------------------
(***************************************************************************)
(* Round 4 (CORE v6, appendix C.3 #13 / C.5 #29 - #31) = ../v5/CoreV5LQ.tla *)
(* plus the two other fences of the v6 witness gate and its maturity rule: *)
(*   Ckpt    2 = only a balance-checkpoint advance (one per day = every    *)
(*           second step) can be witnessed and mature (D4-10(a)); other    *)
(*           advances are accepted (they are the base of the next one) but *)
(*           never mature; 1 = every advance (v5 abstraction)              *)
(*   TTLs    BA_SET_TTL in steps (60 = 30 d): the witness must be accepted *)
(*           while now <= tau_origin + TTL; tau_origin = header time of    *)
(*           the latest matured state (liveAge); the witness lands with    *)
(*           the acceptance when Delay = 2 and Delay - 2 steps later       *)
(*           otherwise; 0 = not modelled                                   *)
(*   FenceM  D4-10(d) in steps (60): at maturity, now - tau_base <= FenceM *)
(*           (reading PV-2: tau_base = header time of the previously       *)
(*           accepted state); 0 = not modelled                             *)
(* A fenced-off / un-witnessable advance is skipped, not blocking.         *)
(* With Ckpt = 1, TTLs = 0, FenceM = 0 the state graph is CoreV5LQ's.      *)
(* The text below is the v5 header.                                        *)
(* Round 3 (CORE v5 / D3 v7) = ../v4/CoreV4LQ.tla plus                     *)
(*   Delay   steps between "advance accepted" and "advance matured":       *)
(*           0 = v4 abstraction; 2 = T_PEND 24 h (D4-13) with a timely     *)
(*           witness; 3 / 4 = witness 12 / 24 h late                       *)
(*   FenceN  D3 v7 5.6 item 1 (in the design since D3 v5, NOT modelled in  *)
(*           round 2): the registry rejects an advance whose base state    *)
(*           (= the last accepted one) has a header time older than        *)
(*           N = 28 d = 56 steps; 0 = not modelled                         *)
(* The text below is the v4 header.                                        *)
(* ES-D11-CORE v4 / ES-D3 v6: chain "alive but censoring" (CENSOR) and     *)
(* drip-feeding blocks (DRIP) against                                      *)
(*   criterion L  = D3 v6 6.3 item 14 (gbc_liveness_gate: W = 7 d,         *)
(*                  G = 600 s, C = 3.5 d, first-seen anchoring), D3-9      *)
(*   criterion Q  = D3 v6 6.3 item 15 + ForceQueue (CORE 4.9) + anchor     *)
(*                  registry D4-9 (FQ_DEADLINE = 7 d)                      *)
(* Review v4 M-2: "proven time is fresh" and "a new withdrawal can be      *)
(* created now" are two different quantities.  Here a user keeps           *)
(* submitting a withdrawal request at every step (directly and, when the   *)
(* ForceQueue is deployed, through it); wait = age of the oldest request   *)
(* that is not yet in a matured (proven) state.                            *)
(*                                                                         *)
(* One step = 12 h (so that 3.5 d = 7 steps is exact).  7 d = 14, 14 d =   *)
(* 28, 35 d = 70 steps.  No stops, SI healthy, single shard (item 14 and   *)
(* D4-9 are per shard; single-shard exit <-> per-shard exit timeline).     *)
(*                                                                         *)
(* Adv = "D1": D1 captured to the action threshold (controls block         *)
(*             production, header times, inclusion of Ethereum finality    *)
(*             records); D2 honest.                                        *)
(* Adv = "D2": D2 captured (signs any checkpoint); in D1 a withholding     *)
(*             minority (>= 31/129) can stall or censor but cannot forge.  *)
(* Adv = "none": honest chain with one outage (<= OutMax steps) and one    *)
(*             Ethereum-prover outage (<= EthOutMax steps); a spammer      *)
(*             floods the ForceQueue.                                      *)
(* Modes of a step: serve (blocks, everything included), qonly (blocks,    *)
(* direct withdrawals censored, visible ForceQueue head consumed as the    *)
(* block validity rule demands), blind (blocks, Ethereum finality records  *)
(* not ingested => queue invisible, nothing consumed), censor (= blind     *)
(* when no ForceQueue exists), halt (no blocks).                           *)
(*                                                                         *)
(* ForceQueue arithmetic: 1 unit = what a spammer can enqueue in one step  *)
(* at FQ_MAX_PER_BLOCK = 8 per Ethereum block (0.667 / s).  A present,     *)
(* visible step consumes CONS = 4 units (FQ_CAP_BASE = 16 per 6 s block =  *)
(* 2.67 / s, scaled with the header-time gap).  Flood = units enqueued per *)
(* step (1 = the contract maximum; > 4 = mutant "no per-block cap").       *)
(***************************************************************************)
EXTENDS Integers, Sequences, FiniteSets, TLC

CONSTANTS
    GateL,      \* D2 members apply item 14
    Anchor,     \* item 14 clause 3 (first-seen anchoring); FALSE = header times only (back-filling counts)
    GateQ,      \* block validity rule + item 15(b) at honest D2 members
    D49b,       \* anchor registry rejects an advance whose state has not consumed every request older than 7 d
    Adv,        \* "none" | "D1" | "D2"
    Flood,
    Sparse,     \* Flood = 0 only: the queue still receives one entry of negligible volume in every step
    OutMax, EthOutMax,
    AllowServe, \* adversarial runs with a ForceQueue: also offer the (dominated) mode "serve"
    ModeSet,    \* adversarial runs: restrict the adversary to these modes ({} = no restriction)
    LAbs,       \* TRUE: counter abstraction of the 14-step presence history (sound over-approximation:
                \* the bit leaving the window is chosen non-deterministically); used for adversarial runs
    WaitMax,    \* bound asserted by InvServe
    RealMin,    \* bound asserted by InvL
    WCAP,
    Delay, FenceN, Ckpt, TTLs, FenceM,
    FenceD2     \* v7 D4-10 (d2) in steps (60): at maturity tm(q) = acceptance + Delay, the age of the anchor (header time of
                \* the previous matured checkpoint entry) must be <= FenceD2; 0 = off (then this module is CoreV6LQ)

VARIABLES
    real,       \* <<b1..b14>>: the chain really produced blocks in step -1 .. -14 (b1 = previous step)
    cc, lastP,  \* LAbs: number of credited steps in the window; presence of the previous step
    bl,         \* ForceQueue backlog (units, FIFO)
    qa,         \* Flood = 0 /\ Sparse: age of the oldest unconsumed entry
    liveAge,    \* now - Vault.lastLiveAt (steps)
    aliveAge,   \* now - CRV.lastAliveAt
    wk, wq, a1, \* step in the alive week; quorum reached this week; honest side's ALIVE-1 holds this week
    incl,       \* age of the oldest request not yet included in a NiuMeta state
    wait,       \* age of the oldest request not yet in a matured state
    out, outDone, eo, eoDone,
    badL,       \* ghost: honest D2 signed (item 14 Pass) with fewer than RealMin really present steps in the window
    exited,
    pend,       \* v5: incl-values of the advances accepted in the last Delay steps (-1 = none), newest first
    accAge      \* v5: steps since the last accepted advance (its header time = base of the next one)

vars == <<real, cc, lastP, bl, qa, liveAge, aliveAge, wk, wq, a1, incl, wait, out, outDone, eo, eoDone, badL, exited, pend, accAge>>

W       == 14     \* GBC_LIVE_WINDOW 7 d
C       == 7      \* GBC_LIVE_COVER_MIN 3.5 d
DEADL   == 14     \* FQ_DEADLINE 7 d
CONS    == 4
ALIVE2  == 28     \* ALIVE-2: 14 d
N_EXIT  == 70     \* 35 d
BLCAP   == (N_EXIT + 2 * W) * (IF Flood > 0 THEN Flood ELSE 1)
FQ      == GateQ \/ D49b
Min(a, b) == IF a < b THEN a ELSE b
Max(a, b) == IF a > b THEN a ELSE b

Init ==
    /\ real = [i \in 1..W |-> TRUE] /\ cc = W /\ lastP = TRUE
    /\ bl = 0 /\ qa = 0 /\ liveAge = 0 /\ aliveAge = 0 /\ wk = 0 /\ wq = FALSE /\ a1 = FALSE
    /\ incl = 0 /\ wait = 0 /\ out = 0 /\ outDone = FALSE /\ eo = 0 /\ eoDone = FALSE
    /\ badL = FALSE /\ exited = FALSE
    /\ pend = [i \in 1..Delay |-> -1] /\ accAge = 0

Modes0 ==
    IF Adv = "none" THEN {"serve"} \cup (IF ~outDone /\ out < OutMax THEN {"halt"} ELSE {})
    ELSE IF FQ THEN {"qonly", "blind", "halt"} \cup (IF AllowServe THEN {"serve"} ELSE {})
    ELSE {"serve", "censor", "halt"}
Modes == IF Adv = "none" \/ ModeSet = {} THEN Modes0 ELSE Modes0 \cap ModeSet

Step(mode, ethDown, sgn, asg, drop) ==
  LET p      == mode # "halt"
      \* window of W steps ending with the current one; index 1 = current step
      win    == [i \in 1..W |-> IF i = 1 THEN p ELSE real[i - 1]]
      realCov == Cardinality({i \in 1..W : win[i]})
      \* credited presence.  Anchored: a timely checkpoint block lets the adversary back-date the interior of
      \* its own segment (<= 100 x G = 16.7 h): a really present step also credits the step before it
      \* (24 h >= 16.7 h, conservative).  Not anchored: one present step back-fills the whole window.
      cred(i) == IF Adv # "D1" THEN win[i]
                 ELSE IF ~Anchor THEN p
                 ELSE win[i] \/ (i > 1 /\ win[i - 1])
      \* LAbs: the oldest bit leaves (drop), the current step enters; anchored back-dating by a captured D1
      \* also credits the previous step if it was absent
      cc1    == LET a == cc - drop + (IF p THEN 1 ELSE 0)
                         + (IF p /\ ~lastP /\ Adv = "D1" /\ Anchor THEN 1 ELSE 0)
                IN  IF a > W THEN W ELSE a
      cover  == IF LAbs THEN (IF Adv = "D1" /\ ~Anchor THEN (IF p THEN W ELSE 0) ELSE cc1)
                ELSE Cardinality({i \in 1..W : cred(i)})
      Lpass  == p /\ (~GateL \/ cover >= C)
      vis    == p /\ mode \in {"serve", "qonly"} /\ ~ethDown
      bl1    == IF FQ THEN Min(bl + Flood, BLCAP) ELSE 0
      bl2    == IF vis THEN Max(bl1 - CONS, 0) ELSE bl1
      qAge   == IF ~FQ THEN 0
                ELSE IF Flood > 0 THEN (bl2 + Flood - 1) \div Flood
                ELSE IF Sparse /\ ~vis THEN Min(qa + 1, DEADL + 1) ELSE 0
      overdue == FQ /\ qAge > DEADL                    \* FQ.requiredBy(tau) > fq_consumed
      sign   == p /\ (IF Adv = "D2" THEN sgn ELSE Lpass /\ (GateQ => ~overdue))
      fenceOK == FenceN = 0 \/ accAge + 1 <= FenceN
      acc    == sign /\ (D49b => ~overdue) /\ fenceOK
      \* v6: will this advance mature?  checkpoint step, witness inside the set's TTL, maturity fence
      useful == /\ wk % Ckpt = 0
                /\ (TTLs = 0 \/ liveAge + 1 + (IF Delay > 2 THEN Delay - 2 ELSE 0) <= TTLs)
                /\ (FenceM = 0 \/ accAge + 1 + Delay <= FenceM)
                /\ (FenceD2 = 0 \/ liveAge + 1 + Delay <= FenceD2)
      incl1  == IF mode = "serve" THEN 0
                ELSE IF FQ /\ vis THEN Min(incl + 1, qAge)
                ELSE Min(incl + 1, WCAP)
      \* v5: the advance accepted Delay steps ago matures now (its header time is Delay steps old)
      matV   == IF Delay = 0 THEN (IF acc /\ useful THEN incl1 ELSE -1) ELSE pend[Delay]
      wait1  == IF matV >= 0 THEN Min(matV + Delay, WCAP) ELSE Min(wait + 1, WCAP)
      live1  == IF matV >= 0 THEN Delay ELSE Min(liveAge + 1, N_EXIT)
      \* alive co-signature: honest D1 seats need a finalized block this week, honest D2 seats an item-14 Pass
      \* this week (D3-11); ALIVE-2 on the start-of-step clock; the captured side signs at will
      a1n    == (IF wk = 0 THEN FALSE ELSE a1) \/ (IF Adv = "D2" THEN p ELSE Lpass)
      pol    == a1n /\ liveAge <= ALIVE2
      wq1    == (IF wk = 0 THEN FALSE ELSE wq) \/ (pol /\ (Adv = "none" \/ asg))
      alive1 == IF wq1 THEN 0 ELSE Min(aliveAge + 1, N_EXIT)
      exitNow == live1 >= N_EXIT /\ alive1 >= N_EXIT
  IN
  IF exitNow
  THEN /\ exited' = TRUE /\ real' = [i \in 1..W |-> TRUE] /\ cc' = W /\ lastP' = TRUE /\ bl' = 0 /\ qa' = 0 /\ liveAge' = 0 /\ aliveAge' = 0
       /\ wk' = 0 /\ wq' = FALSE /\ a1' = FALSE /\ incl' = 0 /\ wait' = 0
       /\ out' = 0 /\ outDone' = FALSE /\ eo' = 0 /\ eoDone' = FALSE
       /\ badL' = badL /\ pend' = [i \in 1..Delay |-> -1] /\ accAge' = 0
  ELSE /\ exited' = FALSE
       \* v5 metric: age of the oldest request at the moment it enters a matured state
       /\ (IF matV >= 0 /\ wait1 < wait + 1 /\ wait + 1 > TLCGet(3)
           THEN TLCSet(3, wait + 1) /\ PrintT(<<"NEWSERVED", wait + 1>>) ELSE TRUE)
       /\ real' = IF GateL /\ ~LAbs /\ (Anchor \/ Adv # "D1") THEN win ELSE real
       /\ cc' = (IF GateL /\ LAbs THEN cc1 ELSE cc) /\ lastP' = (IF GateL /\ LAbs THEN p ELSE lastP)
       /\ bl' = bl2 /\ qa' = (IF Flood = 0 THEN qAge ELSE 0) /\ liveAge' = live1 /\ aliveAge' = alive1
       /\ wk' = (wk + 1) % W /\ wq' = wq1 /\ a1' = a1n
       /\ incl' = incl1 /\ wait' = wait1
       /\ out' = IF Adv = "none" /\ mode = "halt" THEN out + 1 ELSE 0
       /\ outDone' = (outDone \/ (out > 0 /\ mode # "halt"))
       /\ eo' = IF ethDown THEN eo + 1 ELSE 0
       /\ eoDone' = (eoDone \/ (eo > 0 /\ ~ethDown))
       /\ pend' = [i \in 1..Delay |-> IF i = 1 THEN (IF acc /\ useful THEN incl1 ELSE -1) ELSE pend[i - 1]]
       /\ accAge' = IF acc THEN 0 ELSE Min(accAge + 1, FenceN + 1)
       /\ badL' = (badL \/ (Adv # "D2" /\ GateL /\ ~LAbs /\ sign /\ realCov < RealMin))

Next ==
    \/ exited /\ UNCHANGED vars
    \/ /\ ~exited
       /\ \E mode \in Modes :
          \E ethDown \in (IF Adv = "none" /\ ~eoDone /\ eo < EthOutMax THEN BOOLEAN ELSE {FALSE}) :
          \E sgn \in (IF Adv = "D2" /\ mode # "halt" THEN BOOLEAN ELSE {FALSE}) :
          \E asg \in (IF Adv # "none" THEN BOOLEAN ELSE {FALSE}) :
          \E drop \in (IF GateL /\ LAbs THEN {d \in {0, 1} : (d = 1 => cc >= 1) /\ (d = 0 => cc <= W - 1)} ELSE {0}) :
            Step(mode, ethDown, sgn, asg, drop)

Spec == Init /\ [][Next]_vars

ASSUME TLCSet(1, 0) /\ TLCSet(2, 0) /\ TLCSet(3, 0)
TrackWait == IF wait > TLCGet(1) THEN TLCSet(1, wait) /\ PrintT(<<"NEWWAIT", wait>>) ELSE TRUE
TrackLive == IF liveAge > TLCGet(2) THEN TLCSet(2, liveAge) /\ PrintT(<<"NEWLIVE", liveAge>>) ELSE TRUE

\* every request reaches a matured state within WaitMax steps, or the bridge exits
InvServe  == exited \/ wait <= WaitMax
InvNoExit == ~exited
\* v5: the base of the next advance is still inside the fence N (otherwise nothing is ever accepted again)
InvNoDoom == /\ (FenceN = 0 \/ exited \/ accAge < FenceN)
             \* v6: the installed set has not expired (otherwise nothing is ever witnessed again without a bootstrap pin)
             /\ (TTLs = 0 \/ exited \/ liveAge <= TTLs)
\* item 14: an honest signature implies >= RealMin really present steps in the 7-day window
InvL      == ~badL
\* honest chain: the ForceQueue never makes it miss the deadline
InvFQ     == Adv = "none" => (Flood = 0 \/ (bl + Flood - 1) \div Flood <= DEADL)
=============================================================================

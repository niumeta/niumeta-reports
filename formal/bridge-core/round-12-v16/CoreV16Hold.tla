----------------------------- MODULE CoreV16Hold -----------------------------
(***************************************************************************)
(* ROUND 12, appendix C.2 #10: deposits usable only after review           *)
(* (ES-D11-CORE v16 10.4; D4-20 v16; DR-6 v16) + the two main-session      *)
(* decisions of handover 1.116 on item 105:                                *)
(*  (a) the hold TRAVELS with a forced-debited amount (the part of a       *)
(*      forced debit that is taken from held funds stays held at the       *)
(*      receiver, under the coverage condition of the original deposit);   *)
(*  (b) bal_cov_v1 is keyed by the registry ADDRESS.                       *)
(* One shard, two principals (p1 receives the mints, p2 is the other       *)
(* party), blocks h = 0, 1, ...  Small model.                              *)
(*  Mint: deposit number i (global, monotone) mints NOM to p1 in the block *)
(*   under construction (h_mint = h + 1) and writes a hold record.  A      *)
(*   FORGED mint (a minting defect: nUSD without a deposit) is what the    *)
(*   review is for: no honest witness layer signs a checkpoint whose state *)
(*   contains it.                                                          *)
(*  Checkpoint: the current registry exports the coverage fact (seq, H,    *)
(*   ingestedCount, witnessOk) for the state after block h - only if the   *)
(*   release predicate holds: expert witness, and after the latch also the *)
(*   guardian review (ExpCap / GuaCap: that layer is captured and signs    *)
(*   anything; an honest layer signs iff the state has no forged mint).    *)
(*  Import: a fact enters NiuMeta DLY blocks after it was emitted - v16:   *)
(*   only if its emitter is Vault.currentReg() AT THE IMPORT; an event of  *)
(*   any other address is ignored.  (Dedupe key (reg, seq): an imported    *)
(*   fact leaves the log; of the pending facts of one emitter only the     *)
(*   newest is kept - an older one is dominated.)  bal_cov only advances   *)
(*   (H and ingestedCount both not smaller).                               *)
(*  Block end: if the record at the cursor satisfies i <= cov.ic /\        *)
(*   h_mint <= cov.H it is unlocked (K_UNLOCK = 1 deposit per block) - new *)
(*   fact in this block or not.                                            *)
(*  User debit (Spend / Xfer): only from spendable = balance - held.       *)
(*  Forced debit: spendable first, then held (records with the largest     *)
(*   deposit number first).                                                *)
(*  Exit: pins the newest witnessed checkpoint state; a principal's claim  *)
(*   is its balance in that state, held part included.                     *)
(* Adversary: forged mints (NF), a contract X that emits coverage events   *)
(*  with the same signature (Rogue), the replaced registry emitting after  *)
(*  it was replaced (OldReg), a current registry A that exports an         *)
(*  oversized fact before it is replaced (ADef - outside the premise of    *)
(*  10.4; used for (b) only), forced debits it can provoke, stalls.        *)
(* Mode (mutations / negative controls):                                   *)
(*  "anysrc"      coverage events accepted by signature only (v15)         *)
(*  "emit_time"   source judged at EMISSION: events the replaced registry  *)
(*                emitted before the swap are still imported after it      *)
(*  "cov_by_shard" bal_cov_v1 keyed by shard only (v16 text; (b) off)      *)
(*  "no_travel"   forced-debited held amount is spendable at the receiver  *)
(*                (v16 text; (a) off)                                      *)
(*  "spend_held"  a user debit may use held funds                          *)
(*  "need_new_fact" unlock only in a block that imported a fact (v15)      *)
(*  "no_cover"    unlock without the coverage test                         *)
(*  "timeout_unlock" a record is unlocked 3 blocks after its mint without  *)
(*                a cover (the path 10.4 (6) excludes)                     *)
(*  "exit_spendable" exit claim = spendable part only                      *)
(*  "forced_spendable_only" forced debit takes spendable only (v15)        *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC
CONSTANTS ND, NF, NOM, DLY, HMAX, OPS, FDEB, Mode, Rogue, OldReg, ADef, SwapOn, StallOn, Latch, ExpCap, GuaCap, ExitOn
VARIABLES h, ing, newFact,                   \* chain: height, ingested count of the state after block h, a fact came in this block
          bal, recs,                         \* accounts: balance per principal, hold records
          minted, nforged, fg0,              \* mints: number, forged ones, height of the first forged mint (0: none)
          facts, nseq, cur, swapH, stall,    \* Ethereum: coverage events not yet imported, per-emitter sequence, current registry
          cov, trueCov,                      \* bal_cov_v1 (by key); ghost: the newest GENUINE cover imported
          badUnlock, badUnlockB, leak, usedHeld, lagc, unl,     \* ghosts
          snap, exited, ent,                 \* exit
          fdeb, ops                          \* budgets
chain == <<h, ing, newFact>>
acct  == <<bal, recs>>
mintv == <<minted, nforged, fg0>>
eth   == <<facts, nseq, cur, swapH, stall>>
covv  == <<cov, trueCov>>
gh    == <<badUnlock, badUnlockB, leak, usedHeld, lagc, unl>>
exitv == <<snap, exited, ent>>
cnt   == <<fdeb, ops>>
vars == <<chain, acct, mintv, eth, covv, gh, exitv, cnt>>
M(x) == x \in Mode
P == {"p1", "p2"}
Other(p) == IF p = "p1" THEN "p2" ELSE "p1"
RECURSIVE SumNom(_)
SumNom(S) == IF S = {} THEN 0 ELSE LET r == CHOOSE x \in S : TRUE IN r.nom + SumNom(S \ {r})
Held(p)  == SumNom({r \in recs : r.p = p})
Spendable(p) == bal[p] - Held(p)
ForgedHeld == SumNom({r \in recs : r.fg})
Key(reg) == IF M("cov_by_shard") THEN "s" ELSE reg
C0 == [H |-> 0, ic |-> 0]
NoSnap == [H |-> -1, bal |-> [p \in P |-> 0], held |-> [p \in P |-> 0], fg |-> FALSE]

Init == /\ h = 0 /\ ing = 0 /\ newFact = FALSE /\ bal = [p \in P |-> 0] /\ recs = {}
        /\ minted = 0 /\ nforged = 0 /\ fg0 = 0
        /\ facts = {} /\ nseq = [r \in {"A", "B", "X"} |-> 0] /\ cur = "A" /\ swapH = -1 /\ stall = FALSE
        /\ cov = [k \in {"A", "B", "X", "s"} |-> C0] /\ trueCov = C0
        /\ badUnlock = FALSE /\ badUnlockB = FALSE /\ leak = 0 /\ usedHeld = FALSE /\ lagc = 0 /\ unl = 0
        /\ snap = NoSnap /\ exited = FALSE /\ ent = [p \in P |-> 0] /\ fdeb = 0 /\ ops = 0

\* ---- NiuMeta side
Mint == /\ ~exited /\ minted < ND
        /\ \E f \in (IF nforged < NF THEN BOOLEAN ELSE {FALSE}) :
             /\ minted' = minted + 1 /\ bal' = [bal EXCEPT !["p1"] = @ + NOM]
             /\ recs' = recs \cup {[id |-> minted + 1, p |-> "p1", nom |-> NOM, hm |-> h + 1, fg |-> f]}
             /\ nforged' = (IF f THEN nforged + 1 ELSE nforged)
             /\ fg0' = (IF f /\ fg0 = 0 THEN h + 1 ELSE fg0)
        /\ UNCHANGED <<chain, eth, covv, gh, exitv, cnt>>
\* user-initiated debit of one unit (payment, stake, withdrawal seal ...): only spendable
Spend == /\ ~exited /\ ops < OPS
         /\ \E p \in P : /\ bal[p] >= 1 /\ (Spendable(p) >= 1 \/ M("spend_held"))
                         /\ bal' = [bal EXCEPT ![p] = @ - 1]
                         /\ usedHeld' = (usedHeld \/ Spendable(p) < 1)
         /\ ops' = ops + 1
         /\ UNCHANGED <<chain, recs, mintv, eth, covv, badUnlock, badUnlockB, leak, lagc, unl, exitv, fdeb>>
\* transfer of one spendable unit to the other principal (received funds are spendable)
Xfer == /\ ~exited /\ ops < OPS
        /\ \E p \in P : /\ Spendable(p) >= 1 /\ bal' = [bal EXCEPT ![p] = @ - 1, ![Other(p)] = @ + 1]
        /\ ops' = ops + 1
        /\ UNCHANGED <<chain, recs, mintv, eth, covv, gh, exitv, fdeb>>
\* protocol-forced debit of one unit from p in favour of the other principal: spendable first, then held (largest number)
MaxRec(p) == CHOOSE r \in {x \in recs : x.p = p} : \A y \in {x \in recs : x.p = p} : y.id <= r.id
Forced == /\ ~exited /\ fdeb < FDEB
          /\ \E p \in P : /\ bal[p] >= 1
               /\ LET q == Other(p) IN
                  IF Spendable(p) >= 1 \/ M("forced_spendable_only")
                  THEN /\ Spendable(p) >= 1 /\ bal' = [bal EXCEPT ![p] = @ - 1, ![q] = @ + 1] /\ UNCHANGED <<recs, leak>>
                  ELSE LET r == MaxRec(p)
                           rest == IF r.nom = 1 THEN recs \ {r} ELSE (recs \ {r}) \cup {[r EXCEPT !.nom = @ - 1]}
                           qr == {x \in rest : x.p = q /\ x.id = r.id}
                           moved == IF qr = {} THEN rest \cup {[r EXCEPT !.p = q, !.nom = 1]}
                                    ELSE LET o == CHOOSE x \in qr : TRUE IN (rest \ {o}) \cup {[o EXCEPT !.nom = @ + 1]}
                       IN /\ bal' = [bal EXCEPT ![p] = @ - 1, ![q] = @ + 1]
                          /\ recs' = (IF M("no_travel") THEN rest ELSE moved)
                          /\ leak' = (IF M("no_travel") /\ r.fg THEN leak + 1 ELSE leak)
          /\ fdeb' = fdeb + 1
          /\ UNCHANGED <<chain, mintv, eth, covv, badUnlock, badUnlockB, usedHeld, lagc, unl, exitv, ops>>
\* ---- checkpoint -> registry -> Ethereum log
NoForgedAt(H) == fg0 = 0 \/ fg0 > H
Witnessed(H) == /\ (ExpCap \/ NoForgedAt(H))
                /\ (Latch => (GuaCap \/ NoForgedAt(H)))
\* only the NEWEST pending event of an emitter (of the same kind) is kept: an older one is dominated (cov only advances)
Emit(reg, H, ic, gen) == /\ facts' = {f \in facts : ~(f.reg = reg /\ f.gen = gen)} \cup {[reg |-> reg, H |-> H, ic |-> ic, born |-> h, gen |-> gen, pre |-> (reg = cur)]}
                         /\ nseq' = [nseq EXCEPT ![reg] = IF gen THEN @ ELSE @ + 1]
Checkpoint == /\ ~stall /\ ~exited /\ Witnessed(h) /\ h >= 1
              /\ snap.H < h                                   \* one checkpoint per height
              /\ Emit(cur, h, ing, NoForgedAt(h))
              /\ snap' = [H |-> h, bal |-> bal, held |-> [p \in P |-> Held(p)], fg |-> ~NoForgedAt(h)]
              /\ UNCHANGED <<chain, acct, mintv, cur, swapH, stall, covv, gh, exited, ent, cnt>>
\* adversarial events: a foreign contract; the replaced registry after the swap; a defective current registry A (ADef)
AdvEmit == /\ \E reg \in {"A", "X"} :
                /\ nseq[reg] < 1                              \* one adversarial event per emitter
                /\ \/ (reg = "X" /\ Rogue)
                   \/ (reg = "A" /\ OldReg /\ cur = "B")
                   \/ (reg = "A" /\ ADef /\ cur = "A")
                /\ Emit(reg, HMAX, ND, FALSE)
           /\ UNCHANGED <<chain, acct, mintv, cur, swapH, stall, covv, gh, exitv, cnt>>
Swap == /\ SwapOn /\ cur = "A" /\ cur' = "B" /\ swapH' = h
        /\ UNCHANGED <<chain, acct, mintv, facts, nseq, stall, covv, gh, exitv, cnt>>
SetStall == /\ StallOn /\ ~stall /\ stall' = TRUE
            /\ UNCHANGED <<chain, acct, mintv, facts, nseq, cur, swapH, covv, gh, exitv, cnt>>
\* ---- import into NiuMeta (same path as the deposits; matured)
SourceOK(f) == \/ M("anysrc")
               \/ f.reg = cur
               \/ (M("emit_time") /\ f.reg \in {"A", "B"} /\ f.pre)
Import == /\ ~exited
          /\ \E f \in facts : /\ h >= f.born + DLY /\ SourceOK(f)
               /\ facts' = facts \ {f}
               /\ LET k == Key(f.reg) IN
                  cov' = (IF f.H >= cov[k].H /\ f.ic >= cov[k].ic THEN [cov EXCEPT ![k] = [H |-> f.H, ic |-> f.ic]] ELSE cov)
               /\ trueCov' = (IF f.gen /\ f.H >= trueCov.H THEN [H |-> f.H, ic |-> f.ic] ELSE trueCov)
          /\ newFact' = TRUE
          /\ UNCHANGED <<h, ing, acct, mintv, nseq, cur, swapH, stall, gh, exitv, cnt>>
\* ---- block end: unlock at the cursor
HeadId == CHOOSE i \in {r.id : r \in recs} : \A j \in {r.id : r \in recs} : i <= j
Cov == cov[Key(cur)]
HeadCovered == recs # {} /\ (\/ M("no_cover")
                              \/ (M("timeout_unlock") /\ \A r \in {x \in recs : x.id = HeadId} : h - r.hm >= 3)
                              \/ \A r \in {x \in recs : x.id = HeadId} : r.id <= Cov.ic /\ r.hm <= Cov.H)
Block == /\ h < HMAX /\ ~exited /\ h' = h + 1 /\ ing' = minted /\ newFact' = FALSE
         /\ IF HeadCovered /\ (newFact \/ ~M("need_new_fact"))
            THEN LET U == {x \in recs : x.id = HeadId} IN
                 /\ recs' = recs \ U /\ unl' = (IF unl < 2 THEN unl + 1 ELSE unl)
                 /\ badUnlock' = (badUnlock \/ \E r \in U : ~(r.id <= trueCov.ic /\ r.hm <= trueCov.H))
                 /\ badUnlockB' = (badUnlockB \/ \E r \in U : swapH >= 0 /\ r.hm > swapH /\ ~(r.id <= trueCov.ic /\ r.hm <= trueCov.H))
                 /\ leak' = leak + SumNom({r \in U : r.fg})
                 /\ lagc' = 0
            ELSE /\ UNCHANGED <<recs, unl, badUnlock, badUnlockB, leak>>
                 /\ lagc' = (IF HeadCovered THEN 1 ELSE 0)
         /\ UNCHANGED <<bal, mintv, eth, covv, usedHeld, exitv, cnt>>
\* ---- exit: pins the newest witnessed checkpoint state
Exit == /\ ExitOn /\ ~exited /\ snap.H >= 0 /\ exited' = TRUE
        /\ ent' = [p \in P |-> IF M("exit_spendable") THEN snap.bal[p] - snap.held[p] ELSE snap.bal[p]]
        /\ UNCHANGED <<chain, acct, mintv, eth, covv, gh, snap, cnt>>
Next == Mint \/ Spend \/ Xfer \/ Forced \/ Checkpoint \/ AdvEmit \/ Swap \/ SetStall \/ Import \/ Block \/ Exit
Spec == Init /\ [][Next]_vars

TypeOK == h \in 0..HMAX /\ minted \in 0..ND /\ \A p \in P : bal[p] >= 0
\* 10.4 (2)(4): spendable >= 0; a user-initiated debit never uses held funds
InvHeldNotSpent == ~usedHeld /\ \A p \in P : Spendable(p) >= 0
\* 10.4 (3)(5)(6): a record is unlocked only when a genuine fact of the then-current registry, imported under the v16 rule,
\* covers it - whatever else happens (stall, foreign events, replaced registry); premise: the CURRENT registry is not
\* defective (not with ADef)
InvUnlockNeedsCover == ~badUnlock
\* decision (b): a deposit minted after the registry was replaced is unlocked only under a genuine cover
InvUnlockAfterSwap == ~badUnlockB
\* the value of a forged mint never becomes spendable anywhere (it stays held, wherever a forced debit moves it)
InvForgedContained == leak = 0 /\ ForgedHeld = nforged * NOM
\* 10.4 (7): the exit claim of a principal is its whole balance in the pinned state (held part included)
InvExitIncludesHeld == exited => \A p \in P : ent[p] = snap.bal[p]
\* the pinned state is a witnessed one: no forged mint in it (with an honest witness layer)
InvExitNoForged == exited => ~snap.fg
\* 10.4 (5) v16: a covered record at the cursor is unlocked at the next block end - new fact or not
InvUnlockContinues == lagc = 0
\* probes (violated = reachable)
ProbeNoUnlock == unl = 0
ProbeNoTwoUnlocks == unl < 2
=============================================================================

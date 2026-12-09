---------------------------- MODULE CoreV19Merged ----------------------------
(***************************************************************************)
(* ROUND 14 (V259 TLA-14), appendix C.2 #3a of ES-D11-CORE v19: the MERGED *)
(* model - CoreV19Hold (deposits usable after review, tenure slot of 10.4  *)
(* (2) v19) with the import made of THREE LEGS as in CoreV18Cursor(K):     *)
(*  Submit*  a record is accepted in a block (FFG leg; only cursor, proofs *)
(*           and shape are checked there): it joins pend with the tenure e *)
(*           of its basis state.  Three kinds: deposit (dedup key = number *)
(*           j), coverage fact (key = the event), ForceQueue entry (key).  *)
(*  Eff      the record is usable (guardian witness + maturity; any real   *)
(*           record at any later moment, so the order of usability may be  *)
(*           inverted w.r.t. the basis order) and N_imp >= cursor holds    *)
(*           again: it takes effect - cursor := e, tenure marker := tenure *)
(*           of e and clearing in the SAME step, then its content; the     *)
(*           dedup key is consumed HERE.  A record whose key is already    *)
(*           consumed is ignored but still moves cursor and marker.        *)
(*  Drop     usable but below the cursor: void, nothing consumed; the      *)
(*           Ethereum fact can be submitted again.                         *)
(*  SubmitFake (FFGBroken): both FFG proofs forged - a record with the     *)
(*           fabricated basis 99 and the dedup key FKEY of a real deposit  *)
(*           (0: none) is accepted in a block; the guardian light client   *)
(*           never witnesses it (GLCCap: it does - outside the premise).   *)
(*  CurMode "all3" = v18 / v19 text;  "block" = v17 text (cursor moves at  *)
(*  the in-block acceptance, no re-check).  Mode "nocheck": all3 without   *)
(*  the re-check at usability.  Mode "key_accept": the dedup key is        *)
(*  occupied at the in-block acceptance.  Mode "dups": several real        *)
(*  records of the same key may be in transit.  PMAX: real records in      *)
(*  transit at a time.  Everything else (accounts, checkpoints, registry   *)
(*  tenures, adversarial emitters, unlock, exit, the other Modes) is       *)
(*  CoreV19Hold unchanged.  Ghosts: lastEff / badOrder (InvEffMono),       *)
(*  cmax = newest basis tenure of a real record that took effect,          *)
(*  staleEff (a real record of tenure 0 took effect after one of a later   *)
(*  tenure: InvNoStaleRegFact), fakeDone, dropped, ign.                    *)
(*  InvCoverAfterSeenSwap reads cmax (= cur under the text).               *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC
CONSTANTS ND, NF, NOM, DLY, HMAX, OPS, FDEB, KU, Mode, Rogue, OldPost, ADef, EMAX, StallOn, Latch, ExpCap, GuaCap, ExitOn, SysOn, PrePost, EdgeOn,
          NS, NFQ, HotOn, FFGBroken, GLCCap, CurMode, FKEY, PMAX
ASSUME NS \in {1, 2} /\ (NS = 1 \/ (~ExitOn /\ ~SysOn))     \* exit / system account only in the one-shard configurations
VARIABLES pend, doneDep, doneFq, nfake, lastEff, badOrder, staleEff, fakeDone, dropped, cmax, ign,   \* the import pipeline and its ghosts
          h, ing, newFact,                   \* chain: height, ingested count of the state after block h, a fact came in this block
          bal, orec, shr,                    \* accounts: balance, original hold records, shares
          minted, nforged, fg0,              \* mints: number, forged ones, per shard the height of the first forged mint (0: none)
          facts, advn, era, swapH, stall, rof,   \* Ethereum: events not yet imported, adversarial events, tenure, last executeHot, registry of each tenure
          cov, covL, tm, pclr, cur,          \* bal_cov_v1[s], lazy copy ("dual"), eth_tenure_v1, clearing pending ("clear_late"), import cursor
          trueCov, seenE,                    \* ghosts: per shard the newest GENUINE cover imported; newest tenure of which a fact was accepted
          badUnlock, badUnlockB, badUnlockC, badUnlockD, leak, usedHeld, lagc, unl, shu, shm, gun,     \* ghosts
          snap, exited, ent, lastCp,         \* exit; per shard the height of its last checkpoint
          fdeb, ops                          \* budgets
pipe  == <<pend, doneDep, doneFq, nfake, lastEff, badOrder, staleEff, fakeDone, dropped, cmax, ign>>
chain == <<h, ing, newFact, pipe>>
acct  == <<bal, orec, shr>>
mintv == <<minted, nforged, fg0>>
eth   == <<facts, advn, era, swapH, stall, rof>>
covv  == <<cov, covL, tm, pclr, cur, trueCov, seenE>>
gh    == <<badUnlock, badUnlockB, badUnlockC, badUnlockD, leak, usedHeld, lagc, unl, shu, shm, gun>>
exitv == <<snap, exited, ent, lastCp>>
cnt   == <<fdeb, ops>>
vars == <<chain, acct, mintv, eth, covv, gh, exitv, cnt>>
M(x) == x \in Mode
S == 0..(NS - 1)
U == {"p1", "p2"}
P == IF SysOn THEN U \cup {"sys"} ELSE U
Other(p) == IF p = "p1" THEN "p2" ELSE "p1"
PS(s) == IF s = 0 THEN "p1" ELSE "p2"
Flip(r) == IF r = "A" THEN "B" ELSE "A"
RECURSIVE SumNom(_)
SumNom(X) == IF X = {} THEN 0 ELSE LET r == CHOOSE x \in X : TRUE IN r.nom + SumNom(X \ {r})
Held(p)  == SumNom({r \in orec : r.p = p}) + SumNom({s \in shr : s.q = p})
Spendable(p) == bal[p] - Held(p)
ForgedHeld == SumNom({r \in orec : r.fg}) + SumNom({s \in shr : s.fg})
C0 == [H |-> 0, ic |-> 0]
Bot == [reg |-> "-", ten |-> -1]
Empty(t) == [reg |-> t.reg, ten |-> t.ten, H |-> 0, ic |-> 0]
NoSnap == [H |-> -1, bal |-> [p \in P |-> 0], held |-> [p \in P |-> 0], fg |-> FALSE]
NoF == [reg |-> "-", s |-> 0, H |-> 0, ic |-> 0, born |-> 0, gen |-> FALSE, era |-> 0, edge |-> FALSE]
RealPend == {r \in pend : r.real}
DepKeys == doneDep \cup {r.key : r \in {x \in RealPend : x.k = "dep"}}

Init == /\ h = 0 /\ ing = 0 /\ newFact = FALSE /\ bal = [p \in P |-> 0] /\ orec = {} /\ shr = {}
        /\ minted = 0 /\ nforged = 0 /\ fg0 = [s \in S |-> 0]
        /\ facts = {} /\ advn = [r \in {"A", "B", "X"} |-> 0] /\ era = 0 /\ swapH = -1 /\ stall = FALSE /\ rof = [e \in 0..EMAX |-> "A"]
        /\ cov = [s \in S |-> Empty(Bot)] /\ covL = [s \in S |-> Empty(Bot)] /\ tm = Bot /\ pclr = FALSE /\ cur = 0
        /\ trueCov = [s \in S |-> C0] /\ seenE = 0
        /\ badUnlock = FALSE /\ badUnlockB = FALSE /\ badUnlockC = FALSE /\ badUnlockD = FALSE
        /\ leak = 0 /\ usedHeld = FALSE /\ lagc = 0 /\ unl = 0 /\ shu = FALSE /\ shm = FALSE /\ gun = -1
        /\ snap = NoSnap /\ exited = FALSE /\ ent = [p \in P |-> 0] /\ lastCp = [s \in S |-> -1] /\ fdeb = 0 /\ ops = 0
        /\ pend = {} /\ doneDep = {} /\ doneFq = {} /\ nfake = 0 /\ lastEff = 0 /\ badOrder = FALSE /\ staleEff = FALSE
        /\ fakeDone = FALSE /\ dropped = 0 /\ cmax = 0 /\ ign = FALSE

\* ---- import basis (10.4 (3)(c) v17 / v18): a finalised state not older than the log and not older than the cursor
Basis(lo) == {e \in lo..era : M("nocursor") \/ e >= cur}
\* ---- 10.4 (2) v19: the tenure marker is written in the step in which a record (kind k) based on tenure e takes effect
Marks(k) == ~(M("tm_fact_only") /\ k # "fact") /\ ~(M("tm_no_fq") /\ k = "fq")
TmNew(e, k) == IF M("v18slot") \/ ~Marks(k) THEN tm
               ELSE IF M("kreg") THEN [reg |-> rof[e], ten |-> 0]
               ELSE [reg |-> rof[e], ten |-> e]
\* ... and a change of the marker clears the slots of ALL shards in that step ("clear_own": only shard s0; lazy / late: not here)
SlotsAfter(c, e, k, s0) == IF M("v18slot") \/ M("lazy") \/ M("clear_late") \/ TmNew(e, k) = tm THEN c
                           ELSE [s \in S |-> IF M("clear_own") /\ s # s0 THEN c[s] ELSE Empty(TmNew(e, k))]
PclrAfter(e, k) == IF M("clear_late") THEN (pclr \/ TmNew(e, k) # tm) ELSE pclr
Stale(b, t) == b.reg # t.reg \/ b.ten # t.ten
LazyRead(b, t) == IF Stale(b, t) THEN C0 ELSE [H |-> b.H, ic |-> b.ic]

\* ---- NiuMeta side
\* a FORGED mint (minting defect: nUSD without a deposit; nothing is imported)
MintF == /\ ~exited /\ Cardinality(DepKeys) + nforged < ND /\ nforged < NF
         /\ \E s \in S :
              /\ bal' = [bal EXCEPT ![PS(s)] = @ + NOM]
              /\ orec' = orec \cup {[id |-> minted + 1, s |-> s, p |-> PS(s), nom |-> NOM, hm |-> h + 1, fg |-> TRUE]}
              /\ fg0' = [fg0 EXCEPT ![s] = IF @ = 0 THEN h + 1 ELSE @]
         /\ minted' = minted + 1 /\ nforged' = nforged + 1
         /\ UNCHANGED <<chain, shr, eth, covv, gh, exitv, cnt>>
\* user-initiated debit of one unit (payment, stake, withdrawal seal + platform fee ...): only spendable
Spend == /\ ~exited /\ ops < OPS
         /\ \E p \in P : /\ bal[p] >= 1 /\ (Spendable(p) >= 1 \/ M("spend_held"))
                         /\ bal' = [bal EXCEPT ![p] = @ - 1]
                         /\ usedHeld' = (usedHeld \/ Spendable(p) < 1)
         /\ ops' = ops + 1
         /\ UNCHANGED <<chain, orec, shr, mintv, eth, covv, badUnlock, badUnlockB, badUnlockC, badUnlockD, leak, lagc, unl, shu, shm, gun, exitv, fdeb>>
\* transfer of one spendable unit between the two users (received funds are spendable)
Xfer == /\ ~exited /\ ops < OPS
        /\ \E p \in U : /\ Spendable(p) >= 1 /\ bal' = [bal EXCEPT ![p] = @ - 1, ![Other(p)] = @ + 1]
        /\ ops' = ops + 1
        /\ UNCHANGED <<chain, orec, shr, mintv, eth, covv, gh, exitv, fdeb>>
\* protocol-forced debit of one unit from p in favour of q: spendable first, then held - the item (original record or
\* share) with the largest deposit number; the held unit becomes a share (i, q)
Items(p) == {[k |-> "o", id |-> r.id, fg |-> r.fg] : r \in {x \in orec : x.p = p /\ x.nom >= 1}}
            \cup {[k |-> "s", id |-> s.id, fg |-> s.fg] : s \in {x \in shr : x.q = p}}
AddShare(X, i, q, f) == IF \E s \in X : s.id = i /\ s.q = q
                        THEN {IF s.id = i /\ s.q = q THEN [s EXCEPT !.nom = @ + 1] ELSE s : s \in X}
                        ELSE X \cup {[id |-> i, q |-> q, nom |-> 1, fg |-> f]}
SubShare(X, i, q) == {s \in {IF x.id = i /\ x.q = q THEN [x EXCEPT !.nom = @ - 1] ELSE x : x \in X} : s.nom >= 1}
Forced == /\ ~exited /\ fdeb < FDEB
          /\ \E p \in P, q \in P :
               /\ p # q /\ bal[p] >= 1
               /\ IF Spendable(p) >= 1 \/ M("forced_spendable_only")
                  THEN /\ Spendable(p) >= 1 /\ bal' = [bal EXCEPT ![p] = @ - 1, ![q] = @ + 1] /\ UNCHANGED <<orec, shr, leak, shm>>
                  ELSE \E it \in {x \in Items(p) : \A y \in Items(p) : y.id <= x.id} :
                         LET o1 == IF it.k = "o" THEN {IF r.id = it.id THEN [r EXCEPT !.nom = @ - 1] ELSE r : r \in orec} ELSE orec
                             s1 == IF it.k = "s" THEN SubShare(shr, it.id, p) ELSE shr
                             locked == ~M("no_travel") /\ ~(q = "sys" /\ M("sys_no_lock"))
                             s2 == IF locked THEN AddShare(s1, it.id, q, it.fg) ELSE s1
                             \* 10.4 (4) v17: the original record keeps its cursor position while shares hang under i
                             o2 == {r \in o1 : r.nom >= 1 \/ (~M("del_at_zero") /\ \E s \in s2 : s.id = r.id)}
                         IN /\ bal' = [bal EXCEPT ![p] = @ - 1, ![q] = @ + 1]
                            /\ orec' = o2 /\ shr' = s2
                            /\ leak' = (IF ~locked /\ it.fg THEN leak + 1 ELSE leak)
                            /\ shm' = (shm \/ it.k = "s")
          /\ fdeb' = fdeb + 1
          /\ UNCHANGED <<chain, mintv, eth, covv, badUnlock, badUnlockB, badUnlockC, badUnlockD, usedHeld, lagc, unl, shu, gun, exitv, ops>>
\* ---- checkpoint of shard s -> registry -> Ethereum log
NoForgedAt(s, H) == fg0[s] = 0 \/ fg0[s] > H
Witnessed(s, H) == /\ (ExpCap \/ NoForgedAt(s, H))
                   /\ (Latch => (GuaCap \/ NoForgedAt(s, H)))
\* only the NEWEST pending event of an emitter (same shard, same kind, same tenure) is kept: an older one is dominated
Emit(reg, s, H, ic, gen) == facts' = {f \in facts : ~(f.reg = reg /\ f.s = s /\ f.gen = gen /\ f.era = era)}
                                     \cup {[reg |-> reg, s |-> s, H |-> H, ic |-> ic, born |-> h, gen |-> gen, era |-> era, edge |-> FALSE]}
Checkpoint == /\ ~stall /\ ~exited /\ h >= 1
              /\ \E s \in S :
                   /\ Witnessed(s, h) /\ lastCp[s] < h                    \* one checkpoint per shard and height
                   /\ Emit(rof[era], s, h, ing, NoForgedAt(s, h))
                   /\ lastCp' = [lastCp EXCEPT ![s] = h]
                   /\ snap' = [H |-> h, bal |-> bal, held |-> [p \in P |-> Held(p)], fg |-> ~NoForgedAt(s, h)]
              /\ UNCHANGED <<chain, acct, mintv, advn, era, swapH, stall, rof, covv, gh, exited, ent, cnt>>
\* adversarial events (oversized, one per emitter, for a shard of its choice): a foreign contract; registry A while it is NOT
\* current; a defective current registry A in its first tenure (ADef); registry B before it is installed (PrePost)
AdvEmit == /\ \E reg \in {"A", "B", "X"}, s \in S :
                /\ advn[reg] < 1
                /\ \/ (reg = "X" /\ Rogue)
                   \/ (reg = "A" /\ OldPost /\ era >= 1 /\ rof[era] # "A")
                   \/ (reg = "A" /\ ADef /\ era = 0)
                   \/ (reg = "B" /\ PrePost /\ era = 0)
                /\ Emit(reg, s, HMAX, ND, FALSE)
                /\ advn' = [advn EXCEPT ![reg] = 1]
           /\ UNCHANGED <<chain, acct, mintv, era, swapH, stall, rof, covv, gh, exitv, cnt>>
Swap == /\ era < EMAX /\ era' = era + 1 /\ swapH' = h /\ rof' = [rof EXCEPT ![era + 1] = Flip(rof[era])]
        /\ UNCHANGED <<chain, acct, mintv, facts, advn, stall, covv, gh, exitv, cnt>>
\* executeHot that keeps the registry (newReg = currentReg): hotInstalledAt changes, the address does not
HotOnly == /\ HotOn /\ era < EMAX /\ era' = era + 1 /\ swapH' = h /\ rof' = [rof EXCEPT ![era + 1] = rof[era]]
           /\ UNCHANGED <<chain, acct, mintv, facts, advn, stall, covv, gh, exitv, cnt>>
\* the install block: the registry that the executeHot of this block installs (HotOn: possibly the current one again) emits an
\* oversized event before it, in the same Ethereum block
EdgeSwap == /\ EdgeOn /\ era < EMAX
            /\ \E r2 \in (IF HotOn THEN {"A", "B"} ELSE {Flip(rof[era])}), s \in S :
                 /\ advn[r2] < 1
                 /\ facts' = facts \cup {[reg |-> r2, s |-> s, H |-> HMAX, ic |-> ND, born |-> h, gen |-> FALSE, era |-> era, edge |-> TRUE]}
                 /\ advn' = [advn EXCEPT ![r2] = 1]
                 /\ era' = era + 1 /\ swapH' = h /\ rof' = [rof EXCEPT ![era + 1] = r2]
            /\ UNCHANGED <<chain, acct, mintv, stall, covv, gh, exitv, cnt>>
SetStall == /\ StallOn /\ ~stall /\ stall' = TRUE
            /\ UNCHANGED <<chain, acct, mintv, facts, advn, era, swapH, rof, covv, gh, exitv, cnt>>
\* ---- import of a coverage fact (same pipeline as the deposits; matured), basis e
\* first gate, at admission (10.4 (3)(c) v16 / v18): emitter = currentReg of the basis state, emitted strictly after its install block
SourceOK(f, e) == \/ M("anysrc")
                  \/ (/\ f.reg = rof[e]
                      /\ IF M("tstart_ge") THEN (f.era = e \/ (f.edge /\ f.era = e - 1)) ELSE f.era = e)
\* second gate, in the slot update itself (10.4 (2) v19): (alpha) f.reg = marker.reg, (beta) ts_E(N) > marker.ten - the event was
\* emitted after the install block of the marker's tenure t (an event of the install block of t carries era t - 1)
GateOK(f, t) == /\ (M("no_alpha") \/ f.reg = t.reg)
                /\ (M("no_beta") \/ M("kreg") \/ f.era >= t.ten)
\* ---- the import pipeline (10.4 (3)(c) v18 / v19)
\* "key_accept": a key carried by ANY in-transit record is refused;  default without "dups": one real record per key in transit
KeyFree(k, j, f) == /\ (M("key_accept") => ~\E r \in pend : r.k = k /\ r.key = j /\ r.f = f)
                    /\ (~M("dups") => ~\E r \in RealPend : r.k = k /\ r.key = j /\ r.f = f)
Admit(r) == /\ pend' = pend \cup {r}
            /\ cur' = (IF CurMode = "block" THEN r.e ELSE cur)
PipeSame == UNCHANGED <<doneDep, doneFq, lastEff, badOrder, staleEff, fakeDone, dropped, cmax, ign>>
RestSame == UNCHANGED <<h, ing, newFact, acct, mintv, eth, cov, covL, tm, pclr, trueCov, seenE, gh, exitv, cnt>>
SubmitDep == /\ ~exited /\ Cardinality(RealPend) < PMAX
             /\ \E j \in 1..ND, e \in Basis(0) :
                  /\ j \notin doneDep /\ Cardinality(DepKeys \cup {j}) + nforged <= ND /\ KeyFree("dep", j, NoF)
                  /\ Admit([k |-> "dep", key |-> j, e |-> e, real |-> TRUE, f |-> NoF])
             /\ PipeSame /\ RestSame /\ UNCHANGED nfake
SubmitFQ == /\ ~exited /\ Cardinality(RealPend) < PMAX
            /\ \E j \in 1..NFQ, e \in Basis(0) :
                 /\ j \notin doneFq /\ KeyFree("fq", j, NoF)
                 /\ Admit([k |-> "fq", key |-> j, e |-> e, real |-> TRUE, f |-> NoF])
            /\ PipeSame /\ RestSame /\ UNCHANGED nfake
SubmitFact == /\ ~exited /\ Cardinality(RealPend) < PMAX
              /\ \E f \in facts : \E e \in Basis(f.era) :
                   /\ h >= f.born + DLY /\ SourceOK(f, e)
                   /\ (f.edge => e >= f.era + 1)
                   /\ ((M("late_only") /\ ~f.gen) => e = EMAX)
                   /\ KeyFree("fact", 0, f)
                   /\ Admit([k |-> "fact", key |-> 0, e |-> e, real |-> TRUE, f |-> f])
              /\ PipeSame /\ RestSame /\ UNCHANGED nfake
\* both FFG proofs forged: a record with a fabricated basis (99) and the key FKEY is accepted in a block
SubmitFake == /\ ~exited /\ FFGBroken /\ nfake < 1 /\ 99 >= cur
              /\ (M("key_accept") => (FKEY \notin doneDep /\ ~\E r \in pend : r.k = "dep" /\ r.key = FKEY))
              /\ Admit([k |-> "dep", key |-> FKEY, e |-> 99, real |-> FALSE, f |-> NoF]) /\ nfake' = 1
              /\ PipeSame /\ RestSame
\* the record is usable and passes the re-check: it takes effect (cursor, marker + clearing, content, dedup key)
EffR(r) == /\ (GLCCap \/ r.real)
           /\ (CurMode = "block" \/ M("nocheck") \/ r.e >= cur)
           /\ pend' = pend \ {r}
           /\ cur' = (IF CurMode = "all3" THEN r.e ELSE cur)
           /\ lastEff' = r.e /\ badOrder' = (badOrder \/ r.e < lastEff)
           /\ staleEff' = (staleEff \/ (r.real /\ r.e < 1 /\ cmax >= 1))
           /\ cmax' = (IF r.real /\ r.e > cmax THEN r.e ELSE cmax)
           /\ fakeDone' = (fakeDone \/ ~r.real)
           /\ IF ~r.real
              THEN UNCHANGED <<newFact, doneDep, doneFq, ign, acct, minted, facts, cov, covL, tm, pclr, trueCov, seenE>>
              ELSE IF r.k = "dep"
              THEN LET s == (r.key - 1) % NS IN
                   /\ tm' = TmNew(r.e, "dep") /\ cov' = SlotsAfter(cov, r.e, "dep", s) /\ pclr' = PclrAfter(r.e, "dep")
                   /\ IF r.key \in doneDep
                      THEN ign' = TRUE /\ UNCHANGED <<doneDep, acct, minted>>
                      ELSE /\ doneDep' = doneDep \cup {r.key} /\ minted' = minted + 1
                           /\ bal' = [bal EXCEPT ![PS(s)] = @ + NOM]
                           /\ orec' = orec \cup {[id |-> minted + 1, s |-> s, p |-> PS(s), nom |-> NOM, hm |-> h + 1, fg |-> FALSE]}
                           /\ UNCHANGED <<shr, ign>>
                   /\ UNCHANGED <<newFact, doneFq, facts, covL, trueCov, seenE>>
              ELSE IF r.k = "fq"
              THEN /\ tm' = TmNew(r.e, "fq") /\ cov' = SlotsAfter(cov, r.e, "fq", 0) /\ pclr' = PclrAfter(r.e, "fq")
                   /\ doneFq' = doneFq \cup {r.key} /\ ign' = (ign \/ r.key \in doneFq)
                   /\ UNCHANGED <<newFact, doneDep, acct, minted, facts, covL, trueCov, seenE>>
              ELSE LET f   == r.f
                       e   == r.e
                       live == f \in facts             \* its key (the event) is not consumed yet
                       t   == TmNew(e, "fact")
                       c1  == SlotsAfter(cov, e, "fact", f.s)
                       b0  == c1[f.s]
                       b   == IF M("lazy") /\ Stale(b0, t) THEN Empty(t) ELSE b0
                       adv == IF f.H >= b.H /\ f.ic >= b.ic THEN [b EXCEPT !.H = f.H, !.ic = f.ic] ELSE b
                       new == IF M("v18slot") THEN (IF f.reg = b.reg THEN adv ELSE [reg |-> f.reg, ten |-> b.ten, H |-> f.H, ic |-> f.ic])
                              ELSE IF GateOK(f, t) THEN adv ELSE b0
                       bl  == IF Stale(covL[f.s], t) THEN Empty(t) ELSE covL[f.s]
                       advl == IF f.H >= bl.H /\ f.ic >= bl.ic THEN [bl EXCEPT !.H = f.H, !.ic = f.ic] ELSE bl
                   IN /\ tm' = t /\ pclr' = PclrAfter(e, "fact")
                      /\ cov' = (IF live THEN [c1 EXCEPT ![f.s] = new] ELSE c1)
                      /\ covL' = (IF live /\ M("dual") /\ GateOK(f, t) THEN [covL EXCEPT ![f.s] = advl] ELSE covL)
                      /\ trueCov' = (IF live THEN [trueCov EXCEPT ![f.s] = IF f.gen /\ f.H >= @.H THEN [H |-> f.H, ic |-> f.ic] ELSE @] ELSE trueCov)
                      /\ seenE' = (IF live /\ f.reg = rof[e] /\ e > seenE THEN e ELSE seenE)
                      /\ facts' = facts \ {f} /\ newFact' = (newFact \/ live) /\ ign' = (ign \/ ~live)
                      /\ UNCHANGED <<doneDep, doneFq, acct, minted>>
           /\ UNCHANGED <<h, ing, nfake, dropped, nforged, fg0, advn, era, swapH, stall, rof, gh, exitv, cnt>>
Eff == ~exited /\ \E r \in pend : EffR(r)
\* usable but older than the cursor: the record is void (nothing consumed); its Ethereum fact can be submitted again
Drop == /\ ~exited /\ CurMode = "all3" /\ ~M("nocheck")
        /\ \E r \in pend : /\ (GLCCap \/ r.real) /\ r.e < cur
                           /\ pend' = pend \ {r} /\ dropped' = (IF dropped < 2 THEN dropped + 1 ELSE dropped)
        /\ UNCHANGED <<cur, doneDep, doneFq, nfake, lastEff, badOrder, staleEff, fakeDone, cmax, ign>> /\ RestSame
\* ---- block end: per shard unlock at the cursor, up to KU deposit numbers
CovNow(s) == IF M("lazy") \/ M("readcmp") THEN LazyRead(cov[s], tm) ELSE [H |-> cov[s].H, ic |-> cov[s].ic]
Ids(s) == {r.id : r \in {x \in orec : x.s = s}}
MinId(X) == CHOOSE i \in X : \A j \in X : i <= j
Covered(i) == \E r \in orec : /\ r.id = i
                              /\ (\/ M("no_cover")
                                  \/ (M("timeout_unlock") /\ h - r.hm >= 3)
                                  \/ (r.id <= CovNow(r.s).ic /\ r.hm <= CovNow(r.s).H))
HeadCovered(s) == Ids(s) # {} /\ Covered(MinId(Ids(s)))
UIds(s) == IF ~HeadCovered(s) THEN {}
           ELSE LET i1 == MinId(Ids(s)) rest == Ids(s) \ {MinId(Ids(s))} IN
                IF KU = 1 \/ rest = {} \/ ~Covered(MinId(rest)) THEN {i1} ELSE {i1, MinId(rest)}
UAll == UNION {UIds(s) : s \in S}
TrueC(r) == r.id <= trueCov[r.s].ic /\ r.hm <= trueCov[r.s].H
Block == /\ h < HMAX /\ ~exited /\ h' = h + 1 /\ ing' = minted /\ newFact' = FALSE
         /\ LET fresh == newFact \/ ~M("need_new_fact")
                UO == IF fresh THEN {r \in orec : r.id \in UAll} ELSE {}
                US == IF fresh /\ ~M("per_record") THEN {s \in shr : s.id \in UAll} ELSE {}
                \* "del_at_zero": shares whose original record is gone - the cursor has passed their number - are released
                OR == IF M("del_at_zero") THEN {s \in shr : \A r \in orec : r.id # s.id} ELSE {}
                bad == (\E r \in UO : ~TrueC(r)) \/ (\E s \in OR : s.fg)
            IN /\ orec' = orec \ UO /\ shr' = shr \ (US \cup OR)
               /\ unl' = (IF UO # {} /\ unl < 2 THEN (IF Cardinality(UAll) >= 2 THEN 2 ELSE unl + 1) ELSE unl)
               /\ shu' = (shu \/ US # {})
               /\ badUnlock' = (badUnlock \/ bad)
               /\ badUnlockB' = (badUnlockB \/ \E r \in UO : swapH >= 0 /\ r.hm > swapH /\ ~TrueC(r))
               /\ badUnlockC' = (badUnlockC \/ (bad /\ seenE >= 1))
               /\ badUnlockD' = (badUnlockD \/ (bad /\ cmax >= 1))
               /\ leak' = leak + SumNom({r \in UO : r.fg}) + SumNom({s \in US \cup OR : s.fg})
               /\ lagc' = (IF UAll # {} /\ ~fresh THEN 1 ELSE 0)
               \* probe ghost (Mode "gprobe" only): the newest tenure marker under which a genuinely covered unlock happened
               /\ gun' = (IF M("gprobe") /\ UO # {} /\ ~bad /\ tm.ten > gun THEN tm.ten ELSE gun)
         \* "clear_late": the clearing that a change of the marker asked for happens only now, after the unlock of this block
         /\ cov' = (IF M("clear_late") /\ pclr THEN [s \in S |-> Empty(tm)] ELSE cov) /\ pclr' = FALSE
         /\ UNCHANGED <<bal, mintv, eth, covL, tm, cur, trueCov, seenE, usedHeld, shm, exitv, cnt, pipe>>
\* ---- exit: pins the newest witnessed checkpoint state (one-shard configurations)
Exit == /\ ExitOn /\ ~exited /\ snap.H >= 0 /\ exited' = TRUE
        /\ ent' = [p \in P |-> IF M("exit_spendable") THEN snap.bal[p] - snap.held[p] ELSE snap.bal[p]]
        /\ UNCHANGED <<chain, acct, mintv, eth, covv, gh, snap, lastCp, cnt>>
Next == SubmitDep \/ SubmitFQ \/ SubmitFact \/ SubmitFake \/ Eff \/ Drop \/ MintF \/ Spend \/ Xfer \/ Forced \/ Checkpoint \/ AdvEmit \/ Swap \/ HotOnly \/ EdgeSwap \/ SetStall \/ Block \/ Exit
Spec == Init /\ [][Next]_vars
\* liveness: weak fairness of the honest pipeline (submission of deposits / ForceQueue entries, effect, void); the forged
\* submission and everything else are not fair
FairSpec == Spec /\ WF_vars(SubmitDep) /\ WF_vars(SubmitFQ) /\ WF_vars(Eff) /\ WF_vars(Drop)

\* VIEW for Mode "lazy": the slot replaced by what it reads as (the stale content of a slot of another tenure is unobservable)
NormCov == [s \in S |-> [reg |-> tm.reg, ten |-> tm.ten, H |-> LazyRead(cov[s], tm).H, ic |-> LazyRead(cov[s], tm).ic]]
ViewLazy == <<chain, acct, mintv, eth, <<NormCov, covL, tm, pclr, cur, trueCov, seenE>>, gh, exitv, cnt>>

TypeOK == h \in 0..HMAX /\ minted \in 0..ND /\ cur \in (0..EMAX) \cup {99} /\ Cardinality(RealPend) <= PMAX /\ \A p \in P : bal[p] >= 0
\* 10.4 (2)(4): spendable >= 0; a user-initiated debit never uses held funds
InvHeldNotSpent == ~usedHeld /\ \A p \in P : Spendable(p) >= 0
\* 10.4 (3)(5)(6): a deposit number is unlocked only when a GENUINE fact imported under the rules covers it (premise: no
\* registry exports a wrong fact while it is current - not with ADef)
InvUnlockNeedsCover == ~badUnlock
\* round-12 form of decision (b): a deposit minted after the last executeHot (Ethereum time) is unlocked only under a genuine cover
InvUnlockAfterSwap == ~badUnlockB
\* ... once a fact of a NEW tenure has been accepted (basis in that tenure) every unlock is genuinely covered
InvCoverAfterNewFact == ~badUnlockC
\* ... once the import cursor has passed the first executeHot (some effective import is based on a state of a later tenure)
InvCoverAfterSeenSwap == ~badUnlockD
\* the value of a forged mint never becomes spendable anywhere (it stays held, wherever a forced debit moves it)
InvForgedContained == leak = 0 /\ ForgedHeld = nforged * NOM
\* 10.4 (4)(5) v17: a share always hangs under a present original record (it is unlocked with it, never left behind)
InvNoOrphanShare == \A s \in shr : \E r \in orec : r.id = s.id
\* 10.4 (7): the exit claim of a principal is its whole balance in the pinned state (held part included)
InvExitIncludesHeld == exited => \A p \in P : ent[p] = snap.bal[p]
\* the pinned state is a witnessed one: no forged mint in it (with an honest witness layer)
InvExitNoForged == exited => ~snap.fg
\* 10.4 (5): a covered record at the cursor is unlocked at the next block end - new fact or not
InvUnlockContinues == lagc = 0
\* 10.4 (2) v19: the marker is the tenure of the state the cursor stands in (once an import has taken effect)
InvMarkSync == tm = Bot \/ cur = 99 \/ (tm.ten = cur /\ tm.reg = rof[cur])
\* physical clearing of all shards: every slot belongs to the marker's tenure (so the comparison of 10.4 (5) v19 never bites)
InvSlotTenure == \A s \in S : ~Stale(cov[s], tm)
\* Mode "dual": the lazy copy reads as the physical slot, in every state and every shard
InvLazyEq == \A s \in S : LazyRead(covL[s], tm) = [H |-> cov[s].H, ic |-> cov[s].ic]
\* the import cursor only advances
CurMono == [][cur' >= cur]_vars
\* probes (violated = reachable)
ProbeNoUnlock == unl = 0
ProbeNoTwoUnlocks == unl < 2
ProbeNoShareUnlock == ~shu
ProbeNoShareMoved == ~shm
\* (Mode "gprobe") a genuinely covered unlock under the marker of tenure 1 / tenure 2
ProbeNoGoodUnlockT1 == gun < 1
ProbeNoGoodUnlockT2 == gun < 2
\* ... in tenure 2 with the registry of tenure 0 back (ABA) / with a registry that never changed (two hot-only swaps)
ProbeNoGoodUnlockABA == ~(gun = 2 /\ rof[1] # rof[0] /\ rof[2] = rof[0])
ProbeNoGoodUnlockHot == ~(gun >= 1 /\ rof[gun] = rof[gun - 1])
\* a ForceQueue import alone made the marker change (cleared the slots)
ProbeNoFqClear == ~(doneFq # {} /\ minted = nforged /\ seenE = 0 /\ tm.ten >= 1)
\* ---- pipeline properties (CoreV18Cursor / CursorK)
InvNoFakeEffect == ~fakeDone
InvEffMono == ~badOrder
InvNoStaleRegFact == ~staleEff
\* every real deposit and ForceQueue entry eventually takes effect - forged record or not (configurations with NF = 0)
PImportLive == <>(doneDep = 1..ND /\ doneFq = 1..NFQ)
ProbeNoDrop == dropped = 0
ProbeNoIgnored == ~ign
ProbeNotAllDone == ~(doneDep = 1..ND /\ doneFq = 1..NFQ)
\* a real deposit took effect although a forged record is (still) in transit
ProbeNoEffWithFake == ~(nfake = 1 /\ doneDep # {} /\ \E r \in pend : ~r.real)
=============================================================================

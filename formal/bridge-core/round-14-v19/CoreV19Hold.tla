----------------------------- MODULE CoreV19Hold -----------------------------
(***************************************************************************)
(* ROUND 14 (V259 TLA-14), appendix C.2 #3 / #3c of ES-D11-CORE v19.       *)
(* Rewritten from CoreV18Hold (round 13, V248).  The candidate "tenure" +  *)
(* "slot_src" of round 13 is now the RULE (10.4 (2) v19), and what v19     *)
(* adds beyond the round-13 candidate is modelled literally:               *)
(*  (a) the tenure marker eth_tenure_v1 = (reg, ten) is a variable of its  *)
(*      own (tm), written in the SAME step as the import cursor (cur) from *)
(*      the basis state of the record that takes effect; three kinds of    *)
(*      import go through it: deposits (MintG), coverage facts (Import)    *)
(*      and - new - ForceQueue entries (FQImp, budget NFQ).  Initial       *)
(*      value (bottom, bottom) = [reg |-> "-", ten |-> -1].                *)
(*  (b) NS shards (1 or 2): one slot bal_cov_v1[s] per shard, ONE cursor   *)
(*      and ONE marker; a change of the marker clears the slots of ALL     *)
(*      shards in that step, before the content of the record is processed *)
(*      and before the unlock at the end of the block.  Shard s mints to   *)
(*      its home principal (p1 / p2); deposit numbers and ingestedCount    *)
(*      are global (10.4 (3)(b) v16); both shards share the block clock.   *)
(*  (c) HotOnly (HotOn): executeHot that keeps the registry and changes    *)
(*      hotInstalledAt: the tenure index goes up, the address stays.  The  *)
(*      tenures are era 0, 1, 2; rof[e] is the registry of tenure e (set   *)
(*      by Swap / HotOnly / EdgeSwap; without HotOn rof = A, B, A as in    *)
(*      round 13).                                                         *)
(*  (d) Mode "lazy": slots are never cleared; a slot whose (reg, ten)      *)
(*      differs from the marker reads as empty (unlock and update).        *)
(*      Mode "dual": the physical slot (cov) and a lazy copy (covL) side   *)
(*      by side; InvLazyEq = both read the same at every state.            *)
(*  slot-update re-check 10.4 (2) v19 (alpha)(beta) - both ON by default:  *)
(*      alpha: f.reg = marker.reg;  beta: ts_E(N) > marker.ten, i.e. the   *)
(*      event was emitted after the install block of the marker's tenure   *)
(*      (an install-block event carries the era before it, edge = TRUE).   *)
(*      Mode "no_alpha" / "no_beta" switch them off (appendix C.2 #3c).    *)
(* Mode (negative controls of appendix C.2 #3; each must be found):        *)
(*  "v18slot"      the v16-v18 single slot (same reg: advance only; other  *)
(*                 reg: replace), no marker, emission lower bound (v18     *)
(*                 text = round-13 Mode {"tstart"})                        *)
(*  "kreg"         marker = address only (cleared when the address of the  *)
(*                 basis state differs)                                    *)
(*  "tm_fact_only" the marker is written only by a coverage-fact import    *)
(*  "tm_no_fq"     ... by deposits and facts, not by ForceQueue entries    *)
(*  "clear_own"    only the slot of the record's own shard is cleared      *)
(*  "clear_late"   slots are cleared after the unlock of the same block    *)
(*  "readcmp"      the unlock also compares (reg, ten) with the marker     *)
(*                 (10.4 (5) v19 read literally, on top of the clearing)   *)
(*  "tstart_ge"    admission bound written >= (accepts install-block       *)
(*                 events); "anysrc" no source check at admission          *)
(*  "nocursor", "late_only", "no_travel", "sys_no_lock", "del_at_zero",    *)
(*  "per_record", "spend_held", "need_new_fact", "no_cover",               *)
(*  "timeout_unlock", "exit_spendable", "forced_spendable_only": as in     *)
(*  CoreV18Hold.  ("cov_by_shard", "aba_keep", "read_cur" are dropped.)    *)
(* With NS = 1, NFQ = 0, HotOn = FALSE, Mode = {} the graph is that of     *)
(* CoreV18Hold with Mode = {"tenure", "slot_src"} (regression list 20).    *)
(* Ethereum time is abstracted to tenures as in round 13: a log carries    *)
(* the era in which it was emitted; an import picks a basis era e with     *)
(* (era of the log) <= e <= (current era) and e >= cur.                    *)
(* Adversary as in CoreV18Hold (forged mints, contract X, OldPost, ADef =  *)
(* registry A defective in its FIRST tenure, PrePost, install-block event, *)
(* choice of the basis, forced debits, stalls); every oversized event is   *)
(* for a shard of the adversary's choice.                                  *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC
CONSTANTS ND, NF, NOM, DLY, HMAX, OPS, FDEB, KU, Mode, Rogue, OldPost, ADef, EMAX, StallOn, Latch, ExpCap, GuaCap, ExitOn, SysOn, PrePost, EdgeOn,
          NS, NFQ, HotOn
ASSUME NS \in {1, 2} /\ (NS = 1 \/ (~ExitOn /\ ~SysOn))     \* exit / system account only in the one-shard configurations
VARIABLES h, ing, newFact,                   \* chain: height, ingested count of the state after block h, a fact came in this block
          bal, orec, shr,                    \* accounts: balance, original hold records, shares
          minted, nforged, fg0,              \* mints: number, forged ones, per shard the height of the first forged mint (0: none)
          facts, advn, era, swapH, stall, rof,   \* Ethereum: events not yet imported, adversarial events, tenure, last executeHot, registry of each tenure
          cov, covL, tm, pclr, cur,          \* bal_cov_v1[s], lazy copy ("dual"), eth_tenure_v1, clearing pending ("clear_late"), import cursor
          trueCov, seenE,                    \* ghosts: per shard the newest GENUINE cover imported; newest tenure of which a fact was accepted
          badUnlock, badUnlockB, badUnlockC, badUnlockD, leak, usedHeld, lagc, unl, shu, shm, gun,     \* ghosts
          snap, exited, ent, lastCp,         \* exit; per shard the height of its last checkpoint
          fdeb, ops, fqn                     \* budgets
chain == <<h, ing, newFact>>
acct  == <<bal, orec, shr>>
mintv == <<minted, nforged, fg0>>
eth   == <<facts, advn, era, swapH, stall, rof>>
covv  == <<cov, covL, tm, pclr, cur, trueCov, seenE>>
gh    == <<badUnlock, badUnlockB, badUnlockC, badUnlockD, leak, usedHeld, lagc, unl, shu, shm, gun>>
exitv == <<snap, exited, ent, lastCp>>
cnt   == <<fdeb, ops, fqn>>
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

Init == /\ h = 0 /\ ing = 0 /\ newFact = FALSE /\ bal = [p \in P |-> 0] /\ orec = {} /\ shr = {}
        /\ minted = 0 /\ nforged = 0 /\ fg0 = [s \in S |-> 0]
        /\ facts = {} /\ advn = [r \in {"A", "B", "X"} |-> 0] /\ era = 0 /\ swapH = -1 /\ stall = FALSE /\ rof = [e \in 0..EMAX |-> "A"]
        /\ cov = [s \in S |-> Empty(Bot)] /\ covL = [s \in S |-> Empty(Bot)] /\ tm = Bot /\ pclr = FALSE /\ cur = 0
        /\ trueCov = [s \in S |-> C0] /\ seenE = 0
        /\ badUnlock = FALSE /\ badUnlockB = FALSE /\ badUnlockC = FALSE /\ badUnlockD = FALSE
        /\ leak = 0 /\ usedHeld = FALSE /\ lagc = 0 /\ unl = 0 /\ shu = FALSE /\ shm = FALSE /\ gun = -1
        /\ snap = NoSnap /\ exited = FALSE /\ ent = [p \in P |-> 0] /\ lastCp = [s \in S |-> -1] /\ fdeb = 0 /\ ops = 0 /\ fqn = 0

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
\* a genuine deposit of shard s is imported (basis e) and minted in the block under construction
MintG == /\ ~exited /\ minted < ND
         /\ \E s \in S, e \in Basis(0) :
              /\ cur' = e /\ tm' = TmNew(e, "dep") /\ cov' = SlotsAfter(cov, e, "dep", s) /\ pclr' = PclrAfter(e, "dep")
              /\ bal' = [bal EXCEPT ![PS(s)] = @ + NOM]
              /\ orec' = orec \cup {[id |-> minted + 1, s |-> s, p |-> PS(s), nom |-> NOM, hm |-> h + 1, fg |-> FALSE]}
         /\ minted' = minted + 1
         /\ UNCHANGED <<chain, shr, nforged, fg0, eth, covL, trueCov, seenE, gh, exitv, cnt>>
\* a FORGED mint (minting defect: nUSD without a deposit; nothing is imported)
MintF == /\ ~exited /\ minted < ND /\ nforged < NF
         /\ \E s \in S :
              /\ bal' = [bal EXCEPT ![PS(s)] = @ + NOM]
              /\ orec' = orec \cup {[id |-> minted + 1, s |-> s, p |-> PS(s), nom |-> NOM, hm |-> h + 1, fg |-> TRUE]}
              /\ fg0' = [fg0 EXCEPT ![s] = IF @ = 0 THEN h + 1 ELSE @]
         /\ minted' = minted + 1 /\ nforged' = nforged + 1
         /\ UNCHANGED <<chain, shr, eth, covv, gh, exitv, cnt>>
\* a ForceQueue entry (of a principal of shard s) is imported on basis e and becomes visible: no effect on balances, but it is an
\* import like the others - cursor and tenure marker in the same step (10.4 (2)(3)(c) v19)
FQImp == /\ ~exited /\ fqn < NFQ
         /\ \E s \in S, e \in Basis(0) :
              /\ cur' = e /\ tm' = TmNew(e, "fq") /\ cov' = SlotsAfter(cov, e, "fq", s) /\ pclr' = PclrAfter(e, "fq")
         /\ fqn' = fqn + 1
         /\ UNCHANGED <<chain, acct, mintv, eth, covL, trueCov, seenE, gh, exitv, fdeb, ops>>
\* user-initiated debit of one unit (payment, stake, withdrawal seal + platform fee ...): only spendable
Spend == /\ ~exited /\ ops < OPS
         /\ \E p \in P : /\ bal[p] >= 1 /\ (Spendable(p) >= 1 \/ M("spend_held"))
                         /\ bal' = [bal EXCEPT ![p] = @ - 1]
                         /\ usedHeld' = (usedHeld \/ Spendable(p) < 1)
         /\ ops' = ops + 1
         /\ UNCHANGED <<chain, orec, shr, mintv, eth, covv, badUnlock, badUnlockB, badUnlockC, badUnlockD, leak, lagc, unl, shu, shm, gun, exitv, fdeb, fqn>>
\* transfer of one spendable unit between the two users (received funds are spendable)
Xfer == /\ ~exited /\ ops < OPS
        /\ \E p \in U : /\ Spendable(p) >= 1 /\ bal' = [bal EXCEPT ![p] = @ - 1, ![Other(p)] = @ + 1]
        /\ ops' = ops + 1
        /\ UNCHANGED <<chain, orec, shr, mintv, eth, covv, gh, exitv, fdeb, fqn>>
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
          /\ UNCHANGED <<chain, mintv, eth, covv, badUnlock, badUnlockB, badUnlockC, badUnlockD, usedHeld, lagc, unl, shu, gun, exitv, ops, fqn>>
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
Import == /\ ~exited
          /\ \E f \in facts : \E e \in Basis(f.era) :
               /\ h >= f.born + DLY /\ SourceOK(f, e)
               /\ (f.edge => e >= f.era + 1)
               /\ ((M("late_only") /\ ~f.gen) => e = EMAX)
               /\ facts' = facts \ {f} /\ cur' = e
               /\ LET t   == TmNew(e, "fact")
                      c1  == SlotsAfter(cov, e, "fact", f.s)
                      b0  == c1[f.s]
                      b   == IF M("lazy") /\ Stale(b0, t) THEN Empty(t) ELSE b0
                      adv == IF f.H >= b.H /\ f.ic >= b.ic THEN [b EXCEPT !.H = f.H, !.ic = f.ic] ELSE b
                      new == IF M("v18slot") THEN (IF f.reg = b.reg THEN adv ELSE [reg |-> f.reg, ten |-> b.ten, H |-> f.H, ic |-> f.ic])
                             ELSE IF GateOK(f, t) THEN adv ELSE b0
                      bl  == IF Stale(covL[f.s], t) THEN Empty(t) ELSE covL[f.s]
                      advl == IF f.H >= bl.H /\ f.ic >= bl.ic THEN [bl EXCEPT !.H = f.H, !.ic = f.ic] ELSE bl
                  IN /\ tm' = t /\ pclr' = PclrAfter(e, "fact")
                     /\ cov' = [c1 EXCEPT ![f.s] = new]
                     /\ covL' = (IF M("dual") /\ GateOK(f, t) THEN [covL EXCEPT ![f.s] = advl] ELSE covL)
               /\ trueCov' = [trueCov EXCEPT ![f.s] = IF f.gen /\ f.H >= @.H THEN [H |-> f.H, ic |-> f.ic] ELSE @]
               /\ seenE' = (IF f.reg = rof[e] /\ e > seenE THEN e ELSE seenE)
          /\ newFact' = TRUE
          /\ UNCHANGED <<h, ing, acct, mintv, advn, era, swapH, stall, rof, gh, exitv, cnt>>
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
               /\ badUnlockD' = (badUnlockD \/ (bad /\ cur >= 1))
               /\ leak' = leak + SumNom({r \in UO : r.fg}) + SumNom({s \in US \cup OR : s.fg})
               /\ lagc' = (IF UAll # {} /\ ~fresh THEN 1 ELSE 0)
               \* probe ghost (Mode "gprobe" only): the newest tenure marker under which a genuinely covered unlock happened
               /\ gun' = (IF M("gprobe") /\ UO # {} /\ ~bad /\ tm.ten > gun THEN tm.ten ELSE gun)
         \* "clear_late": the clearing that a change of the marker asked for happens only now, after the unlock of this block
         /\ cov' = (IF M("clear_late") /\ pclr THEN [s \in S |-> Empty(tm)] ELSE cov) /\ pclr' = FALSE
         /\ UNCHANGED <<bal, mintv, eth, covL, tm, cur, trueCov, seenE, usedHeld, shm, exitv, cnt>>
\* ---- exit: pins the newest witnessed checkpoint state (one-shard configurations)
Exit == /\ ExitOn /\ ~exited /\ snap.H >= 0 /\ exited' = TRUE
        /\ ent' = [p \in P |-> IF M("exit_spendable") THEN snap.bal[p] - snap.held[p] ELSE snap.bal[p]]
        /\ UNCHANGED <<chain, acct, mintv, eth, covv, gh, snap, lastCp, cnt>>
Next == MintG \/ MintF \/ FQImp \/ Spend \/ Xfer \/ Forced \/ Checkpoint \/ AdvEmit \/ Swap \/ HotOnly \/ EdgeSwap \/ SetStall \/ Import \/ Block \/ Exit
Spec == Init /\ [][Next]_vars

\* VIEW for Mode "lazy": the slot replaced by what it reads as (the stale content of a slot of another tenure is unobservable)
NormCov == [s \in S |-> [reg |-> tm.reg, ten |-> tm.ten, H |-> LazyRead(cov[s], tm).H, ic |-> LazyRead(cov[s], tm).ic]]
ViewLazy == <<chain, acct, mintv, eth, <<NormCov, covL, tm, pclr, cur, trueCov, seenE>>, gh, exitv, cnt>>

TypeOK == h \in 0..HMAX /\ minted \in 0..ND /\ cur \in 0..EMAX /\ \A p \in P : bal[p] >= 0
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
InvMarkSync == tm = Bot \/ (tm.ten = cur /\ tm.reg = rof[cur])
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
ProbeNoFqClear == ~(fqn >= 1 /\ minted = nforged /\ seenE = 0 /\ tm.ten >= 1)
=============================================================================

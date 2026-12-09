----------------------------- MODULE CoreV18Hold -----------------------------
(***************************************************************************)
(* ROUND 13, takeover V248 (2026-12-05).  CoreV17Hold (V149) + the three   *)
(* things appendix C.2 #3b of ES-D11-CORE v18 asks for beyond it:          *)
(*  PrePost: registry B emits an oversized event BEFORE it is installed    *)
(*           (era 0); "emitted before installation".                       *)
(*  EdgeOn : the registry that is about to be installed emits an oversized *)
(*           event in the SAME Ethereum block as executeHot, before it     *)
(*           (action EdgeSwap; the event has ts_E = hotInstalledAt of the  *)
(*           new tenure, field edge = TRUE; its basis state is at / after  *)
(*           the end of that block, i.e. of the new tenure).               *)
(*  Mode "tstart_ge": the lower bound written ts_E >= hotInstalledAt       *)
(*           (accepts edge events); "tstart" = the v18 text (strict >).    *)
(*  Mode "slot_src": the slot's reg is written ONLY from currentReg of the  *)
(*           basis state (with "tenure" / "kreg"); a fact of another       *)
(*           emitter never writes the slot (it is ignored there) - what a  *)
(*           real "second gate" behind the source check would be.          *)
(* The v18 TEXT of 10.4 (2)(3)(c) in this model = Mode {"tstart"} (slot as *)
(* in v17; emission lower bound; cursor).  With PrePost = EdgeOn = FALSE   *)
(* the graph is that of CoreV17Hold (facts carry one more constant field). *)
(***************************************************************************)
(***************************************************************************)
(* ROUND 13, appendix C.2 #3: deposits usable only after review, by the    *)
(* LITERAL text of ES-D11-CORE v17 10.4 (2)(3)(4)(5), D4-20 v17, I-81 v17. *)
(* Rewritten from CoreV16Hold (round 12 modelled the decisions (a)(b) of   *)
(* handover 1.116 before they were text; three things were idealised there *)
(* and are literal here):                                                  *)
(*  - 10.4 (4) v17: the held part of a forced debit becomes a SHARE        *)
(*    dep_hold_share_v1[s][i][q] under the ORIGINAL record (s, i): the     *)
(*    original record keeps the cursor position even with nom = 0 while    *)
(*    shares hang under i; a share that is forced-debited again moves on   *)
(*    under the same i (largest deposit number first, shares take part by  *)
(*    their i); a system account as receiver is locked the same way.       *)
(*  - 10.4 (5) v17: K_UNLOCK counts DEPOSIT NUMBERS: when the cursor       *)
(*    passes i the original record and all its shares are unlocked in the  *)
(*    same block (KU = 1 or 2 numbers per block).                          *)
(*  - 10.4 (2) v17: bal_cov_v1[s] is ONE slot (reg, seq, H, ingestedCount) *)
(*    = "keyed by the registry address, only the current key kept": an     *)
(*    accepted fact of the same reg advances it (H and ic both not         *)
(*    smaller), an accepted fact of another reg REPLACES it; the block-end *)
(*    unlock reads this slot, i.e. the key of the emitter of the most      *)
(*    recently accepted fact (round 12 read the key of the registry that   *)
(*    is current on Ethereum at that instant - an idealisation: NiuMeta    *)
(*    learns currentReg only through an import; Mode "read_cur").          *)
(*  - 10.4 (3)(c) v17: every Ethereum import (deposit or coverage fact)    *)
(*    names the finalised Ethereum height N_imp it is based on; the source *)
(*    test is "emitter == Vault.currentReg() in the state at N_imp"; the   *)
(*    import cursor eth_import_cursor_v1 only advances (N_imp >= cursor).  *)
(* Ethereum time is abstracted to TENURES ("eras") of the registry: era 0  *)
(* = registry A, era 1 = B (after the first swap), era 2 = A again (ABA).  *)
(* A log carries the era in which it was emitted; an import picks a basis  *)
(* era e with (era of the log) <= e <= (current era) and, with the cursor, *)
(* e >= cur; currentReg in the basis state is RegOf(e).                    *)
(* One shard; principals p1 (receives the mints), p2, and - SysOn - a      *)
(* system account "sys"; blocks h = 0, 1, ...  Small model.                *)
(* Adversary: forged mints (NF; no deposit behind them, hence no import),  *)
(*  a contract X emitting coverage events (Rogue), a registry that emits   *)
(*  an oversized event while it is NOT current (OldPost: A during era 1),  *)
(*  a defective current registry A that exports an oversized fact in its   *)
(*  FIRST tenure (ADef, era 0; outside the premise of 10.4 - used for the  *)
(*  key / ABA properties), the choice of the import basis, forced debits,  *)
(*  stalls.                                                                *)
(* Mode (mutations / negative controls / candidates):                      *)
(*  "nocursor"    no import cursor (v16): any basis era <= current         *)
(*  "anysrc"      coverage events accepted by signature only (v15)         *)
(*  "cov_by_shard" one key per shard, advance only (v16 text)              *)
(*  "aba_keep"    a value PER ADDRESS is kept and the key of the last      *)
(*                accepted emitter is read ("the old value of the address  *)
(*                is used again": the ABA mutation of appendix C.2 #3)     *)
(*  "read_cur"    per-address values, unlock reads the key of the registry *)
(*                current on Ethereum at that instant (round-12 model)     *)
(*  "kreg"        CANDIDATE: every accepted import (deposit or fact) tells *)
(*                NiuMeta currentReg of its basis state; if it differs     *)
(*                from the slot's reg the slot is reset to (that reg, 0, 0)*)
(*  "tenure"      CANDIDATE: the same with a TENURE identity (the slot is  *)
(*                keyed by the tenure of the basis state; a fact is        *)
(*                accepted only if its log lies in the tenure of the basis *)
(*                state)                                                   *)
(*  "tstart"      CANDIDATE (ES-D3 v17 24, main session): a coverage event *)
(*                of the registry that is current in the basis state       *)
(*                counts only if it was emitted at / after the start of    *)
(*                that registry's CURRENT tenure (log in the tenure of the *)
(*                basis state); the slot itself stays as in the text       *)
(*  "late_only"   scenario restriction: the wrong event of A (ADef /       *)
(*                OldPost) is imported only on a basis of A's SECOND       *)
(*                tenure (isolates the "imported late" path)               *)
(*  "no_travel"   forced-debited held amount is spendable at the receiver  *)
(*  "sys_no_lock" ... only when the receiver is the system account         *)
(*  "del_at_zero" the original record is deleted when its nom reaches 0    *)
(*                although shares hang under it (v16 wording); the cursor  *)
(*                then passes i and the orphaned shares are released       *)
(*  "per_record"  K_UNLOCK counted per record: only the original record is *)
(*                unlocked when the cursor passes i                        *)
(*  "spend_held", "need_new_fact", "no_cover", "timeout_unlock",           *)
(*  "exit_spendable", "forced_spendable_only": as in CoreV16Hold           *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC
CONSTANTS ND, NF, NOM, DLY, HMAX, OPS, FDEB, KU, Mode, Rogue, OldPost, ADef, EMAX, StallOn, Latch, ExpCap, GuaCap, ExitOn, SysOn, PrePost, EdgeOn
VARIABLES h, ing, newFact,                   \* chain: height, ingested count of the state after block h, a fact came in this block
          bal, orec, shr,                    \* accounts: balance, original hold records, shares
          minted, nforged, fg0,              \* mints: number, forged ones, height of the first forged mint (0: none)
          facts, advn, era, swapH, stall,    \* Ethereum: coverage events not yet imported, adversarial events, tenure, last swap
          cov, covm, cur,                    \* bal_cov_v1 (one slot), per-address values (modes aba_keep / read_cur), import cursor
          trueCov, seenE,                    \* ghosts: newest GENUINE cover imported; newest tenure of which a fact was accepted
          badUnlock, badUnlockB, badUnlockC, badUnlockD, leak, usedHeld, lagc, unl, shu, shm,     \* ghosts
          snap, exited, ent,                 \* exit
          fdeb, ops                          \* budgets
chain == <<h, ing, newFact>>
acct  == <<bal, orec, shr>>
mintv == <<minted, nforged, fg0>>
eth   == <<facts, advn, era, swapH, stall>>
covv  == <<cov, covm, cur, trueCov, seenE>>
gh    == <<badUnlock, badUnlockB, badUnlockC, badUnlockD, leak, usedHeld, lagc, unl, shu, shm>>
exitv == <<snap, exited, ent>>
cnt   == <<fdeb, ops>>
vars == <<chain, acct, mintv, eth, covv, gh, exitv, cnt>>
M(x) == x \in Mode
U == {"p1", "p2"}
P == IF SysOn THEN U \cup {"sys"} ELSE U
Other(p) == IF p = "p1" THEN "p2" ELSE "p1"
RegOf(e) == IF e = 1 THEN "B" ELSE "A"
RECURSIVE SumNom(_)
SumNom(S) == IF S = {} THEN 0 ELSE LET r == CHOOSE x \in S : TRUE IN r.nom + SumNom(S \ {r})
Held(p)  == SumNom({r \in orec : r.p = p}) + SumNom({s \in shr : s.q = p})
Spendable(p) == bal[p] - Held(p)
ForgedHeld == SumNom({r \in orec : r.fg}) + SumNom({s \in shr : s.fg})
C0 == [H |-> 0, ic |-> 0]
NoSnap == [H |-> -1, bal |-> [p \in P |-> 0], held |-> [p \in P |-> 0], fg |-> FALSE]

Init == /\ h = 0 /\ ing = 0 /\ newFact = FALSE /\ bal = [p \in P |-> 0] /\ orec = {} /\ shr = {}
        /\ minted = 0 /\ nforged = 0 /\ fg0 = 0
        /\ facts = {} /\ advn = [r \in {"A", "B", "X"} |-> 0] /\ era = 0 /\ swapH = -1 /\ stall = FALSE
        /\ cov = [reg |-> "A", ten |-> 0, H |-> 0, ic |-> 0] /\ covm = [k \in {"A", "B", "X"} |-> C0] /\ cur = 0
        /\ trueCov = C0 /\ seenE = 0
        /\ badUnlock = FALSE /\ badUnlockB = FALSE /\ badUnlockC = FALSE /\ badUnlockD = FALSE
        /\ leak = 0 /\ usedHeld = FALSE /\ lagc = 0 /\ unl = 0 /\ shu = FALSE /\ shm = FALSE
        /\ snap = NoSnap /\ exited = FALSE /\ ent = [p \in P |-> 0] /\ fdeb = 0 /\ ops = 0

\* ---- import basis (10.4 (3)(c) v17): a finalised state not older than the log and - cursor - not older than the last basis
Basis(lo) == {e \in lo..era : M("nocursor") \/ e >= cur}
\* candidates: what NiuMeta learns about currentReg from the basis state of ANY accepted import
Learn(e) == IF M("tenure") /\ e # cov.ten THEN [reg |-> RegOf(e), ten |-> e, H |-> 0, ic |-> 0]
            ELSE IF M("kreg") /\ RegOf(e) # cov.reg THEN [reg |-> RegOf(e), ten |-> 0, H |-> 0, ic |-> 0]
            ELSE cov

\* ---- NiuMeta side
\* a genuine deposit is imported (basis e) and minted in the block under construction
MintG == /\ ~exited /\ minted < ND
         /\ \E e \in Basis(0) : cur' = e /\ cov' = Learn(e)
         /\ minted' = minted + 1 /\ bal' = [bal EXCEPT !["p1"] = @ + NOM]
         /\ orec' = orec \cup {[id |-> minted + 1, p |-> "p1", nom |-> NOM, hm |-> h + 1, fg |-> FALSE]}
         /\ UNCHANGED <<chain, shr, nforged, fg0, eth, covm, trueCov, seenE, gh, exitv, cnt>>
\* a FORGED mint (minting defect: nUSD without a deposit; nothing is imported)
MintF == /\ ~exited /\ minted < ND /\ nforged < NF
         /\ minted' = minted + 1 /\ bal' = [bal EXCEPT !["p1"] = @ + NOM]
         /\ orec' = orec \cup {[id |-> minted + 1, p |-> "p1", nom |-> NOM, hm |-> h + 1, fg |-> TRUE]}
         /\ nforged' = nforged + 1 /\ fg0' = (IF fg0 = 0 THEN h + 1 ELSE fg0)
         /\ UNCHANGED <<chain, shr, eth, covv, gh, exitv, cnt>>
\* user-initiated debit of one unit (payment, stake, withdrawal seal + platform fee ...): only spendable
Spend == /\ ~exited /\ ops < OPS
         /\ \E p \in P : /\ bal[p] >= 1 /\ (Spendable(p) >= 1 \/ M("spend_held"))
                         /\ bal' = [bal EXCEPT ![p] = @ - 1]
                         /\ usedHeld' = (usedHeld \/ Spendable(p) < 1)
         /\ ops' = ops + 1
         /\ UNCHANGED <<chain, orec, shr, mintv, eth, covv, badUnlock, badUnlockB, badUnlockC, badUnlockD, leak, lagc, unl, shu, shm, exitv, fdeb>>
\* transfer of one spendable unit between the two users (received funds are spendable)
Xfer == /\ ~exited /\ ops < OPS
        /\ \E p \in U : /\ Spendable(p) >= 1 /\ bal' = [bal EXCEPT ![p] = @ - 1, ![Other(p)] = @ + 1]
        /\ ops' = ops + 1
        /\ UNCHANGED <<chain, orec, shr, mintv, eth, covv, gh, exitv, fdeb>>
\* protocol-forced debit of one unit from p in favour of q: spendable first, then held - the item (original record or
\* share) with the largest deposit number; the held unit becomes a share (i, q)
Items(p) == {[k |-> "o", id |-> r.id, fg |-> r.fg] : r \in {x \in orec : x.p = p /\ x.nom >= 1}}
            \cup {[k |-> "s", id |-> s.id, fg |-> s.fg] : s \in {x \in shr : x.q = p}}
AddShare(S, i, q, f) == IF \E s \in S : s.id = i /\ s.q = q
                        THEN {IF s.id = i /\ s.q = q THEN [s EXCEPT !.nom = @ + 1] ELSE s : s \in S}
                        ELSE S \cup {[id |-> i, q |-> q, nom |-> 1, fg |-> f]}
SubShare(S, i, q) == {s \in {IF x.id = i /\ x.q = q THEN [x EXCEPT !.nom = @ - 1] ELSE x : x \in S} : s.nom >= 1}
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
          /\ UNCHANGED <<chain, mintv, eth, covv, badUnlock, badUnlockB, badUnlockC, badUnlockD, usedHeld, lagc, unl, shu, exitv, ops>>
\* ---- checkpoint -> registry -> Ethereum log
NoForgedAt(H) == fg0 = 0 \/ fg0 > H
Witnessed(H) == /\ (ExpCap \/ NoForgedAt(H))
                /\ (Latch => (GuaCap \/ NoForgedAt(H)))
\* only the NEWEST pending event of an emitter (same kind, same tenure) is kept: an older one is dominated
Emit(reg, H, ic, gen) == facts' = {f \in facts : ~(f.reg = reg /\ f.gen = gen /\ f.era = era)}
                                  \cup {[reg |-> reg, H |-> H, ic |-> ic, born |-> h, gen |-> gen, era |-> era, edge |-> FALSE]}
Checkpoint == /\ ~stall /\ ~exited /\ Witnessed(h) /\ h >= 1
              /\ snap.H < h                                   \* one checkpoint per height
              /\ Emit(RegOf(era), h, ing, NoForgedAt(h))
              /\ snap' = [H |-> h, bal |-> bal, held |-> [p \in P |-> Held(p)], fg |-> ~NoForgedAt(h)]
              /\ UNCHANGED <<chain, acct, mintv, advn, era, swapH, stall, covv, gh, exited, ent, cnt>>
\* adversarial events (oversized, one per emitter): a foreign contract; registry A while it is NOT current (era 1); a
\* defective current registry A in its first tenure (ADef)
AdvEmit == /\ \E reg \in {"A", "B", "X"} :
                /\ advn[reg] < 1
                /\ \/ (reg = "X" /\ Rogue)
                   \/ (reg = "A" /\ OldPost /\ era = 1)
                   \/ (reg = "A" /\ ADef /\ era = 0)
                   \/ (reg = "B" /\ PrePost /\ era = 0)
                /\ Emit(reg, HMAX, ND, FALSE)
                /\ advn' = [advn EXCEPT ![reg] = 1]
           /\ UNCHANGED <<chain, acct, mintv, era, swapH, stall, covv, gh, exitv, cnt>>
Swap == /\ era < EMAX /\ era' = era + 1 /\ swapH' = h
        /\ UNCHANGED <<chain, acct, mintv, facts, advn, stall, covv, gh, exitv, cnt>>
\* the install block: the registry about to be installed emits an oversized event, then executeHot (same Ethereum block)
EdgeSwap == /\ EdgeOn /\ era < EMAX /\ advn[RegOf(era + 1)] < 1
            /\ facts' = facts \cup {[reg |-> RegOf(era + 1), H |-> HMAX, ic |-> ND, born |-> h, gen |-> FALSE, era |-> era, edge |-> TRUE]}
            /\ advn' = [advn EXCEPT ![RegOf(era + 1)] = 1]
            /\ era' = era + 1 /\ swapH' = h
            /\ UNCHANGED <<chain, acct, mintv, stall, covv, gh, exitv, cnt>>
SetStall == /\ StallOn /\ ~stall /\ stall' = TRUE
            /\ UNCHANGED <<chain, acct, mintv, facts, advn, era, swapH, covv, gh, exitv, cnt>>
\* ---- import of a coverage fact (same pipeline as the deposits; matured), basis e
SourceOK(f, e) == \/ M("anysrc")
                  \/ (/\ f.reg = RegOf(e)
                      /\ ((M("tenure") \/ M("tstart")) => f.era = e)
                      /\ (M("tstart_ge") => (f.era = e \/ (f.edge /\ f.era = e - 1))))
Import == /\ ~exited
          /\ \E f \in facts : \E e \in Basis(f.era) :
               /\ h >= f.born + DLY /\ SourceOK(f, e)
               /\ (f.edge => e >= f.era + 1)
               /\ ((M("late_only") /\ ~f.gen) => e = 2)
               /\ facts' = facts \ {f} /\ cur' = e
               /\ LET b   == Learn(e)
                      up  == f.H >= b.H /\ f.ic >= b.ic
                      adv == IF up THEN [b EXCEPT !.H = f.H, !.ic = f.ic] ELSE b
                      upm == f.H >= covm[f.reg].H /\ f.ic >= covm[f.reg].ic
                  IN /\ cov' = (IF M("cov_by_shard") THEN adv
                                ELSE IF M("aba_keep") \/ M("read_cur") THEN [b EXCEPT !.reg = f.reg]
                                ELSE IF f.reg = b.reg THEN adv
                                ELSE IF M("slot_src") THEN b
                                ELSE [reg |-> f.reg, ten |-> b.ten, H |-> f.H, ic |-> f.ic])
                     /\ covm' = (IF (M("aba_keep") \/ M("read_cur")) /\ upm THEN [covm EXCEPT ![f.reg] = [H |-> f.H, ic |-> f.ic]] ELSE covm)
               /\ trueCov' = (IF f.gen /\ f.H >= trueCov.H THEN [H |-> f.H, ic |-> f.ic] ELSE trueCov)
               /\ seenE' = (IF f.reg = RegOf(e) /\ e > seenE THEN e ELSE seenE)
          /\ newFact' = TRUE
          /\ UNCHANGED <<h, ing, acct, mintv, advn, era, swapH, stall, gh, exitv, cnt>>
\* ---- block end: unlock at the cursor, up to KU deposit numbers
CovNow == IF M("read_cur") THEN covm[RegOf(era)] ELSE IF M("aba_keep") THEN covm[cov.reg] ELSE [H |-> cov.H, ic |-> cov.ic]
Ids == {r.id : r \in orec}
MinId(S) == CHOOSE i \in S : \A j \in S : i <= j
Covered(i) == \E r \in orec : /\ r.id = i
                              /\ (\/ M("no_cover")
                                  \/ (M("timeout_unlock") /\ h - r.hm >= 3)
                                  \/ (r.id <= CovNow.ic /\ r.hm <= CovNow.H))
HeadCovered == Ids # {} /\ Covered(MinId(Ids))
UIds == IF ~HeadCovered THEN {}
        ELSE LET i1 == MinId(Ids) rest == Ids \ {MinId(Ids)} IN
             IF KU = 1 \/ rest = {} \/ ~Covered(MinId(rest)) THEN {i1} ELSE {i1, MinId(rest)}
TrueC(r) == r.id <= trueCov.ic /\ r.hm <= trueCov.H
Block == /\ h < HMAX /\ ~exited /\ h' = h + 1 /\ ing' = minted /\ newFact' = FALSE
         /\ LET go == HeadCovered /\ (newFact \/ ~M("need_new_fact"))
                UO == IF go THEN {r \in orec : r.id \in UIds} ELSE {}
                US == IF go /\ ~M("per_record") THEN {s \in shr : s.id \in UIds} ELSE {}
                \* "del_at_zero": shares whose original record is gone - the cursor has passed their number - are released
                OR == IF M("del_at_zero") THEN {s \in shr : \A r \in orec : r.id # s.id} ELSE {}
                bad == (\E r \in UO : ~TrueC(r)) \/ (\E s \in OR : s.fg)
            IN /\ orec' = orec \ UO /\ shr' = shr \ (US \cup OR)
               /\ unl' = (IF UO # {} /\ unl < 2 THEN (IF Cardinality(UIds) = 2 THEN 2 ELSE unl + 1) ELSE unl)
               /\ shu' = (shu \/ US # {})
               /\ badUnlock' = (badUnlock \/ bad)
               /\ badUnlockB' = (badUnlockB \/ \E r \in UO : swapH >= 0 /\ r.hm > swapH /\ ~TrueC(r))
               /\ badUnlockC' = (badUnlockC \/ (bad /\ seenE >= 1))
               /\ badUnlockD' = (badUnlockD \/ (bad /\ cur >= 1))
               /\ leak' = leak + SumNom({r \in UO : r.fg}) + SumNom({s \in US \cup OR : s.fg})
               /\ lagc' = (IF HeadCovered /\ ~go THEN 1 ELSE 0)
         /\ UNCHANGED <<bal, mintv, eth, covv, usedHeld, shm, exitv, cnt>>
\* ---- exit: pins the newest witnessed checkpoint state
Exit == /\ ExitOn /\ ~exited /\ snap.H >= 0 /\ exited' = TRUE
        /\ ent' = [p \in P |-> IF M("exit_spendable") THEN snap.bal[p] - snap.held[p] ELSE snap.bal[p]]
        /\ UNCHANGED <<chain, acct, mintv, eth, covv, gh, snap, cnt>>
Next == MintG \/ MintF \/ Spend \/ Xfer \/ Forced \/ Checkpoint \/ AdvEmit \/ Swap \/ EdgeSwap \/ SetStall \/ Import \/ Block \/ Exit
Spec == Init /\ [][Next]_vars

TypeOK == h \in 0..HMAX /\ minted \in 0..ND /\ cur \in 0..EMAX /\ \A p \in P : bal[p] >= 0
\* 10.4 (2)(4): spendable >= 0; a user-initiated debit never uses held funds
InvHeldNotSpent == ~usedHeld /\ \A p \in P : Spendable(p) >= 0
\* 10.4 (3)(5)(6): a deposit number is unlocked only when a GENUINE fact imported under the rules covers it (premise: no
\* registry exports a wrong fact while it is current - not with ADef)
InvUnlockNeedsCover == ~badUnlock
\* round-12 form of decision (b): a deposit minted after the swap (Ethereum time) is unlocked only under a genuine cover
InvUnlockAfterSwap == ~badUnlockB
\* ... once a fact of the NEW registry has been accepted (basis in its tenure) every unlock is genuinely covered
InvCoverAfterNewFact == ~badUnlockC
\* ... once the import cursor has passed the swap (some accepted import is based on a state of the new tenure)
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
\* the import cursor only advances (tautological with the cursor; reachable regression without it is ProbeCurBack)
CurMono == [][cur' >= cur]_vars
\* probes (violated = reachable)
ProbeNoUnlock == unl = 0
ProbeNoTwoUnlocks == unl < 2
ProbeNoShareUnlock == ~shu
ProbeNoShareMoved == ~shm
ProbeNoEra2Unlock == ~(era = 2 /\ unl >= 1 /\ cov.reg = "A" /\ seenE = 2)
\* a GENUINELY covered unlock in A's second tenure (after a fact of that tenure was accepted) is reachable
ProbeNoEra2GoodUnlock == ~(era = 2 /\ unl >= 1 /\ cov.reg = "A" /\ seenE = 2 /\ ~badUnlock)
\* a genuinely covered unlock in B's tenure is reachable
ProbeNoEra1GoodUnlock == ~(era = 1 /\ unl >= 1 /\ cov.reg = "B" /\ seenE = 1 /\ ~badUnlock)
=============================================================================

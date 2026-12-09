----------------------------- MODULE CoreV8Root -----------------------------
(***************************************************************************)
(* ES-D11-CORE v8 4.5.2 / 4.5.3 (review v7 R7-L1), appendix C.2 #29:       *)
(* a divergence re-anchor with k* == act[0].k and rec # act[0] leaves TWO  *)
(* epoch entries with the same (c, k, gen): the old one in vo[0] ("old":   *)
(* may only resume / voidVeto), the new one in act[0] ("new").  Both       *)
(* stopSeq start at small numbers; the rosters share members.              *)
(*   BindRoot  TRUE (v8): withdraw / void messages carry E.pkRoot          *)
(*             FALSE (v7): only (k, stopSeq)                               *)
(*   KeyRoot   TRUE (v8): vetoTab cell identified by (c, k, pkRoot)        *)
(*             FALSE (v7): by (c, k) - one cell for both entries           *)
(* Ghost e of a signature = the entry its honest signer signed it for.     *)
(***************************************************************************)
EXTENDS Integers, FiniteSets
CONSTANTS Hc, Ho, Hn, Ad, T_STOP, MAJ, BindRoot, KeyRoot, MaxFlip
Hon == Hc \cup Ho \cup Hn
Roster(e) == IF e = "old" THEN Hc \cup Ho \cup Ad ELSE Hc \cup Hn \cup Ad
Ent == {"old", "new"}
VARIABLES on, ss, seq, banned, cond, flips, sigs, cross, harm, cell, vblk
vars == <<on, ss, seq, banned, cond, flips, sigs, cross, harm, cell, vblk>>
Key(e) == IF KeyRoot THEN e ELSE "k"
\* the old entry enters vo[0] with a stop in effect (instance 1) and with its veto cell in any state
Init == /\ \E S \in SUBSET Roster("old") : Cardinality(S) >= T_STOP /\ ss = [e \in Ent |-> IF e = "old" THEN S ELSE {}]
        /\ on = [e \in Ent |-> e = "old"] /\ seq = [e \in Ent |-> IF e = "old" THEN 1 ELSE 0]
        /\ banned = [e \in Ent |-> {}] /\ cond \in [Ent -> BOOLEAN] /\ flips = 0 /\ sigs = {}
        /\ cross = FALSE /\ harm = FALSE /\ vblk = FALSE
        /\ \E c0 \in {"none", "valid", "voided"} : cell = [x \in {Key("old"), Key("new")} |-> IF x = Key("old") THEN c0 ELSE "none"]
Flip(e) == /\ flips < MaxFlip /\ flips' = flips + 1 /\ cond' = [cond EXCEPT ![e] = ~cond[e]]
           /\ UNCHANGED <<on, ss, seq, banned, sigs, cross, harm, cell, vblk>>
\* stop at the new entry (act[0]); honest seats sign only while the reason holds
StopNew(S) == /\ S \subseteq Roster("new") /\ Cardinality(S) >= T_STOP /\ S \cap banned["new"] = {}
              /\ (S \cap Hon # {} => cond["new"])
              /\ IF on["new"] THEN ss' = [ss EXCEPT !["new"] = ss["new"] \cup S] /\ S \ ss["new"] # {} /\ UNCHANGED <<on, seq>>
                 ELSE /\ seq["new"] < 2 /\ ss' = [ss EXCEPT !["new"] = S] /\ on' = [on EXCEPT !["new"] = TRUE]
                      /\ seq' = [seq EXCEPT !["new"] = seq["new"] + 1]
              /\ UNCHANGED <<banned, cond, flips, sigs, cross, harm, cell, vblk>>
\* RESUME-1 / RESUME-4: the honest members of the entry's roster sign void (all) and withdrawal (those inside)
HSign(e) == /\ on[e] /\ ~cond[e]
            /\ LET new == {[m |-> m, e |-> e, s |-> seq[e], t |-> "v"] : m \in Hon \cap Roster(e)}
                          \cup {[m |-> m, e |-> e, s |-> seq[e], t |-> "w"] : m \in Hon \cap ss[e]}
               IN ~(new \subseteq sigs) /\ sigs' = sigs \cup new
            /\ UNCHANGED <<on, ss, seq, banned, cond, flips, cross, harm, cell, vblk>>
\* a signature of honest m is accepted at entry e as kind t: same stopSeq, and (v8) same pkRoot
Has(m, e, t)  == \E x \in sigs : x.m = m /\ x.t = t /\ x.s = seq[e] /\ (BindRoot => x.e = e)
Own(m, e, t)  == \E x \in sigs : x.m = m /\ x.t = t /\ x.s = seq[e] /\ x.e = e
Void(e, R) == /\ on[e] /\ R \subseteq Roster(e) \ ss[e] /\ Cardinality(R) > Cardinality(ss[e]) /\ Cardinality(R) >= MAJ
              /\ \A m \in R \cap Hon : Has(m, e, "v")
              /\ on' = [on EXCEPT ![e] = FALSE] /\ ss' = [ss EXCEPT ![e] = {}] /\ banned' = [banned EXCEPT ![e] = banned[e] \cup ss[e]]
              /\ LET x == \E m \in R \cap Hon : ~Own(m, e, "v") IN
                 /\ cross' = (cross \/ x) /\ harm' = (harm \/ (x /\ cond[e] /\ ss[e] \cap Hon # {}))
              /\ UNCHANGED <<seq, cond, flips, sigs, cell, vblk>>
Withdraw(e, R) == /\ on[e] /\ R # {} /\ R \subseteq ss[e] /\ \A m \in R \cap Hon : Has(m, e, "w")
                  /\ LET rest == ss[e] \ R
                         ends == Cardinality(rest) < T_STOP /\ Cardinality(R) > Cardinality(rest)   \* (first withdrawal of the instance)
                     IN /\ ss' = [ss EXCEPT ![e] = IF ends THEN {} ELSE rest] /\ on' = [on EXCEPT ![e] = ~ends]
                        /\ banned' = [banned EXCEPT ![e] = banned[e] \cup R \cup (IF ends THEN rest ELSE {})]
                  /\ LET x == \E m \in R \cap Hon : ~Own(m, e, "w") IN
                     /\ cross' = (cross \/ x) /\ harm' = (harm \/ (x /\ cond[e]))
                  /\ UNCHANGED <<seq, cond, flips, sigs, cell, vblk>>
\* veto of one action h: the old entry's cell may get voided (by its own roster); the honest quorum of the new entry
\* then vetoes the same h
VoidVetoOld == /\ cell[Key("old")] = "valid" /\ cell' = [cell EXCEPT ![Key("old")] = "voided"]
               /\ UNCHANGED <<on, ss, seq, banned, cond, flips, sigs, cross, harm, vblk>>
VetoNew == /\ Cardinality((Hon \cap Roster("new")) \ banned["new"]) >= T_STOP /\ cell[Key("new")] # "valid" /\ ~vblk
           /\ IF cell[Key("new")] = "voided" THEN vblk' = TRUE /\ UNCHANGED cell      \* "exists and voided => revert"
              ELSE cell' = [cell EXCEPT ![Key("new")] = "valid"] /\ UNCHANGED vblk
           /\ UNCHANGED <<on, ss, seq, banned, cond, flips, sigs, cross, harm>>
Next == \/ \E e \in Ent : Flip(e) \/ HSign(e)
        \/ \E S \in SUBSET Roster("new") : StopNew(S)
        \/ \E e \in Ent : \E R \in SUBSET Roster(e) : Void(e, R) \/ Withdraw(e, R)
        \/ VoidVetoOld \/ VetoNew
Spec == Init /\ [][Next]_vars
TypeOK == \A e \in Ent : ss[e] \subseteq Roster(e) /\ banned[e] \subseteq Roster(e) /\ seq[e] \in 0..2
\* no honest withdraw / void signature is accepted at the entry it was not signed for
InvNoCrossReplay == ~cross
InvNoCrossHarm   == ~harm
\* the new entry's honest quorum is never refused a veto because of the old entry's voided cell
InvVetoReach     == ~vblk
=============================================================================

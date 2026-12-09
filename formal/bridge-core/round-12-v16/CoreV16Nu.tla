------------------------------ MODULE CoreV16Nu ------------------------------
(***************************************************************************)
(* ROUND 12, appendix C.1 #7: the proposal nonce nu (S10; ES-D11-CORE v16  *)
(* 4.5.7 (c), CRV-NODE-17 / 18 v16).  ONE target chain c, one cell.        *)
(*  contract (bytes):                                                      *)
(*   proposeChainOp (any kind, target c) written  => opNonce += 1;         *)
(*   the approval / co-signature attached to a P-ii / P-iii proposal is    *)
(*   checked with the nonce BEFORE the write; execution, vetoed,           *)
(*   vetoCancelable, cancelChainOp and the P-iii execution co-signature    *)
(*   (_p3D2) use the nonce of the proposal in the cell = opNonce - 1.      *)
(*   P-i: permissionless while the chain is aged, cannot be approved or    *)
(*   vetoed (class byte 1 => veto reverts), cannot displace a live         *)
(*   proposal; P-ii / P-iii displace a live P-i.  vetoTab is keyed by h.   *)
(*   ADD = the same automaton with addNonce (no P-i): HK = 2, Aged FALSE.  *)
(*  node rules (v16): CRV-NODE-18 (i) proposal objects are signed with nu  *)
(*   = FINAL opNonce; (ii) the P-iii execution co-signature is signed only *)
(*   when the FINAL cell holds kind 3, with nu = FINAL opNonce - 1; (iii)  *)
(*   the submitter re-reads the latest opNonce and does not submit         *)
(*   signatures made for another value.  CRV-NODE-17 v16: veto messages    *)
(*   are signed on the 32 bytes as they are on chain - also for a general  *)
(*   class h whose top 96 bits equal MAGIC ("near id").                    *)
(* Roles.  Honest: wants one operation of kind HK (2 = P-ii, 3 = P-iii) on *)
(*  an aged chain; signs, proposes and executes the day it can (urgent).   *)
(*  Adversary: proposes the P-i whenever the contract allows (AdvPi); has  *)
(*  ONE approval of the other domain for an operation of its own, given    *)
(*  for nonce 0 with a 26-day deadline (AdvOp) - the honest third domain   *)
(*  vetoes that operation the day it is in the cell; has VK vetoes of a    *)
(*  captured third chain against the honest operation, castable on the     *)
(*  pending proposal or on a FUTURE nonce (pre-set veto), each voided VLAT *)
(*  days after it was cast (72 h post-void delay = VG); proposes a general *)
(*  class action with a near-MAGIC id approved by a captured majority      *)
(*  (NearOp) - the honest third domain must be able to veto it.            *)
(* Mode (negative controls):                                               *)
(*  "nonu"       no nonce in the approval object (v13)                     *)
(*  "pi_nobump"  the P-i does not increment opNonce while the cell still   *)
(*               reads opNonce - 1 (at opNonce = 0 the cell id is not a    *)
(*               structured id: general class, vetoable)                   *)
(*  "xs_lit"     the execution co-signature is signed with nu = FINAL      *)
(*               opNonce (CRV-NODE-18 v15 literally)                       *)
(*  "veto_refuse" CRV-NODE-17 v15 literally applied to vetoes: the honest  *)
(*               signer refuses a veto on a near-MAGIC h                   *)
(*  "noreread"   the submitter does not re-read (submits stale signatures: *)
(*               the contract reverts - observation only)                  *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC
CONSTANTS TLOCK, PEXP, AW, VG, E5, RS, FL, VK, VLAT, PRE, NMAX, TMAX, HK, Aged, AdvPi, AdvOp, NearOp, Mode
VARIABLES now, nu, nuF, cell, cellF, chg, happ, hx, done, doneAt, aapp, reuse, badExec, vetoes, vleft,
          bumpEp, bumpMax, bumpTot, piVeto, stale, gst, gready, gv, gbad, rev
vars == <<now, nu, nuF, cell, cellF, chg, happ, hx, done, doneAt, aapp, reuse, badExec, vetoes, vleft,
          bumpEp, bumpMax, bumpTot, piVeto, stale, gst, gready, gv, gbad, rev>>
M(x) == x \in Mode
None == [k |-> 0, v |-> 0, ready |-> 0, own |-> "n"]
NoSig == [v |-> -9, dl |-> -1]
Max(a, b) == IF a > b THEN a ELSE b
\* the FINAL view of Ethereum the signers read (CRV-NODE-18): FL = 0 the latest state, FL = 1 the state of the day before
FNu == IF FL = 0 THEN nu ELSE nuF
FCell == IF FL = 0 THEN cell ELSE cellF

Init == /\ now = 0 /\ nu = 0 /\ nuF = 0 /\ cell = None /\ cellF = None /\ chg = 0
        /\ happ = NoSig /\ hx = NoSig /\ done = FALSE /\ doneAt = -1
        /\ aapp = (IF AdvOp THEN [v |-> 0, dl |-> AW] ELSE NoSig) /\ reuse = 0 /\ badExec = FALSE
        /\ vetoes = {} /\ vleft = VK
        /\ bumpEp = 0 /\ bumpMax = 0 /\ bumpTot = 0 /\ piVeto = FALSE /\ stale = 0
        /\ gst = "none" /\ gready = -1 /\ gv = -1 /\ gbad = FALSE /\ rev = 0

\* ---- contract predicates (h = <<kind, nonce>>; gen is constant until an execution, which ends the run)
Live(k, v)    == {x \in vetoes : x.k = k /\ x.v = v /\ x.void = -1}
Vetoed(k, v)  == Live(k, v) # {}
Cancelable(k, v) == \E x \in Live(k, v) : now >= x.since + VG
LastVoid(k, v) == LET V == {x.void : x \in {y \in vetoes : y.k = k /\ y.v = v /\ y.void # -1}} IN
                  IF V = {} THEN -99 ELSE CHOOSE m \in V : \A z \in V : z <= m
Expired == cell.k # 0 /\ now > cell.ready + PEXP
\* dead: a P-i is dead once the chain is no longer aged - the chain stays aged here until the honest operation executes
CellFreeFor(k) == \/ cell.k = 0 \/ Expired
                  \/ (k \in {2, 3} /\ cell.k = 1)
Bump(n) == IF n >= NMAX THEN NMAX ELSE n + 1

\* ---- honest side
HWant == ~done
\* CRV-NODE-18 (i): proposal objects are signed for the FINAL opNonce (RS days after it last changed)
HSign == /\ HWant /\ happ.v # FNu /\ now >= chg + RS
         /\ ~(cell.own = "h" /\ cell.k = HK /\ ~Expired)            \* nothing to sign for while the own proposal is pending
         /\ happ' = [v |-> FNu, dl |-> now + AW]
         /\ UNCHANGED <<now, nu, nuF, cell, cellF, chg, hx, done, doneAt, aapp, reuse, badExec, vetoes, vleft, bumpEp, bumpMax, bumpTot, piVeto, stale, gst, gready, gv, gbad, rev>>
\* CRV-NODE-18 (iii): re-read the latest opNonce; the contract checks the attached approval with the nonce before the write
HProposeEn == /\ HWant /\ happ.v # -9 /\ now <= happ.dl /\ CellFreeFor(HK)
              /\ ~(cell.own = "h" /\ cell.k = HK /\ ~Expired)
              /\ (M("nonu") \/ happ.v = nu)
HPropose == /\ HProposeEn
            /\ cell' = [k |-> HK, v |-> nu, ready |-> now + TLOCK, own |-> "h"] /\ nu' = Bump(nu) /\ chg' = now
            /\ UNCHANGED <<now, nuF, cellF, happ, hx, done, doneAt, aapp, reuse, badExec, vetoes, vleft, bumpEp, bumpMax, bumpTot, piVeto, stale, gst, gready, gv, gbad, rev>>
\* without the re-read a stale submission is attempted and reverts (88): counted, nothing else happens
HStale == /\ M("noreread") /\ HWant /\ happ.v # -9 /\ happ.v # nu /\ now <= happ.dl /\ CellFreeFor(HK) /\ stale < 3
          /\ stale' = stale + 1 /\ rev' = rev + 1
          /\ UNCHANGED <<now, nu, nuF, cell, cellF, chg, happ, hx, done, doneAt, aapp, reuse, badExec, vetoes, vleft, bumpEp, bumpMax, bumpTot, piVeto, gst, gready, gv, gbad>>
\* CRV-NODE-18 (ii): the D2 execution co-signature - FINAL cell holds kind 3; nu = FINAL opNonce - 1
XNu == IF M("xs_lit") THEN FNu ELSE FNu - 1
HXSignEn == /\ HK = 3 /\ HWant /\ FCell.k = 3 /\ FCell.own = "h" /\ cell = FCell /\ now >= cell.ready
            /\ ~(hx.v = XNu /\ hx.dl >= now)
HXSign == /\ HXSignEn /\ hx' = [v |-> XNu, dl |-> now + E5]
          /\ UNCHANGED <<now, nu, nuF, cell, cellF, chg, happ, done, doneAt, aapp, reuse, badExec, vetoes, vleft, bumpEp, bumpMax, bumpTot, piVeto, stale, gst, gready, gv, gbad, rev>>
HExecEn == /\ cell.own = "h" /\ cell.k = HK /\ now >= cell.ready /\ now <= cell.ready + PEXP
           /\ ~Vetoed(HK, cell.v) /\ now >= LastVoid(HK, cell.v) + VG
           /\ (HK = 3 => (hx.v = cell.v /\ now <= hx.dl))
HExec == /\ HExecEn /\ done' = TRUE /\ doneAt' = now /\ cell' = None
         /\ UNCHANGED <<now, nu, nuF, cellF, chg, happ, hx, aapp, reuse, badExec, vetoes, vleft, bumpEp, bumpMax, bumpTot, piVeto, stale, gst, gready, gv, gbad, rev>>
\* the honest third domain vetoes the adversary's operation the day it is in the cell; honest majority voids captured vetoes
HVetoEn == cell.own = "a" /\ cell.k = 2 /\ ~Vetoed(2, cell.v) /\ ~Expired
HVeto == /\ HVetoEn /\ vetoes' = vetoes \cup {[k |-> 2, v |-> cell.v, since |-> now, by |-> "h", void |-> -1]}
         /\ UNCHANGED <<now, nu, nuF, cell, cellF, chg, happ, hx, done, doneAt, aapp, reuse, badExec, vleft, bumpEp, bumpMax, bumpTot, piVeto, stale, gst, gready, gv, gbad, rev>>
VoidDue == \E x \in vetoes : x.by = "a" /\ x.void = -1 /\ now >= x.since + VLAT
HVoid == /\ \E x \in vetoes : /\ x.by = "a" /\ x.void = -1 /\ now >= x.since + VLAT
                              /\ vetoes' = (vetoes \ {x}) \cup {[x EXCEPT !.void = now]}
         /\ UNCHANGED <<now, nu, nuF, cell, cellF, chg, happ, hx, done, doneAt, aapp, reuse, badExec, vleft, bumpEp, bumpMax, bumpTot, piVeto, stale, gst, gready, gv, gbad, rev>>
\* near-MAGIC general-class action: the honest third domain signs the veto on the 32 bytes (v16) - or refuses (v15 literal)
HVetoGEn == gst = "pend" /\ gv = -1 /\ ~M("veto_refuse")
HVetoG == /\ HVetoGEn /\ gv' = now
          /\ UNCHANGED <<now, nu, nuF, cell, cellF, chg, happ, hx, done, doneAt, aapp, reuse, badExec, vetoes, vleft, bumpEp, bumpMax, bumpTot, piVeto, stale, gst, gready, gbad, rev>>

\* ---- adversary
\* the P-i: permissionless while the chain is aged; cannot displace a live proposal
APi == /\ AdvPi /\ Aged /\ ~done /\ (cell.k = 0 \/ Expired) /\ nu < NMAX
       /\ cell' = [k |-> 1, v |-> (IF M("pi_nobump") THEN nu - 1 ELSE nu), ready |-> now + TLOCK, own |-> "a"]
       /\ nu' = (IF M("pi_nobump") THEN nu ELSE Bump(nu)) /\ chg' = (IF M("pi_nobump") THEN chg ELSE now)
       \* approvals the honest side holds for the current nonce are void now
       /\ LET hit == ~M("pi_nobump") /\ ~M("nonu") /\ happ.v = nu /\ now <= happ.dl
              base == IF cell.k # 0 THEN 0 ELSE bumpEp          \* written over an expired proposal: a new episode
          IN
          /\ bumpEp' = (IF hit THEN base + 1 ELSE base)
          /\ bumpMax' = (IF hit THEN Max(bumpMax, base + 1) ELSE bumpMax)
          /\ bumpTot' = (IF hit THEN bumpTot + 1 ELSE bumpTot)
       /\ UNCHANGED <<now, nuF, cellF, happ, hx, done, doneAt, aapp, reuse, badExec, vetoes, vleft, piVeto, stale, gst, gready, gv, gbad, rev>>
\* the adversary's own operation with the ONE approval it has
AProp == /\ AdvOp /\ aapp.v # -9 /\ now <= aapp.dl /\ CellFreeFor(2) /\ ~(cell.own = "a" /\ cell.k = 2 /\ ~Expired) /\ nu < NMAX
         /\ (M("nonu") \/ aapp.v = nu)
         /\ cell' = [k |-> 2, v |-> (IF M("nonu") THEN 0 ELSE nu), ready |-> now + TLOCK, own |-> "a"] /\ nu' = Bump(nu) /\ chg' = now
         /\ reuse' = reuse + 1
         /\ UNCHANGED <<now, nuF, cellF, happ, hx, done, doneAt, aapp, badExec, vetoes, vleft, bumpEp, bumpMax, bumpTot, piVeto, stale, gst, gready, gv, gbad, rev>>
AExec == /\ cell.own = "a" /\ cell.k = 2 /\ now >= cell.ready /\ now <= cell.ready + PEXP /\ ~Vetoed(2, cell.v)
         /\ now >= LastVoid(2, cell.v) + VG
         /\ badExec' = TRUE /\ cell' = None
         /\ UNCHANGED <<now, nu, nuF, cellF, chg, happ, hx, done, doneAt, aapp, reuse, vetoes, vleft, bumpEp, bumpMax, bumpTot, piVeto, stale, gst, gready, gv, gbad, rev>>
\* a captured third chain vetoes the honest operation: the pending one or a future nonce (pre-set); a P-i id is not vetoable -
\* unless it is not a structured id (pi_nobump at opNonce = 0: cell.v = -1)
VTargets == (IF cell.own = "h" THEN {<<cell.k, cell.v>>} ELSE {}) \cup {<<HK, v>> : v \in nu..(nu + PRE)}
            \cup (IF cell.k = 1 /\ cell.v = -1 THEN {<<1, -1>>} ELSE {})
AVeto == /\ vleft > 0 /\ ~done
         /\ \E h \in VTargets : /\ ~(\E x \in vetoes : x.k = h[1] /\ x.v = h[2]) /\ h[2] <= NMAX
                                /\ vetoes' = vetoes \cup {[k |-> h[1], v |-> h[2], since |-> now, by |-> "a", void |-> -1]}
                                /\ piVeto' = (piVeto \/ h[1] = 1)
         /\ vleft' = vleft - 1
         /\ UNCHANGED <<now, nu, nuF, cell, cellF, chg, happ, hx, done, doneAt, aapp, reuse, badExec, bumpEp, bumpMax, bumpTot, stale, gst, gready, gv, gbad, rev>>
\* cancelChainOp: anybody, vetoCancelable(h of the cell) or expired.  A cleared cell starts a new "episode" for InvPiBumpOnce
CancelEn == cell.k # 0 /\ (Expired \/ Cancelable(cell.k, cell.v))
Cancel == /\ CancelEn /\ cell' = None /\ bumpEp' = 0
          /\ UNCHANGED <<now, nu, nuF, cellF, chg, happ, hx, done, doneAt, aapp, reuse, badExec, vetoes, vleft, bumpMax, bumpTot, piVeto, stale, gst, gready, gv, gbad, rev>>
\* near-MAGIC general-class action approved by a captured majority (Vault side: its own pending slot)
GProp == /\ NearOp /\ gst = "none" /\ gst' = "pend" /\ gready' = now + TLOCK
         /\ UNCHANGED <<now, nu, nuF, cell, cellF, chg, happ, hx, done, doneAt, aapp, reuse, badExec, vetoes, vleft, bumpEp, bumpMax, bumpTot, piVeto, stale, gv, gbad, rev>>
GExec == /\ gst = "pend" /\ now >= gready /\ gv = -1 /\ gst' = "exec" /\ gbad' = TRUE
         /\ UNCHANGED <<now, nu, nuF, cell, cellF, chg, happ, hx, done, doneAt, aapp, reuse, badExec, vetoes, vleft, bumpEp, bumpMax, bumpTot, piVeto, stale, gready, gv, rev>>
GCancel == /\ gst = "pend" /\ gv # -1 /\ now >= gv + VG /\ gst' = "cancel"
           /\ UNCHANGED <<now, nu, nuF, cell, cellF, chg, happ, hx, done, doneAt, aapp, reuse, badExec, vetoes, vleft, bumpEp, bumpMax, bumpTot, piVeto, stale, gready, gv, gbad, rev>>

\* ---- time: the honest parties act the day they can
Urgent == (HWant /\ happ.v # FNu /\ now >= chg + RS /\ ~(cell.own = "h" /\ cell.k = HK /\ ~Expired))
          \/ HProposeEn \/ HXSignEn \/ HExecEn \/ HVetoEn \/ VoidDue \/ HVetoGEn
          \* (anybody may cancel: the honest side clears the adversary's vetoed / expired proposal the day it can)
          \/ (cell.own = "a" /\ cell.k = 2 /\ CancelEn)
Tick == /\ now < TMAX /\ ~Urgent /\ now' = now + 1
        /\ nuF' = (IF FL = 0 THEN nuF ELSE nu) /\ cellF' = (IF FL = 0 THEN cellF ELSE cell)      \* (unused when FL = 0)
        /\ UNCHANGED <<nu, cell, chg, happ, hx, done, doneAt, aapp, reuse, badExec, vetoes, vleft, bumpEp, bumpMax, bumpTot, piVeto, stale, gst, gready, gv, gbad, rev>>
Next == \/ Tick \/ HSign \/ HPropose \/ HStale \/ HXSign \/ HExec \/ HVeto \/ HVoid \/ HVetoG
        \/ APi \/ AProp \/ AExec \/ AVeto \/ Cancel \/ GProp \/ GExec \/ GCancel
Spec == Init /\ [][Next]_vars

TypeOK == nu \in 0..NMAX /\ cell.k \in 0..3 /\ reuse \in 0..NMAX /\ vleft \in 0..VK
\* the cap NMAX is never reached (so it restricts nobody)
InvNuRoom == nu < NMAX
\* S10: an approval is good for ONE proposal (with the nonce); without it the adversary re-proposes with the old approval
InvNoStaleApproval == reuse <= 1
\* the operation the honest third domain vetoes never executes
InvNoBadExec == ~badExec
\* v15 (T4 review L-4): between two clearings of the cell the P-i voids collected approvals at most once
InvPiBumpOnce == bumpMax <= 1
\* a P-i in the cell is never vetoed
InvPiNotVetoable == ~piVeto
\* v16 (M-1): the near-MAGIC general-class action approved by a captured majority never executes
InvNearNotExec == ~gbad
\* no stale submission ever reaches the contract (CRV-NODE-18 (iii))
InvNoRevert == rev = 0
\* probe: violated = the honest operation can execute
ProbeNoHExec == ~done
TrackNu == /\ (IF doneAt > TLCGet(1) THEN TLCSet(1, doneAt) /\ PrintT(<<"NEWDONEAT", doneAt>>) ELSE TRUE)
           /\ (IF bumpTot > TLCGet(2) THEN TLCSet(2, bumpTot) /\ PrintT(<<"NEWBUMPTOT", bumpTot>>) ELSE TRUE)
           /\ (IF bumpMax > TLCGet(3) THEN TLCSet(3, bumpMax) /\ PrintT(<<"NEWBUMPEP", bumpMax>>) ELSE TRUE)
           /\ (IF nu > TLCGet(4) THEN TLCSet(4, nu) /\ PrintT(<<"NEWNU", nu>>) ELSE TRUE)
=============================================================================

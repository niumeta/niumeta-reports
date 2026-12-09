---------------------------- MODULE CoreV10D1Auth ----------------------------
(***************************************************************************)
(* ROUND 8.  CoreV9D1Auth (round 7, v9 text) + the v10 rules of            *)
(* ES-D11-CORE v10 4.5.3 / 4.5.4, notes 20 / 21 / 22 (appendix C.1 A #1-7, *)
(* #10-14, B #20).  V10 = {} and the neutral values of the new constants   *)
(* (ELEN = {EPOCH}, RForge = "none", Cap129 = FALSE, VK = 0, T0Stay =      *)
(* FALSE, WithRepl = FALSE) give the state graph of CoreV9D1Auth (same     *)
(* number of distinct states: regression of C.1 #15).                      *)
(*                                                                         *)
(* V10 switches (contract rules of v10):                                   *)
(*  "sp"    note 20: act[0].n < 129 => rotate needs a proof: target small  *)
(*          -> FINAL read of the committed record, target 129 -> MATURED   *)
(*          read; independent of hasAuth.  act[0].n = 129: pure signature. *)
(*  "ord"   re-anchor order test without act[0].k: rec # act[0] (+ P-i and *)
(*          P-iii: rec.snapshot > act[0].snapshot; P-i executes only while *)
(*          the chain is still aged).  Without it: the v9 k tests.         *)
(*  "disp"  note 21: P-ii / P-iii displace a pending P-i.                  *)
(*  "dead"  note 21: dead proposals may be cleared (P-i: chain not aged;   *)
(*          P-ii: act[0] # the act[0] recorded at proposal; P-iii: authGen *)
(*          changed) and a proposal may be written over a dead / expired   *)
(*          one; P-iii executes only with authGen unchanged.               *)
(*  "xsel"  note 22: P-iii writes a record chosen at execution: final,     *)
(*          n = 129, not older than the proposal record, newer than act[0],*)
(*          age <= RECOVER_EXEC_AGE_MAX, with its own self-proof.          *)
(*  "xnew"  only the N7-4 part: the fixed proposal record must be newer    *)
(*          than act[0] at execution.                                      *)
(*  "d2w"   note 22: P-iii (proposal and execution) needs the same-shard   *)
(*          D2 window closed (constant D2Closed).                          *)
(*  "pii"   model feature (not a rule): the deviation re-anchor P-ii.      *)
(*  "pii_xhash" P-ii executes only if act[0] is still the recorded one.    *)
(* Mode (mutations / negative controls): those of round 7 and              *)
(*  "pi_disp"   P-i may displace P-ii / P-iii                              *)
(*  "dead_now"  dead test of P-iii = "hasAuth and not aged right now"      *)
(* NO candidate repair of round 8 / joint review v10 is in this module.     *)
(* XSelf: whose self-proof exists at execution for a record other than the *)
(*  proposal record: "latest" = only the newest final 129 record (CRV-     *)
(*  NODE-13 v10 literal), "any" = every candidate epoch signs when asked.  *)
(* New adversary powers: Cap129 (every 129 epoch is captured: may sign a   *)
(*  forged record, any snapshot the contract allows when "ord"); RForge    *)
(*  ("d2cap": a captured small Working finalises a block with a forged 129 *)
(*  roster and the captured D2 co-signs the checkpoint; "any": the honest  *)
(*  D2 co-signs it too, i.e. D2-12 / 12.4 #53 does NOT hold); VK voided    *)
(*  vetoes of another shard's D1 chain against the pending P-iii, each     *)
(*  voided VLAT days after it was cast, 72 h (3 d) post-void delay.        *)
(* ELEN: the real epoch length is chosen from ELEN at every boundary       *)
(*  (CRV_EPOCH_MIN = EPOCH stays 7): forged epoch numbers can lead.        *)
(* Record field f: 0 = committed by NiuMeta, 1 = forged (not committed),   *)
(*  2 = forged roster that IS committed (RForge).                          *)
(***************************************************************************)
EXTENDS Integers, TLC
CONSTANTS EPOCH, MAXAGE, TLOCK, PEXP, TP, RPROP, REXEC, AW, SunH, SunE, TMAX, NVals, FN, Mode,
          GradMay, SmallCap, Coop, D2On, SelfOn, D2Cap, RegBug, WitBreak, ExitMay, WithExit, EXITD, ALIVE2, OtherStall,
          V10, ELEN, D2Closed, Cap129, RForge, VK, VLAT, T0Stay, WithRepl, DEVB, XSelf
VARIABLES now, w, grad, gBoot, head, prev, mh, fh, wit, exited, nb, lb, ek, l129, c129,
          act0, be, slot, rslot, aliveAge, stall, exitOK,
          smallDl, t0, wendAt, ovh, ovhF, badAuth, reen, everEnd, rej, noform, transEnd, pure129, lateForged, gBad,
          displaced, recForged, recNoSelf, recNoD2, recOpen, regress, staleW, execDead, resur, fSmall, minLeft, xOther,
          blkA, blkR, blkK, xblk, vleft, vt, lva, devT0, repl
niu    == <<now, w, grad, gBoot, head, prev, mh, fh, wit, exited, nb, lb, ek, l129, c129>>
exitv  == <<aliveAge, stall, exitOK>>
authg  == <<smallDl, ovh, ovhF, badAuth, reen, lateForged, gBad>>
recg   == <<displaced, recForged, recNoSelf, recNoD2, recOpen, regress, staleW, execDead, resur, minLeft, xOther>>
blk    == <<blkA, blkR, blkK, xblk>>
vetov  == <<vleft, vt, lva>>
vars == <<niu, exitv, authg, recg, blk, vetov, act0, be, slot, rslot, t0, wendAt, everEnd, rej, noform, transEnd,
          pure129, fSmall, devT0, repl>>
M(x)   == x \in Mode
M10(x) == x \in V10
GH  == V10 # {} \/ M("trk")      \* history ghosts of round 8 (off in the v9 regression)
SP  == M10("sp")
ORD == M10("ord")
Min(x, y) == IF x < y THEN x ELSE y
Rec(k, n, b, s, f) == [k |-> k, n |-> n, boot |-> b, snap |-> s, f |-> f]
NoRec  == Rec(0, 0, 0, 0, 0)
NoSlot == [kind |-> "none", ready |-> 0, rec |-> NoRec, self |-> FALSE, d2 |-> FALSE, a0 |-> NoRec, agc |-> FALSE, dd |-> FALSE]

AgedAt(t)    == t - act0.snap > MAXAGE \/ (M("v8wc") /\ act0.n < 129 /\ t >= SunE)
AuthOf(r, bee, t) == IF M("v8wc") THEN TRUE ELSE r.n = 129 \/ (r.boot = 1 /\ ~bee /\ t < SunE)
HasAuthAt(t) == AuthOf(act0, be, t)
Aged    == AgedAt(now)
HasAuth == HasAuthAt(now)
Compl(r, t) == IF M("v8wc") THEN (IF ~be /\ r.boot = 1 /\ t < SunE THEN 7 <= r.n /\ r.n <= 128 ELSE r.n = 129)
               ELSE 7 <= r.n /\ r.n <= 129
Frozen(ex) == M("rule4") /\ ex
Latest(h, p, t) == IF h.k = 0 \/ h.snap + TP <= t THEN h ELSE p
OCAP == 27
AdvCtl == act0.f # 0 \/ (SmallCap /\ act0.n < 129) \/ (Cap129 /\ act0.n = 129)
RealEnd == grad \/ now >= SunH

Init == /\ now = 0 /\ w \in {x \in NVals : 7 <= x /\ x <= 128} /\ grad = FALSE /\ gBoot = 1
        /\ head = Rec(0, w, 1, 0, 0) /\ prev = head /\ mh = head /\ fh = head /\ wit = TRUE /\ exited = FALSE
        /\ nb \in {e \in ELEN : TRUE} /\ lb = 0 /\ ek = 0 /\ l129 = NoRec /\ c129 = {}
        /\ act0 = head /\ be = FALSE /\ slot = NoSlot /\ rslot = NoSlot
        /\ aliveAge = 0 /\ stall = 0 /\ exitOK = FALSE
        /\ smallDl = -1 /\ t0 = -1 /\ wendAt = (IF SunH <= 0 THEN 0 ELSE -1) /\ ovh = 0 /\ ovhF = 0
        /\ badAuth = FALSE /\ reen = FALSE /\ everEnd = FALSE /\ rej = FALSE /\ noform = FALSE /\ transEnd = FALSE
        /\ pure129 = FALSE /\ lateForged = FALSE /\ gBad = FALSE /\ displaced = FALSE /\ recForged = FALSE
        /\ recNoSelf = FALSE /\ recNoD2 = FALSE /\ recOpen = FALSE /\ regress = FALSE /\ staleW = FALSE
        /\ execDead = FALSE /\ resur = FALSE /\ fSmall = FALSE /\ minLeft = 99 /\ xOther = FALSE
        /\ blkA = FALSE /\ blkR = FALSE /\ blkK = FALSE /\ xblk = FALSE /\ vleft = VK /\ vt = -1 /\ lva = -1 /\ devT0 = -1 /\ repl = -1

\* ---------------- CRV: writing a record ----------------
Accept(r) == /\ act0' = r
             /\ be' = (be \/ (r.boot = 0 /\ ~M("nolatch")))
             /\ everEnd' = (everEnd \/ r.boot = 0)
             /\ transEnd' = (transEnd \/ (r.f = 0 /\ r.boot = 0 /\ ~(wendAt # -1 /\ wendAt <= r.snap)))
             /\ t0' = IF r.n = 129 /\ r.f = 0 THEN -1 ELSE t0
             /\ devT0' = IF ~M10("pii") THEN devT0 ELSE IF r.f = 1 THEN (IF devT0 = -1 THEN now ELSE devT0) ELSE -1
\* a pending P-iii after act[0] := r (authGen += 1 on every 129 record written; ghost dd for the "dead_now" mutation)
MarkR(r) == IF rslot.kind # "rec" THEN rslot
            ELSE [rslot EXCEPT !.agc = (@ \/ (M10("dead") /\ r.n = 129)),
                               !.dd  = (@ \/ (M("dead_now") /\ AuthOf(r, be \/ (r.boot = 0 /\ ~M("nolatch")), now) /\ now - r.snap <= MAXAGE))]
NeedProof(new) == /\ ~M("v8wc") /\ ~M("noproof") /\ new.n = 129
                  /\ ~HasAuth
RotOK(r) == /\ r.k > act0.k /\ r.snap >= act0.snap + (r.k - act0.k) * EPOCH /\ Compl(r, now)
            /\ IF SP THEN (act0.n < 129 => (IF r.n < 129 THEN fh.snap >= r.snap ELSE mh.snap >= r.snap))
               ELSE (NeedProof(r) => mh = r)
RotTargets == IF SP THEN {head, prev, l129} ELSE {head}
RotateHonestEn == ~Aged /\ \E r \in RotTargets : RotOK(r)
RotateHonest == /\ ~Aged
                /\ \E r \in RotTargets : /\ RotOK(r) /\ Accept(r) /\ rslot' = MarkR(r)
                                         /\ fSmall' = (fSmall \/ (GH /\ act0.n < 129 /\ r.f # 0))
                /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg /\ UNCHANGED vetov
                /\ UNCHANGED <<slot, wendAt, rej, noform, pure129, repl>>
\* a forged record: the largest epoch number the time constraint allows (keeps the forged chain young); snapshot aligned,
\* or (with "ord", where the snapshot is what the order test reads) the latest one the contract accepts (= now)
RotateForged == /\ AdvCtl /\ ~Aged /\ (SP => act0.n = 129)
                /\ LET j == (now - act0.snap) \div EPOCH IN
                   /\ j >= 1
                   /\ \E n2 \in FN, sn \in (IF ORD THEN {act0.snap + j * EPOCH, now} ELSE {act0.snap + j * EPOCH}) :
                        LET r == Rec(act0.k + j, n2, 1, sn, 1) IN
                        /\ (~SP => ~NeedProof(r)) /\ Compl(r, now)
                        /\ pure129' = (pure129 \/ (~HasAuth /\ n2 = 129 /\ ~M("v8wc")))
                        /\ Accept(r) /\ rslot' = MarkR(r)
                        /\ fSmall' = (fSmall \/ (GH /\ act0.n < 129))
                /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg /\ UNCHANGED vetov
                /\ UNCHANGED <<slot, wendAt, rej, noform, repl>>

\* ---------------- CRV: authority ----------------
Will(dl) == AdvCtl \/ act0.n = 129 \/ (dl < SunE /\ (Coop => ~RealEnd))
AuthGhosts ==
  /\ badAuth' = (badAuth \/ ~(act0.n = 129 \/ (act0.boot = 1 /\ ~everEnd /\ now < SunE)))
  /\ reen' = (reen \/ (act0.n < 129 /\ everEnd))
  /\ lateForged' = (lateForged \/ (act0.f # 0 /\ now >= SunE))
  \* I-48 (g): a small epoch signing after the real end of the window has a snapshot before the end and is <= 26 d old
  /\ gBad' = (gBad \/ (GH /\ act0.n < 129 /\ wendAt # -1 /\ ~(act0.snap < wendAt /\ now - act0.snap <= MAXAGE)))
  /\ ovh'  = IF act0.n < 129 /\ act0.f = 0 /\ wendAt # -1 /\ Min(now - wendAt, OCAP) > ovh THEN Min(now - wendAt, OCAP) ELSE ovh
  /\ ovhF' = IF act0.f # 0 /\ wendAt # -1 /\ Min(now - wendAt, OCAP) > ovhF THEN Min(now - wendAt, OCAP) ELSE ovhF
Approve == /\ ~Aged /\ HasAuth
           /\ \E dl \in {now, now + AW} :
                /\ Will(dl) /\ ((act0.n < 129 /\ ~M("nodl") /\ ~M("v8wc")) => dl < SunE)
                /\ smallDl' = IF act0.n < 129 /\ dl >= SunE THEN SunE ELSE smallDl
           /\ AuthGhosts
           /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED recg /\ UNCHANGED vetov
           /\ UNCHANGED <<act0, be, slot, rslot, t0, wendAt, everEnd, rej, noform, transEnd, pure129, fSmall, devT0, repl>>
SignAlive == /\ WithExit /\ ~Aged /\ HasAuth /\ Will(now) /\ aliveAge > 0 /\ (AdvCtl \/ stall <= ALIVE2)
             /\ aliveAge' = 0 /\ exitOK' = FALSE /\ AuthGhosts
             /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED recg /\ UNCHANGED vetov
             /\ UNCHANGED <<act0, be, slot, rslot, stall, smallDl, t0, wendAt, everEnd, rej, noform, transEnd, pure129, fSmall, devT0, repl>>

\* ---------------- CRV: chain operations (ONE cell per chain: slot = P-i / P-ii, rslot = P-iii) ----------------
Expired(s) == s.kind # "none" /\ now > s.ready + PEXP
PiDead   == slot.kind = "aged" /\ ~Aged
PiiDead  == slot.kind = "dev" /\ slot.a0 # act0
PiiiDead == rslot.kind = "rec" /\ (IF M("dead_now") THEN HasAuth /\ ~Aged ELSE rslot.agc)
AnyDead  == M10("dead") /\ (PiDead \/ PiiDead \/ PiiiDead \/ Expired(slot) \/ Expired(rslot))
CellFreeFor(kind) == \/ (slot.kind = "none" /\ rslot.kind = "none")
                     \/ AnyDead
                     \/ (M10("disp") /\ kind \in {"dev", "rec"} /\ slot.kind = "aged")
                     \/ (M("pi_disp") /\ kind = "aged" /\ (slot.kind = "dev" \/ rslot.kind = "rec"))
VReset == vt' = -1 /\ lva' = -1 /\ UNCHANGED vleft
\* P-i: permissionless proposal once the chain is aged; executes with the matured head record
ProposeAged == /\ Aged /\ CellFreeFor("aged")
               /\ slot' = [NoSlot EXCEPT !.kind = "aged", !.ready = now + TLOCK] /\ rslot' = NoSlot /\ VReset
               /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
               /\ UNCHANGED <<act0, be, t0, wendAt, everEnd, rej, noform, transEnd, pure129, fSmall, devT0, repl>>
ExecAgedEn == /\ slot.kind = "aged" /\ now >= slot.ready /\ now <= slot.ready + PEXP
              /\ (IF ORD THEN mh # act0 /\ mh.snap > act0.snap /\ Aged ELSE mh.k >= act0.k /\ mh # act0)
              /\ now - mh.snap <= MAXAGE /\ Compl(mh, now)
ExecAged == /\ ExecAgedEn /\ Accept(mh) /\ slot' = NoSlot
            /\ regress' = (regress \/ (GH /\ mh.snap <= act0.snap))
            /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED vetov
            /\ UNCHANGED <<displaced, recForged, recNoSelf, recNoD2, recOpen, staleW, execDead, resur, minLeft, xOther>>
            /\ UNCHANGED <<rslot, wendAt, rej, noform, pure129, fSmall, repl>>
CancelAged == /\ slot.kind = "aged" /\ now > slot.ready + PEXP /\ slot' = NoSlot
              /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg /\ UNCHANGED vetov
              /\ UNCHANGED <<act0, be, rslot, t0, wendAt, everEnd, rej, noform, transEnd, pure129, fSmall, devT0, repl>>
\* v10: anybody clears a dead proposal (cancelChainOp with chainOpDead)
CancelDead == /\ M10("dead") /\ (PiDead \/ PiiDead \/ PiiiDead)
              /\ slot' = NoSlot /\ rslot' = NoSlot /\ VReset
              /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
              /\ UNCHANGED <<act0, be, t0, wendAt, everEnd, rej, noform, transEnd, pure129, fSmall, devT0, repl>>
\* P-ii (deviation): act[0] is not the committed record of its number; the other domain (same-shard D2) co-signs
\* 4.5.4 literal: currentReg.crvRecord(c, act[0].k) (MATURED state) returns a committed record # act[0]: the matured state
\* must already contain a record of number act[0].k
DevProvable == act0.f = 1 /\ mh.k >= act0.k
\* (the honest submitter does not write over its own pending P-ii: it re-proposes only after the cell was cleared / expired)
ProposeDevEn == M10("pii") /\ DevProvable /\ D2On /\ CellFreeFor("dev") /\ (slot.kind # "dev" \/ Expired(slot))
ProposeDev == /\ ProposeDevEn
              /\ slot' = [NoSlot EXCEPT !.kind = "dev", !.ready = now + TLOCK, !.a0 = act0] /\ rslot' = NoSlot /\ VReset
              /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
              /\ UNCHANGED <<act0, be, t0, wendAt, everEnd, rej, noform, transEnd, pure129, fSmall, devT0, repl>>
ExecDevEn == /\ slot.kind = "dev" /\ now >= slot.ready /\ now <= slot.ready + PEXP
             /\ (IF ORD THEN mh # act0 ELSE mh.k >= act0.k /\ mh # act0)
             /\ now - mh.snap <= MAXAGE /\ Compl(mh, now)
             /\ (M10("pii_xhash") => slot.a0 = act0)
ExecDev == /\ ExecDevEn /\ Accept(mh) /\ slot' = NoSlot
           /\ execDead' = (execDead \/ (M10("dead") /\ PiiDead))
           /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED vetov
           /\ UNCHANGED <<displaced, recForged, recNoSelf, recNoD2, recOpen, regress, staleW, resur, minLeft, xOther>>
           /\ UNCHANGED <<rslot, wendAt, rej, noform, pure129, fSmall, repl>>
\* P-iii
RecPre == M("rec_displace") \/ ~HasAuth \/ Aged
RSrc   == IF M("rec_matured") THEN mh ELSE fh
KOK(r) == IF ORD THEN r # act0 /\ r.snap > act0.snap ELSE r.k > act0.k
D2WOK  == M10("d2w") => D2Closed
\* everything a honest proposal needs except a free cell and the order test
PropCore == /\ RecPre /\ D2WOK /\ RSrc.n = 129 /\ RSrc.f = 0 /\ RSrc.snap + TP <= now /\ now - RSrc.snap <= RPROP /\ SelfOn /\ D2On
ProposeRecEn == /\ RecPre /\ D2WOK /\ CellFreeFor("rec") /\ RSrc.n = 129 /\ RSrc.f = 0 /\ KOK(RSrc)
                /\ RSrc.snap + TP <= now /\ now - RSrc.snap <= RPROP
                /\ (SelfOn \/ M("rec_noself")) /\ (D2On \/ M("rec_nod2"))
                /\ ~(rslot.kind = "rec" /\ rslot.rec = RSrc /\ ~Expired(rslot) /\ ~PiiiDead)
PutRec(r, sf, dd2) ==
              /\ rslot' = [NoSlot EXCEPT !.kind = "rec", !.ready = now + TLOCK, !.rec = r, !.self = sf, !.d2 = dd2]
              /\ slot' = NoSlot /\ VReset
              /\ recOpen' = (recOpen \/ ~D2Closed)
              /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg
              /\ UNCHANGED <<displaced, recForged, recNoSelf, recNoD2, regress, staleW, execDead, resur, minLeft, xOther>>
              /\ UNCHANGED <<act0, be, t0, wendAt, everEnd, rej, noform, transEnd, pure129, fSmall, devT0, repl>>
ProposeRec == ProposeRecEn /\ PutRec(RSrc, SelfOn, D2On)
\* a forged "final" record (registry bug); its self-proof is the forger's own keys; the D2 co-sign needs a captured D2
ProposeRecForged == /\ RegBug /\ RecPre /\ D2WOK /\ CellFreeFor("rec") /\ (D2Cap \/ M("rec_nod2"))
                    /\ PutRec(Rec(act0.k + 1, 129, 0, now, 1), TRUE, D2Cap)
\* a forged roster that is committed and final (RForge): the forger's keys sign the self-proof; D2 approves it if captured,
\* or - RForge = "any" - because for a honest D2 member it IS the committed head record (CRV-NODE-13)
ProposeRecCF == /\ fh.f = 2 /\ fh.n = 129 /\ RecPre /\ D2WOK /\ CellFreeFor("rec") /\ KOK(fh)
                /\ fh.snap + TP <= now /\ now - fh.snap <= RPROP /\ (D2Cap \/ RForge = "any")
                /\ ~(rslot.kind = "rec" /\ rslot.rec = fh)
                /\ PutRec(fh, TRUE, TRUE)
VetoOK == vt = -1 /\ (lva = -1 \/ now >= lva + 3)
\* the record written at execution
\* candidates: every committed 129 record of age <= REXEC (c129) and the proposal record
XCands == IF M10("xsel") THEN c129 \cup {rslot.rec} ELSE {rslot.rec}
NewestFinal129 == LET F == {r \in c129 : fh.snap >= r.snap /\ r.snap + TP <= now} IN
                  IF F = {} THEN NoRec ELSE CHOOSE r \in F : \A q \in F : q.snap <= r.snap
XOK(r) == /\ r.n = 129 /\ now - r.snap <= REXEC
          /\ (M10("xsel") => /\ r.snap >= rslot.rec.snap /\ r.snap > act0.snap
                             /\ (r = rslot.rec \/ (fh.snap >= r.snap /\ r.snap + TP <= now))
                             /\ (r.f # 0 \/ r = rslot.rec \/ (SelfOn /\ (XSelf = "any" \/ r = NewestFinal129))))
          /\ (M10("xnew") => r.snap > act0.snap)
ExecRecPre == /\ rslot.kind = "rec" /\ now >= rslot.ready /\ now <= rslot.ready + PEXP /\ RecPre /\ D2WOK /\ VetoOK
              /\ ((M10("dead") /\ ~M("dead_now")) => ~rslot.agc)
ExecRecEn == ExecRecPre /\ \E r \in XCands : XOK(r)
ExecRecHon == ExecRecPre /\ \E r \in XCands : XOK(r) /\ r.f = 0
ExecRec == /\ ExecRecPre
           /\ \E r \in XCands :
                /\ XOK(r) /\ Accept(r)
                /\ recForged' = (recForged \/ r.f # 0)
                /\ regress' = (regress \/ (GH /\ r.snap <= act0.snap))
                /\ staleW' = (staleW \/ now - r.snap > REXEC \/ r.snap < rslot.rec.snap)
                /\ minLeft' = (IF M10("xsel") THEN Min(minLeft, MAXAGE - (now - r.snap)) ELSE minLeft)
                /\ xOther' = (xOther \/ (M10("xsel") /\ r # rslot.rec))
           /\ rslot' = NoSlot /\ VReset
           /\ displaced' = (displaced \/ (HasAuth /\ ~Aged))
           /\ recNoSelf' = (recNoSelf \/ ~rslot.self) /\ recNoD2' = (recNoD2 \/ ~rslot.d2)
           /\ recOpen' = (recOpen \/ ~D2Closed)
           /\ execDead' = (execDead \/ rslot.dd) /\ resur' = (resur \/ rslot.agc)
           /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg
           /\ UNCHANGED <<slot, wendAt, rej, noform, pure129, fSmall, repl>>
CancelRec == /\ rslot.kind = "rec" /\ now > rslot.ready + PEXP /\ rslot' = NoSlot /\ VReset
             /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
             /\ UNCHANGED <<act0, be, slot, t0, wendAt, everEnd, rej, noform, transEnd, pure129, fSmall, devT0, repl>>
\* another shard's D1 chain (adversary) vetoes the pending P-iii; the veto is voided VLAT days later (honest majority of
\* that epoch), execution waits 72 h after the void
VetoRec == /\ rslot.kind = "rec" /\ vleft > 0 /\ vt = -1
           /\ vt' = now /\ vleft' = vleft - 1 /\ UNCHANGED lva
           /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
           /\ UNCHANGED <<act0, be, slot, rslot, t0, wendAt, everEnd, rej, noform, transEnd, pure129, fSmall, devT0, repl>>
VoidDue == vt # -1 /\ now >= vt + VLAT
VoidVeto == /\ VoidDue /\ vt' = -1 /\ lva' = now /\ UNCHANGED vleft
            /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
            /\ UNCHANGED <<act0, be, slot, rslot, t0, wendAt, everEnd, rej, noform, transEnd, pure129, fSmall, devT0, repl>>
\* B #20: after the Vault has exited, replacing the hot vault = one authorized action (D1 with authority + D2) + 21 d
ReplEn == WithRepl /\ exited /\ repl = -1 /\ HasAuth /\ ~Aged /\ act0.f = 0 /\ D2On /\ ~Frozen(exited)
ProposeRepl == /\ ReplEn /\ repl' = now + TLOCK
               /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg /\ UNCHANGED vetov
               /\ UNCHANGED <<act0, be, slot, rslot, t0, wendAt, everEnd, rej, noform, transEnd, pure129, fSmall, devT0>>

\* ---------------- time ----------------
Urgent == \/ (ProposeRecEn /\ SelfOn /\ D2On)
          \/ (IF V10 = {} THEN ExecRecEn /\ rslot.rec.f = 0 ELSE ExecRecHon)
          \/ ExecAgedEn
          \/ (Coop /\ ~AdvCtl /\ RotateHonestEn)
          \/ ProposeDevEn \/ (M10("pii") /\ ExecDevEn /\ D2On)
          \/ VoidDue
          \/ ReplEn
Tick ==
  /\ now < TMAX /\ ~Urgent /\ now' = now + 1
  /\ LET t  == now + 1
         bd == t = nb
         k  == ek + 1
     IN \E w2 \in (IF bd THEN NVals ELSE {w}), g2 \in (IF GradMay /\ ~grad /\ (bd \/ t = lb + 1) THEN BOOLEAN ELSE {grad}),
           wt2 \in (IF WitBreak /\ wit THEN BOOLEAN ELSE {wit}), ex2 \in (IF ExitMay /\ ~exited THEN BOOLEAN ELSE {exited}),
           e2 \in (IF bd THEN ELEN ELSE {0}),
           fg \in (IF bd /\ SmallCap /\ w < 129 /\ (RForge = "any" \/ (RForge = "d2cap" /\ D2Cap)) THEN {0, 2} ELSE {0}) :
        LET gb2    == IF ~bd THEN gBoot ELSE IF gBoot = 1 /\ w2 < 129 /\ t < SunH THEN 1 ELSE 0
            b2     == IF M("v8wc") THEN gb2 ELSE IF ~g2 /\ t < SunH THEN 1 ELSE 0
            formed == bd /\ (fg = 2 \/ (IF M("v8wc") THEN (gb2 = 1 /\ 7 <= w2 /\ w2 <= 128) \/ w2 = 129 ELSE 7 <= w2 /\ w2 <= 129))
            h2     == IF formed THEN Rec(k, (IF fg = 2 THEN 129 ELSE w2), b2, t, fg) ELSE head
            p2     == IF formed THEN head ELSE prev
            lt     == Latest(h2, p2, t)
            forced == M("fix99") /\ (g2 \/ t >= SunH) /\ w2 < 129
            is129  == formed /\ fg = 0 /\ w2 = 129
        IN /\ w' = w2 /\ grad' = g2 /\ gBoot' = gb2 /\ head' = h2 /\ prev' = p2 /\ wit' = wt2 /\ exited' = ex2
           /\ nb' = (IF bd THEN t + e2 ELSE nb) /\ lb' = (IF bd THEN t ELSE lb) /\ ek' = (IF bd THEN k ELSE ek)
           /\ l129' = (IF V10 # {} /\ formed /\ h2.n = 129 THEN h2 ELSE l129)
           /\ c129' = (IF ~M10("xsel") THEN c129 ELSE {r \in c129 \cup (IF formed /\ h2.n = 129 THEN {h2} ELSE {}) : t - r.snap <= REXEC})
           /\ mh' = IF wt2 /\ ~Frozen(ex2) THEN lt ELSE mh
           /\ fh' = IF ~Frozen(ex2) /\ D2On THEN lt ELSE fh
           /\ aliveAge' = IF WithExit THEN Min(aliveAge + 1, EXITD + 1) ELSE 0
           /\ \E st \in (IF ~WithExit THEN {0} ELSE IF forced \/ (OtherStall /\ stall > 0) THEN {stall + 1}
                         ELSE IF OtherStall THEN {0, 1} ELSE {0}) :
                /\ stall' = Min(st, ALIVE2 + EXITD + 1)
                /\ exitOK' = (WithExit /\ Min(st, ALIVE2 + EXITD + 1) >= EXITD /\ Min(aliveAge + 1, EXITD + 1) >= EXITD)
           /\ rej' = (rej \/ (formed /\ ~Compl(h2, t)))
           /\ noform' = (noform \/ (bd /\ 7 <= w2 /\ w2 <= 129 /\ ~formed))
           /\ wendAt' = IF wendAt = -1 /\ (g2 \/ t >= SunH) THEN t ELSE wendAt
           /\ t0' = IF act0.n = 129 /\ act0.f = 0 /\ ~AgedAt(t) THEN -1
                    ELSE IF T0Stay /\ bd /\ ~is129 THEN -1
                    ELSE IF t0 = -1 /\ is129 /\ (~HasAuthAt(t) \/ AgedAt(t)) THEN t ELSE t0
  /\ blkA' = (blkA \/ (V10 = {} /\ PropCore /\ KOK(RSrc) /\ slot.kind = "aged"))
  /\ blkR' = (blkR \/ (V10 = {} /\ PropCore /\ KOK(RSrc) /\ rslot.kind = "rec" /\ rslot.rec # RSrc))
  /\ blkK' = (blkK \/ (PropCore /\ ~KOK(RSrc) /\ (ORD => RSrc.snap > act0.snap)))
  \* a ripe P-i / P-ii that cannot execute although the registry offers a fresh matured committed record other than act[0]
  \* (i.e. only the order test is in the way)
  /\ xblk' = (xblk \/ (GH /\ slot.kind \in {"aged", "dev"} /\ now >= slot.ready /\ now <= slot.ready + PEXP
                         /\ mh.f = 0 /\ mh # act0 /\ now - mh.snap <= MAXAGE /\ Compl(mh, now)
                         /\ (slot.kind = "aged" => Aged) /\ (slot.kind = "dev" => (M10("pii_xhash") => slot.a0 = act0))
                         /\ ~ExecAgedEn /\ ~ExecDevEn))
  /\ repl' = (IF repl >= 0 /\ now + 1 >= repl THEN -2 ELSE repl)
  /\ UNCHANGED authg /\ UNCHANGED recg /\ UNCHANGED vetov
  /\ UNCHANGED <<act0, be, slot, rslot, everEnd, transEnd, pure129, fSmall, devT0>>

Next == Tick \/ RotateHonest \/ RotateForged \/ Approve \/ SignAlive \/ ProposeAged \/ ExecAged \/ CancelAged
        \/ ProposeRec \/ ProposeRecForged \/ ProposeRecCF \/ ExecRec \/ CancelRec \/ CancelDead
        \/ ProposeDev \/ ExecDev \/ VetoRec \/ VoidVeto \/ ProposeRepl
Spec == Init /\ [][Next]_vars

OvhC == IF act0.n < 129 /\ act0.f = 0 /\ wendAt # -1 /\ HasAuth /\ ~Aged THEN now - wendAt ELSE 0
TrackOvh == /\ (IF OvhC > TLCGet(1) THEN TLCSet(1, OvhC) /\ PrintT(<<"NEWOVHC", OvhC>>) ELSE TRUE)
            /\ (IF ovh > TLCGet(2) THEN TLCSet(2, ovh) /\ PrintT(<<"NEWOVH", ovh>>) ELSE TRUE)
            /\ (IF ovhF > TLCGet(3) THEN TLCSet(3, ovhF) /\ PrintT(<<"NEWOVHF", ovhF>>) ELSE TRUE)
\* largest observed (now - t0): the recovery time actually needed
TrackRec == IF t0 >= 0 /\ now - t0 > TLCGet(4) THEN TLCSet(4, now - t0) /\ PrintT(<<"NEWREC", now - t0>>) ELSE TRUE
TypeOK == be \in BOOLEAN /\ grad \in BOOLEAN /\ slot.kind \in {"none", "aged", "dev"} /\ rslot.kind \in {"none", "rec"} /\ t0 \in -1..TMAX
          /\ ~(slot.kind # "none" /\ rslot.kind # "none")
InvAuthBound == ~badAuth /\ smallDl < SunE
BootLatch == [][be => be']_vars
InvNoReEnable == ~reen
InvChainAlive == ~rej /\ ~noform
InvNoTransientEnd == ~transEnd
InvNoPostEndSmallTo129 == ~pure129
InvAuthHardCap == ~lateForged
\* I-48 (f)/(h): no small epoch ever writes a record that NiuMeta did not commit; a small act[0] is a committed record
InvNoForgedBySmall == ~fSmall
InvNoForgedRecord == act0.n < 129 => act0.f = 0
\* I-48 (g)
InvGradHardAuth == ~gBad /\ ovhF = 0 /\ ovh <= MAXAGE
InvRecoverReach == t0 >= 0 => now <= t0 + REXEC
InvRecoverReachP == (t0 >= 0 /\ ~blkA /\ ~blkR /\ ~blkK) => now <= t0 + REXEC
InvRecoverReachNoK == (t0 >= 0 /\ ~blkK) => now <= t0 + REXEC
InvRecoverReachNoA == (t0 >= 0 /\ ~blkA /\ ~blkK) => now <= t0 + REXEC
InvRecoverReachNoCell == (t0 >= 0 /\ ~blkA /\ ~blkR) => now <= t0 + REXEC
InvRecoverFast  == t0 >= 0 => now <= t0 + 3
\* C.1 #10: k voided vetoes only postpone (72 h + void latency each)
InvRecoverReachVeto == t0 >= 0 => now <= t0 + REXEC + (VK - vleft) * (3 + VLAT)
InvWriteFresh == ~staleW
\* joint review v10 R10-M1 (measurement): remaining epoch age (MAXAGE - age) of the record written by a P-iii execution
TrackLeft == IF minLeft < 99 /\ MAXAGE - minLeft > TLCGet(5) THEN TLCSet(5, MAXAGE - minLeft) /\ PrintT(<<"NEWXAGE", MAXAGE - minLeft>>) ELSE TRUE
InvRecoverTwoDomain == ~recNoSelf /\ ~recNoD2 /\ (recForged => (D2Cap /\ (RegBug \/ RForge # "none")))
InvRecoverNoDisplace == ~displaced
\* I-70
InvRecoverNoFoundation == ~recOpen
\* I-67
InvNoRegress == ~regress
\* a forged record never becomes act[0] without a captured D2 (observation for D2-12 / 12.4 #53)
InvForgedNeedsD2 == act0.f = 2 => D2Cap
\* the order test never keeps a honest P-iii proposal out although its record is newer than act[0], nor a ripe P-i / P-ii from executing
InvReanchorNotBlockedByK == ~blkK /\ ~xblk
\* note 21: a proposal whose dead test was true never executes; a P-iii never executes after authGen changed
InvDeadClearSafe == ~execDead
InvNoResurrect == ~resur
\* P-ii: a forged act[0] is replaced by a committed record within DEVB days (same-shard D2 honest, witness chain intact)
InvDevReach == devT0 >= 0 => now <= devT0 + DEVB
InvNoForcedExitByEnd == ~exitOK /\ stall = 0
InvNoFreeze == (WithExit /\ stall >= ALIVE2 + EXITD) => exitOK
=============================================================================

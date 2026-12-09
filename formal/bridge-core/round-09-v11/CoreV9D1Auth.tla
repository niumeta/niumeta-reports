---------------------------- MODULE CoreV9D1Auth ----------------------------
(***************************************************************************)
(* ROUND 7.  ES-D11-CORE v9 4.5.2 / 4.5.3 (hasAuth, bootEnded, rotate with *)
(* proof, approve deadline), 4.5.4 (P-i aged re-anchor, P-iii recovery     *)
(* re-anchor), notes 15 / 18, I-48 / I-64, appendix C.1 #3 #4 #5 #9.       *)
(* ONE D1 chain of one shard + its same-shard D2 (abstract), day steps.    *)
(* NiuMeta side: Working size w at every epoch boundary (every EPOCH days, *)
(*   any value of NVals), a record is committed iff 7 <= w <= 129 (v9),    *)
(*   d1Boot(k) = ~boot_graduated /\ H_k < bootstrap_expiry_height (SunH);  *)
(*   graduation latches (when GradMay) at an epoch boundary or the day     *)
(*   after it (reduction: only the position relative to the boundary       *)
(*   matters; "the day after" is the worst case for the overhang).         *)
(* Registry: mh = head record of the latest MATURED state (needs the       *)
(*   witness-set chain: wit), fh = head record of the latest FINAL state   *)
(*   (guest + D2 checkpoint co-sign + T_PEND = TP days; no witness).       *)
(* CRV side: act[0] (a record; f = forged, i.e. not a committed record and *)
(*   its keys are the adversary's), bootEnded (be), one pending chain-op   *)
(*   slot (the text: chainOp[c] is ONE cell per target chain), approve /   *)
(*   signAlive / rotate / P-i / P-iii.                                     *)
(* Adversary: controls every forged record; with SmallCap also every real  *)
(*   small epoch (n < 129) up to its action threshold; proposes P-i at     *)
(*   will (permissionless); with RegBug the registry's FINAL read returns  *)
(*   a forged record; with D2Cap the same-shard D2 co-signs for it.        *)
(* Honest parties: "urgent" steps (time does not pass while one is         *)
(*   enabled): CRV-NODE-13 (propose / execute recovery), execution of a    *)
(*   ripe aged re-anchor, and - with Coop - CRV-NODE-10 / 12 (a honest     *)
(*   small epoch rotates as soon as the contract lets it).                 *)
(* Mode = set of mutations:                                                *)
(*   "nolatch" no bootEnded        "nodl" no deadline < BOOT_SUNSET_ETH    *)
(*   "noproof" no proof for the rotation small-without-auth -> 129         *)
(*   "v8wc"    the v8 rules (windowClosed, d1Boot recursion with n < 129)  *)
(*   "fix99"   D2-3 literal: outside the window D1 finality needs 99 / 129 *)
(*   "rec_nod2" "rec_noself" "rec_displace" "rec_matured"  P-iii controls  *)
(*   "rule4"   v8 registry rule 4: no advance after the Vault has exited   *)
(***************************************************************************)
EXTENDS Integers, TLC
CONSTANTS EPOCH, MAXAGE, TLOCK, PEXP, TP, RPROP, REXEC, AW, SunH, SunE, TMAX, NVals, FN, Mode,
          GradMay, SmallCap, Coop, D2On, SelfOn, D2Cap, RegBug, WitBreak, ExitMay, WithExit, EXITD, ALIVE2, OtherStall
VARIABLES now, w, grad, gBoot, head, prev, mh, fh, wit, exited, act0, be, slot, rslot, aliveAge, stall, exitOK,
          smallDl, t0, wendAt, ovh, ovhF, badAuth, reen, everEnd, rej, noform, transEnd, pure129, lateForged,
          displaced, recForged, recNoSelf, recNoD2, blkA, blkR, blkK
vars == <<now, w, grad, gBoot, head, prev, mh, fh, wit, exited, act0, be, slot, rslot, aliveAge, stall, exitOK,
          smallDl, t0, wendAt, ovh, ovhF, badAuth, reen, everEnd, rej, noform, transEnd, pure129, lateForged,
          displaced, recForged, recNoSelf, recNoD2, blkA, blkR, blkK>>
blk    == <<blkA, blkR, blkK>>
niu    == <<now, w, grad, gBoot, head, prev, mh, fh, wit, exited>>
exitv  == <<aliveAge, stall, exitOK>>
authg  == <<smallDl, ovh, ovhF, badAuth, reen, lateForged>>
recg   == <<displaced, recForged, recNoSelf, recNoD2>>
M(x) == x \in Mode
Min(x, y) == IF x < y THEN x ELSE y
Rec(k, n, b, s, f) == [k |-> k, n |-> n, boot |-> b, snap |-> s, f |-> f]
NoSlot == [kind |-> "none", ready |-> 0, rec |-> Rec(0, 0, 0, 0, FALSE), self |-> FALSE, d2 |-> FALSE]

AgedAt(t)    == t - act0.snap > MAXAGE \/ (M("v8wc") /\ act0.n < 129 /\ t >= SunE)
HasAuthAt(t) == IF M("v8wc") THEN TRUE ELSE act0.n = 129 \/ (act0.boot = 1 /\ ~be /\ t < SunE)
Aged    == AgedAt(now)
HasAuth == HasAuthAt(now)
Compl(r, t) == IF M("v8wc") THEN (IF ~be /\ r.boot = 1 /\ t < SunE THEN 7 <= r.n /\ r.n <= 128 ELSE r.n = 129)
               ELSE 7 <= r.n /\ r.n <= 129
Frozen(ex) == M("rule4") /\ ex
Latest(h, p, t) == IF h.k = 0 \/ h.snap + TP <= t THEN h ELSE p
OCAP == 27
AdvCtl == act0.f \/ (SmallCap /\ act0.n < 129)
RealEnd == grad \/ now >= SunH

Init == /\ now = 0 /\ w \in {x \in NVals : 7 <= x /\ x <= 128} /\ grad = FALSE /\ gBoot = 1
        /\ head = Rec(0, w, 1, 0, FALSE) /\ prev = head /\ mh = head /\ fh = head /\ wit = TRUE /\ exited = FALSE
        /\ act0 = head /\ be = FALSE /\ slot = NoSlot /\ rslot = NoSlot
        /\ aliveAge = 0 /\ stall = 0 /\ exitOK = FALSE
        /\ smallDl = -1 /\ t0 = -1 /\ wendAt = (IF SunH <= 0 THEN 0 ELSE -1) /\ ovh = 0 /\ ovhF = 0
        /\ badAuth = FALSE /\ reen = FALSE /\ everEnd = FALSE /\ rej = FALSE /\ noform = FALSE /\ transEnd = FALSE
        /\ pure129 = FALSE /\ lateForged = FALSE /\ displaced = FALSE /\ recForged = FALSE /\ recNoSelf = FALSE /\ recNoD2 = FALSE
        /\ blkA = FALSE /\ blkR = FALSE /\ blkK = FALSE

\* ---------------- CRV: writing a record ----------------
Accept(r) == /\ act0' = r
             /\ be' = (be \/ (r.boot = 0 /\ ~M("nolatch")))
             /\ everEnd' = (everEnd \/ r.boot = 0)
             /\ transEnd' = (transEnd \/ (~r.f /\ r.boot = 0 /\ ~(wendAt # -1 /\ wendAt <= r.snap)))
             /\ t0' = IF r.n = 129 /\ ~r.f THEN -1 ELSE t0
NeedProof(new) == /\ ~M("v8wc") /\ ~M("noproof") /\ new.n = 129
                  /\ ~HasAuth
RotateHonestEn == /\ ~Aged /\ head.k > act0.k /\ head.snap >= act0.snap + (head.k - act0.k) * EPOCH /\ Compl(head, now)
                  /\ (NeedProof(head) => mh = head)
RotateHonest == /\ RotateHonestEn /\ Accept(head)
                /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
                /\ UNCHANGED <<slot, rslot, wendAt, rej, noform, pure129>>
\* a forged record: the largest epoch number the time constraint allows, snapshot aligned (keeps the forged chain young)
RotateForged == /\ AdvCtl /\ ~Aged
                /\ LET j == (now - act0.snap) \div EPOCH IN
                   /\ j >= 1
                   /\ \E n2 \in FN :
                        LET r == Rec(act0.k + j, n2, 1, act0.snap + j * EPOCH, TRUE) IN
                        /\ ~NeedProof(r) /\ Compl(r, now)
                        /\ pure129' = (pure129 \/ (~HasAuth /\ n2 = 129 /\ ~M("v8wc")))
                        /\ Accept(r)
                /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
                /\ UNCHANGED <<slot, rslot, wendAt, rej, noform>>

\* ---------------- CRV: authority ----------------
\* who is willing to sign: the adversary where it controls act[0]; a real 129 epoch; a honest small epoch only with a
\* deadline before the sunset (CRV-NODE-11) and, with Coop, not after its own committed bootEnd (CRV-NODE-10)
Will(dl) == AdvCtl \/ act0.n = 129 \/ (dl < SunE /\ (Coop => ~RealEnd))
AuthGhosts ==
  /\ badAuth' = (badAuth \/ ~(act0.n = 129 \/ (act0.boot = 1 /\ ~everEnd /\ now < SunE)))
  /\ reen' = (reen \/ (act0.n < 129 /\ everEnd))
  /\ lateForged' = (lateForged \/ (act0.f /\ now >= SunE))
  \* (state-space reduction, 17:03) the two overhang ghosts saturate at OCAP; smallDl keeps only "some deadline >= SunE"
  /\ ovh'  = IF act0.n < 129 /\ ~act0.f /\ wendAt # -1 /\ Min(now - wendAt, OCAP) > ovh THEN Min(now - wendAt, OCAP) ELSE ovh
  /\ ovhF' = IF act0.f /\ wendAt # -1 /\ Min(now - wendAt, OCAP) > ovhF THEN Min(now - wendAt, OCAP) ELSE ovhF
Approve == /\ ~Aged /\ HasAuth
           /\ \E dl \in {now, now + AW} :
                /\ Will(dl) /\ ((act0.n < 129 /\ ~M("nodl") /\ ~M("v8wc")) => dl < SunE)
                /\ smallDl' = IF act0.n < 129 /\ dl >= SunE THEN SunE ELSE smallDl
           /\ AuthGhosts
           /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED recg
           /\ UNCHANGED <<act0, be, slot, rslot, t0, wendAt, everEnd, rej, noform, transEnd, pure129>>
SignAlive == /\ WithExit /\ ~Aged /\ HasAuth /\ Will(now) /\ aliveAge > 0 /\ (AdvCtl \/ stall <= ALIVE2)
             /\ aliveAge' = 0 /\ exitOK' = FALSE /\ AuthGhosts
             /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED recg
             /\ UNCHANGED <<act0, be, slot, rslot, stall, smallDl, t0, wendAt, everEnd, rej, noform, transEnd, pure129>>

\* ---------------- CRV: chain operations ----------------
\* chainOp[c] is ONE cell per target chain (4.5.2): slot (P-i) and rslot (P-iii) are never both occupied
FreeFor(kind) == slot.kind = "none" /\ rslot.kind = "none"
\* P-i: permissionless proposal once the chain is aged; executes with the matured head record
ProposeAged == /\ Aged /\ FreeFor("aged")
               /\ slot' = [NoSlot EXCEPT !.kind = "aged", !.ready = now + TLOCK]
               /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
               /\ UNCHANGED <<act0, be, rslot, t0, wendAt, everEnd, rej, noform, transEnd, pure129>>
ExecAgedEn == /\ slot.kind = "aged" /\ now >= slot.ready /\ now <= slot.ready + PEXP
              /\ mh.k >= act0.k /\ mh # act0 /\ now - mh.snap <= MAXAGE /\ Compl(mh, now)
ExecAged == /\ ExecAgedEn /\ Accept(mh) /\ slot' = NoSlot
            /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
            /\ UNCHANGED <<rslot, wendAt, rej, noform, pure129>>
CancelAged == /\ slot.kind = "aged" /\ now > slot.ready + PEXP /\ slot' = NoSlot
              /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
              /\ UNCHANGED <<act0, be, rslot, t0, wendAt, everEnd, rej, noform, transEnd, pure129>>
\* P-iii
RecPre == M("rec_displace") \/ ~HasAuth \/ Aged
RSrc   == IF M("rec_matured") THEN mh ELSE fh
KOK(r) == r.k > act0.k
\* everything a honest proposal needs except a free cell and the epoch-number comparison
PropCore == /\ RecPre /\ RSrc.n = 129 /\ ~RSrc.f /\ RSrc.snap + TP <= now /\ now - RSrc.snap <= RPROP /\ SelfOn /\ D2On
ProposeRecEn == /\ RecPre /\ FreeFor("rec") /\ RSrc.n = 129 /\ ~RSrc.f /\ KOK(RSrc)
                /\ RSrc.snap + TP <= now /\ now - RSrc.snap <= RPROP
                /\ (SelfOn \/ M("rec_noself")) /\ (D2On \/ M("rec_nod2"))
ProposeRec == /\ ProposeRecEn
              /\ rslot' = [kind |-> "rec", ready |-> now + TLOCK, rec |-> RSrc, self |-> SelfOn, d2 |-> D2On]
              /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
              /\ UNCHANGED <<act0, be, slot, t0, wendAt, everEnd, rej, noform, transEnd, pure129>>
\* a forged "final" record (registry bug); its self-proof is the forger's own keys; the D2 co-sign needs a captured D2
ProposeRecForged == /\ RegBug /\ RecPre /\ FreeFor("rec") /\ (D2Cap \/ M("rec_nod2"))
                    /\ rslot' = [kind |-> "rec", ready |-> now + TLOCK, rec |-> Rec(act0.k + 1, 129, 0, now, TRUE), self |-> TRUE, d2 |-> D2Cap]
                    /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
                    /\ UNCHANGED <<act0, be, slot, t0, wendAt, everEnd, rej, noform, transEnd, pure129>>
ExecRecEn == /\ rslot.kind = "rec" /\ now >= rslot.ready /\ now <= rslot.ready + PEXP
             /\ now - rslot.rec.snap <= REXEC /\ RecPre
ExecRec == /\ ExecRecEn /\ Accept(rslot.rec) /\ rslot' = NoSlot
           /\ displaced' = (displaced \/ (HasAuth /\ ~Aged))
           /\ recForged' = (recForged \/ rslot.rec.f) /\ recNoSelf' = (recNoSelf \/ ~rslot.self) /\ recNoD2' = (recNoD2 \/ ~rslot.d2)
           /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg
           /\ UNCHANGED <<slot, wendAt, rej, noform, pure129>>
CancelRec == /\ rslot.kind = "rec" /\ now > rslot.ready + PEXP /\ rslot' = NoSlot
             /\ UNCHANGED niu /\ UNCHANGED blk /\ UNCHANGED exitv /\ UNCHANGED authg /\ UNCHANGED recg
             /\ UNCHANGED <<act0, be, slot, t0, wendAt, everEnd, rej, noform, transEnd, pure129>>

\* ---------------- time ----------------
Urgent == \/ (ProposeRecEn /\ SelfOn /\ D2On)
          \/ (ExecRecEn /\ ~rslot.rec.f)
          \/ ExecAgedEn
          \/ (Coop /\ ~AdvCtl /\ RotateHonestEn)
Tick ==
  /\ now < TMAX /\ ~Urgent /\ now' = now + 1
  /\ LET t  == now + 1
         bd == t % EPOCH = 0
         k  == t \div EPOCH
     IN \E w2 \in (IF bd THEN NVals ELSE {w}), g2 \in (IF GradMay /\ ~grad /\ t % EPOCH \in {0, 1} THEN BOOLEAN ELSE {grad}),
           wt2 \in (IF WitBreak /\ wit THEN BOOLEAN ELSE {wit}), ex2 \in (IF ExitMay /\ ~exited THEN BOOLEAN ELSE {exited}) :
        LET gb2    == IF ~bd THEN gBoot ELSE IF gBoot = 1 /\ w2 < 129 /\ t < SunH THEN 1 ELSE 0
            b2     == IF M("v8wc") THEN gb2 ELSE IF ~g2 /\ t < SunH THEN 1 ELSE 0
            formed == bd /\ (IF M("v8wc") THEN (gb2 = 1 /\ 7 <= w2 /\ w2 <= 128) \/ w2 = 129 ELSE 7 <= w2 /\ w2 <= 129)
            h2     == IF formed THEN Rec(k, w2, b2, t, FALSE) ELSE head
            p2     == IF formed THEN head ELSE prev
            lt     == Latest(h2, p2, t)
            forced == M("fix99") /\ (g2 \/ t >= SunH) /\ w2 < 129
        IN /\ w' = w2 /\ grad' = g2 /\ gBoot' = gb2 /\ head' = h2 /\ prev' = p2 /\ wit' = wt2 /\ exited' = ex2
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
           /\ t0' = IF act0.n = 129 /\ ~act0.f /\ ~AgedAt(t) THEN -1
                    ELSE IF t0 = -1 /\ formed /\ w2 = 129 /\ (~HasAuthAt(t) \/ AgedAt(t)) THEN t ELSE t0
  /\ blkA' = (blkA \/ (PropCore /\ KOK(RSrc) /\ slot.kind = "aged"))
  /\ blkR' = (blkR \/ (PropCore /\ KOK(RSrc) /\ rslot.kind = "rec" /\ rslot.rec # RSrc))      \* a pending proposal for ANOTHER record
  /\ blkK' = (blkK \/ (PropCore /\ ~KOK(RSrc)))
  /\ UNCHANGED authg /\ UNCHANGED recg
  /\ UNCHANGED <<act0, be, slot, rslot, everEnd, transEnd, pure129>>

Next == Tick \/ RotateHonest \/ RotateForged \/ Approve \/ SignAlive \/ ProposeAged \/ ExecAged \/ CancelAged
        \/ ProposeRec \/ ProposeRecForged \/ ExecRec \/ CancelRec
Spec == Init /\ [][Next]_vars

\* C.1 #9: authority of a REAL small act[0] after the window has really ended (contract level; B from the cfg)
OvhC == IF act0.n < 129 /\ ~act0.f /\ wendAt # -1 /\ HasAuth /\ ~Aged THEN now - wendAt ELSE 0
TrackOvh == /\ (IF OvhC > TLCGet(1) THEN TLCSet(1, OvhC) /\ PrintT(<<"NEWOVHC", OvhC>>) ELSE TRUE)
            /\ (IF ovh > TLCGet(2) THEN TLCSet(2, ovh) /\ PrintT(<<"NEWOVH", ovh>>) ELSE TRUE)
            /\ (IF ovhF > TLCGet(3) THEN TLCSet(3, ovhF) /\ PrintT(<<"NEWOVHF", ovhF>>) ELSE TRUE)
TypeOK == be \in BOOLEAN /\ grad \in BOOLEAN /\ slot.kind \in {"none", "aged"} /\ rslot.kind \in {"none", "rec"} /\ t0 \in -1..TMAX
\* I-48 (b): an accepted D1 approve / signAlive has n = 129, or d1Boot = 1 /\ no d1Boot = 0 record was ever written /\
\* now < BOOT_SUNSET_ETH; no small-epoch approval carries a deadline >= BOOT_SUNSET_ETH
InvAuthBound == ~badAuth /\ smallDl < SunE
\* I-48 (c) and its purpose: after a d1Boot = 0 record no small epoch has authority again (forged d1Boot = 1 records)
BootLatch == [][be => be']_vars
InvNoReEnable == ~reen
\* I-48 (a) / N-6: every roster 7..129 commits a record and CRV accepts it at any time
InvChainAlive == ~rej /\ ~noform
\* R8-H2: a real record carries d1Boot = 0 only after graduation / the backstop height (never because of n)
InvNoTransientEnd == ~transEnd
\* I-48 (d): an epoch without authority never hands the chain to a 129 record by signature alone
InvNoPostEndSmallTo129 == ~pure129
\* (added in round 7) BOOT_SUNSET_ETH is a HARD bound for authority that does not come from a committed 129 roster:
\* no forged record signs approve / signAlive at or after BOOT_SUNSET_ETH
InvAuthHardCap == ~lateForged
\* I-64: once a 129 record is committed while the chain has no authority (t0), a real 129 record is act[0] by t0 + 25 d
InvRecoverReach == t0 >= 0 => now <= t0 + REXEC
\* the same with the premises "no honest proposal was kept out by an occupied cell (P-i: blkA; an earlier P-iii: blkR)
\* or by k* > act[0].k (blkK)": the baseline for the negative controls of C.1 #4
InvRecoverReachP == (t0 >= 0 /\ ~blkA /\ ~blkR /\ ~blkK) => now <= t0 + REXEC
InvRecoverReachNoK == (t0 >= 0 /\ ~blkK) => now <= t0 + REXEC          \* fails only through an occupied cell
InvRecoverReachNoA == (t0 >= 0 /\ ~blkA /\ ~blkK) => now <= t0 + REXEC  \* fails only through an earlier P-iii proposal
InvRecoverReachNoCell == (t0 >= 0 /\ ~blkA /\ ~blkR) => now <= t0 + REXEC \* fails only through k* > act[0].k
InvRecoverFast  == t0 >= 0 => now <= t0 + 3
InvRecoverTwoDomain == ~recNoSelf /\ ~recNoD2 /\ (recForged => (RegBug /\ D2Cap))
InvRecoverNoDisplace == ~displaced
\* C.1 #5: the end of the window alone never leads to exit, payouts go on (no other stall source: OtherStall = FALSE)
InvNoForcedExitByEnd == ~exitOK /\ stall = 0
InvNoFreeze == (WithExit /\ stall >= ALIVE2 + EXITD) => exitOK
=============================================================================

---------------------------- MODULE CoreV12VetoCap ---------------------------
(***************************************************************************)
(* ROUND 9 (C.1 #5, #8; I-67 v11 / I-76; note 26): CoreV10VetoCap +        *)
(*   RotGuard: rotate reverts while vo[VoSlots] (the entry it would push   *)
(*     out) still carries a live, un-voided stop.                          *)
(*   ReGuard (negative control only): P-i / P-ii / P-iii revert while any  *)
(*     of the three entries they push out carries a live stop.             *)
(*   Split: ghosts by entry kind - vbRot / vbRe / vbDev (a live stop was   *)
(*     pushed out by a rotation / by P-i or P-iii / by P-ii), voMaxD (most *)
(*     stop days left on an entry pushed out by P-ii), devBlk (days in a   *)
(*     row on which P-ii could execute but for ReGuard).                   *)
(* All three FALSE: CoreV10VetoCap (same state count).                     *)
(***************************************************************************)
(***************************************************************************)
(* ROUND 8 (C.1 A #5; I-67): CoreV9VetoCap + the deviation re-anchor P-ii  *)
(*   DevOn: P-ii of v10 4.5.4 - the head is young (a forged record that    *)
(*   keeps rotating); written record = the matured head record: ANY        *)
(*   committed epoch of age <= MaxProofLag, NOT required to be newer than  *)
(*   the head (v10: "only rec # act[0] and the age window"); one cell.     *)
(*   DevNewer: (probe) the written record must be newer than the head.     *)
(*   v10 P-iii = RecoverOn with RecNewer = TRUE and RecLo = T_PEND (2):    *)
(*   the record is chosen at execution (final, age 2..25, newer than head) *)
(* DevOn = FALSE is CoreV9VetoCap (same state count).                      *)
(* ROUND 7 (C.1 #4): ../v4/CoreV4VetoCap.tla + the recovery re-anchor      *)
(* P-iii of CORE v9 4.5.4 ("vo capacity lemma under recovery entry").      *)
(*   recover : RecoverOn; no age condition on the head (the chain only has *)
(*             to be without authority: a small epoch after the window);   *)
(*             written record = a committed epoch of age RecLo..RecHi      *)
(*             (proposed at age <= 3 d, 21 d time lock, executed at age    *)
(*             <= 25 d) other than the head; act[0..2] enter vo, the old   *)
(*             vo[2..4] leave; at most one recovery per 21 d (cd).         *)
(*             RecNewer: the written record must be newer than the head at *)
(*             EXECUTION (the text checks k* > act[0].k only at proposal). *)
(*             One chainOp cell + 21 d time lock: with RecoverOn any two   *)
(*             re-anchors (P-i or P-iii) are at least 21 d apart (cd).     *)
(*   voMax   : largest number of stop days left on an entry pushed out.    *)
(* RecoverOn = FALSE is CoreV4VetoCap (same state count).                  *)
(* ES-D11-CORE v4 4.5.3: the two capacity lemmas of one CRV chain.         *)
(*   note 13 (vetoTab): "at most VETO_SLOTS = 5 veto cells of one action   *)
(*            are valid at the same time, so a new veto always finds an    *)
(*            empty or lapsed cell."                                       *)
(*   note 4 (vo zone):  "VO_SLOTS = 4 is enough: when vo[3] is pushed out, *)
(*            its stop has already expired."                               *)
(* One chain, one action h.  EVERY epoch may veto / stop whenever the      *)
(* issue rule allows and nothing is ever voided (worst case for capacity). *)
(* Time is relative: an epoch is identified by its age (days); the NiuMeta *)
(* side commits one epoch every 7 days (densest spacing): an epoch of age  *)
(* a exists iff a == phase (mod 7).                                        *)
(*   rotate   : head not aged (age <= 26); new epoch = any newer committed *)
(*              one (skipping allowed); several rotations a day allowed    *)
(*              (catch-up: every act[0] signs as soon as it is installed)  *)
(*   reanchor : head age >= ReanchorAt; written value = head record of the *)
(*              registry's latest MATURED state: any committed epoch newer *)
(*              than the head with age <= MaxProofLag (contract bound: 26; *)
(*              6 = "the matured state is never more than a week old").    *)
(*              ReanchorAt: the chain is aged at 26 d + eps, the time lock *)
(*              is 21 d, so the earliest execution is at 47 d + eps.  With *)
(*              integer days this is 48 if every boundary is rounded up,   *)
(*              and 47 if "veto at age 47 d" and "re-anchor at 47 d + eps" *)
(*              fall on the same day (epoch spacing 7 d + a few seconds    *)
(*              makes the written record's age <= 26 d at that moment).    *)
(*   veto     : head: not aged, or age <= AgedIss (47); act[1..2]: age <=  *)
(*              VIM (26).  valid: (a) head and age <= 51, or (b) age <= 30 *)
(*              or days-since-veto <= 3 + VCM                              *)
(*   stop     : head: age <= 51; act[1..2]: age <= 30; lasts STOP_TTL = 7  *)
(***************************************************************************)
EXTENDS Integers, Sequences, FiniteSets, TLC

CONSTANTS Slots, VoSlots, MaxProofLag, ReanchorAt, VIM, AgedIss, VCM, WithStops, WithVetoes, RecoverOn, RecLo, RecHi, RecNewer, DevOn, DevNewer, RotGuard, ReGuard, Split

VARIABLES phase, act, vo, cells, voBad, voMax, cd, vbRot, vbRe, vbDev, voMaxD, devBlk
\* act = <<head, act[1], act[2]>>, vo = <<vo[0] .. vo[VoSlots-1]>>, entries [a |-> age or -1, su |-> stop days left]
\* cells = set of [a |-> epoch age, vs |-> days since veto]
vars == <<phase, act, vo, cells, voBad, voMax, cd, vbRot, vbRe, vbDev, voMaxD, devBlk>>
gh == <<vbRot, vbRe, vbDev, voMaxD, devBlk>>

MAX_AGE  == 26
UNBOND   == 30
AGED_VAL == 51
STOP_TTL == 7
ACAP     == 60
NOE      == [a |-> -1, su |-> 0]

Valid(c) == \/ (c.a = act[1].a /\ c.a <= AGED_VAL)
            \/ c.a <= UNBOND
            \/ c.vs <= 3 + VCM
NValid == Cardinality({c \in cells : Valid(c)})

Init == /\ phase = 0
        /\ act = <<[a |-> 0, su |-> 0], [a |-> 7, su |-> 0], [a |-> 14, su |-> 0]>>
        /\ vo = [i \in 1..VoSlots |-> NOE]
        /\ cells = {} /\ voBad = FALSE /\ voMax = 0 /\ cd = 0
        /\ vbRot = FALSE /\ vbRe = FALSE /\ vbDev = FALSE /\ voMaxD = 0 /\ devBlk = 0

Committed(a) == a >= 0 /\ a % 7 = phase

\* push the sequence of entries p (newest first) into vo; entries falling off the end must carry no live stop
MaxS(S) == CHOOSE x \in S : \A y \in S : y <= x
Push(p, who) == LET all == p \o vo
                    bad == \E i \in (VoSlots + 1)..Len(all) : all[i].su > 0
                    mo  == MaxS({all[i].su : i \in (VoSlots + 1)..Len(all)})
                IN
           /\ vo' = SubSeq(all, 1, VoSlots)
           /\ voBad' = (voBad \/ bad)
           /\ voMax' = MaxS({mo, voMax})
           /\ vbRot' = (vbRot \/ (Split /\ who = "rot" /\ bad))
           /\ vbRe'  = (vbRe  \/ (Split /\ who = "re" /\ bad))
           /\ vbDev' = (vbDev \/ (Split /\ who = "dev" /\ bad))
           /\ voMaxD' = (IF Split /\ who = "dev" THEN MaxS({mo, voMaxD}) ELSE voMaxD)
\* note 26
RotClear == RotGuard => vo[VoSlots].su = 0
ReClear  == ReGuard => \A i \in (VoSlots - 2)..VoSlots : vo[i].su = 0
RotWanted  == act[1].a <= MAX_AGE /\ \E a \in 0..MAX_AGE : Committed(a) /\ a < act[1].a
RotBlocked == RotWanted /\ ~RotClear

Rotate == /\ act[1].a <= MAX_AGE /\ RotClear
          /\ \E a \in 0..MAX_AGE : /\ Committed(a) /\ a < act[1].a
                                   /\ act' = <<[a |-> a, su |-> 0], act[1], act[2]>>
          /\ Push(<<act[3]>>, "rot")
          /\ UNCHANGED <<phase, cells, cd, devBlk>>

Reanchor == /\ act[1].a >= ReanchorAt /\ ((RecoverOn \/ DevOn) => cd = 0) /\ ReClear
            /\ \E a \in 0..MaxProofLag : /\ Committed(a) /\ a < act[1].a
                                         /\ act' = <<[a |-> a, su |-> 0], NOE, NOE>>
            /\ Push(<<act[1], act[2], act[3]>>, "re")
            /\ cd' = (IF RecoverOn \/ DevOn THEN 21 ELSE cd) /\ UNCHANGED <<phase, cells, devBlk>>

Recover == /\ RecoverOn /\ cd = 0 /\ act[1].a >= 0 /\ ReClear
           /\ \E a \in RecLo..RecHi : /\ Committed(a) /\ a # act[1].a /\ (RecNewer => a < act[1].a)
                                      /\ act' = <<[a |-> a, su |-> 0], NOE, NOE>>
           /\ Push(<<act[1], act[2], act[3]>>, "re")
           /\ cd' = 21 /\ UNCHANGED <<phase, cells, devBlk>>

DevWanted  == DevOn /\ cd = 0 /\ act[1].a >= 0 /\ act[1].a <= MAX_AGE /\ \E a \in 0..MaxProofLag : Committed(a) /\ (DevNewer => a < act[1].a)
DevBlocked == DevWanted /\ ~ReClear
Deviate == /\ DevOn /\ cd = 0 /\ act[1].a >= 0 /\ act[1].a <= MAX_AGE /\ ReClear
           /\ \E a \in 0..MaxProofLag : /\ Committed(a) /\ (DevNewer => a < act[1].a)
                                        /\ act' = <<[a |-> a, su |-> 0], NOE, NOE>>
           /\ Push(<<act[1], act[2], act[3]>>, "dev")
           /\ cd' = 21 /\ UNCHANGED <<phase, cells, devBlk>>

CanVeto(j) == /\ WithVetoes /\ act[j].a >= 0
              /\ IF j = 1 THEN act[1].a <= MAX_AGE \/ act[1].a <= AgedIss ELSE act[j].a <= VIM
              /\ ~(\E c \in cells : c.a = act[j].a)
Veto == \E j \in 1..3 : /\ CanVeto(j)
                        /\ cells' = cells \cup {[a |-> act[j].a, vs |-> 0]}
                        /\ UNCHANGED <<phase, act, vo, voBad, voMax, cd>> /\ UNCHANGED gh

CanStop(j) == /\ WithStops /\ act[j].a >= 0 /\ act[j].su < STOP_TTL
              /\ act[j].a <= (IF j = 1 THEN AGED_VAL ELSE UNBOND)
Stop == \E j \in 1..3 : /\ CanStop(j)
                        /\ act' = [act EXCEPT ![j].su = STOP_TTL]
                        /\ UNCHANGED <<phase, vo, cells, voBad, voMax, cd>> /\ UNCHANGED gh

Sat(a) == IF a < 0 THEN -1 ELSE IF a >= ACAP THEN ACAP ELSE a + 1
AgeE(e) == [a |-> Sat(e.a), su |-> IF e.su > 0 THEN e.su - 1 ELSE 0]
Tick == /\ phase' = (phase + 1) % 7
        /\ act' = [i \in 1..3 |-> AgeE(act[i])]
        /\ vo' = [i \in 1..VoSlots |-> AgeE(vo[i])]
        /\ cells' = {[a |-> Sat(c.a), vs |-> IF c.vs >= 10 THEN 10 ELSE c.vs + 1] : c \in {x \in cells : Valid(x)}}
        /\ UNCHANGED <<voBad, voMax, vbRot, vbRe, vbDev, voMaxD>> /\ cd' = (IF cd > 0 THEN cd - 1 ELSE 0)
        /\ devBlk' = (IF Split /\ ReGuard /\ DevBlocked THEN (IF devBlk >= 35 THEN 35 ELSE devBlk + 1) ELSE 0)

Next == Rotate \/ Reanchor \/ Recover \/ Deviate \/ Veto \/ Stop \/ Tick
Spec == Init /\ [][Next]_vars

InvCap == NValid <= Slots      \* note 13
InvVo  == ~voBad               \* note 4
TrackVo == IF voMax > TLCGet(1) THEN TLCSet(1, voMax) /\ PrintT(<<"NEWLEFT", voMax>>) ELSE TRUE
\* ---------------- round 9 ----------------
InvVoRot == ~vbRot                 \* I-76: no rotation pushes out a live stop
InvVoRe  == ~vbRe                  \* I-67 v11: no P-i / P-iii entry pushes out a live stop (lemma)
InvVoDev == ~vbDev                 \* (residual, EXPECTED to fail without ReGuard) P-ii entry
\* I-76 second half: a blocked rotation waits at most the rest of that stop (an entry in vo is never stopped again)
InvRotateEventually == RotBlocked => vo[VoSlots].su <= STOP_TTL
TrackRot == /\ (IF RotBlocked /\ vo[VoSlots].su > TLCGet(2) THEN TLCSet(2, vo[VoSlots].su) /\ PrintT(<<"NEWROTWAIT", vo[VoSlots].su>>) ELSE TRUE)
            /\ (IF RotBlocked /\ act[1].a + vo[VoSlots].su > TLCGet(3) THEN TLCSet(3, act[1].a + vo[VoSlots].su) /\ PrintT(<<"NEWROTAGE", act[1].a + vo[VoSlots].su>>) ELSE TRUE)
            /\ (IF voMaxD > TLCGet(4) THEN TLCSet(4, voMaxD) /\ PrintT(<<"NEWLEFTDEV", voMaxD>>) ELSE TRUE)
\* a blocked rotation never leaves the head aged when it is released
InvRotNoAge == RotBlocked => act[1].a + vo[VoSlots].su <= MAX_AGE
\* P-ii can execute whenever it is due (FALSE under ReGuard: the party holding act[0] can keep live stops in vo[2..4])
InvDevExec == ~DevBlocked
TrackDevBlk == IF devBlk > TLCGet(5) THEN TLCSet(5, devBlk) /\ PrintT(<<"NEWDEVBLK", devBlk>>) ELSE TRUE
InvDevBlkShort == devBlk <= 7
=============================================================================

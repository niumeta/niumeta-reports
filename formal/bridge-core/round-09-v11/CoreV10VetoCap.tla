---------------------------- MODULE CoreV10VetoCap ---------------------------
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

CONSTANTS Slots, VoSlots, MaxProofLag, ReanchorAt, VIM, AgedIss, VCM, WithStops, WithVetoes, RecoverOn, RecLo, RecHi, RecNewer, DevOn, DevNewer

VARIABLES phase, act, vo, cells, voBad, voMax, cd
\* act = <<head, act[1], act[2]>>, vo = <<vo[0] .. vo[VoSlots-1]>>, entries [a |-> age or -1, su |-> stop days left]
\* cells = set of [a |-> epoch age, vs |-> days since veto]
vars == <<phase, act, vo, cells, voBad, voMax, cd>>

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

Committed(a) == a >= 0 /\ a % 7 = phase

\* push the sequence of entries p (newest first) into vo; entries falling off the end must carry no live stop
Push(p) == LET all == p \o vo IN
           /\ vo' = SubSeq(all, 1, VoSlots)
           /\ voBad' = (voBad \/ (\E i \in (VoSlots + 1)..Len(all) : all[i].su > 0))
           /\ voMax' = (LET out == {all[i].su : i \in (VoSlots + 1)..Len(all)} \cup {voMax} IN CHOOSE x \in out : \A y \in out : y <= x)

Rotate == /\ act[1].a <= MAX_AGE
          /\ \E a \in 0..MAX_AGE : /\ Committed(a) /\ a < act[1].a
                                   /\ act' = <<[a |-> a, su |-> 0], act[1], act[2]>>
          /\ Push(<<act[3]>>)
          /\ UNCHANGED <<phase, cells, cd>>

Reanchor == /\ act[1].a >= ReanchorAt /\ ((RecoverOn \/ DevOn) => cd = 0)
            /\ \E a \in 0..MaxProofLag : /\ Committed(a) /\ a < act[1].a
                                         /\ act' = <<[a |-> a, su |-> 0], NOE, NOE>>
            /\ Push(<<act[1], act[2], act[3]>>)
            /\ cd' = (IF RecoverOn \/ DevOn THEN 21 ELSE cd) /\ UNCHANGED <<phase, cells>>

Recover == /\ RecoverOn /\ cd = 0 /\ act[1].a >= 0
           /\ \E a \in RecLo..RecHi : /\ Committed(a) /\ a # act[1].a /\ (RecNewer => a < act[1].a)
                                      /\ act' = <<[a |-> a, su |-> 0], NOE, NOE>>
           /\ Push(<<act[1], act[2], act[3]>>)
           /\ cd' = 21 /\ UNCHANGED <<phase, cells>>

Deviate == /\ DevOn /\ cd = 0 /\ act[1].a >= 0 /\ act[1].a <= MAX_AGE
           /\ \E a \in 0..MaxProofLag : /\ Committed(a) /\ (DevNewer => a < act[1].a)
                                        /\ act' = <<[a |-> a, su |-> 0], NOE, NOE>>
           /\ Push(<<act[1], act[2], act[3]>>)
           /\ cd' = 21 /\ UNCHANGED <<phase, cells>>

CanVeto(j) == /\ WithVetoes /\ act[j].a >= 0
              /\ IF j = 1 THEN act[1].a <= MAX_AGE \/ act[1].a <= AgedIss ELSE act[j].a <= VIM
              /\ ~(\E c \in cells : c.a = act[j].a)
Veto == \E j \in 1..3 : /\ CanVeto(j)
                        /\ cells' = cells \cup {[a |-> act[j].a, vs |-> 0]}
                        /\ UNCHANGED <<phase, act, vo, voBad, voMax, cd>>

CanStop(j) == /\ WithStops /\ act[j].a >= 0 /\ act[j].su < STOP_TTL
              /\ act[j].a <= (IF j = 1 THEN AGED_VAL ELSE UNBOND)
Stop == \E j \in 1..3 : /\ CanStop(j)
                        /\ act' = [act EXCEPT ![j].su = STOP_TTL]
                        /\ UNCHANGED <<phase, vo, cells, voBad, voMax, cd>>

Sat(a) == IF a < 0 THEN -1 ELSE IF a >= ACAP THEN ACAP ELSE a + 1
AgeE(e) == [a |-> Sat(e.a), su |-> IF e.su > 0 THEN e.su - 1 ELSE 0]
Tick == /\ phase' = (phase + 1) % 7
        /\ act' = [i \in 1..3 |-> AgeE(act[i])]
        /\ vo' = [i \in 1..VoSlots |-> AgeE(vo[i])]
        /\ cells' = {[a |-> Sat(c.a), vs |-> IF c.vs >= 10 THEN 10 ELSE c.vs + 1] : c \in {x \in cells : Valid(x)}}
        /\ UNCHANGED <<voBad, voMax>> /\ cd' = (IF cd > 0 THEN cd - 1 ELSE 0)

Next == Rotate \/ Reanchor \/ Recover \/ Deviate \/ Veto \/ Stop \/ Tick
Spec == Init /\ [][Next]_vars

InvCap == NValid <= Slots      \* note 13
InvVo  == ~voBad               \* note 4
TrackVo == IF voMax > TLCGet(1) THEN TLCSet(1, voMax) /\ PrintT(<<"NEWLEFT", voMax>>) ELSE TRUE
=============================================================================

---------------------------- MODULE CoreV6VetoCap ----------------------------
(***************************************************************************)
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

CONSTANTS Slots, VoSlots, MaxProofLag, ReanchorAt, VIM, AgedIss, VCM, WithStops, WithVetoes, WdOn

VARIABLES phase, act, vo, cells, voBad
\* act = <<head, act[1], act[2]>>, vo = <<vo[0] .. vo[VoSlots-1]>>, entries [a |-> age or -1, su |-> stop days left]
\* cells = set of [a |-> epoch age, vs |-> days since veto]
vars == <<phase, act, vo, cells, voBad>>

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
        /\ cells = {} /\ voBad = FALSE

Committed(a) == a >= 0 /\ a % 7 = phase

\* push the sequence of entries p (newest first) into vo; entries falling off the end must carry no live stop
Push(p) == LET all == p \o vo IN
           /\ vo' = SubSeq(all, 1, VoSlots)
           /\ voBad' = (voBad \/ (\E i \in (VoSlots + 1)..Len(all) : all[i].su > 0))

Rotate == /\ act[1].a <= MAX_AGE
          /\ \E a \in 0..MAX_AGE : /\ Committed(a) /\ a < act[1].a
                                   /\ act' = <<[a |-> a, su |-> 0], act[1], act[2]>>
          /\ Push(<<act[3]>>)
          /\ UNCHANGED <<phase, cells>>

Reanchor == /\ act[1].a >= ReanchorAt
            /\ \E a \in 0..MaxProofLag : /\ Committed(a) /\ a < act[1].a
                                         /\ act' = <<[a |-> a, su |-> 0], NOE, NOE>>
            /\ Push(<<act[1], act[2], act[3]>>)
            /\ UNCHANGED <<phase, cells>>

CanVeto(j) == /\ WithVetoes /\ act[j].a >= 0
              /\ IF j = 1 THEN act[1].a <= MAX_AGE \/ act[1].a <= AgedIss ELSE act[j].a <= VIM
              /\ ~(\E c \in cells : c.a = act[j].a)
Veto == \E j \in 1..3 : /\ CanVeto(j)
                        /\ cells' = cells \cup {[a |-> act[j].a, vs |-> 0]}
                        /\ UNCHANGED <<phase, act, vo, voBad>>

CanStop(j) == /\ WithStops /\ act[j].a >= 0 /\ act[j].su < STOP_TTL
              /\ act[j].a <= (IF j = 1 THEN AGED_VAL ELSE UNBOND)
Stop == \E j \in 1..3 : /\ CanStop(j)
                        /\ act' = [act EXCEPT ![j].su = STOP_TTL]
                        /\ UNCHANGED <<phase, vo, cells, voBad>>

Sat(a) == IF a < 0 THEN -1 ELSE IF a >= ACAP THEN ACAP ELSE a + 1
AgeE(e) == [a |-> Sat(e.a), su |-> IF e.su > 0 THEN e.su - 1 ELSE 0]
Tick == /\ phase' = (phase + 1) % 7
        /\ act' = [i \in 1..3 |-> AgeE(act[i])]
        /\ vo' = [i \in 1..VoSlots |-> AgeE(vo[i])]
        /\ cells' = {[a |-> Sat(c.a), vs |-> IF c.vs >= 10 THEN 10 ELSE c.vs + 1] : c \in {x \in cells : Valid(x)}}
        /\ UNCHANGED voBad

\* v6 (appendix C.2 #8): the candidate withdraw branch of voidVeto (and voidVeto itself) can void any valid cell at
\* any time; over-approximated by REMOVING the cell (the same epoch may then even veto again)
WdAny == /\ WdOn /\ \E c \in cells : cells' = cells \ {c}
         /\ UNCHANGED <<phase, act, vo, voBad>>
Next == Rotate \/ Reanchor \/ Veto \/ Stop \/ Tick \/ WdAny
Spec == Init /\ [][Next]_vars

InvCap == NValid <= Slots      \* note 13
InvVo  == ~voBad               \* note 4
=============================================================================

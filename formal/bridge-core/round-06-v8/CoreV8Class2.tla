---------------------------- MODULE CoreV8Class2 ---------------------------
(***************************************************************************)
(* ES-D11-CORE v8 1.3 / 4.5.1 (R-20), appendix C.2 #17, C.4 #46: the five  *)
(* classes h / b / m / M / A of an epoch of n seats with a attacker seats, *)
(* as pure arithmetic: one initial state per (n, a), no transitions.       *)
(* Mode "bft"   T_act = n - (n-1)\div 3, T_stop = n\div 3 + 1 (D2 and the   *)
(*              D1 window epochs 7..128: one code path)                    *)
(*      "d1"    n = 129: 99 / 44 / 65                                      *)
(*      "fix99" negative control: small epochs keep T_act = 99             *)
(*      "half"  negative control: T_stop = n \div 2                        *)
(***************************************************************************)
EXTENDS Integers
CONSTANTS NS, Mode, MDef      \* MDef "text": m = T_stop <= a < maj (1.3);  "strict": m = T_stop <= a, 2a < n;  M from 2a >= n
VARIABLES n, a
Tact(x)  == IF Mode = "fix99" \/ (Mode = "d1" /\ x = 129) THEN 99 ELSE x - ((x - 1) \div 3)
Tstop(x) == IF Mode = "half" THEN x \div 2 ELSE IF Mode = "d1" /\ x = 129 THEN 44 ELSE (x \div 3) + 1
Maj(x)   == (x \div 2) + 1
ASSUME Mode = "bft" => /\ <<Tact(7), Tstop(7), Maj(7)>> = <<5, 3, 4>> /\ <<Tact(10), Tstop(10), Maj(10)>> = <<7, 4, 6>>
                       /\ <<Tact(128), Tstop(128), Maj(128)>> = <<86, 43, 65>>          \* C.4 #46
Ph == a <= n - Tact(n)
Pb == n - Tact(n) < a /\ a < Tstop(n)
Pm == Tstop(n) <= a /\ (IF MDef = "text" THEN a < Maj(n) ELSE 2 * a < n)
PM == (IF MDef = "text" THEN Maj(n) <= a ELSE 2 * a >= n /\ a >= Tstop(n)) /\ a < Tact(n)
PA == a >= Tact(n)
B(p) == IF p THEN 1 ELSE 0
Init == n \in NS /\ a \in 0..n
Next == UNCHANGED <<n, a>>
Spec == Init /\ [][Next]_<<n, a>>
\* thresholds are ordered and reachable (fix99: approve unreachable for n < 99)
InvThresholds == 1 <= Tstop(n) /\ Tstop(n) <= Maj(n) /\ Maj(n) <= Tact(n) /\ Tact(n) <= n
\* exactly one class; h and m exclusive
InvPartition == B(Ph) + B(Pb) + B(Pm) + B(PM) + B(PA) = 1
InvHM        == n - Tact(n) < Tstop(n)
\* h: honest alone act, stop and void; the attacker cannot stop.   b: nobody acts, the attacker cannot stop
InvH == Ph => (n - a >= Tact(n) /\ a < Tstop(n) /\ n - a >= Tstop(n) /\ n - a >= Maj(n))
InvB == Pb => (n - a < Tact(n) /\ a < Tact(n) /\ a < Tstop(n))
\* m: the attacker can stop, the honest majority voids any stop of the attacker (> its size and >= majority),
\*    and the attacker has no second disjoint stop group (once per epoch)
InvVoidable == Pm => (n - a > a /\ n - a >= Maj(n))
InvOnceArith == (Ph \/ Pb \/ Pm) => 2 * Tstop(n) > a
\* M: the attacker's stop cannot be voided, the attacker cannot act;  A: it acts
InvM == PM => (~(n - a > a /\ n - a >= Maj(n)) /\ a < Tact(n) /\ n - a < Tact(n))
\* a stop quorum blocks every action quorum of the others: who can act alone leaves fewer than T_stop outside
InvStopVsAct == (n - a >= Tact(n)) => a < Tstop(n)
\* the honest brake (>= T_stop honest seats) exists in h / b / m
InvBrakeReach == (Ph \/ Pb \/ Pm) => n - a >= Tstop(n)
\* observation: it also exists in the whole of M iff n is not a multiple of 3 (and, D1 129, iff a <= 85)
InvBrakeReachM == PM => n - a >= Tstop(n)
InvBrakeReachM3 == (PM /\ n % 3 # 0) => n - a >= Tstop(n)
\* observation: class b is non-empty only for n = 0 mod 3 (and D1 129: 31..43)
InvNoB == ~Pb
=============================================================================

----------------------------- MODULE GuardianGate -----------------------------
\* 02 §2.11：守护人同意（consent 两位）与资产闸。余额恒达门槛，只看名单一侧。
\* 记录侧按读取时的纯函数取值，eager 侧逐事件落实；两侧须同判，且闸开着就必有真实的、全员签过的名单。
EXTENDS Integers
CONSTANTS T, MaxNow,
          ByDigestOnly,   \* 负控：立案继承同意时只比摘要、不比人数
          OneBit,         \* 负控：当前与待生效共用一位
          LateVoid,       \* 负控：格告警作废等到期才算
          KeepOnCancel    \* 负控：取消时不清位 1，下一次立案沿用
Inf == 99
None == [kind |-> "none"]
Size(d) == CASE d = "x" -> 2 [] d \in {"y", "z"} -> 3 [] OTHER -> 0
\* n 是 KeySet 里写的人数，可与名单真实人数不符
Sets == {[n |-> 0, d |-> "0"], [n |-> 2, d |-> "x"], [n |-> 3, d |-> "x"], [n |-> 3, d |-> "y"], [n |-> 3, d |-> "z"]}
Kinds == {"C", "B", "G"}
Rank(k) == CASE k = "C" -> 1 [] k = "B" -> 2 [] OTHER -> 3
VARIABLES now, cur, b0, pend, b1, aAt, aNew, ecur, ep, signed
rv == <<cur, b0, pend, b1>>
lt == <<aAt, aNew>>
vars == <<now, rv, lt, ecur, ep, signed>>
Void(p) == p.kind \in {"C", "G"} /\ p.filed < aAt /\ aAt <= p.eff
Ripe == pend # None /\ now >= pend.eff /\ ~Void(pend) /\ ~(pend.kind = "G" /\ pend.st = 1)
EffG == IF Ripe THEN pend.g ELSE cur
EffB == IF Ripe THEN b1 ELSE b0
Live == pend # None /\ now < pend.eff /\ (LateVoid \/ ~Void(pend))
Alive == pend # None /\ now < pend.eff /\ ~Void(pend)      \* 状态机本身不受负控影响
Gate == \/ EffG.n >= 3 /\ EffB
        \/ Live /\ pend.g.n >= 3 /\ b1
EGate == \/ ecur.g.n >= 3 /\ ecur.ok
         \/ ep # None /\ ep.g.n >= 3 /\ ep.ok
Match(g, d) == g.d = d /\ g.n = Size(d)
Init == /\ now = 0 /\ cur \in Sets /\ b0 = FALSE /\ pend = None /\ b1 = FALSE
        /\ aAt = Inf /\ aNew = FALSE /\ ecur = [g |-> cur, ok |-> FALSE] /\ ep = None /\ signed = {}
Same(g, h) == g.d = h.d /\ (ByDigestOnly \/ g.n = h.n)
File(k, g) ==
  /\ ~Alive \/ Rank(k) > Rank(pend.kind)
  /\ ~(aNew /\ k \in {"C", "G"})
  /\ k = "G" => g = EffG                                   \* 守护人改不了名单
  /\ cur' = EffG /\ b0' = (IF OneBit THEN Same(g, EffG) /\ EffB ELSE EffB)
  /\ pend' = [kind |-> k, g |-> g, filed |-> now, eff |-> now + 1 + T, st |-> 0]
  /\ b1' = ((Same(g, EffG) /\ EffB) \/ (KeepOnCancel /\ b1))
  /\ ep' = [kind |-> k, g |-> g, eff |-> now + 1 + T, st |-> 0, ok |-> g = ecur.g /\ ecur.ok]
  /\ UNCHANGED <<now, lt, ecur, signed>>
Cancel == /\ Alive
          /\ pend' = None /\ b1' = (KeepOnCancel /\ b1) /\ ep' = None
          /\ UNCHANGED <<now, cur, b0, lt, ecur, signed>>
Object == /\ Alive /\ pend.kind \in {"B", "G"} /\ pend.st = 0
          /\ pend' = [pend EXCEPT !.st = 1, !.eff = @ + T]
          /\ ep' = [ep EXCEPT !.st = 1, !.eff = @ + T]
          /\ UNCHANGED <<now, cur, b0, b1, lt, ecur, signed>>
Confirm == /\ Alive /\ pend.kind = "G" /\ pend.st = 1
           /\ pend' = [pend EXCEPT !.st = 2] /\ ep' = [ep EXCEPT !.st = 2]
           /\ UNCHANGED <<now, cur, b0, b1, lt, ecur, signed>>
\* 名单 d 全员签过的同意：两份名单各自比对、各自置位
Consent(d) ==
  LET hc == Match(EffG, d)  hp == Alive /\ Match(pend.g, d) IN
  /\ hc \/ hp
  /\ cur' = EffG /\ pend' = (IF Alive THEN pend ELSE None)
  /\ b0' = (EffB \/ hc \/ (OneBit /\ hp))
  /\ b1' = (IF Alive THEN b1 \/ hp ELSE FALSE)
  /\ ecur' = [ecur EXCEPT !.ok = @ \/ Match(ecur.g, d)]
  /\ ep' = (IF ep = None THEN None ELSE [ep EXCEPT !.ok = @ \/ Match(ep.g, d)])
  /\ signed' = signed \cup {d}
  /\ UNCHANGED <<now, lt>>
SetA == /\ aAt = Inf /\ aAt' = now + 1 /\ aNew' = TRUE
        /\ ep' = (IF ep.kind \in {"C", "G"} THEN None ELSE ep)
        /\ UNCHANGED <<now, rv, ecur, signed>>
Tick == /\ now < MaxNow /\ now' = now + 1 /\ aNew' = FALSE
        /\ IF ep # None /\ ep.eff <= now + 1
           THEN /\ ep' = None
                /\ ecur' = (IF ep.kind = "G" /\ ep.st = 1 THEN ecur ELSE [g |-> ep.g, ok |-> ep.ok])
           ELSE UNCHANGED <<ep, ecur>>
        /\ UNCHANGED <<rv, aAt, signed>>
Next == \/ \E k \in Kinds, g \in Sets : File(k, g)
        \/ Cancel \/ Object \/ Confirm \/ SetA \/ Tick
        \/ \E d \in {"x", "y", "z"} : Consent(d)
Spec == Init /\ [][Next]_vars
-----------------------------------------------------------------------------
PureEqualsEager == Gate = EGate /\ EffG = ecur.g
Real(g) == Size(g.d) >= 3 /\ g.d \in signed
OpenMeansConsented == Gate => Real(EffG) \/ (Alive /\ Real(pend.g))
BitsWellFormed == /\ b0 => cur.n > 0
                  /\ (b1 /\ ~KeepOnCancel) => pend # None /\ pend.g.n > 0
=============================================================================

------------------------------ MODULE LatchOrder ------------------------------
\* 02.2.23 的三个纯函数 effective、cooldown、device_wait 与格告警 a：
\* 任意次序、同一纪元内交错、记录是否被写过，结果须与逐事件落实的参考实现（eager）一致
EXTENDS Integers
CONSTANTS T, MaxNow, Off,    \* 立案等待 T（反对后再加 T）；其 at = active + Off（规格取 1）
          CD,                \* 冷却长
          VoidCools,         \* 负控：被格告警作废的也按到期作废记冷却
          DropWait           \* 负控：落实到期结果时漏写 device_wait
Inf == 99
None == [kind |-> "none"]
VARIABLES now, pend, cur, cdu, dw, aAt, aNew, eager
vars == <<now, pend, cur, cdu, dw, aAt, aNew, eager>>
\* cur：已落实的当前版本号；cdu：记录里的 cooldown_until；dw：记录里的 device_wait（0 为没有，否则为立案的版本号）
\* pend.id：新版本号；pend.dr：带设备钥重置
Void(p) == p.kind \in {"C", "G"} /\ p.filed < aAt /\ aAt <= p.eff
Lapsed(p) == p.kind = "G" /\ p.st = 1
Ripe == pend # None /\ now >= pend.eff /\ ~Void(pend) /\ ~Lapsed(pend)
Eff == IF Ripe THEN pend.id ELSE cur
Dw  == IF Ripe /\ pend.dr THEN pend.id ELSE dw
Cd  == IF pend = None \/ now < pend.eff \/ pend.kind # "G" \/ (Void(pend) /\ ~VoidCools) THEN cdu
       ELSE IF Lapsed(pend) THEN pend.eff + CD ELSE 0
SetDw == IF DropWait THEN dw ELSE Dw
Live == pend # None /\ ~Void(pend) /\ now < pend.eff
Init == /\ now = 0 /\ pend = None /\ cur = 0 /\ cdu = 0 /\ dw = 0 /\ aAt = Inf /\ aNew = FALSE
        /\ eager = [cur |-> 0, cd |-> 0, dw |-> 0, p |-> None]
\* 取消或覆盖一笔仍有效的守护人立案：自此刻起算
Hit == IF Live /\ pend.kind = "G" THEN now + CD ELSE Cd
EHit == IF eager.p.kind = "G" THEN now + CD ELSE eager.cd
File(k, r) == /\ Live => k # pend.kind
              /\ Eff < 2
              /\ r => k # "C"
              /\ ~(aNew /\ k \in {"C", "G"})
              /\ k = "G" => now >= Cd
              /\ cur' = Eff /\ cdu' = Hit /\ dw' = SetDw
              /\ pend' = [kind |-> k, id |-> Eff + 1, filed |-> now, eff |-> now + 1 + T, st |-> 0, dr |-> r]
              /\ eager' = [eager EXCEPT !.cd = EHit, !.p = pend']
              /\ UNCHANGED <<now, aAt, aNew>>
Cancel == /\ Live /\ pend' = None /\ cdu' = Hit
          /\ eager' = [eager EXCEPT !.p = None, !.cd = EHit]
          /\ UNCHANGED <<now, cur, dw, aAt, aNew>>
Object == /\ Live /\ pend.kind # "C" /\ pend.st = 0
          /\ pend' = [pend EXCEPT !.st = 1, !.eff = @ + T]
          /\ eager' = [eager EXCEPT !.p = pend']
          /\ UNCHANGED <<now, cur, cdu, dw, aAt, aNew>>
Confirm == /\ Live /\ Lapsed(pend)
           /\ pend' = [pend EXCEPT !.st = 2]
           /\ eager' = [eager EXCEPT !.p = pend']
           /\ UNCHANGED <<now, cur, cdu, dw, aAt, aNew>>
\* 登记待登记的设备：先落实，再清 device_wait；仍有效的待生效变更不动
Reg == /\ Dw # 0
       /\ cur' = Eff /\ cdu' = Cd /\ dw' = 0 /\ pend' = (IF Live THEN pend ELSE None)
       /\ eager' = [eager EXCEPT !.dw = 0]
       /\ UNCHANGED <<now, aAt, aNew>>
Touch == /\ pend # None /\ ~Live /\ cur' = Eff /\ cdu' = Cd /\ dw' = SetDw /\ pend' = None
         /\ UNCHANGED <<now, aAt, aNew, eager>>
SetA == /\ aAt = Inf /\ aAt' = now + Off /\ aNew' = TRUE
        /\ eager' = IF eager.p.kind \in {"C", "G"} THEN [eager EXCEPT !.p = None] ELSE eager
        /\ UNCHANGED <<now, pend, cur, cdu, dw>>
Tick == /\ now < MaxNow /\ now' = now + 1 /\ aNew' = FALSE
        /\ eager' = IF eager.p = None \/ eager.p.eff > now + 1 THEN eager
                    ELSE IF Lapsed(eager.p) THEN [eager EXCEPT !.p = None, !.cd = now + 1 + CD]
                    ELSE [cur |-> eager.p.id, p |-> None, cd |-> IF eager.p.kind = "G" THEN 0 ELSE eager.cd,
                          dw |-> IF eager.p.dr THEN eager.p.id ELSE eager.dw]
        /\ UNCHANGED <<pend, cur, cdu, dw, aAt>>
Next == (\E k \in {"C", "B", "G"}, r \in BOOLEAN : File(k, r)) \/ Cancel \/ Object \/ Confirm \/ Reg \/ Touch \/ SetA \/ Tick
Spec == Init /\ [][Next]_vars
PureEqualsEager == Eff = eager.cur /\ Cd = eager.cd /\ Dw = eager.dw     \* 纯函数 = 逐事件落实
NoRollback == [][Eff' >= Eff]_vars                      \* 已生效者不倒回
=============================================================================

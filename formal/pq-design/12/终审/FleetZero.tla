---------------------------- MODULE FleetZero ----------------------------
(* 丙路审查自写（2026-12-08）。全体机密执行机都诚实，只做机密执行机换代与置 X。
   问：X 之后是否总还剩一台合格机密执行机？（12.2.16 ②、§2.10“它自己必须升级时”）
   Stagger = FALSE：任意换代；Stagger = TRUE：运营约定“任一 P 窗内至多一台换代”。 *)
EXTENDS PinMaturity
CONSTANT Stagger
Recent(n) == rec[n].lr # 0 /\ rec[n].lr + P >= act
UpgradeH(n, m) == /\ (Stagger => \A k \in Nodes \ {n} : ~Recent(k))
                  /\ Upgrade(n, m, TRUE)
NextH == \/ Tick \/ SetXTx \/ SetXDate
         \/ \E n \in Nodes, m \in Meas : UpgradeH(n, m)
SpecH == Init /\ [][NextH]_vars
FleetSurvives == X => \E n \in Nodes : ConfOk(n)
=============================================================================

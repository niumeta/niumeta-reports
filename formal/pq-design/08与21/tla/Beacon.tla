------------------------------- MODULE Beacon -------------------------------
(* 21 §2.2 与 08a.2.16：一个高度 h 内，各席何时进入 h（由对手决定把 h-1 的提交证给谁）、P0 的揭示怎样传播、何时可记缺席。
   离散时间，传播上界 1 格；view v 在第 K*v 格提议；截止点 = K*v - 2。作恶席能否决任一 view，凑“缺席”块须 Need 名诚实席。
   P0：1 诚实在线；2 作恶（任何时候可只发给任一人）；3 掉线。
   开关：Gossip 提交证收到即转发（一席进入，1 格内人人进入）；Buffer 未进入 h 的席也缓存揭示；Dwell 进入不满一个完整 view 不投缺席块；
         Forward 首次收到揭示即转发；Cutoff 用截止点；Refuse 持有即不投缺席块；Exempt 附预投证的重提豁免；
         Fixed 贡献者固定为 P0（FALSE = 取最终出块者）；Cut 断网：P0 的揭示只有对手收到 *)
EXTENDS Naturals, FiniteSets
CONSTANTS Oth, Need, K, MaxView, P0, Gossip, Buffer, Dwell, Forward, Cutoff, Refuse, Exempt, Fixed, Cut
VARIABLES now, ent, got, pend, p0e, prop, acc, lock, fin, refused, contrib
vars == <<now, ent, got, pend, p0e, prop, acc, lock, fin, refused, contrib>>
Inf == 99
Last == K * MaxView + 1
NoProp == [v |-> 99, tag |-> 9, hon |-> FALSE, re |-> FALSE]
Init == /\ now = 0 /\ ent = [e \in Oth |-> Inf] /\ got = [e \in Oth |-> Inf] /\ pend = [e \in Oth |-> {}] /\ p0e = Inf
        /\ prop = NoProp /\ acc = {} /\ lock = 9 /\ fin = 9 /\ refused = FALSE /\ contrib = "none"
Rest == <<prop, acc, lock, fin, refused, contrib>>
In(e) == ent[e] # Inf
View == now \div K
Send == IF P0 = 1 /\ ~Cut THEN [e \in Oth |-> IF got[e] = Inf THEN pend[e] \cup {now + 1} ELSE pend[e]] ELSE pend
EnterP0 == P0 # 3 /\ p0e = Inf /\ p0e' = now /\ pend' = Send /\ UNCHANGED <<now, ent, got>> /\ UNCHANGED Rest
Enter(e) == ~In(e) /\ ent' = [ent EXCEPT ![e] = now] /\ UNCHANGED <<now, got, pend, p0e>> /\ UNCHANGED Rest
(* 一条在途揭示送达：未进入 h 又不缓存，即丢 *)
Deliver(e) ==
  /\ got[e] = Inf
  /\ \/ \E d \in pend[e] : /\ d >= now
          /\ IF In(e) \/ Buffer
             THEN /\ got' = [got EXCEPT ![e] = now]
                  /\ pend' = [x \in Oth |-> IF x = e THEN {} ELSE IF Forward /\ got[x] = Inf THEN pend[x] \cup {now + 1} ELSE pend[x]]
             ELSE got' = got /\ pend' = [pend EXCEPT ![e] = @ \ {d}]
     \/ /\ P0 = 2 \/ Cut
        /\ In(e) \/ Buffer
        /\ got' = [got EXCEPT ![e] = now]
        /\ pend' = [x \in Oth |-> IF x = e THEN {} ELSE IF Forward /\ got[x] = Inf THEN pend[x] \cup {now + 1} ELSE pend[x]]
  /\ UNCHANGED <<now, ent, p0e>> /\ UNCHANGED Rest
FirstIn == LET S == {ent[e] : e \in Oth} \cup {IF P0 = 1 THEN p0e ELSE Inf} IN CHOOSE x \in S : \A y \in S : x <= y
Tick == /\ now < Last /\ fin = 9
        /\ \A e \in Oth : \A d \in pend[e] : d > now                                   (* 到期必达 *)
        /\ Gossip /\ FirstIn + 1 <= now => (\A e \in Oth : In(e)) /\ (P0 = 1 => p0e # Inf)
        /\ prop # NoProp /\ now >= K * prop.v + 1 => \A e \in Oth : In(e)              (* 提案带上一块的列表，收到即进入 *)
        /\ now' = now + 1 /\ UNCHANGED <<ent, got, p0e, lock, fin, refused, contrib>>
        /\ IF (now + 1) % K = 0
           THEN /\ prop' = NoProp /\ acc' = {}
                /\ pend' = IF P0 = 1 /\ ~Cut /\ p0e # Inf THEN [e \in Oth |-> IF got[e] = Inf THEN pend[e] \cup {now + 2} ELSE pend[e]] ELSE pend   (* 每个 view 开始再发 *)
           ELSE UNCHANGED <<prop, acc, pend>>
PropHonest(e) ==
   /\ now % K = 0 /\ View >= 1 /\ View <= MaxView /\ prop = NoProp /\ fin = 9 /\ In(e)
   /\ prop' = [v |-> View, hon |-> TRUE, re |-> lock # 9, tag |-> IF lock # 9 THEN lock ELSE IF got[e] < now THEN 1 ELSE 0]
   /\ acc' = {} /\ UNCHANGED <<now, ent, got, pend, p0e, lock, fin, refused, contrib>>
PropByz ==
   /\ now % K = 0 /\ View >= 1 /\ View <= MaxView /\ prop = NoProp /\ fin = 9
   /\ \E tg \in {0, 1} : prop' = [v |-> View, hon |-> FALSE, re |-> lock = tg, tag |-> tg]
   /\ acc' = {} /\ UNCHANGED <<now, ent, got, pend, p0e, lock, fin, refused, contrib>>
Re == Exempt /\ prop.re
Blocks0(e) == /\ prop.tag = 0 /\ ~Re
              /\ \/ Refuse /\ (IF Cutoff THEN got[e] <= K * prop.v - 2 ELSE got[e] # Inf)
                 \/ Dwell /\ ent[e] > K * (prop.v - 1)
(* 诚实提案的活性前提：各诚实席都已进入本高度满一个 view *)
Settled == \A e \in Oth : ent[e] <= K * (prop.v - 1)
Vote(e) ==
   /\ prop # NoProp /\ e \notin acc /\ fin = 9 /\ In(e) /\ now <= K * prop.v + 1
   /\ IF Blocks0(e) THEN refused' = (refused \/ (prop.hon /\ Settled)) /\ acc' = acc
      ELSE (lock = 9 \/ lock = prop.tag) /\ acc' = acc \cup {e} /\ refused' = refused
   /\ UNCHANGED <<now, ent, got, pend, p0e, prop, lock, fin, contrib>>
Cert == /\ prop # NoProp /\ Cardinality(acc) >= Need /\ lock = 9 /\ lock' = prop.tag
        /\ UNCHANGED <<now, ent, got, pend, p0e, prop, acc, fin, refused, contrib>>
Final == /\ prop # NoProp /\ Cardinality(acc) >= Need /\ fin = 9 /\ fin' = prop.tag
         /\ contrib' = (IF Fixed THEN (IF prop.tag = 1 THEN "P0" ELSE "absent") ELSE "other")
         /\ UNCHANGED <<now, ent, got, pend, p0e, prop, acc, lock, refused>>
Next == Tick \/ EnterP0 \/ PropByz \/ Cert \/ Final \/ \E e \in Oth : Enter(e) \/ Deliver(e) \/ PropHonest(e) \/ Vote(e)
Spec == Init /\ [][Next]_vars
(* 诚实在线的 P0，其贡献必然计入：否决、作恶提议者、扣押提交证都换不掉它 *)
HonestCounts == (P0 = 1 /\ fin # 9) => contrib = "P0"
TwoOutcomes == contrib \in {"none", "P0", "absent"}
(* 进入高度满一个 view 之后，诚实提议者的块不会因信标规则被任何诚实席拒投 *)
HonestNeverRefused == ~refused
=============================================================================

---------------------------- MODULE BeaconStart ----------------------------
(* 独立复核：21 §2.2 的“诚实贡献去不掉”是否依赖“各诚实席同时进入高度 h”。
   对手握有补足 h-1 提交证所需的票（诚实在线 < t），因而决定每个诚实席何时得知 H_{h-1} 已终局（进入高度 h）。
   P0 诚实：一进入高度 h 就发揭示，其后每个 view 开始再发一次（21.2.6）。
   未进入高度 h 的席丢弃该揭示（21 §3.3：只收“链头加 1”者），除非 Buffer。
   作恶提议者在某个 view v >= 1 的拍首提出 tag = 0 的块；诚实席按 21.2.8 判：截止点 K*v-2 之前已持有才拒投。
   离散时间，传播上界 1 格，一个 view 为 K 格。
   开关：Gossip  任一诚实席进入高度后 1 格内全体诚实席都进入（提交证转发一次）
         Dwell   进入高度 h 不满一个完整 view 的席，不投 tag = 0 的块
         Buffer  未进入高度者也缓存揭示 *)
EXTENDS Naturals, FiniteSets
CONSTANTS Hon, P0, Need, K, MaxView, Gossip, Dwell, Buffer, Inf
VARIABLES now, ent, got, sends, done, prop, acc, fin
vars == <<now, ent, got, sends, done, prop, acc, fin>>
NoV == 99
Last == K * MaxView + 2
Others == Hon \ {P0}
Init == /\ now = 0 /\ ent = [e \in Hon |-> Inf] /\ got = [e \in Hon |-> Inf] /\ sends = {} /\ done = {}
        /\ prop = NoV /\ acc = {} /\ fin = FALSE
Entered(e) == ent[e] # Inf
Enter(e) == /\ ~Entered(e) /\ ent' = [ent EXCEPT ![e] = now]
            /\ IF e = P0 THEN got' = [got EXCEPT ![e] = now] /\ sends' = sends \cup {now}
                         ELSE UNCHANGED <<got, sends>>
            /\ UNCHANGED <<now, done, prop, acc, fin>>
Resend == /\ now % K = 0 /\ Entered(P0) /\ now \notin sends /\ sends' = sends \cup {now}
          /\ UNCHANGED <<now, ent, got, done, prop, acc, fin>>
Deliver(e, s) == /\ e \in Others /\ s \in sends /\ <<e, s>> \notin done /\ now \in {s, s + 1}
                 /\ done' = done \cup {<<e, s>>}
                 /\ got' = IF got[e] = Inf /\ (Entered(e) \/ Buffer) THEN [got EXCEPT ![e] = now] ELSE got
                 /\ UNCHANGED <<now, ent, sends, prop, acc, fin>>
Tick == /\ now < Last
        /\ \A s \in sends : \A e \in Others : s + 1 <= now => <<e, s>> \in done
        /\ (now % K = 0 /\ Entered(P0)) => now \in sends
        /\ Gossip => \A e \in Hon : (\E x \in Hon : Entered(x) /\ ent[x] + 1 <= now) => Entered(e)
        /\ (prop # NoV /\ now >= K * prop + 1) => \A e \in Hon : Entered(e)     \* 提案带 PrevCommit，收到即进入
        /\ now' = now + 1
        /\ IF (now + 1) % K = 0 THEN prop' = NoV /\ acc' = {} ELSE UNCHANGED <<prop, acc>>
        /\ UNCHANGED <<ent, got, sends, done, fin>>
PropByz == /\ now % K = 0 /\ now >= K /\ now \div K <= MaxView /\ prop = NoV /\ ~fin
           /\ prop' = now \div K /\ acc' = {} /\ UNCHANGED <<now, ent, got, sends, done, fin>>
Vote(e) == /\ prop # NoV /\ e \in Others /\ e \notin acc /\ Entered(e) /\ now <= K * prop + 1 /\ ~fin
           /\ ~(got[e] # Inf /\ got[e] + 2 <= K * prop)             \* 21.2.8：截止点之前已持有即不投
           /\ Dwell => ent[e] + K <= K * prop
           /\ acc' = acc \cup {e} /\ UNCHANGED <<now, ent, got, sends, done, prop, fin>>
Final == /\ prop # NoV /\ Cardinality(acc) >= Need /\ ~fin /\ fin' = TRUE
         /\ UNCHANGED <<now, ent, got, sends, done, prop, acc>>
Next == Tick \/ Resend \/ PropByz \/ Final \/ (\E e \in Hon : Enter(e) \/ Vote(e) \/ \E s \in sends : Deliver(e, s))
Spec == Init /\ [][Next]_vars
(* 诚实 P0 的高度不得以 tag = 0 终局 *)
HonestCounts == ~fin
=============================================================================

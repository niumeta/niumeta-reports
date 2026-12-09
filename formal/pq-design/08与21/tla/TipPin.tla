------------------------------- MODULE TipPin -------------------------------
(* 08 §2.2、§2.6：链尖证书、滞后一块钉住、逐块换届、重启、15/21 盖章与专家删除。
   P(h) = 被块 h+1 钉住的 h 的签名列表；V(h) = 高度 h 的另一份同样有效、但未被钉住的列表。
   开关：DiskFirst  应用前先落盘链尖证书        Resign  链尖锁保留到下一块终局，可重签
         NewStamp   盖章 h 须持 P(h-1)（FALSE = 旧规则：须持 h 的列表，链尾可用 V(h)）
         PinDisk    投票前钉住列表已落盘（FALSE = 只在内存，重启即失） *)
EXTENDS Naturals, FiniteSets, TLC
CONSTANTS HE, b, W, T, HG, TG, ByzG, H, DiskFirst, Resign, NewStamp, PinDisk, MaxRestart, LateVote
VARIABLES tip, app, rec, mem, dsk, hp, gP, gV, gs, st, rst
vars == <<tip, app, rec, mem, dsk, hp, gP, gV, gs, st, rst>>
Init == /\ tip = 0 /\ app = [e \in HE |-> 0] /\ rec = {} /\ mem = {} /\ dsk = {} /\ hp = [e \in HE |-> {}]
        /\ gP = [g \in HG |-> {}] /\ gV = [g \in HG |-> {}] /\ gs = [g \in HG |-> 0] /\ st = 0 /\ rst = 0
Hon(h) == W[h] \cap HE
TipCert == mem \cup dsk
(* 终局 h = tip+1。提议者（诚实）须拿得出链尖证书；投票的诚实席须已应用 tip 并持有 P(tip)。
   作恶席的票可只发给部分人，所以先凑齐证书的是任意非空集合 M *)
Finalize == LET h == tip + 1 IN
  /\ h <= H /\ (tip > 0 => TipCert # {})
  /\ \E Q \in SUBSET W[h] : \E M \in (SUBSET Hon(h)) \ {{}} :
       /\ Cardinality(Q) >= T /\ Q \cap HE # {} /\ M \subseteq Q
       /\ \A e \in Q \cap HE : app[e] >= tip
       /\ hp' = [e \in HE |-> IF tip > 0 /\ e \in Q THEN hp[e] \cup {tip} ELSE hp[e]]
       /\ rec' = Q \cap HE /\ mem' = M
  /\ dsk' = {} /\ tip' = h /\ UNCHANGED <<app, gP, gV, gs, st, rst>>
Persist(e) == e \in mem /\ e \notin dsk /\ dsk' = dsk \cup {e} /\ UNCHANGED <<tip, app, rec, mem, hp, gP, gV, gs, st, rst>>
(* 应用链尖：旧规则在应用后即释放锁记录 *)
Apply(e) == /\ tip > 0 /\ app[e] = tip - 1 /\ (IF DiskFirst THEN e \in dsk ELSE e \in TipCert)
            /\ app' = [app EXCEPT ![e] = tip] /\ rec' = (IF Resign THEN rec ELSE rec \ {e})
            /\ UNCHANGED <<tip, mem, dsk, hp, gP, gV, gs, st, rst>>
(* 落后席：非链尖高度凭已被钉住的证书追上 *)
Catch(e) == /\ app[e] < tip - 1 /\ app' = [app EXCEPT ![e] = @ + 1] /\ UNCHANGED <<tip, rec, mem, dsk, hp, gP, gV, gs, st, rst>>
(* 链尖高度仍能出票的诚实席：尚未应用者可在后续 view 对锁定块投票；已应用者须有锁记录才可重签；
   LateVote：当时没投过票、凭他人证书应用了该块的席，也可对这个已终局的块补投 *)
Signers == {e \in Hon(tip) : app[e] < tip \/ e \in rec \/ (Resign /\ LateVote)}
Gather(e) == /\ tip > 0 /\ e \notin TipCert /\ (TipCert # {} \/ Cardinality(Signers) >= T)
             /\ mem' = mem \cup {e} /\ UNCHANGED <<tip, app, rec, dsk, hp, gP, gV, gs, st, rst>>
Restart(e) == /\ rst < MaxRestart /\ (e \in mem \/ (~PinDisk /\ hp[e] # {})) /\ rst' = rst + 1 /\ mem' = mem \ {e}
              /\ hp' = (IF PinDisk THEN hp ELSE [hp EXCEPT ![e] = {}])
              /\ UNCHANGED <<tip, app, rec, dsk, gP, gV, gs, st>>
Prune(e) == \E h \in hp[e] : /\ st >= (IF NewStamp THEN h + 1 ELSE h)
              /\ hp' = [hp EXCEPT ![e] = @ \ {h}] /\ UNCHANGED <<tip, app, rec, mem, dsk, gP, gV, gs, st, rst>>
RecvP(g) == \E h \in 1..(tip - 1) : /\ h \notin gP[g] /\ ((\E e \in HE : h \in hp[e]) \/ (\E k \in HG : h \in gP[k]))
              /\ gP' = [gP EXCEPT ![g] = @ \cup {h}] /\ UNCHANGED <<tip, app, rec, mem, dsk, hp, gV, gs, st, rst>>
RecvV(g) == /\ ~NewStamp /\ tip > 0 /\ tip \notin gV[g] /\ TipCert # {} /\ gV' = [gV EXCEPT ![g] = @ \cup {tip}]
            /\ UNCHANGED <<tip, app, rec, mem, dsk, hp, gP, gs, st, rst>>
MaySign(g, h) == IF NewStamp THEN (h = 1 \/ (h - 1) \in gP[g]) /\ (h < tip \/ TipCert # {})
                 ELSE IF h < tip THEN h \in gP[g] ELSE h \in gV[g]
Sign(g) == LET h == gs[g] + 1 IN /\ h <= tip /\ MaySign(g, h)
              /\ (~NewStamp /\ h > 1 => (h - 1) \in gP[g])
              /\ gs' = [gs EXCEPT ![g] = h] /\ UNCHANGED <<tip, app, rec, mem, dsk, hp, gP, gV, st, rst>>
Stamp == /\ st < tip /\ ByzG + Cardinality({g \in HG : gs[g] >= st + 1}) >= TG
         /\ st' = st + 1 /\ UNCHANGED <<tip, app, rec, mem, dsk, hp, gP, gV, gs, rst>>
Next == \/ Finalize
        \/ \E e \in HE : Persist(e) \/ Apply(e) \/ Catch(e) \/ Gather(e) \/ Restart(e) \/ Prune(e)
        \/ \E g \in HG : RecvP(g) \/ RecvV(g) \/ Sign(g)
        \/ Stamp
Live == /\ WF_vars(Finalize) /\ WF_vars(Stamp)
        /\ \A e \in HE : WF_vars(Persist(e)) /\ WF_vars(Apply(e)) /\ WF_vars(Catch(e)) /\ WF_vars(Gather(e))
        /\ \A g \in HG : WF_vars(RecvP(g)) /\ WF_vars(RecvV(g)) /\ WF_vars(Sign(g))
Spec == Init /\ [][Next]_vars
LSpec == Spec /\ Live
SymG == Permutations(HG)
(* 链不会因丢失链尖证书而停住 *)
TipRecoverable == tip = 0 \/ TipCert # {} \/ Cardinality(Signers) >= T
(* 已被钉住的列表永不丢 *)
NoLoss == \A h \in 1..(tip - 1) : (\E e \in HE : h \in hp[e]) \/ (\E g \in HG : h \in gP[g])
(* 入账高度所钉住的列表，由不少于 TG-ByzG 名诚实守卫者持有 *)
StampHeld == \A h \in 1..(st - 1) : Cardinality({g \in HG : h \in gP[g]}) >= TG - ByzG
Done == <>(tip = H /\ st = H)
=============================================================================

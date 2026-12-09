------------------------------- MODULE KtGen -------------------------------
(* 06.2.6：生成一轮（承诺 → 贡献 → 确认）。链上只做一件事：材料到点不齐或确认不一致即本轮作废，下一轮重来。
   链上不判谁错、不出列任何人。谁在作假由各成员按“已上链的哈希与摘要 + 作废轮公开的材料”线下认定，
   再由在任者附议换下（06.2.14）。本模型检验的是：这样认定从不指向诚实者；有人拖着不做时，
   只要附议换人，生成终会完成；不换人则可能永远完不成。

   缩小规模：3 个槽位，每把子钥 2 个持有者（每对槽位一把）。不建密码运算：信封内容与承诺是否相符在模型里
   是真值（作废后申诉人公开本轮一次性收件钥种子，任何人都可解封、逐份对哈希）。
   对手：恶意槽位可以不提交、发坏信封、扣住信封不发、乱申诉、确认错值、不确认。
   环境：网络可以丢掉任何一封信封；诚实槽位可被压住一个窗口（断网、人不在）。 *)
EXTENDS Naturals, FiniteSets

CONSTANTS Slots,
          MaxByzTotal,     \* 整个过程中出现过的恶意槽位人次上限（含换进来的）
          MaxPress,        \* 诚实槽位被压住一个窗口的次数上限
          ReceiptCheck,    \* 收方收到即逐份对链上哈希（06.2.6 第 2 步）
          DigestFirst,     \* 发送方先把信封摘要上链，内容由此钉死；负控 FALSE = 事后无从认定
          VoteOn           \* 在任者附议换下被认定者与一再缺席者；负控 FALSE

VARIABLES phase, byzS, byzUsed, comm, env, got, pend, posted, conf, absent, cited, honestCited, pressed, nPress
vars == <<phase, byzS, byzUsed, comm, env, got, pend, posted, conf, absent, cited, honestCited, pressed, nPress>>
Pairs == {<<i, j>> \in Slots \X Slots : i # j}
Hon(s) == s \notin byzS

Fresh == /\ comm' = [s \in Slots |-> FALSE]
         /\ env' = [p \in Pairs |-> "none"] /\ got' = [p \in Pairs |-> FALSE]
         /\ pend' = [p \in Pairs |-> FALSE] /\ posted' = [p \in Pairs |-> FALSE]
         /\ conf' = [s \in Slots |-> "none"] /\ pressed' = {}

Init == /\ phase = "commit" /\ honestCited = FALSE
        /\ byzS \in {B \in SUBSET Slots : Cardinality(B) <= MaxByzTotal}
        /\ byzUsed = Cardinality(byzS)
        /\ comm = [s \in Slots |-> FALSE]
        /\ env = [p \in Pairs |-> "none"] /\ got = [p \in Pairs |-> FALSE]
        /\ pend = [p \in Pairs |-> FALSE] /\ posted = [p \in Pairs |-> FALSE]
        /\ conf = [s \in Slots |-> "none"]
        /\ absent = {} /\ cited = {} /\ pressed = {} /\ nPress = 0

(* 本轮作废。B = 按公开材料可被认定作假的槽位（可空）；A = 本轮缺席的槽位（链上可见，可空） *)
Void(B, A) ==
    /\ cited' = cited \cup B /\ honestCited' = (honestCited \/ \E s \in B : Hon(s))
    /\ absent' = absent \cup A
    /\ phase' = "commit" /\ Fresh
    /\ UNCHANGED <<byzS, byzUsed, nPress>>

(* 附议换人：被认定作假者，或缺席过而至今不见人的。诚实者被压住之后会回来，不在此列。
   换进来的人可能仍是恶意的，直到人次用完。 *)
VoteOut(s) ==
    /\ VoteOn /\ phase = "commit" /\ (s \in cited \/ (s \in absent /\ ~Hon(s)))
    /\ \E nb \in BOOLEAN :
         /\ nb => byzUsed < MaxByzTotal
         /\ byzS' = (IF nb THEN byzS \cup {s} ELSE byzS \ {s})
         /\ byzUsed' = (IF nb THEN byzUsed + 1 ELSE byzUsed)
    /\ cited' = cited \ {s} /\ absent' = absent \ {s}
    /\ Fresh /\ UNCHANGED <<phase, honestCited, nPress>>

Press(s) == /\ phase = "commit" /\ Hon(s) /\ ~comm[s] /\ s \notin pressed /\ nPress < MaxPress
            /\ pressed' = pressed \cup {s} /\ nPress' = nPress + 1
            /\ UNCHANGED <<phase, byzS, byzUsed, comm, env, got, pend, posted, conf, absent, cited, honestCited>>
Commit(s) == /\ phase = "commit" /\ ~comm[s] /\ s \notin pressed
             /\ comm' = [comm EXCEPT ![s] = TRUE]
             /\ UNCHANGED <<phase, byzS, byzUsed, env, got, pend, posted, conf, absent, cited, honestCited, pressed, nPress>>
(* 承诺窗口到点：有缺席即作废 *)
CloseCommit == /\ phase = "commit" /\ \A s \in Slots : Hon(s) => (comm[s] \/ s \in pressed)
               /\ IF \E s \in Slots : ~comm[s]
                  THEN Void({}, {s \in Slots : ~comm[s]})
                  ELSE /\ phase' = "contrib"
                       /\ UNCHANGED <<byzS, byzUsed, comm, env, got, pend, posted, conf, absent, cited, honestCited, pressed, nPress>>

(* 贡献：发送方先把信封摘要上链，再走链下通道发出；网络可能丢 *)
Send(i, j, c, d) ==
    /\ phase = "contrib" /\ env[<<i, j>>] = "none"
    /\ c \in (IF Hon(i) THEN {"good"} ELSE {"good", "bad"})
    /\ d \in BOOLEAN
    /\ env' = [env EXCEPT ![<<i, j>>] = c] /\ got' = [got EXCEPT ![<<i, j>>] = d]
    /\ UNCHANGED <<phase, byzS, byzUsed, comm, pend, posted, conf, absent, cited, honestCited, pressed, nPress>>
(* “未收到”：收方在链上提出，发送方把该信封上链即了结；不上链则本轮作废、发送方记缺席 *)
ComplainUnreceived(j, i) ==
    /\ phase = "contrib" /\ env[<<i, j>>] # "none" /\ ~pend[<<i, j>>] /\ ~posted[<<i, j>>]
    /\ (Hon(j) => ~got[<<i, j>>])
    /\ pend' = [pend EXCEPT ![<<i, j>>] = TRUE]
    /\ UNCHANGED <<phase, byzS, byzUsed, comm, env, got, posted, conf, absent, cited, honestCited, pressed, nPress>>
Post(i, j) ==
    /\ phase = "contrib" /\ pend[<<i, j>>] /\ ~posted[<<i, j>>]
    /\ posted' = [posted EXCEPT ![<<i, j>>] = TRUE] /\ got' = [got EXCEPT ![<<i, j>>] = TRUE]
    /\ UNCHANGED <<phase, byzS, byzUsed, comm, env, pend, conf, absent, cited, honestCited, pressed, nPress>>
PostTimeout(i, j) ==
    /\ phase = "contrib" /\ pend[<<i, j>>] /\ ~posted[<<i, j>>] /\ ~Hon(i)
    /\ Void({}, {i})
(* “内容不符”：收方不确认，本轮作废；收方公开本轮一次性收件钥种子与信封，任何人解封、逐份对链上哈希：
   信封与上链摘要相符而内容与哈希不符 ⇒ 认定发送方；全部相符 ⇒ 认定申诉人。
   没有“摘要先上链”时，发送方可抵赖“那不是我发的”，认定不成立（负控）：此时按申诉人所说认定。 *)
ComplainContent(j, i) ==
    /\ phase = "contrib" /\ got[<<i, j>>]
    /\ (Hon(j) => (ReceiptCheck /\ env[<<i, j>>] = "bad"))
    /\ Void({IF DigestFirst THEN (IF env[<<i, j>>] = "bad" THEN i ELSE j) ELSE i}, {})

ToConfirm ==
    /\ phase = "contrib"
    /\ \A p \in Pairs : Hon(p[2]) => (got[p] /\ (ReceiptCheck => env[p] = "good"))
    /\ \A p \in Pairs : env[p] # "none"
    /\ phase' = "confirm"
    /\ UNCHANGED <<byzS, byzUsed, comm, env, got, pend, posted, conf, absent, cited, honestCited, pressed, nPress>>
(* 确认：诚实者按收到的贡献合成种子并提交承诺；收下过坏信封而未申诉的，合成值就是错的 *)
Confirm(s, c) ==
    /\ phase = "confirm" /\ conf[s] = "none"
    /\ c \in (IF Hon(s)
              THEN {IF \A i \in Slots \ {s} : env[<<i, s>>] = "good" THEN "right" ELSE "wrong"}
              ELSE {"right", "wrong"})
    /\ conf' = [conf EXCEPT ![s] = c]
    /\ UNCHANGED <<phase, byzS, byzUsed, comm, env, got, pend, posted, absent, cited, honestCited, pressed, nPress>>
(* 确认窗口到点：不一致或不齐即作废。不一致时该把子钥的持有者各自公开对它的贡献值，
   任何人可重算：确认值与重算值不同者被认定 *)
CloseConfirm ==
    /\ phase = "confirm" /\ \A s \in Slots : Hon(s) => conf[s] # "none"
    /\ LET wrongS == {s \in Slots : conf[s] = "wrong"}
           noneS  == {s \in Slots : conf[s] = "none"} IN
       IF wrongS # {} \/ noneS # {} THEN Void(wrongS, noneS)
       ELSE /\ phase' = "done"
            /\ UNCHANGED <<byzS, byzUsed, comm, env, got, pend, posted, conf, absent, cited, honestCited, pressed, nPress>>

Next ==
    \/ CloseCommit \/ ToConfirm \/ CloseConfirm
    \/ \E s \in Slots : Commit(s) \/ Press(s) \/ VoteOut(s) \/ (\E c \in {"right", "wrong"} : Confirm(s, c))
    \/ \E p \in Pairs : (\E c \in {"good", "bad"}, d \in BOOLEAN : Send(p[1], p[2], c, d))
                        \/ ComplainUnreceived(p[2], p[1]) \/ Post(p[1], p[2]) \/ PostTimeout(p[1], p[2])
                        \/ ComplainContent(p[2], p[1])

HonestFair ==
    /\ WF_vars(CloseCommit) /\ WF_vars(ToConfirm) /\ WF_vars(CloseConfirm)
    /\ \A s \in Slots : /\ WF_vars(Hon(s) /\ Commit(s))
                        /\ WF_vars(Hon(s) /\ \E c \in {"right", "wrong"} : Confirm(s, c))
                        /\ SF_vars(VoteOut(s))
    /\ \A p \in Pairs : /\ WF_vars(\E c \in {"good", "bad"}, d \in BOOLEAN : Send(p[1], p[2], c, d))
                        /\ WF_vars(Hon(p[2]) /\ ComplainUnreceived(p[2], p[1]))
                        /\ WF_vars(Hon(p[1]) /\ Post(p[1], p[2]))
                        /\ WF_vars(PostTimeout(p[1], p[2]))
                        /\ WF_vars(Hon(p[2]) /\ ComplainContent(p[2], p[1]))
Spec == Init /\ [][Next]_vars
FairSpec == Spec /\ HonestFair
----------------------------------------------------------------------------
(* B1 按公开材料的认定从不指向诚实槽位（网络任意丢信封、诚实槽位被压住亦然） *)
HonestNeverCited == ~honestCited
(* B2 生成完成时，各槽位的确认一致且正确 *)
DoneIsRight == phase = "done" => \A s \in Slots : conf[s] = "right"
(* B3 被压住的诚实槽位只记缺席，不会因此被换下（VoteOut 的前置不含它）；链上没有任何自动出列 *)
(* LB 诚实者照做、在任者对被认定者与不见人者附议换人，生成最终完成 *)
EventuallyDone == <>(phase = "done")
=============================================================================

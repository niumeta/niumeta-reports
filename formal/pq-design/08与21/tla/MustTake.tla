------------------------------ MODULE MustTake ------------------------------
(* 08a.2.24 必收件：作恶在席不足以分叉、却足以否决任何诚实提案（129 席的 31–68 席）时，能不能把某人的续期交易一直挡在块外。
   一步一拍。H 诚实在席；凑提交证另需 Need 名诚实席（作恶席自己的票不够）。一件必收件，发起人可给不同人发两个版本。
   hold[s] 首次持有的拍；seal[s] 封进自己的批的拍（持有满 W 拍还没入块就封）；诚实席的批下一拍人人落盘、人人可装。
   诚实提议者装入一切可装的必收件；诚实席：自己的批封出满 S 拍后，不投不收它的新建块。
   开关：Refuse 到期不投；ByKind 按（发起人、种类）判，有一笔即可（FALSE = 须是本席持有的那一笔）；
         BySeal 从封进自己的批起算（FALSE = 持有满 W 拍就不投，不管别人拿不拿得到） *)
EXTENDS Naturals, FiniteSets
CONSTANTS H, Need, W, S, MaxT, Refuse, ByKind, BySeal
VARIABLES t, hold, ver, seal, done, refused, late
vars == <<t, hold, ver, seal, done, refused, late>>
No == 99
Init == /\ t = 0 /\ hold = [s \in H |-> No] /\ ver = [s \in H |-> 0] /\ seal = [s \in H |-> No]
        /\ done = FALSE /\ refused = FALSE /\ late = FALSE
Held == {s \in H : hold[s] # No}
(* 可装的版本：某诚实席上一拍或更早封出的 *)
Ready == {ver[s] : s \in {x \in H : seal[x] < t}}
Oblig(s, inc) == /\ Refuse /\ IF BySeal THEN seal[s] # No /\ seal[s] + S <= t ELSE hold[s] # No /\ hold[s] + W <= t
                 /\ IF ByKind THEN inc = 0 ELSE inc # ver[s]
Beat ==
  /\ t < MaxT /\ ~done
  (* 发起人（或作恶席）此拍把某个版本交给任意几席；另，诚实席封出的批下一拍人人持有 *)
  /\ \E G \in SUBSET (H \ Held) : \E v \in [G -> {1, 2}] :
     LET h1 == [s \in H |-> IF s \in G THEN t ELSE IF hold[s] = No /\ Ready # {} THEN t ELSE hold[s]]
         v1 == [s \in H |-> IF s \in G THEN v[s] ELSE IF hold[s] = No /\ Ready # {} THEN CHOOSE x \in Ready : TRUE ELSE ver[s]] IN
     /\ hold' = h1 /\ ver' = v1
     /\ seal' = [s \in H |-> IF seal[s] = No /\ h1[s] # No /\ h1[s] + W <= t THEN t ELSE seal[s]]
  (* 提议者：诚实则装一个可装的版本；作恶则装或不装 *)
  /\ \E hon \in BOOLEAN : \E inc \in (IF hon THEN (IF Ready = {} THEN {0} ELSE Ready) ELSE {0, 1, 2}) :
     LET V == {s \in H : ~Oblig(s, inc)} IN
     /\ refused' = (refused \/ (hon /\ V # H))
     /\ \/ UNCHANGED <<done, late>>                                        (* 作恶席否决，本拍落空 *)
        \/ /\ Cardinality(V) >= Need
           /\ IF inc # 0 THEN done' = TRUE /\ UNCHANGED late
              ELSE done' = FALSE /\ late' = (late \/ \A s \in H : hold[s] # No /\ hold[s] + W + S <= t)   (* 不含它的块终局了 *)
  /\ t' = t + 1
Spec == Init /\ [][Beat]_vars
(* 人人持有满 W + S 拍之后，没有不收它的块能终局 *)
NotCensored == ~late
(* 诚实提议者的块不会因本规则被诚实席拒投 *)
HonestNotRefused == ~refused
=============================================================================

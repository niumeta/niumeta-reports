------------------------------ MODULE BeaconElig ------------------------------
(* 21 §2.3：可选集合的取值时点。对手在块 c 里能放“改变可选资格”的交易（重登锚、停用、令人失约）。
   对手在块 c 提出之时已知的种子：已揭示到 c-1，再加从 c 起连续 Run 个作恶贡献者自己的值。
   seed_g 由贡献 <= g-L 决定；高度 h 的出块者取 seed_{h-1}，所以 c + Run - 1 >= h-1-L 时对手已知选席结果。
   D = 可选集合取自多少块之前的块末状态：E(h) 取高度 h-D 的块末。Sel = "mod" | "min"。 *)
EXTENDS Naturals
CONSTANTS L, D, MaxH, MaxRun
VARIABLES c, run, hit
Init == c = 1 /\ run = 0 /\ hit = FALSE
Adv == run < MaxRun /\ run' = run + 1 /\ UNCHANGED <<c, hit>>
Block == c < MaxH /\ c' = c + 1 /\ run' = (IF run > 0 THEN run - 1 ELSE 0) /\ UNCHANGED hit
(* 在块 c 内改资格，影响某高度 h 的集合，而 h 的选席结果此时已知 *)
Grind == /\ LET h == c + D IN c + run - 1 >= h - 1 - L
         /\ hit' = TRUE /\ UNCHANGED <<c, run>>
Next == Adv \/ Block \/ Grind
Spec == Init /\ [][Next]_<<c, run, hit>>
EFrozen == ~hit
=============================================================================

---- MODULE MCpre ----
EXTENDS PrefixCover
\* 高度 1 的组 a1..a4 中 a3、a4 长期离线：凑不齐 3 家，只能由高度 2 的组覆盖。
\* 高度 2 的组 b1、b2、b3 加拜占庭 bz。
GroupDef == <<{"a1","a2","a3","a4"}, {"b1","b2","b3","bz"}>>
GuardsDef == {"a1","a2","a3","a4","b1","b2","b3","bz"}
====

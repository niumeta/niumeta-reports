#!/bin/bash
# TLA-14 C.2 #3d: dedup keys and ignored records on CoreV19CursorK - two REAL records of one key in transit (DUP = 2), tenure marker
# with the cursor, IgnMode "adv" (v19 text: an ignored record moves cursor and marker) against "hold" (it does not).
cd 〈模型目录〉/v19; export TMO=${TMO:-2400}
Ck() { ./cur19k.sh "$@"; }
IC=TypeOK,InvCursorReachable,InvNoFakeEffect,InvEffMono,InvNoStaleRegFact
IM=InvMarkSync,InvNoStaleAfterSeen,InvCurSeen
# ---- regression: DUP = 1, "adv" = CoreV18CursorK (K18_all3_samekey_live 514 936; K18r_all3_live 514 936)
SPECNAME=FairSpec Ck K19r_all3_samekey_live $IC PImportLive 'CurMode="all3"' 'Mode={"room"}' FKEY=1
SPECNAME=FairSpec Ck K19r_all3_live $IC PImportLive 'CurMode="all3"' 'Mode={"room"}' FKEY=0
C() { python3 cmp19.py "$@" | while read -r l; do echo "$(date +%H:%M:%S) NOTE cmp $l" >> results.log; done; }
C K19r_all3_samekey_live=K18_all3_samekey_live K19r_all3_live=K18r_all3_live
# ---- negative control: key occupied at the in-block acceptance (K18n_all3_samekey_keyaccept_live), with DUP = 1 and 2
SPECNAME=FairSpec Ck K19n_samekey_keyaccept_live "" PImportLive 'CurMode="all3"' 'Mode={"room", "key_accept"}' FKEY=1
SPECNAME=FairSpec Ck K19n_dup2_samekey_keyaccept_live "" PImportLive 'CurMode="all3"' 'Mode={"room", "key_accept"}' FKEY=1 DUP=2
# ---- probes (violated = reachable): two real same-key records in transit; the later one ignored; voids
Ck K19p_dup2_transit ProbeNoDupTransit "" DUP=2
Ck K19p_dup2_ignored ProbeNoDupIgnored "" DUP=2
Ck K19p_dup2_drop ProbeNoDrop "" DUP=2
# ---- v19 text ("adv"), DUP = 2: safety (plain Spec, no "room") and liveness
Ck K19_dup2_adv $IC,$IM CurMono DUP=2
SPECNAME=FairSpec Ck K19_dup2_adv_live $IC,$IM PImportLive DUP=2 'Mode={"room"}' FKEY=1
SPECNAME=FairSpec Ck K19_dup2_adv_sorted_live $IC,$IM PImportLive DUP=2 'Mode={"room", "sorted"}' FKEY=1
Ck K19_dup2_adv_sw2 $IC,$IM CurMono DUP=2 SW=2 SW2=4
# ---- the other choice ("hold"): the same properties, each on its own so that every verdict is reported
Ck K19o_dup2_hold_ic $IC CurMono DUP=2 'IgnMode="hold"'
Ck K19o_dup2_hold_marksync InvMarkSync "" DUP=2 'IgnMode="hold"'
Ck K19o_dup2_hold_curseen InvCurSeen "" DUP=2 'IgnMode="hold"'
Ck K19o_dup2_hold_staleseen InvNoStaleAfterSeen "" DUP=2 'IgnMode="hold"'
SPECNAME=FairSpec Ck K19o_dup2_hold_live $IC PImportLive DUP=2 'Mode={"room"}' 'IgnMode="hold"' FKEY=1
# with one record per key the two choices cannot differ (nothing is ever ignored): same graph
Ck K19o_dup1_hold $IC,$IM CurMono 'IgnMode="hold"'
Ck K19o_dup1_adv $IC,$IM CurMono

#!/bin/bash
# TLA-14 C.2 #3d, re-cut of list 25 from K19_dup2_adv on: two REAL records of one key in transit (DUP = 2) in configurations that
# can be exhausted - Mode "noseq" (no acceptance sequence number in the records), NMAX 5, two or three keys; one small configuration
# with the sequence numbers kept.  The regression is repeated on the edited module (noseq off = round 13).
cd 〈模型目录〉/v19; export TMO=${TMO:-1800}
Ck() { ./cur19k.sh "$@"; }
IC=TypeOK,InvCursorReachable,InvNoFakeEffect,InvEffMono,InvNoStaleRegFact
IM=InvMarkSync,InvNoStaleAfterSeen,InvCurSeen
C() { python3 cmp19.py "$@" | while read -r l; do echo "$(date +%H:%M:%S) NOTE cmp $l" >> results.log; done; }
SPECNAME=FairSpec Ck K19r2_all3_samekey_live $IC PImportLive 'CurMode="all3"' 'Mode={"room"}' FKEY=1
C K19r2_all3_samekey_live=K18_all3_samekey_live
B='NMAX=5 ND=2 SW=2 DUP=2'
# ---- probes
Ck K19p_ns_dup_ignored ProbeNoDupIgnored "" $B 'Mode={"noseq"}'
Ck K19p_ns_drop ProbeNoDrop "" $B 'Mode={"noseq"}'
# ---- negative control with two real records per key
SPECNAME=FairSpec Ck K19n_ns_keyaccept_live "" PImportLive $B 'Mode={"noseq", "room", "key_accept"}' FKEY=1
# ---- v19 text ("adv"): safety and liveness
Ck K19_ns_adv $IC,$IM CurMono $B 'Mode={"noseq"}' FKEY=1
SPECNAME=FairSpec Ck K19_ns_adv_live $IC,$IM PImportLive $B 'Mode={"noseq", "room"}' FKEY=1
SPECNAME=FairSpec Ck K19_ns_adv_sorted_live $IC,$IM PImportLive $B 'Mode={"noseq", "room", "sorted"}' FKEY=1
Ck K19_ns_adv_sw2 $IC,$IM CurMono NMAX=5 ND=2 SW=2 SW2=4 DUP=2 'Mode={"noseq"}' FKEY=1
Ck K19_ns_adv_nd3 $IC,$IM CurMono NMAX=5 ND=3 SW=2 DUP=2 'Mode={"noseq"}' FKEY=1
Ck K19_seq_adv_small $IC,$IM CurMono NMAX=4 ND=2 SW=2 DUP=2 FKEY=1
# ---- the other choice ("hold"), each property on its own
Ck K19o_ns_hold_ic $IC CurMono $B 'Mode={"noseq"}' 'IgnMode="hold"' FKEY=1
Ck K19o_ns_hold_marksync InvMarkSync "" $B 'Mode={"noseq"}' 'IgnMode="hold"' FKEY=1
Ck K19o_ns_hold_curseen InvCurSeen "" $B 'Mode={"noseq"}' 'IgnMode="hold"' FKEY=1
Ck K19o_ns_hold_staleseen InvNoStaleAfterSeen "" $B 'Mode={"noseq"}' 'IgnMode="hold"' FKEY=1
SPECNAME=FairSpec Ck K19o_ns_hold_live $IC PImportLive $B 'Mode={"noseq", "room"}' 'IgnMode="hold"' FKEY=1
# with one record per key nothing is ever ignored: the two choices give the same graph
Ck K19o_dup1_hold $IC,$IM CurMono 'IgnMode="hold"'
Ck K19o_dup1_adv $IC,$IM CurMono
C K19o_dup1_hold=K19o_dup1_adv

#!/bin/bash
# TLA-14 C.2 #3: the round-13 mutation set (list 50) on the v19 module - every one of the eight invariants keeps a negative control
# that is found, in a configuration that can reach the mutation (TLA-13 4.4: block height 5 for the timeout, two forced debits for
# del_at_zero).  v19 text otherwise (NS = 1; NFQ = 1 and HotOn where it costs nothing).
cd 〈模型目录〉/v19; export TMO=${TMO:-1200}
H() { ./hold19.sh "$@"; }
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
B4='HMAX=4'
N() { local n=$1 inv=$2 mode=$3; shift 3; H "$n" "$inv" "" $B4 "Mode={$mode}" "$@"; }
N H19n_a_no_travel InvForgedContained '"no_travel"'
N H19n_a_sys_no_lock InvForgedContained '"sys_no_lock"' SysOn=TRUE Rogue=FALSE OldPost=FALSE EMAX=0 StallOn=FALSE
N H19n_a_del_at_zero_fdeb2 InvNoOrphanShare '"del_at_zero"' FDEB=2 Rogue=FALSE OldPost=FALSE EMAX=0
N H19n_a_del_at_zero_forged_fdeb2 InvForgedContained '"del_at_zero"' FDEB=2 Rogue=FALSE OldPost=FALSE EMAX=0
N H19n_a_per_record InvNoOrphanShare '"per_record"' Rogue=FALSE OldPost=FALSE EMAX=0
N H19n_spend_held InvHeldNotSpent '"spend_held"'
N H19n_no_cover InvUnlockNeedsCover '"no_cover"'
H H19n_timeout_unlock_h5 InvUnlockNeedsCover "" HMAX=5 'Mode={"timeout_unlock"}'
N H19n_need_new_fact InvUnlockContinues '"need_new_fact"'
N H19n_exit_spendable InvExitIncludesHeld '"exit_spendable"'
H H19n_prelatch_expcap InvForgedContained "" $B4 ExpCap=TRUE
H H19n_latch_bothcap InvForgedContained "" $B4 Latch=TRUE ExpCap=TRUE GuaCap=TRUE
H H19n_exit_forged_expcap InvExitNoForged "" $B4 ExpCap=TRUE
H H19n_after_swap_adef InvUnlockAfterSwap "" $B4 ADef=TRUE Rogue=FALSE OldPost=FALSE OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE
H H19p_unlock ProbeNoUnlock "" $B4
H H19p_share_unlock ProbeNoShareUnlock "" $B4
H H19p_share_moved ProbeNoShareMoved "" $B4 FDEB=2 Rogue=FALSE OldPost=FALSE EMAX=0
# positives of list 50 that exercise shares / latch on the v19 module
H H19_share_fdeb2 TypeOK,$I8 "" $B4 FDEB=2 Rogue=FALSE OldPost=FALSE EMAX=0
H H19_share_sys TypeOK,$I8 "" $B4 FDEB=2 SysOn=TRUE Rogue=FALSE OldPost=FALSE EMAX=0 StallOn=FALSE
H H19_share_ku2 TypeOK,$I8 "" $B4 KU=2 FDEB=2 Rogue=FALSE OldPost=FALSE EMAX=0
H H19_text_latch $I8 "" $B4 Latch=TRUE NFQ=1 HotOn=TRUE
H H19_text_latch_expcap $I8 "" $B4 Latch=TRUE ExpCap=TRUE
H H19_text_latch_guacap $I8 "" $B4 Latch=TRUE GuaCap=TRUE
PROPS=x H H19_text_curmono TypeOK CurMono $B4 NFQ=1 HotOn=TRUE

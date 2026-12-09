#!/bin/bash
# C.2 #3 (v17): deposits usable only after review, LITERAL text of 10.4 v17 (module CoreV17Hold, written this round).
# Base configuration: 2 mints of 2 units (at most 1 forged), height up to HMAX = 4 (5 where noted), import delay 1 block,
# one user operation, one forced debit, K_UNLOCK = 1; adversary: foreign contract X, registry A emitting while replaced,
# one registry swap (EMAX = 1), stall, exit.  Names: H17_ positive, H17n_ negative control / mutation (must be found),
# H17x_ literal text where a property FAILS (finding), H17c_ candidate fix, H17o_ observation, H17p_ probe (reachable).
cd 〈模型目录〉/v17; export TMO=${TMO:-1200}
H() { ./hold17.sh "$@"; }
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap
B4='HMAX=4'
# ---- (1) text positives, premise of 10.4 (no registry exports a wrong fact while current)
H H17_text TypeOK,$I8 "" $B4
PROPS=CurMono H H17_text_curmono TypeOK CurMono $B4
H H17_text_latch $I8 "" $B4 Latch=TRUE
H H17_text_latch_expcap $I8 "" $B4 Latch=TRUE ExpCap=TRUE
H H17_text_latch_guacap $I8 "" $B4 Latch=TRUE GuaCap=TRUE
H H17_text_dly2 $I8 "" $B4 DLY=2
H H17_text_nf2 $I8 "" $B4 NF=2
# shares: second forced debit (a share moves on), system account as receiver, K_UNLOCK = 2
H H17_share_fdeb2 TypeOK,$I8 "" $B4 FDEB=2 Rogue=FALSE OldPost=FALSE EMAX=0
H H17_share_sys TypeOK,$I8 "" $B4 FDEB=2 SysOn=TRUE Rogue=FALSE OldPost=FALSE EMAX=0 StallOn=FALSE
H H17_share_ku2 TypeOK,$I8 "" $B4 KU=2 FDEB=2 Rogue=FALSE OldPost=FALSE EMAX=0
H H17_share_nd3_ku2 TypeOK,$I8 "" $B4 ND=3 NOM=1 KU=2 FDEB=2 OPS=0 Rogue=FALSE OldPost=FALSE EMAX=0 StallOn=FALSE ExitOn=FALSE
# ---- (2) share / unlock mutations (must be found)
N() { local n=$1 inv=$2 mode=$3; shift 3; H "$n" "$inv" "" $B4 "Mode={$mode}" "$@"; }
N H17n_a_no_travel InvForgedContained '"no_travel"'
N H17n_a_sys_no_lock InvForgedContained '"sys_no_lock"' SysOn=TRUE Rogue=FALSE OldPost=FALSE EMAX=0 StallOn=FALSE
N H17o_a_sys_no_lock_users InvForgedContained '"sys_no_lock"' Rogue=FALSE OldPost=FALSE EMAX=0 StallOn=FALSE
N H17n_a_del_at_zero InvNoOrphanShare '"del_at_zero"' Rogue=FALSE OldPost=FALSE EMAX=0
N H17n_a_del_at_zero_forged InvForgedContained '"del_at_zero"' Rogue=FALSE OldPost=FALSE EMAX=0
N H17n_a_per_record InvNoOrphanShare '"per_record"' Rogue=FALSE OldPost=FALSE EMAX=0
N H17n_spend_held InvHeldNotSpent '"spend_held"'
N H17n_no_cover InvUnlockNeedsCover '"no_cover"'
N H17n_timeout_unlock InvUnlockNeedsCover '"timeout_unlock"'
N H17n_need_new_fact InvUnlockContinues '"need_new_fact"'
N H17n_exit_spendable InvExitIncludesHeld '"exit_spendable"'
H H17n_prelatch_expcap InvForgedContained "" $B4 ExpCap=TRUE
H H17n_latch_bothcap InvForgedContained "" $B4 Latch=TRUE ExpCap=TRUE GuaCap=TRUE
H H17n_exit_forged_expcap InvExitNoForged "" $B4 ExpCap=TRUE
N H17o_forced_spendable_only $I8 '"forced_spendable_only"'
# probes
H H17p_unlock ProbeNoUnlock "" $B4
H H17p_share_unlock ProbeNoShareUnlock "" $B4
H H17p_share_moved ProbeNoShareMoved "" $B4 FDEB=2 Rogue=FALSE OldPost=FALSE EMAX=0
H H17p_two_unlocks_ku2 ProbeNoTwoUnlocks "" $B4 KU=2 Rogue=FALSE OldPost=FALSE EMAX=0
# ---- (3) source / import cursor (10.4 (3)(c) v17)
N H17n_src_anysrc_by_shard InvUnlockNeedsCover '"anysrc", "cov_by_shard"'
N H17o_src_anysrc_literal InvUnlockNeedsCover '"anysrc"'
N H17o_src_anysrc_read_cur $I8 '"anysrc", "read_cur"'
# the predecessor exported an oversized fact while current (ADef); one swap
AD='ADef=TRUE Rogue=FALSE OldPost=FALSE OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE'
H H17_cur_newfact InvCoverAfterNewFact "" $B4 $AD
N H17n_cur_nocursor InvCoverAfterNewFact '"nocursor"' $AD
N H17n_b_by_shard_adef InvCoverAfterNewFact '"cov_by_shard"' $AD
# ---- (4) the key of bal_cov_v1 (10.4 (2) v17), one swap
H H17x_b_after_swap InvUnlockAfterSwap "" $B4 $AD
H H17x_b_after_seen_swap InvCoverAfterSeenSwap "" $B4 $AD
N H17o_b_read_cur InvUnlockAfterSwap,InvCoverAfterNewFact,InvCoverAfterSeenSwap '"read_cur"' $AD
N H17c_b_kreg $IK '"kreg"' $AD
N H17o_b_kreg_after_swap InvUnlockAfterSwap '"kreg"' $AD
N H17c_b_tenure $IK '"tenure"' $AD
# ---- (5) ABA (A -> B -> A), EMAX = 2
A2='EMAX=2 OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE'
N H17x_aba_kreg_adef $IK '"kreg"' $A2 ADef=TRUE Rogue=FALSE OldPost=FALSE
N H17x_aba_kreg_oldpost InvUnlockNeedsCover '"kreg"' $A2 Rogue=FALSE
H H17p_aba_era2_unlock ProbeNoEra2Unlock "" $B4 $A2 Rogue=FALSE OldPost=FALSE
# ---- (6) the whole text / the candidate at the larger height
H H17_text_h5 TypeOK,$I8 "" HMAX=5
N H17c_text_tenure_h5 TypeOK,$I8 '"tenure"' HMAX=5
N H17c_tenure_all TypeOK,$I8,$IK '"tenure"' $B4 EMAX=2 ADef=FALSE FDEB=1 OPS=1

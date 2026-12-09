#!/bin/bash
# C.2 #10: deposits usable only after review (10.4 v16) + decisions (a) / (b) of handover 1.116.  Module CoreV16Hold.
cd 〈模型目录〉/v16; export TMO=1200
ALL=TypeOK,InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
# ---- positive: the v16 text with (a) and (b); release predicate before / after the latch
./hold16.sh H16_text $ALL ""
./hold16.sh H16_text_latch $ALL "" Latch=TRUE
./hold16.sh H16_text_latch_expcap $ALL "" Latch=TRUE ExpCap=TRUE
./hold16.sh H16_text_latch_guacap $ALL "" Latch=TRUE GuaCap=TRUE
./hold16.sh H16_text_dly2 $ALL "" DLY=2 HMAX=6
./hold16.sh H16_text_nd3 $ALL "" ND=3 NOM=1 HMAX=6
./hold16.sh H16_text_nd3_nom2 $ALL "" ND=3 HMAX=5 OPS=1
./hold16.sh H16_text_nf2 $ALL "" NF=2
# the v16 TEXT without the two decisions (what (a) / (b) are for)
./hold16.sh H16n_a_no_travel TypeOK,InvForgedContained "" 'Mode={"no_travel"}'
./hold16.sh H16o_a_no_travel_rest TypeOK,InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues "" 'Mode={"no_travel"}'
./hold16.sh H16n_b_by_shard_adef TypeOK,InvUnlockAfterSwap "" 'Mode={"cov_by_shard"}' ADef=TRUE
./hold16.sh H16_b_by_reg_adef TypeOK,InvUnlockAfterSwap,InvHeldNotSpent,InvExitIncludesHeld,InvUnlockContinues "" ADef=TRUE
./hold16.sh H16_text_by_shard $ALL "" 'Mode={"cov_by_shard", "no_travel"}' NF=0
./hold16.sh H16_by_shard_only $ALL "" 'Mode={"cov_by_shard"}'
# ---- forged source (M-3): events of a foreign contract / of the replaced registry
./hold16.sh H16n_src_anysrc_by_shard TypeOK,InvUnlockNeedsCover "" 'Mode={"anysrc", "cov_by_shard"}'
./hold16.sh H16n_src_anysrc_by_shard_forged TypeOK,InvForgedContained "" 'Mode={"anysrc", "cov_by_shard"}'
./hold16.sh H16n_src_anysrc_oldreg_only TypeOK,InvUnlockNeedsCover "" 'Mode={"anysrc", "cov_by_shard"}' Rogue=FALSE
./hold16.sh H16n_src_anysrc_rogue_only TypeOK,InvUnlockNeedsCover "" 'Mode={"anysrc", "cov_by_shard"}' OldReg=FALSE
./hold16.sh H16o_src_anysrc_by_reg $ALL "" 'Mode={"anysrc"}'
./hold16.sh H16o_src_emit_time $ALL "" 'Mode={"emit_time"}'
./hold16.sh H16o_src_emit_time_by_shard $ALL "" 'Mode={"emit_time", "cov_by_shard"}'
# ---- the other negatives
./hold16.sh H16n_spend_held TypeOK,InvHeldNotSpent "" 'Mode={"spend_held"}'
./hold16.sh H16n_no_cover TypeOK,InvUnlockNeedsCover "" 'Mode={"no_cover"}'
./hold16.sh H16n_timeout_unlock TypeOK,InvUnlockNeedsCover "" 'Mode={"timeout_unlock"}'
./hold16.sh H16n_need_new_fact TypeOK,InvUnlockContinues "" 'Mode={"need_new_fact"}'
./hold16.sh H16n_exit_spendable TypeOK,InvExitIncludesHeld "" 'Mode={"exit_spendable"}'
./hold16.sh H16n_prelatch_expcap TypeOK,InvForgedContained "" ExpCap=TRUE
./hold16.sh H16n_latch_bothcap TypeOK,InvForgedContained "" Latch=TRUE ExpCap=TRUE GuaCap=TRUE
./hold16.sh H16n_exit_forged_expcap TypeOK,InvExitNoForged "" ExpCap=TRUE
# ---- probes (violated = reachable): unlocks happen at all; two unlocks from one fact in successive blocks
./hold16.sh H16p_unlock TypeOK,ProbeNoUnlock ""
./hold16.sh H16p_two_unlocks TypeOK,ProbeNoTwoUnlocks "" Rogue=FALSE OldReg=FALSE SwapOn=FALSE NF=0
MCEXTRA='ProbeNoHeldAtReceiver == ~(\E r \in recs : r.fg /\ \E q \in recs : q.id = r.id /\ q.p # r.p)' ./hold16.sh H16p_travel TypeOK,ProbeNoHeldAtReceiver ""
# forced debit v15 (spendable only): nothing breaks, the debit simply cannot use held funds
./hold16.sh H16o_forced_spendable_only $ALL "" 'Mode={"forced_spendable_only"}'

#!/bin/bash
# round 12: compact counterexamples -> traces/ (python only, no JVM; run after the lists)
cd "$(dirname "$0")"
T() { [ -f "runs/$1/tlc.log" ] && grep -q "^State 1:" "runs/$1/tlc.log" && ./mktrace.sh "$1" "$2" "$3" "${4:-}" || echo "no trace: $1"; }
D1V=now,act0,head,fh,mh,slot,rslot,w
# ---- C.1 #1
T V16n_1_gap_e79_no_nd2 C1-1_neg_without_nodisp2_brake_gap_above_18_days "v16 text without nodisp2 (V14 = fbwait, rotmono, tseff), no captured domain, epoch lengths {7, 9}: InvBrakeGapTotal violated (21 d measured, V16o_1_gap_e79_no_nd2_track).  VIEW run: hidden ghosts of the representative states are arbitrary" $D1V,bgap,bgapH
T V16n_1_l4_e79_no_nd2 C1-1_neg_without_nodisp2_R12-L4_gap_above_48_days "v16 text without nodisp2, captured D2 without execution co-signature: PGap48 violated (VIEW run)" $D1V,bgap,pidis
T V16n_1_gap_e79_tight17 C1-1_bound_18_days_is_tight "v16 text: bgap <= 17 violated (18 d is reached; VIEW run)" $D1V,bgap
T V16n_1_l4_e79_tight47 C1-1_bound_48_days_is_tight "v16 text, R12-L4: bgap <= 47 violated (48 d is reached; VIEW run)" $D1V,bgap
T D16p_1_regout30 C1-1_fbwait_fallback_execution_after_the_registry_stopped "v16 text (fbwait on): a P-iii executes through the fallback branch after RegOut = 30 although the local head is a 129 record (probe, reachable); unreachable without fbwait (D16n_1_regout30_no_fbwait)" $D1V
# ---- C.1 #4
T D16p_4_third_reach C1-4_third_branch_a_P-i_writes_a_small_record "v16 text, PiUrg, T0Stay: the P-i proposed on an aged chain executes after Working fell back and writes the small matured head (probe PNoPiSmall, reachable)" $D1V,pis,t0
T V16n_4_third_e7_p23 C1-4_third_branch_recovery_later_than_23_days_after_the_return_to_129 "v16 text: on a third-branch path the 129 record is act[0] later than t0 + 23 d (P3B23 violated; 24 d measured; VIEW run)" $D1V,pis,t0
# ---- C.1 #5 / #5a
T V16n_5_neither_dev C1-5_neg_without_tseff_and_rotmono_second_branch_true_against_the_honest_chain "V14 without tseff and rotmono (= v13 text + nodisp2 + fbwait): InvNoFalseDev violated (N11-2 again; VIEW run)" now,act0,head,mh,mt,hts,pcut,kcut,slot,fx
T V16n_5a_c13_noage C1-5a_neg_start_point_never_moves_the_honest_chain_becomes_aged "tseff + C13 rotmono (TLA-11 reading: the start point never moves), registry running, Coop: InvRmNoAge violated (VIEW run)" now,act0,head,mh,hts,pcut,kcut,sp,backs,slot,rmb,rmT,rmAged
T V16n_5a_c13_prm3 C1-5a_neg_start_point_never_moves_rotation_held_for_more_than_3_days "the same: PRm3 violated" now,act0,head,mh,hts,pcut,kcut,sp,backs,rmb,rmT
T V16n_5_strict_idle C1-5_neg_rotmono_strict_refuses_a_rotate_without_any_regression "Mode rm_strict (equal header times refused): InvRmIdle violated - a honest rotate is refused although no header time went back (VIEW run)" now,act0,head,hts,sp,backs,rmb,rmT
T V16n_5_strict_regout_noage C1-5_neg_rotmono_strict_with_a_silent_registry_the_honest_chain_becomes_aged "Mode rm_strict, registry silent from day 12: InvRmNoAge violated; with the non-strict rule the same configuration holds (V16_5_eq_ok_regout)" now,act0,head,hts,sp,backs,rmb,rmT,rmAged
# ---- C.1 #7
T N16n_a_stale_nonu C1-7_neg_without_nu_the_old_approval_is_used_twice "CoreV16Nu, Mode nonu: after the veto cancelled the proposal the adversary re-proposes with the same approval"
T N16n_b_pi_nobump C1-7_neg_P-i_without_nonce_bump_is_vetoable "CoreV16Nu, Mode pi_nobump: at opNonce = 0 the cell id of the P-i is not a structured id; a veto is cast on it"
T N16p_b_bump_reach C1-7_P-i_race_voids_the_collected_approvals_once "CoreV16Nu, v16 text: the P-i is proposed after the honest approvals were signed (probe; one bump is reachable, two in one episode are not)"
T N16p_b_pi_reach C1-7_honest_P-iii_executes_after_the_P-i_race "CoreV16Nu, v16 text: the honest P-iii executes (probe)"
T N16n_d_near_refuse C1-7_neg_veto_refused_on_a_near-MAGIC_id_the_action_executes "CoreV16Nu, Mode veto_refuse (CRV-NODE-17 v15 applied to vetoes): the near-MAGIC general-class action approved by a captured majority executes"
T N16n_b_noreread C1-7_neg_without_the_re-read_a_stale_submission_reaches_the_contract "CoreV16Nu, Mode noreread"
# ---- C.1 #6
T B16n_2s_direct_ahead_drift2 C1-6_neg_one-shard_formula_across_two_shards "CoreV16BKey, MultiMode direct, P far ahead in height, header-time lead of P grown by 2 d: InvI79 violated (with the text - MultiMode first - the block branch holds: B16_2s_drift2_blocks_hold)"
T B16n_evict_free C1-6_neg_outage_eviction_treated_as_release "CoreV16BKey, EvMode free"
T B16n_cancel_first C1-6_neg_H_last_not_updated_after_a_withdrawn_exit "CoreV16BKey, LiMode first, CX {16, 17}"
T B16n_nosticky C1-6_neg_in-window_small_epoch_not_sticky "CoreV16BKey, WEND 8, Sticky FALSE: a seat of the small epoch 7 whose last roster is the 129 epoch 14 is released 35 d after it while the small epoch is still act[0]"
T B16n_void5_gen_nonlatest C1-6_D2-5_v14_void_unreachable_general_epoch_age_35_to_37 "CoreV16BKey, BrakeOn, n = 5, 2 keys held by the adversary: a stop of a general epoch (issued by age 30) is alive while one of the 3 other members has completed unbonding (InvVoidReach violated)"
T B16n_void5_gen_latest C1-6_D2-5_v14_void_unreachable_latest_general_epoch_of_an_aged_chain_age_35_to_58 "CoreV16BKey, BrakeOn, n = 5, stops up to age 51 (latest epoch of an aged chain): InvVoidReach violated"
T B16n_void5_small_latest C1-6_D2-5_v14_void_unreachable_small_epoch_age_53_to_58 "CoreV16BKey, BrakeOn, in-window small epoch, stops up to age 51"
# ---- C.2 #10
T H16n_a_no_travel C2-10_neg_forced_debit_without_travelling_hold_forged_value_becomes_spendable "CoreV16Hold, Mode no_travel (v16 text 10.4 (4)): a forged mint is forced-debited to the other principal and is spendable there"
T H16n_b_by_shard_adef C2-10_neg_cov_by_shard_oversized_fact_of_the_replaced_registry_keeps_unlocking "CoreV16Hold, Mode cov_by_shard (v16 text), ADef: after the swap a deposit is unlocked without a genuine cover"
T H16n_src_anysrc_rogue_only C2-10_neg_forged_source_event_of_a_foreign_contract_unlocks "CoreV16Hold, Mode anysrc + cov_by_shard (v15): the event of contract X unlocks"
T H16n_src_anysrc_oldreg_only C2-10_neg_forged_source_event_of_the_replaced_registry_unlocks "CoreV16Hold, Mode anysrc + cov_by_shard: an event the replaced registry emits after the swap unlocks"
T H16n_spend_held C2-10_neg_user_debit_from_held_funds "CoreV16Hold, Mode spend_held"
T H16n_timeout_unlock C2-10_neg_unlock_by_timeout_during_a_stall "CoreV16Hold, Mode timeout_unlock"
T H16n_need_new_fact C2-10_neg_unlock_only_with_a_new_fact_leaves_covered_records_locked "CoreV16Hold, Mode need_new_fact (v15 wording)"
T H16n_exit_spendable C2-10_neg_exit_claim_without_the_held_part "CoreV16Hold, Mode exit_spendable"
T H16n_prelatch_expcap C2-10_pre-latch_captured_expert_witness_covers_a_forged_mint "CoreV16Hold, Latch FALSE, ExpCap: outside the premise before the latch (the release predicate is the expert witness alone)"
T H16p_travel C2-10_decision_a_the_hold_travels_with_the_forced_debit "CoreV16Hold: a forged held unit sits at the receiver after a forced debit (probe, reachable)"
# ---- C.5
T A16n_old_back C5_feature_253_off_a_back_block_is_finalised_after_a_cold_restart "CoreV16Abst, F253 FALSE"
T A16n_f253_nosrc C5_feature_253_on_no_source_for_the_head_header_no_block "CoreV16Abst, F253 TRUE, Src FALSE"
# ---- N12-3
T D16_12_xhead_veto3_lat1_mono_ns N12-3_under_nodisp2_nobody_proposes_the_P-i_and_the_recovery_bound_is_passed "v16 text, replay of TLA-10 D12o_5_xhead_veto3_lat1_mono_ns (PiUrg FALSE): the chain is aged, the matured read is usable, the honest side signs no P-iii (nodisp2) and nobody proposes the P-i: InvRecoverReachVeto violated" now,act0,head,fh,mh,wit,slot,rslot,w,t0
T D16n_12_veto3_nopiurg_witok N12-3b_the_same_with_an_intact_witness_chain "v16 text, the same replay with WitBreak FALSE" now,act0,head,fh,mh,wit,slot,rslot,w,t0
T V16n_n3_nopiurg_witok_pb24 N12-3c_A_group_no_P-i_proposed_recovery_later_than_24_days "v16 text, A group, witness chain intact, PiUrg FALSE: PB24 violated (VIEW run)" now,act0,head,fh,mh,slot,rslot,w,t0
ls traces | wc -l

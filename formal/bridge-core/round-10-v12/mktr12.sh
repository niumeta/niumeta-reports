#!/bin/bash
# round 10: compact counterexamples -> traces/ (run after the lists; python only, no JVM)
cd "$(dirname "$0")"
V=now,act0,head,fh,mh,mt,slot,rslot,w
T() { [ -f "runs/$1/tlc.log" ] && grep -q "^State 1:" "runs/$1/tlc.log" && ./mktrace.sh "$1" "$2" "$3" "${4:-}" || echo "no trace: $1"; }
T D12_4a_gap N10-1_brake_gap_P-iii_proposal_displaces_a_P-i_17_days_before_it_executes "v12 text: InvBrakeGapBounded (act[0] older than 51 d while a P-iii sits in the cell, <= 17 + 1 days) violated; measured 36 d without a brake (D12o_4a_gap_total_track)" now,act0,head,fh,slot,rslot,w,bgap,bgapH
T D12o_4a_gap_veto1 N10-1b_brake_gap_a_voided_veto_leaves_an_unwritable_P-iii_in_the_cell "v12 text + one voided veto at ripeness: the P-iii can no longer be written, is not held and keeps the cell until readyAt + 30 d; measured 85 d (D12o_4a_gap_veto1_track)" now,act0,head,fh,slot,rslot,w,vt,lva,bgap,bgapH
T D12c_a13_text_nodisp N10-1c_candidate_NoDispPi_recovery_later_than_25d_when_the_matured_read_breaks "candidate node rule NoDispPi (not the text): InvRecoverReach (t0 + 25 d) violated when the witness chain breaks after the decision not to displace the P-i; measured 44 d" now,act0,head,fh,mh,wit,slot,rslot,w,t0
T D12_4_hold_stay_23d C1-4_price_of_v12_hold_ends_when_the_chain_ages_reproposal_and_21_days "v12 text: InvRecoverReachHeld of round 9 (no premise on the chain age) violated - the documented price of the 'chain not aged' conjunct; InvRecoverReachHeld12 holds" now,act0,head,fh,slot,rslot,w,hT,ripe
T D12x_1c_d2tgt_le_lag0_exec C1-1c_neg_le_false_P-ii_against_the_honest_D2_chain_is_proposed_and_executes "CMP = le (v11 text), target = honest D2 chain (n = 24), captured D1 co-signs: the P-ii executes (gen += 1, act[1..2] gone)" now,act0,head,mh,mt,slot,fx
T D12x_1c_d2tgt_le_lag3_exec C1-1c_neg_le_same-timestamp_string_made_by_the_captured_D1 "CMP = le, header time chosen by the captured D1 (LagX = 3)" now,act0,head,mh,mt,hts,slot,fx
T D12n_3a_d2_nopgenrole_advclear C1-3_neg_provGen_without_role_one_pure-signature_rotation_of_the_captured_D2_kills_the_P-ii "pgenrole off (v11 function table literal)" now,act0,head,mh,slot,advClr
T D12n_4a_noage_gap C1-4_neg_piiiHeld_without_chain-not-aged_brake_gap_unbounded "Mode h12_noage" now,act0,head,fh,slot,rslot,w,bgap,bgapH
T D12n_4b_noauth_forged_held C1-4_neg_piiiHeld_without_authGen_a_forged_small_act0_is_held "Mode h12_noauth (R11-L8)" now,act0,head,fh,slot,rslot,w
T D12n_5a_oldfinal_pc1 C1-5_neg_older_final_entry_openable_two_writable_records "Mode oldfinal + a D2 execution co-signature still inside its deadline'' (R11-L3)" now,act0,head,prev,fh,rslot,osig,osdl,w
T D12o_5a_latest_e5_26_pc1f O10-2_without_e5_the_fallback_branch_has_two_writable_records "E5 = 26 (no (e5) limit on deadline''): PC1f violated although the registry opens only the latest final entry" now,act0,head,fh,rslot,osig,osdl,w
T D12n_7_cos_noage C1-7_neg_P-ii_row_without_its_own_age_check_accepts_an_Aprime_approve "Mode pii_cos_noage" now,act0,cosDl,cosBad
T D12o_3a_d2_exec_after_return O10-3_pending_P-ii_executes_after_the_deviating_D2_rotated_back_to_a_committed_record "observation" now,act0,head,mh,slot
T B12x_ue35_d0_n7 C1-6_neg_R11-H1_unbonding_35d_bought_keys_install_a_hot_vault "CoreV12BKey, UE = 35 (the six steps of joint review v11 R11-H1)"
T B12_ue53_d2_n7 N10-2_I-79_boundary_UE53_header_time_exactly_2d_ahead_age_exactly_51 "CoreV12BKey, UE = 53, DELTA = 2: approve at epoch age exactly 51 d by keys whose unbonding is complete"
T B12n_req_nosel_off C1-6_neg_unbonding_from_the_exit_request_only_and_unbonding_seats_still_selected "CoreV12BKey, StartMode req, NoSelect FALSE"
T Pn12n_reader_v29_censored C2-11_neg_reader_first_branch_only_censored_honest_member_gets_weight "CoreV12Pin, ReaderMode v29 (R11-L5)"
T L12n_noexpel_restop C2-13_neg_no_expulsion_the_same_identities_stop_the_bridge_again_after_the_re-pin "CoreV12Latch, ExpelOn FALSE (R11-M3)"
T Gr12n_vec_prev_window C2-12_neg_Wg_previous_window_never_flips "CoreV12Grad, WgConv prev (R11-L4)"
T Gr12n_vec_early_window C2-12_neg_window_form_early_entry_of_the_graduation_window_never_flips "CoreV12Grad, IiiMode window, EarlyOn (R11-L4, second vector)"
T U12n_conflazy_advE C2-14_rev_Dual_conflict_not_reported_forged_digest_matures_before_the_latch "reviewer mutation ConfLazy"
T GS12n_stale C2-14_rev_GrSet_member_blanked_after_the_snapshot_is_still_drawn "reviewer mutation DrawMode stale"
T GB12n_timeonly_nofreeze C2-14_rev_GrBond_unbonding_by_header_time_only_evidence_after_unlock "reviewer mutation UnbClock time"
T Q12n_sum_exited C2-14_rev_Quota_quota_of_an_exited_shard_counted "reviewer mutation SumMode exited"
T L12n_conf_one C2-14_rev_Latch_one_recheck_signature_as_conflict_evidence "reviewer mutation ConfMin one"
T AD12n_skip C2-14_rev_Adv_catch-up_call_skips_windows "reviewer mutation AdvMode skip"
ls traces | wc -l

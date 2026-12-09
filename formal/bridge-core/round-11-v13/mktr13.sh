#!/bin/bash
# round 11: compact counterexamples -> traces/ (python only, no JVM; run after the lists)
cd "$(dirname "$0")"
T() { [ -f "runs/$1/tlc.log" ] && grep -q "^State 1:" "runs/$1/tlc.log" && ./mktrace.sh "$1" "$2" "$3" "${4:-}" || echo "no trace: $1"; }
T D13_2_l4_on_e79 N11-1a_R12-L4_under_the_v13_text_the_captured_D2_renews_its_P-iii_on_the_expiry_day_before_a_P-i_gets_in "v13 text (V13 = ALL), captured D2 that never gives the execution co-signature,届长 {7, 9}: PGap48 (no D1 brake for more than 48 days) violated; >= 85 d measured at horizon 140 (V13o_2_l4_on_e79_track)" now,act0,head,fh,slot,rslot,w,bgap,bgapH,pidis
T D13_2_l4_on_adv_e79 N11-1b_proposal_signatures_given_before_the_P-i_and_submitted_after_it_displace_the_P-i "v13 text, HeldSig adv (signatures are given under rule (d) of that moment and submitted later): InvPiNotDisplaced violated" now,act0,head,fh,mh,slot,rslot,w,ps,pidis
T D13_2_gap_adv_e79 N11-1b2_the_same_without_any_captured_domain "v13 text, honest D2, HeldSig adv,届长 {7, 9}: InvPiNotDisplaced violated" now,act0,head,fh,mh,slot,rslot,w,ps,pidis
T V13x_2_gap_e79_text N11-1c_no_captured_domain_brake_gap_19_days_under_the_v13_text "v13 text, everybody honest, sign and submit in one step,届长 {7, 9}: InvBrakeGapTotal (<= 18 d) violated; 21 d measured (V13o_2_gap_e79_text_track).  VIEW run (hidden ghosts of the representative states are arbitrary); the full-graph run D13_2_gap_e79 violates InvBrakeGapBounded as well" now,act0,head,fh,slot,rslot,w,bgap,bgapH
T D13_2_gap_e79 N11-1c2_full_graph_run_of_the_same "v13 text, replay of TLA-10 D12c_4a_gap_nodisp_e79 with the candidate constant off and V13 = ALL: InvBrakeGapBounded violated" now,act0,head,fh,slot,rslot,w,bgap,bgapH
T D13x_6_ts_on_dev N11-2_D2-16_on_the_second_branch_is_true_against_the_honest_D2_chain "tsmono on (D2-16): the honest D2 chain rotated onto the record whose boundary block went back in time; the registry is stuck before it; InvNoFalseDev violated" now,act0,head,mh,mt,hts,hd,pcut,kcut,slot,fx
T D13x_6_ts_on_prop N11-2b_the_false_P-ii_is_accepted_by_the_contract "tsmono on: InvNoFalseProp violated (the captured D1 co-signs)" now,act0,head,mh,mt,hts,pcut,kcut,slot,fx
T D13x_6_d1tgt_ts_on_dev N11-2c_the_same_against_the_honest_D1_chain "tsmono on, target = honest D1 chain (129 epoch, pure-signature rotation), captured D2: InvNoFalseDev violated" now,act0,head,mh,mt,hts,pcut,kcut,slot,w
T D13n_6_ts_off_exec C1-1d_neg_without_D2-16_the_false_P-ii_executes "tsmono off (R12-L1): InvNoFalseExec violated" now,act0,head,mh,mt,hts,pcut,slot,fx
T D13n_6_ts_off_dev C1-1d_neg_without_D2-16_second_branch_true_against_the_honest_chain "tsmono off: InvNoFalseDev violated" now,act0,head,mh,mt,hts,pcut,slot
T D13n_2_gap_nodisp_off C1-2_neg_without_rule_d_the_P-iii_displaces_the_P-i_N10-1_again "v13 text without nodisp: InvBrakeGapBounded violated (36 d measured)" now,act0,head,fh,slot,rslot,w,bgap,bgapH,pidis
T D13n_2_l4_off C1-2_neg_R12-L4_without_rule_d_the_P-i_is_displaced "v13 text without nodisp, captured D2 without execution co-signature: InvPiNotDisplaced violated" now,act0,head,fh,slot,rslot,w,pidis
T D13n_2_a13_text_43 C1-2_price_of_rule_d_recovery_44_days_when_the_matured_read_fails "v13 text: recovery later than t0 + 43 d (PB43 violated; 44 d is the measured maximum)" now,act0,head,fh,mh,wit,slot,rslot,w,t0
T D13n_3_fb_off_ns C1-3_neg_without_rule_ii_prime_fallback_signed_past_a_newer_committed_129_head "v13 text without fbfinal, non-strict header time: InvFbNotPastHead violated (R12-L3)" now,act0,head,fh,rslot,w,fbOld
T D13o_4_e5_1_e79_fb O11-2_lingering_execution_co-signature_bypasses_rule_ii_prime "v13 text, E5 = 1,届长 {7, 9}: a fallback co-signature given the day before readyAt is used after the new 129 head was committed" now,act0,head,fh,rslot,w,osig,osdl,fbOld
T D13n_4_e5_26_pc1f C1-4_neg_without_e5_two_writable_records_in_the_fallback_branch "E5 = 26: PC1f violated (O10-2 again)" now,act0,head,fh,rslot,osig,osdl,w
T D13n_6_c14_off C1-6_neg_v12_submitter_puts_held_signatures_over_the_P-i "CRV-NODE-14 v12 (c14 off), HeldSig hon: InvPiNotDisplaced violated" now,act0,head,fh,mh,slot,rslot,w,ps,pidis
T D13p_6_a51_on C1-6_D2-5_a_prime_honest_approve_after_epoch_age_26 "D2-5 (a') on: the probe ProbeNoHonApxLate is violated = a honest in-window small epoch approves after epoch age 26 d (registry silent)" now,act0,head,mh,apxLate
T D13p_3_regout30_fb_off N11-3_ref_v12_text_fallback_execution_after_the_registry_stopped "v12 text: a P-iii executes through the fallback branch after RegOut although the local head is a 129 record (probe, reachable); unreachable under the v13 text (D13o_3_regout30_fb_on)" now,act0,head,fh,rslot,w
T B13n_blocks_fast C1-5_neg_block_count_only_blocks_10_percent_fast "CoreV13BKey, BindMode blocks, BRATE 11"
T B13n_time_lead2 C1-5_neg_header_time_only_lead_grown_by_2_days "CoreV13BKey, BindMode time, DRIFT 2"
T B13n_and_d2 C1-5_neg_strict_inequality_snapshot_lead_exactly_2_days "CoreV13BKey, the text (and), DELTA 2: approve at contract age exactly 51 by released keys (N10-2 again)"
T B13n_bykey_rk22 C1-5_neg_binding_by_key_key_changed_after_the_last_roster "CoreV13BKey, KeyMode key"
T B13n_ebmr_free C1-5_neg_EBMR_removal_treated_as_release "CoreV13BKey, EbmrMode free"
T B13n_gen_bg26 C1-5_neg_general_branch_26_days "CoreV13BKey, Pure, BG 26"
T B13n_m_d1only C1-5_neg_pending_M_variant_B_witness_member_released_inside_the_evidence_horizon "CoreV13BKey, WMode d1only"
T B13vn_first_nosel_off C2-10_rev_BKey_last_entry_read_as_first_entry "reviewer mutation LiMode first (CoreV12BKeyR), NoSelect FALSE"
T L13p_div_nogate_honest_stop C2-9_without_the_PV_gate_a_divergent_batch_of_honest_identities_stops_the_bridge "CoreV13Latch, PVGate FALSE"
T L13n_ambig_self C2-9_neg_exoneration_by_the_accused_only "CoreV13Latch, Exon self"
ls traces | wc -l

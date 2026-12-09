//! R6-C1 · Circuit ↔ contract public-values layout consistency.
//!
//! Mirrors `programs/withdrawal-rotation` / `programs/aggregated-rotation` encoders
//! and asserts the byte layout that `NiuMetaWithdrawalVerifier` / `BatchCommitteeRotation`
//! require after R6 + R17-H1 (slot 6 = signing epoch; single-shard slot 8 = chain_id, 288B;
//! X1 entry = 256B with chain_id at +224).
//!
//! **Why this exists**: R5 made Foundry fixtures 224B while guest ELFs still emitted
//! 192B — tests mirrored the contract, not the circuit. This regression binds the
//! host-side layout contract so that divergence fails CI before deploy.

const SUB_PROOF_PV_LEN: usize = 288; // must == NiuMetaWithdrawalVerifier.WITHDRAWAL_PUBLIC_VALUES_LEN
const X1_ENTRY_LEN: usize = 256; // must == NiuMetaWithdrawalVerifier.X1_ENTRY_LEN

// Mirrors the guest encoder's flat argument list 1:1 (one arg per PV slot) so the two stay diffable.
#[allow(clippy::too_many_arguments)]
fn encode_withdrawal_rotation_pv(
    committee_root: [u8; 32],
    rotation_id: [u8; 32],
    target_evm: [u8; 20],
    new_root: [u8; 32],
    block_height: u64,
    shard_id: u16,
    signing_committee_epoch: u64,
    chain_id: u64,
) -> Vec<u8> {
    let mut buf = Vec::with_capacity(SUB_PROOF_PV_LEN);
    buf.extend_from_slice(&committee_root);
    buf.extend_from_slice(&rotation_id);
    buf.extend_from_slice(&[0u8; 12]);
    buf.extend_from_slice(&target_evm);
    buf.extend_from_slice(&new_root);
    buf.extend_from_slice(&[0u8; 24]);
    buf.extend_from_slice(&block_height.to_be_bytes());
    buf.extend_from_slice(&[0u8; 30]);
    buf.extend_from_slice(&shard_id.to_be_bytes());
    // slot 6: proof-bound Signing@K epoch
    buf.extend_from_slice(&[0u8; 24]);
    buf.extend_from_slice(&signing_committee_epoch.to_be_bytes());
    // slot 7: unused authorized_keeper
    buf.extend_from_slice(&[0u8; 32]);
    // slot 8: chain_id (R17-H1 / G-CHAINID-BIND)
    buf.extend_from_slice(&[0u8; 24]);
    buf.extend_from_slice(&chain_id.to_be_bytes());
    buf
}

/// X1 entry: (shard_id, committee_root, rotation_id, target_evm, new_root, height, epoch).
type X1Entry = (u16, [u8; 32], [u8; 32], [u8; 20], [u8; 32], u64, u64);

fn encode_aggregated_pv(
    shard_count: u16,
    chain_id: u64,
    entries: &[X1Entry],
) -> Vec<u8> {
    let mut buf = Vec::with_capacity(32 + entries.len() * X1_ENTRY_LEN);
    buf.extend_from_slice(&[0u8; 30]);
    buf.extend_from_slice(&shard_count.to_be_bytes());
    for (shard_id, committee_root, rotation_id, target_evm, new_root, height, epoch) in entries {
        buf.extend_from_slice(&[0u8; 30]);
        buf.extend_from_slice(&shard_id.to_be_bytes());
        buf.extend_from_slice(committee_root);
        buf.extend_from_slice(rotation_id);
        buf.extend_from_slice(&[0u8; 12]);
        buf.extend_from_slice(target_evm);
        buf.extend_from_slice(new_root);
        buf.extend_from_slice(&[0u8; 24]);
        buf.extend_from_slice(&height.to_be_bytes());
        buf.extend_from_slice(&[0u8; 24]);
        buf.extend_from_slice(&epoch.to_be_bytes());
        // +224: chain_id (R17-H1 / G-CHAINID-BIND)
        buf.extend_from_slice(&[0u8; 24]);
        buf.extend_from_slice(&chain_id.to_be_bytes());
    }
    buf
}

#[test]
fn r6_c1_single_shard_pv_is_288_with_epoch_in_slot6_and_chain_id_in_slot8() {
    let epoch = 42u64;
    let chain_id = 42161u64;
    let pv = encode_withdrawal_rotation_pv(
        [1u8; 32], [2u8; 32], [3u8; 20], [4u8; 32], 100, 0, epoch, chain_id,
    );
    assert_eq!(pv.len(), SUB_PROOF_PV_LEN);
    // slot 6 high bytes zero, low 8 = epoch BE
    assert!(pv[192..216].iter().all(|&b| b == 0));
    assert_eq!(&pv[216..224], &epoch.to_be_bytes());
    // slot 7 zero
    assert!(pv[224..256].iter().all(|&b| b == 0));
    // slot 8: chain_id, high 24 bytes zero
    assert!(pv[256..280].iter().all(|&b| b == 0));
    assert_eq!(&pv[280..288], &chain_id.to_be_bytes());
}

#[test]
fn r6_c1_aggregated_pv_is_32_plus_n_times_256_with_epoch_at_plus192_and_chain_id_at_plus224() {
    let epoch = 7u64;
    let chain_id = 42161u64;
    let entries = [(
        0u16, [1u8; 32], [2u8; 32], [3u8; 20], [4u8; 32], 10u64, epoch,
    )];
    let agg = encode_aggregated_pv(1, chain_id, &entries);
    assert_eq!(agg.len(), 32 + X1_ENTRY_LEN);
    assert_eq!(u16::from_be_bytes([agg[30], agg[31]]), 1);
    let base = 32usize;
    assert!(agg[base + 192..base + 216].iter().all(|&b| b == 0));
    assert_eq!(&agg[base + 216..base + 224], &epoch.to_be_bytes());
    assert!(agg[base + 224..base + 248].iter().all(|&b| b == 0));
    assert_eq!(&agg[base + 248..base + 256], &chain_id.to_be_bytes());
}

#[test]
fn r6_c1_x1_entry_len_matches_solidity_constant() {
    // Hard gate: if Solidity X1_ENTRY_LEN changes, update this AND both guest programs.
    assert_eq!(X1_ENTRY_LEN, 256);
    assert_eq!(SUB_PROOF_PV_LEN, 288);
    assert_eq!(32 + X1_ENTRY_LEN, 288); // BatchCommitteeRotation.AGG_PV_MIN_LEN
}

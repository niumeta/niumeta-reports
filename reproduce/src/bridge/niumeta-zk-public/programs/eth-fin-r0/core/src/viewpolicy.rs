//! View rule of P3-B V1.1 §2.1.1–2.1.2 (guest-enforced; no prover choice, P-18), isolated in one place.
//!
//! - Φ (proven-final set) starts as {V_init, C0}; after link j (K_{j−1} → K_j) with j ≥ 2 and
//!   `K_j.epoch == K_{j−1}.epoch + 1`, K_{j−1} joins Φ (**1-finality only**).
//! - V1.2: before link j with target epoch t and current view V (state epoch σ): if `t − σ ≤ A_VIEW = 6` no
//!   transfer is allowed; otherwise transfer to V* = the element of Φ with the largest epoch when `V*.epoch > V.epoch`,
//!   else keep V. Every link additionally needs `t − V.epoch ≤ L_max` (hard bound, checked by the link).
//! - No transfer after the last link (A1 = A of the last view).

use crate::{Reject, R};

use alloc::vec::Vec;

/// A checkpoint (epoch, root).
pub type Cp = (u64, [u8; 32]);

/// Proven-final set Φ.
#[derive(Clone)]
pub struct Phi(Vec<Cp>);

impl Phi {
    /// Φ := {V_init, C0}.
    pub fn new(v_init: Cp, c0: Cp) -> Self {
        let mut v = alloc::vec![v_init];
        if c0 != v_init {
            v.push(c0);
        }
        Phi(v)
    }
    /// Record link j (1-based) `src → tgt`; adds `src` iff j ≥ 2 and the link is 1-finality.
    pub fn after_link(&mut self, j: usize, src: Cp, tgt: Cp) {
        if j >= 2 && tgt.0 == src.0 + 1 && !self.0.contains(&src) {
            self.0.push(src);
        }
    }
    fn latest(&self) -> Cp {
        let mut best = self.0[0];
        for c in &self.0[1..] {
            if c.0 > best.0 {
                best = *c;
            }
        }
        best
    }
}

/// View-age bound A_VIEW (P3-B V1.2 §2.1.2, E tier; guest constant, not a network parameter).
pub const A_VIEW: u64 = 6;

/// Decision before a link (V1.2): `age = t − σ(V)` (`σ` = view state epoch). `age ≤ A_VIEW` ⇒ keep the view;
/// otherwise transfer to the newest element of Φ if it is newer than the view, else keep the view. The hard bound
/// `t − V.epoch ≤ L_max` is enforced by the caller (the link's W window). Never rejects.
pub fn transfer_before_link(phi: &Phi, view: Cp, view_state_epoch: u64, t: u64) -> Option<Cp> {
    transfer_before_link_with(phi, view, view_state_epoch, t, A_VIEW)
}

/// [`transfer_before_link`] with an explicit bound (tests only).
pub fn transfer_before_link_with(phi: &Phi, view: Cp, view_state_epoch: u64, t: u64, a_view: u64) -> Option<Cp> {
    let age = t.saturating_sub(view_state_epoch);
    if age <= a_view {
        return None;
    }
    let v = phi.latest();
    (v.0 > view.0).then_some(v)
}

/// Segment predicate `seg(a, b)` of P3-B V1.1.1 §2.1.4, isolated:
/// `a.root == b.root` (same block: holds, nothing to open) ∨ (`start_slot(a.epoch) < slot(b) ≤ start_slot(a.epoch) + 8192`
/// ∧ `block_roots[start_slot(a.epoch) mod 8192] == a.root`). Returns `Ok(None)` for the same-root branch, else
/// `Ok(Some(start_slot(a.epoch)))` — the caller proves the `block_roots` leaf with its multiproof.
pub fn segment(a: Cp, b_root: &[u8; 32], b_slot: u64) -> R<Option<u64>> {
    if a.1 == *b_root {
        return Ok(None);
    }
    let start = a.0.checked_mul(32).ok_or(Reject::Descendant)?;
    if b_slot <= start || b_slot - start > 8192 {
        return Err(Reject::Descendant);
    }
    Ok(Some(start))
}

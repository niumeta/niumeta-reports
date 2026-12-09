//! Network parameters (P3-B §3.3). They are a guest input; the guest binds them to the PV through
//! `network_params_digest`, and L3 compares the digest to the genesis pin. The guest cross-checks `gvr` and
//! `fork.current_version` against every view state it opens (P-11).

use crate::input::{Reader, Source};
use crate::sha::Stream;
use crate::{Reject, R};
use alloc::vec::Vec;

/// Domain string of the digest.
pub const NET_PARAMS_DOMAIN: &[u8] = b"NiuMeta_EthNetParams_v1";
/// Ethereum mainnet chain id (fixed by the spec formula).
pub const ETH_CHAIN_ID: u64 = 1;
/// Profile E (Electra / Fulu).
pub const PROFILE_E: u8 = 1;
/// Profile G (Gloas).
pub const PROFILE_G: u8 = 2;

/// One fork-schedule entry.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Fork {
    /// fork_version
    pub version: [u8; 4],
    /// activation epoch
    pub epoch: u64,
    /// profile (1 = E, 2 = G)
    pub profile: u8,
}

/// Parsed network parameters.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Params {
    /// genesis_validators_root
    pub gvr: [u8; 32],
    /// threshold T in basis points
    pub threshold_bps: u16,
    /// L_max (epochs)
    pub l_max: u16,
    /// fork schedule (epoch strictly ascending)
    pub forks: Vec<Fork>,
}

impl Params {
    /// Read and validate. Unknown profiles are rejected (P3-B §3.3).
    pub fn read<S: Source>(r: &mut Reader<S>) -> R<Self> {
        let gvr = r.root()?;
        let threshold_bps = r.u16()?;
        let l_max = r.u16()?;
        let nf = r.u8()?;
        if threshold_bps <= 6666 || threshold_bps > 10_000 || l_max == 0 || nf == 0 {
            return Err(Reject::Params);
        }
        let mut forks: Vec<Fork> = Vec::with_capacity(nf as usize);
        for i in 0..nf as usize {
            let version = r.arr::<4>()?;
            let epoch = r.u64()?;
            let profile = r.u8()?;
            if profile != PROFILE_E && profile != PROFILE_G {
                return Err(Reject::ForkUnknown);
            }
            if i > 0 && epoch <= forks[i - 1].epoch {
                return Err(Reject::Params);
            }
            if forks.iter().any(|f| f.version == version) {
                return Err(Reject::Params); // versions distinct (V1.1 §2.10-6, = L3 validate_form)
            }
            forks.push(Fork { version, epoch, profile });
        }
        Ok(Self { gvr, threshold_bps, l_max, forks })
    }

    /// `network_params_digest` (P3-B §3.3).
    pub fn digest(&self) -> [u8; 32] {
        let mut s = Stream::new();
        s.update(NET_PARAMS_DOMAIN);
        s.update(&ETH_CHAIN_ID.to_be_bytes());
        s.update(&self.gvr);
        s.update(&self.threshold_bps.to_be_bytes());
        s.update(&self.l_max.to_be_bytes());
        s.update(&[self.forks.len() as u8]);
        for f in &self.forks {
            s.update(&f.version);
            s.update(&f.epoch.to_be_bytes());
            s.update(&[f.profile]);
        }
        s.finish()
    }

    /// F(e): last entry with `entry.epoch ≤ e`.
    pub fn fork_at(&self, epoch: u64) -> R<Fork> {
        self.forks.iter().rev().find(|f| f.epoch <= epoch).copied().ok_or(Reject::ForkUnknown)
    }

    /// F(e), additionally requiring profile E (this build implements the E tier only; G is fail-closed).
    pub fn fork_e(&self, epoch: u64) -> R<Fork> {
        let f = self.fork_at(epoch)?;
        if f.profile != PROFILE_E {
            return Err(Reject::ForkProfileUnsupported);
        }
        Ok(f)
    }
}

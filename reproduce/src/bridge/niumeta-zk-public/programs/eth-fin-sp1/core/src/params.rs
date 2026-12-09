//! Network parameters P (P3-B §3.3) and the fork schedule F(e).

use crate::err::{Error, R};
use crate::sha::Sha256;
use crate::wire::Rd;
use alloc::vec::Vec;

pub const PROFILE_E: u8 = 1;
pub const PROFILE_G: u8 = 2;
pub const ETH_CHAIN_ID: u64 = 1;
pub const BPS_DENOM: u16 = 10_000;
/// T must exceed 2/3 (sanity bound; the pinned value is enforced in L3 through `network_params_digest`).
pub const T_MIN_EXCLUSIVE: u16 = 6666;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct ForkEntry {
    pub version: [u8; 4],
    pub epoch: u64,
    pub profile: u8,
}

#[derive(Clone, Debug)]
pub struct Params {
    pub gvr: [u8; 32],
    pub threshold_bps: u16,
    pub l_max: u16,
    pub forks: Vec<ForkEntry>,
    pub digest: [u8; 32],
}

impl Params {
    pub fn read(r: &mut Rd) -> R<Self> {
        let gvr = r.h()?;
        let threshold_bps = r.u16()?;
        let l_max = r.u16()?;
        let nf = r.u8()?;
        if threshold_bps <= T_MIN_EXCLUSIVE || threshold_bps > BPS_DENOM || l_max == 0 || nf == 0 {
            return Err(Error::Params);
        }
        let mut forks: Vec<ForkEntry> = Vec::with_capacity(nf as usize);
        for i in 0..nf as usize {
            let version = *r.arr::<4>()?;
            let epoch = r.u64()?;
            let profile = r.u8()?;
            if profile != PROFILE_E && profile != PROFILE_G {
                return Err(Error::Params); // unknown profile ⇒ reject (§3.3)
            }
            if i > 0 && epoch <= forks[i - 1].epoch {
                return Err(Error::Params);
            }
            if forks.iter().any(|f| f.version == version) {
                return Err(Error::Params);
            }
            forks.push(ForkEntry { version, epoch, profile });
        }
        // SHA256("NiuMeta_EthNetParams_v1" ‖ be64(1) ‖ gvr ‖ be16(T) ‖ be16(L_max) ‖ u8(F) ‖ {ver ‖ be64(epoch) ‖ u8(profile)}×F)
        let mut h = Sha256::new();
        h.update(b"NiuMeta_EthNetParams_v1");
        h.update(&ETH_CHAIN_ID.to_be_bytes());
        h.update(&gvr);
        h.update(&threshold_bps.to_be_bytes());
        h.update(&l_max.to_be_bytes());
        h.update(&[nf]);
        for f in &forks {
            h.update(&f.version);
            h.update(&f.epoch.to_be_bytes());
            h.update(&[f.profile]);
        }
        let digest = h.finalize();
        Ok(Params { gvr, threshold_bps, l_max, forks, digest })
    }

    /// F(e): the last entry with `entry.epoch ≤ e`.
    pub fn fork_at(&self, e: u64) -> R<&ForkEntry> {
        self.forks.iter().rev().find(|f| f.epoch <= e).ok_or(Error::ForkUnsupported)
    }

    /// F(e) restricted to the E tier (this guest version implements only E; G ⇒ reject until the Gloas freeze).
    pub fn fork_e(&self, e: u64) -> R<&ForkEntry> {
        let f = self.fork_at(e)?;
        if f.profile != PROFILE_E {
            return Err(Error::ForkUnsupported);
        }
        Ok(f)
    }
}

pub const SLOTS_PER_EPOCH: u64 = 32;
pub const SLOTS_PER_HISTORICAL_ROOT: u64 = 8192;
pub const FAR_FUTURE_EPOCH: u64 = u64::MAX;
pub const DOMAIN_BEACON_ATTESTER: [u8; 4] = [1, 0, 0, 0];

//! Witness reader. The witness is untrusted prover input (P3-B §5.2); the format is this implementation's own
//! (not normative). Integers are little-endian; table records are the normative 129-byte big-endian
//! `ValidatorCompactV2` so they are hashed as given.

use crate::err::{Error, R};

pub struct Rd<'a> {
    b: &'a [u8],
    p: usize,
}

impl<'a> Rd<'a> {
    pub fn new(b: &'a [u8]) -> Self {
        Rd { b, p: 0 }
    }
    pub fn take(&mut self, n: usize) -> R<&'a [u8]> {
        let e = self.p.checked_add(n).ok_or(Error::Wire)?;
        if e > self.b.len() {
            return Err(Error::Wire);
        }
        let s = &self.b[self.p..e];
        self.p = e;
        Ok(s)
    }
    pub fn arr<const N: usize>(&mut self) -> R<&'a [u8; N]> {
        Ok(self.take(N)?.try_into().unwrap())
    }
    pub fn h(&mut self) -> R<[u8; 32]> {
        Ok(*self.arr::<32>()?)
    }
    pub fn u8(&mut self) -> R<u8> {
        Ok(self.take(1)?[0])
    }
    pub fn u16(&mut self) -> R<u16> {
        Ok(u16::from_le_bytes(*self.arr::<2>()?))
    }
    pub fn u32(&mut self) -> R<u32> {
        Ok(u32::from_le_bytes(*self.arr::<4>()?))
    }
    pub fn u64(&mut self) -> R<u64> {
        Ok(u64::from_le_bytes(*self.arr::<8>()?))
    }
    /// `n * size` bytes with overflow check
    pub fn take_n(&mut self, n: u64, size: usize) -> R<&'a [u8]> {
        let len = (n as usize).checked_mul(size).ok_or(Error::Wire)?;
        if n > usize::MAX as u64 {
            return Err(Error::Wire);
        }
        self.take(len)
    }
    pub fn done(&self) -> bool {
        self.p == self.b.len()
    }
}

/// Witness encoding v2 (P3-B V1.1 semantic witness §5.4, this implementation's byte encoding):
/// MAGIC ‖ P ‖ mode u8 ‖ C0 (epoch, root) ‖ [table: V_init (epoch, root)] ‖ OPEN(V_init) ‖ VIEW(V_init) ‖
/// [table: |T| u64 ‖ T records] | [rebind: n × Validator ‖ nmem u64 ‖ nmem × (x‖y)] ‖ nlinks u32 ‖
/// nlinks × { K_j (epoch, root) ‖ has_transition u8 ‖ [TRANS] ‖ natt u32 ‖ atts } ‖ OPEN(C1) ‖ branch(spine→C1) ‖
/// payload field chunks (32 × 32) ‖ body branch (4 × 32).
/// OPEN = header (slot, proposer, parent, state_root, body_root) ‖ 64 state field chunks ‖ fork (prev, cur, epoch);
/// VIEW = validators data root ρ ‖ n; TRANS = OPEN(V_b) ‖ VIEW(V_b) ‖ branch seg(V_a,V_b) ‖ [branch seg(spine,V_b)] ‖
/// nopen u32 ‖ ops ‖ nhelp u32 ‖ helpers.
pub const MAGIC: &[u8; 8] = b"NMEFW2S1";
pub const REG_INCREMENTAL: u8 = 0;
pub const REG_REBIND: u8 = 1;

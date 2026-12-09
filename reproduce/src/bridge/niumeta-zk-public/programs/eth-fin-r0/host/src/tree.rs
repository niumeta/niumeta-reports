//! Host-side Merkle trees and multiproof helper generation (consensus-specs `get_helper_indices`). Untrusted.

use niumeta_eth_fin_r0_core::sha::h64;
use niumeta_eth_fin_r0_core::ssz::{depth_of, Zh};
use std::collections::BTreeSet;

/// A complete binary tree of fixed depth over `leaves`, zero-padded (zero subtree hashes beyond the data).
pub struct Tree {
    /// layers[0] = leaves, layers[depth] = [root]
    pub layers: Vec<Vec<[u8; 32]>>,
    pub depth: u32,
}

impl Tree {
    pub fn new(leaves: Vec<[u8; 32]>, depth: u32, zh: &Zh) -> Self {
        let mut layers = vec![leaves];
        for l in 0..depth as usize {
            let prev = &layers[l];
            let mut next = Vec::with_capacity(prev.len().div_ceil(2));
            let mut i = 0;
            while i < prev.len() {
                let r = if i + 1 < prev.len() { prev[i + 1] } else { zh.0[l] };
                next.push(h64(&prev[i], &r));
                i += 2;
            }
            if next.is_empty() {
                next.push(zh.0[l + 1]);
            }
            layers.push(next);
        }
        if layers[depth as usize].is_empty() {
            layers[depth as usize].push(zh.0[depth as usize]);
        }
        Tree { layers, depth }
    }
    pub fn root(&self) -> [u8; 32] {
        self.layers[self.depth as usize][0]
    }
    /// Node at local gindex `g` (1 = root).
    pub fn node(&self, g: u64, zh: &Zh) -> [u8; 32] {
        let lvl = depth_of(g);
        assert!(lvl <= self.depth);
        let pos = (g - (1u64 << lvl)) as usize;
        let from_bottom = (self.depth - lvl) as usize;
        let layer = &self.layers[from_bottom];
        if pos < layer.len() {
            layer[pos]
        } else {
            zh.0[from_bottom]
        }
    }
}

/// `get_helper_indices(indices)`: sorted descending.
pub fn helper_indices(indices: &[u64]) -> Vec<u64> {
    let mut helpers = BTreeSet::new();
    let mut path = BTreeSet::new();
    for &i in indices {
        let mut g = i;
        while g > 1 {
            path.insert(g);
            helpers.insert(g ^ 1);
            g >>= 1;
        }
    }
    let mut v: Vec<u64> = helpers.difference(&path).copied().collect();
    v.sort_unstable_by(|a, b| b.cmp(a));
    v
}

/// Helper node values for `indices` given a node oracle.
pub fn helpers(indices: &[u64], node: impl Fn(u64) -> [u8; 32]) -> Vec<[u8; 32]> {
    helper_indices(indices).into_iter().map(node).collect()
}

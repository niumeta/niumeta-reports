//! Semantic witness model (P3-B V1.1 §5.4) + this implementation's byte encoding (`eth_fin_sp1_core::wire`).
//! UNTRUSTED prover side.

use eth_fin_sp1_core::ssz::{Header, H};
use eth_fin_sp1_core::wire;

#[derive(Clone)]
pub struct ParamsM {
    pub gvr: H,
    pub t_bps: u16,
    pub l_max: u16,
    pub forks: Vec<([u8; 4], u64, u8)>,
}

/// Checkpoint opening (§2.7.1): header, the 64 state field chunks, the Fork container values.
#[derive(Clone)]
pub struct OpenM {
    pub header: Header,
    pub fields: [H; 64],
    pub fork: ([u8; 4], [u8; 4], u64),
}

/// View-only opening extras: validators data root ρ and n (R = mix_in_length(ρ, n) = fields[11]).
#[derive(Clone, Copy)]
pub struct ViewM {
    pub rho: H,
    pub n: u64,
}

#[derive(Clone)]
pub enum RegM {
    Table { recs: Vec<[u8; 129]> },
    Rebind { vals: Vec<u8>, coords: Vec<[u8; 96]> },
}

#[derive(Clone)]
pub struct AttM {
    pub idx: Vec<u64>,
    pub data: [u8; 128],
    pub sig: [u8; 96],
}

#[derive(Clone)]
pub struct OpM {
    pub i: u64,
    pub old: Option<[u8; 121]>,
    pub new: [u8; 121],
    pub xy: Option<[u8; 96]>,
}

/// w6 transition content (target derived by the guest's view rule, not declared).
#[derive(Clone)]
pub struct TransM {
    pub open: OpenM,
    pub view: ViewM,
    /// seg(V_a, V_b) branch, then (if required) seg(spine_prev, V_b) branch
    pub branches: Vec<Vec<H>>,
    pub ops: Vec<OpM>,
    pub helpers: Vec<H>,
}

#[derive(Clone)]
pub struct LinkM {
    pub tgt: (u64, H),
    pub trans: Option<TransM>,
    pub atts: Vec<AttM>,
}

#[derive(Clone)]
pub struct WitM {
    pub params: ParamsM,
    pub c0: (u64, H),
    /// table mode: Some(V_init); rebind: None (V_init := C0)
    pub v_init: Option<(u64, H)>,
    pub view0: OpenM,
    pub view0_v: ViewM,
    pub reg: RegM,
    pub links: Vec<LinkM>,
    pub c1_open: OpenM,
    pub c1_branch: Vec<H>,
    pub payload_fields: Vec<H>,
    pub body_branch: Vec<H>,
}

fn open(o: &mut Vec<u8>, v: &OpenM) {
    o.extend_from_slice(&v.header.slot.to_le_bytes());
    o.extend_from_slice(&v.header.proposer_index.to_le_bytes());
    o.extend_from_slice(&v.header.parent_root);
    o.extend_from_slice(&v.header.state_root);
    o.extend_from_slice(&v.header.body_root);
    for f in &v.fields {
        o.extend_from_slice(f);
    }
    o.extend_from_slice(&v.fork.0);
    o.extend_from_slice(&v.fork.1);
    o.extend_from_slice(&v.fork.2.to_le_bytes());
}

fn view(o: &mut Vec<u8>, v: &ViewM) {
    o.extend_from_slice(&v.rho);
    o.extend_from_slice(&v.n.to_le_bytes());
}

fn hs(o: &mut Vec<u8>, h: &[H]) {
    for x in h {
        o.extend_from_slice(x);
    }
}

impl WitM {
    pub fn encode(&self) -> Vec<u8> {
        let mut o = Vec::with_capacity(match &self.reg {
            RegM::Rebind { vals, coords } => vals.len() + coords.len() * 96 + (1 << 26),
            RegM::Table { recs } => recs.len() * 129 + (1 << 26),
        });
        o.extend_from_slice(wire::MAGIC);
        let p = &self.params;
        o.extend_from_slice(&p.gvr);
        o.extend_from_slice(&p.t_bps.to_le_bytes());
        o.extend_from_slice(&p.l_max.to_le_bytes());
        o.push(p.forks.len() as u8);
        for (v, e, pr) in &p.forks {
            o.extend_from_slice(v);
            o.extend_from_slice(&e.to_le_bytes());
            o.push(*pr);
        }
        o.push(if self.v_init.is_some() { wire::REG_INCREMENTAL } else { wire::REG_REBIND });
        o.extend_from_slice(&self.c0.0.to_le_bytes());
        o.extend_from_slice(&self.c0.1);
        if let Some(v) = self.v_init {
            o.extend_from_slice(&v.0.to_le_bytes());
            o.extend_from_slice(&v.1);
        }
        open(&mut o, &self.view0);
        view(&mut o, &self.view0_v);
        match &self.reg {
            RegM::Table { recs } => {
                o.extend_from_slice(&(recs.len() as u64).to_le_bytes());
                for r in recs {
                    o.extend_from_slice(r);
                }
            }
            RegM::Rebind { vals, coords } => {
                o.extend_from_slice(vals);
                o.extend_from_slice(&(coords.len() as u64).to_le_bytes());
                for c in coords {
                    o.extend_from_slice(c);
                }
            }
        }
        o.extend_from_slice(&(self.links.len() as u32).to_le_bytes());
        for l in &self.links {
            o.extend_from_slice(&l.tgt.0.to_le_bytes());
            o.extend_from_slice(&l.tgt.1);
            match &l.trans {
                None => o.push(0),
                Some(t) => {
                    o.push(1);
                    open(&mut o, &t.open);
                    view(&mut o, &t.view);
                    for b in &t.branches {
                        hs(&mut o, b);
                    }
                    o.extend_from_slice(&(t.ops.len() as u32).to_le_bytes());
                    for op in &t.ops {
                        o.extend_from_slice(&op.i.to_le_bytes());
                        if let Some(old) = &op.old {
                            o.extend_from_slice(old);
                        }
                        o.extend_from_slice(&op.new);
                        if let Some(xy) = &op.xy {
                            o.extend_from_slice(xy);
                        }
                    }
                    o.extend_from_slice(&(t.helpers.len() as u32).to_le_bytes());
                    hs(&mut o, &t.helpers);
                }
            }
            o.extend_from_slice(&(l.atts.len() as u32).to_le_bytes());
            for a in &l.atts {
                o.extend_from_slice(&(a.idx.len() as u32).to_le_bytes());
                for i in &a.idx {
                    o.extend_from_slice(&i.to_le_bytes());
                }
                o.extend_from_slice(&a.data);
                o.extend_from_slice(&a.sig);
            }
        }
        open(&mut o, &self.c1_open);
        hs(&mut o, &self.c1_branch);
        hs(&mut o, &self.payload_fields);
        hs(&mut o, &self.body_branch);
        o
    }
}

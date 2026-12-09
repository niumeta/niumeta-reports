//! Circuit 0xE1: NiuMeta -> Ethereum withdrawal batch (P3-A §10.3 / §10.11).
use niumeta_eth_r0_guests::{core, run, ZkBls};
fn main() {
    run(core::run_batch::<ZkBls>);
}

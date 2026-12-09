//! Circuit 0xE2: anchor keep-alive (mode 0x02, §10.4) / shard activation (mode 0x03, §10.5).
use niumeta_eth_r0_guests::{core, run, ZkBls};
fn main() {
    run(core::run_keepalive::<ZkBls>);
}

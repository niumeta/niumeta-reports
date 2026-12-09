//! P3-B inbound Ethereum finality SP1 guest (E tier). Thin wrapper: all logic in `eth-fin-sp1-core`.
//! Private inputs (two `read_vec` items, in order): the witness, then the 32 B `reimb_recipient` (V1.2.2, feature 201;
//! all-zero = volunteer). PV is emitted **only** through `commit_slice` (P-12): exactly the 434 bytes of P3-B §3.1
//! (402 B verification prefix ‖ the recipient echoed verbatim).
#![no_main]
sp1_zkvm::entrypoint!(main);

use eth_fin_sp1_core::Error;

pub fn main() {
    let input = sp1_zkvm::io::read_vec();
    let recipient = sp1_zkvm::io::read_vec();
    let r = <[u8; 32]>::try_from(recipient.as_slice())
        .map_err(|_| Error::Wire)
        .and_then(|rr| eth_fin_sp1_core::verify(&input, &rr));
    match r {
        Ok(pv) => sp1_zkvm::io::commit_slice(&pv),
        Err(e) => panic!("eth-fin-sp1 reject: {:?} ({})", e, e as u16),
    }
}

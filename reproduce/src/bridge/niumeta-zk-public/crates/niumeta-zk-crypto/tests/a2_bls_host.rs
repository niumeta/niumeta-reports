//! Host-native sanity for §A2 #2 `deserialize_pk_skip_subgroup`.

use blst::min_pk::SecretKey;
use niumeta_zk_crypto::bls::deserialize_pk_skip_subgroup;

#[test]
fn deserialize_pk_skip_subgroup_accepts_valid_compressed_key() {
    let sk = SecretKey::key_gen(&[0xA2; 32], &[]).expect("key_gen");
    let compressed = sk.sk_to_pk().compress();
    let pk = deserialize_pk_skip_subgroup(&compressed);
    pk.validate().expect("generated key must be in subgroup");
}

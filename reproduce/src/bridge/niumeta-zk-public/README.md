# NiuMeta ZK Public — Ethereum bridge guest programs

This directory is the public audit release of the zero-knowledge guest programs used by the
NiuMeta ↔ Ethereum mainnet bridge. Auditors can rebuild each guest and compare its program vkey /
image id with the values pinned in the Ethereum contracts (`../contracts/src/Ethereum/`) and in the
NiuMeta genesis parameters.

Every proof is produced twice, by two independently written implementations (SP1 and RISC Zero),
and both must verify (decision D-23 / O-6). The two implementations share no guest crate.

## Programs

Each program is an **independent Cargo workspace** with its own `Cargo.lock` and toolchain pin;
build it from its own directory.

| Directory | Prover | Direction | Purpose |
|---|---|---|---|
| `programs/eth-v10/` | SP1 6.10.0 | NiuMeta → Ethereum | `withdrawal-batch` (circuit `0xE1`) and `keepalive` (`0xE2`: committee keep-alive / shard activation) guests, plus `host` and `crypto-v10` |
| `programs/eth-r0/` | RISC Zero 3.0.6 | NiuMeta → Ethereum | independent implementation of the same `0xE1` / `0xE2` statements |
| `programs/eth-fin-sp1/` | SP1 6.10.0 | Ethereum → NiuMeta | inbound Ethereum finality incremental guest (implementation A) |
| `programs/eth-fin-r0/` | RISC Zero 3.0.6 | Ethereum → NiuMeta | inbound Ethereum finality guest (implementation B) |
| `programs/eth-fin-diff/` | — | — | third-party differential harness for the two finality guests (Python; see its README) |

Each workspace carries a `repro-build.sh` (or a Docker recipe under `eth-v10/docker/`) for a
reproducible build of the guest ELF / image.

## Shared crates

| Crate | Contents |
|---|---|
| `crates/niumeta-zk-types` | `no_std` data types (block header, leaf structures) |
| `crates/niumeta-zk-crypto` | Blake3 header / committee-root hashing, BLS12-381 (blst and SP1-precompile paths), Merkle proofs, SP1 stdin helpers |

`programs/eth-v10/crypto-v10` compiles the `hash`, `bls`, `bls_sp1_precompile`, `io` and `merkle`
source files of `niumeta-zk-crypto` against SP1 6.10.0 via `#[path]` (no copy). A change to any
of those files changes the `withdrawal-batch` ELF and its vkey.

The workspace at this level (`Cargo.toml`) contains only the two shared crates. It still pins
`sp1-zkvm =6.2.3` for `niumeta-zk-crypto`'s `io` module; the monorepo uses that build only in
`mc-crypto` dev-dependency parity tests. All dependencies resolve to public crates.io packages:

```sh
cargo metadata --no-deps --format-version 1 | jq '.packages[].source'
```

## What the outbound guests prove

The `0xE1` / `0xE2` guests are committee-attestation machines: hash computation, BLS threshold
verification (≥ 99/129 of the committed committee) and Merkle / single-leaf binding. A valid proof
means the registered committee signed the attested root and the public values are a leaf under
it; it does not prove that the NiuMeta host built an honest tree.

## Security constants

```
BLS_DST              = b"NIUMETA_CHAIN_20260415_BLS_SIG_PROTOCOL_V1"
BRIDGE_WITNESS_DST   = b"NIUMETA_BRIDGE_WITNESS_V3_20260415_BLS_SIG"
POP_MESSAGE          = b"NIUMETA_POP_V1" || principal_id
HASH_DOMAIN_MERKLE_LEAF = 0x00, HASH_DOMAIN_MERKLE_NODE = 0x01
```

The authoritative public-values layouts are in the guests' sources and in the contract audit
package (`../contracts/audit/README.md` §2.4).

# Vendor: risc0/risc0-ethereum `RiscZeroGroth16Verifier` (tag `v3.1.0`)

| field | value |
|------|-----|
| **upstream** | https://github.com/risc0/risc0-ethereum |
| **git tag** | `v3.1.0` (lightweight tag → commit; no rc) |
| **commit** | `ff30da77ba4afdd496290ebebedb205348b15d83` (2026-11-10, "Verify the 3.1 test receipt, and check that 3.1 rejects the 3.0 one"; GitHub reports the commit as unsigned) |
| **fetched by** | ZKETH (T2), 2026-11-17: `git clone` + `git checkout v3.1.0`, files copied unmodified from `contracts/src/`; `origin/main` (`6a9bca7e`, 2026-11-10) has no change under `contracts/src` or `contracts/foundry.toml` relative to the tag |
| **why** | GHSA-mm6c-35cm-g4x2 (risc0-ethereum, critical, 2026-11-11) = on-chain side of risc0 GHSA-g6qg-9j8p-7j87: every `RiscZeroGroth16Verifier` ≤ 3.0.0 accepts a Groth16 receipt whose claim digest was replaced (any image id / journal). Fixed by 3.1.0, selector **`0xe71e6620`** (fixed recursion + Groth16 wrapper circuits, new Groth16 setup 2026-10-20.1). Supersedes `vendor/risc0-ethereum-v3.0.1` (removed). |
| **contract used** | `RiscZeroGroth16Verifier` (immutable, direct) — **never** `RiscZeroVerifierRouter` (upgradeable, owner-set routes; vendored only as the negative test case) |
| **License** | Apache-2.0 (RISC Zero files, upstream `LICENSE` copied); `groth16/Groth16Verifier.sol` is **GPL-3.0** (snarkJS-generated, upstream header kept). We point at RISC Zero's official deployment and do not distribute the bytecode ourselves (P3-C §2.3 option A). |

## Integrity

- git object integrity of the checkout (SHA-1 tree of `ff30da77`) plus an independent re-download of the three changed
  files from `raw.githubusercontent.com/risc0/risc0-ethereum/ff30da77…/contracts/src/…`: sha256 equal.
- `git diff v3.0.1 v3.1.0` over the vendored set touches exactly three files: `ControlID.sol` (new roots),
  `Groth16Verifier.sol` (new verifying key), `RiscZeroGroth16Verifier.sol` (`VERSION = "3.1.0"`). The other five sources,
  `LICENSE` and upstream `contracts/foundry.toml` are unchanged.
- Cross-check against the Rust side (crates.io sources used by ZKFIX):
  - `ControlID.CONTROL_ROOT = e6feef13db7aed4a731c7b0852de1f5c89b137726073f625d05333184d3a551d` = `risc0-circuit-recursion 4.1.0`
    `ALLOWED_CONTROL_ROOT`;
  - `ControlID.BN254_CONTROL_ID = 0ac2eaf9d5ae64ffb75c4747fde32456e9ee6db3b32350cb2a0614ba91d081de` = byte-reverse of
    `BN254_IDENTITY_CONTROL_ID = de81d091…c20a` (reversal documented in `ControlID.sol`);
  - all 26 verifying-key constants of `Groth16Verifier.sol` (alpha, beta, gamma, delta, IC0..IC5) = `risc0-groth16 3.0.6`
    `src/verifier.rs`.

## Files and sha256 (byte-identical to upstream)

| file | sha256 |
|---|---|
| `src/groth16/ControlID.sol` | `d95af60e9cfa2b002b33eef957ba3676625ffdcef343eca68652fed2d5d45f93` |
| `src/groth16/Groth16Verifier.sol` | `e11414d4edbfb9b2f5952ed90dea0ab578305de8f3fb6b97468e70942a021f76` |
| `src/groth16/RiscZeroGroth16Verifier.sol` | `94396a7989abae664abab1c2f313b94a042f1b3ec52a843ddf5d4de3f9543fcd` |
| `src/IRiscZeroSelectable.sol` | `54a8a39dd427e8ec21db31815d80a3df6df992d3244a2370ba21517dde7dd11b` |
| `src/IRiscZeroVerifier.sol` | `cfd7c80872313134d028c0250ddc86036448fb4df290ce4dba113ea80646e180` |
| `src/RiscZeroVerifierRouter.sol` | `75cda2771b91531b96db2baee4e03eedb4a2a42f10350e2a250461c3f5b064eb` |
| `src/StructHash.sol` | `9fd507fc30726dcecf35a7a1d16b2ffe34561721fa37895bb75b9c3cf07f0131` |
| `src/Util.sol` | `4711aa3c42754c996278f62091ffd1422132512e0900a9cdea3fe54235fa5896` |
| `LICENSE` | `0d542e0c8804e39aa7f37eb00da5a762149dc682d7829451287e11b938e94594` |

`foundry.toml` (ours, sha256 `c3a1ffa3…abe8`) mirrors upstream `contracts/foundry.toml` compiler options: **solc 0.8.26**,
via_ir, cancun, optimizer_runs 10000, `bytecode_hash = "none"`. OpenZeppelin (`SafeCast`, `Ownable2Step`) resolves to the
main repo `lib/openzeppelin-contracts` (5.0.2); upstream pins 5.2.0 — the compiled runtime is identical (checked in P3-C
for v3.0.1; re-confirmed by the mainnet full-equality below).

## Mainnet parity

The runtime of `RiscZeroGroth16Verifier` built here and deployed on a throw-away local anvil with
`(CONTROL_ROOT, BN254_CONTROL_ID)` is **byte-identical, immutables included** (5 313 B, keccak
`0x8639f10cacfaa87a9e4f18db3a357ae496a9c835e74ab43ac0c63143226bc59a`) to the official Ethereum mainnet deployment
**`0x8c915b5071206C6E328BC18529586c513408aB3b`** (risc0-ethereum `contracts/deployment.toml` on main, entry
`RiscZeroGroth16Verifier` version `3.1.0`, selector `0xe71e6620`; read-only `eth_getCode` at block ≈ 26 430 917;
`SELECTOR()` = `0xe71e6620`, `VERSION()` = `"3.1.0"`). Check: `bash script/verify_eth_l1_verifier_bytecode.sh`.

Mainnet state seen 2026-11-17 (read-only calls; informational, the atm does not use any of these):

| selector | version | router target (EmergencyStop) | bare verifier | `paused()` |
|---|---|---|---|---|
| `0xe71e6620` | 3.1.0 (fixed) | `0x5144A37e65fd032F628663Cb21E16490378a8630` | `0x8c915b50…aB3b` | false |
| `0x73c457ba` | 3.0.0 (**vulnerable**) | `0x9F9994Eb4Cb5200198FEfb470f8b50301662e696` | `0x2a098988…a84D` | false (stop announced "after a delay") |
| `0xbb001d44` | 2.2.0 (**vulnerable**) | `0x1efDd13f831ceeEa14940806705A53D3211CD698` | `0xafB31f5b…df9` | false |
| `0x8b38038c` | 3.1.0 pre-release | `0x9660bD6d…7F50` | `0x953814e6…2c9e` | stopped |

The emergency stops only act on the router / wrapper. A **bare** verifier has no stop switch: `0x2a098988…a84D` keeps
accepting forged receipts forever, so no NiuMeta contract may reference it again (`G-ZK-VERIFIER-VENDOR-PIN` now pins
only `0x8c915b50…aB3b`).

## Fixtures

Creation code ‖ ABI-encoded constructor args (solc 0.8.26), consumed by `test/Ethereum/L1VaultC1.t.sol`,
`BatchAtmRealProof.t.sol`, `BatchAtmGas.t.sol`:

| fixture | content | sha256 |
|---|---|---|
| `test/Ethereum/mocks/RiscZeroGroth16Verifier_v3.1.0.creation.hex` | `RiscZeroGroth16Verifier(CONTROL_ROOT, BN254_CONTROL_ID)` | `8f31552d9e360444daaad946fb006eefe6b6d9283273da0d9b21f771adac551d` |
| `test/Ethereum/mocks/RiscZeroVerifierRouter_v3.1.0.creation.hex` | `RiscZeroVerifierRouter(admin = 0x…a11c)` (router source unchanged since v3.0.1; byte-identical to the old fixture) | `019f9b0eb226b4b557c1aef90811d14275fa768fc905eb24ff948077dff7fac3` |
| `test/Ethereum/mocks/mainnet/RiscZeroGroth16Verifier_0x8c915b50.runtime.hex` | mainnet runtime (`eth_getCode`) | `01b6d92636f442b128bcaf1b5bdd1774643a329004a73ee44b0e14d7f5338d84` |
| `test/Ethereum/mocks/mainnet/RiscZeroVerifierEmergencyStop_0x5144A37e.runtime.hex` | mainnet runtime of the 3.1.0 EmergencyStop wrapper (negative case) | `4babaf1c415db6be661368c81e71e561ec137a9eb3314062ee7bf8d834b4714e` |

Regenerate / check: `bash script/verify_eth_l1_verifier_bytecode.sh` (rebuilds, compares with mainnet and with both
creation fixtures).

**MUST NOT** modify vendored source in this directory; a new upstream release is a new `vendor/risc0-ethereum-<tag>/`.

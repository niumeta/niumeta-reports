# Vendor: succinctlabs/sp1-contracts `SP1VerifierGroth16` (tag `v6.1.0`)

| field | value |
|------|-----|
| **upstream** | https://github.com/succinctlabs/sp1-contracts |
| **git tag** | `v6.1.0` |
| **commit** | `2ac5ecbbe473421a963d67e55f182e9a36576f7c` |
| **vendored files** | `src/ISP1Verifier.sol` · `src/v6.1.0/SP1VerifierGroth16.sol` · `src/v6.1.0/Groth16Verifier.sol` · `src/v6.1.0/SP1VerifierPlonk.sol` · `src/v6.1.0/PlonkVerifier.sol` (PLONK pair added P3-C 2026-11-09, unmodified from the same commit; the outbound atm uses PLONK, D-18 (b)) |
| **Contract name** | `SP1Verifier` (file `SP1VerifierGroth16.sol`) |
| **Ethereum mainnet deploy** | Groth16 `0xb69f2584CBcFf99a58C4e7002E8b89Af54a6f4e2`, PLONK `0xc3c6dDDAc8829b233Dc6536Ec024775a57b0AF2A` (see below) |
| **selector / VERIFIER_HASH** | Groth16 `0x4388a21c…`, PLONK `0x5a093a2f…` (see below) |
| **License** | MIT (upstream SPDX); `PlonkVerifier.sol` is **Apache-2.0** (Consensys gnark-generated, upstream header kept) |

## compile pin(bytecode alignment)

Aligned with upstream `contracts/foundry.toml` **`[profile.deploy]`** + pinned `solc`:

| item | value |
|----|-----|
| `solc` | `0.8.20` |
| `optimizer` | `true` |
| `optimizer_runs` | `200` |
| `via_ir` | **`false`**(MUST NOT) |
| `bytecode_hash` | `ipfs` |

Main repo `contracts/foundry.toml` uses `solc 0.8.24` + `via_ir=true`; **MUST NOT** build this directory with main profile claiming alignment.

## parity gate

`script/verify_eth_l1_verifier_bytecode.sh` (see the Ethereum mainnet parity section below).

**MUST NOT** modify vendored source in this directory to "patch vulnerability"; if parity check FAIL -> new ADR re-tag, MUST NOT same-day verbal revision on incident.



## Ethereum mainnet parity (P3-C, 2026-11-09)

sha256 (byte-identical to upstream tag `v6.1.0`): `ISP1Verifier.sol` `9e918032…7d7689`, `SP1VerifierGroth16.sol`
`48e1db5b…cb76d0`, `Groth16Verifier.sol` `d5e77712…ec457`, `SP1VerifierPlonk.sol` `23484564…82dd04`,
`PlonkVerifier.sol` `0263d7fd…bd6f9`.

| contract | mainnet (sp1-contracts `deployments/1.json`) | VERIFIER_HASH | runtime | result |
|---|---|---|---|---|
| `SP1VerifierPlonk` v6.1.0 | `0xc3c6dDDAc8829b233Dc6536Ec024775a57b0AF2A` | `0x5a093a2f…07fac` | 10 125 B | **full equal incl. CBOR / IPFS metadata** |
| `SP1VerifierGroth16` v6.1.0 | `0xb69f2584CBcFf99a58C4e7002E8b89Af54a6f4e2` | `0x4388a21c…ee696` | 6 741 B | **full equal incl. CBOR / IPFS metadata** |

Full equality needs the deployment's exact standard-JSON settings (Sourcify `exact_match`): solc 0.8.20, optimizer 200,
evmVersion **shanghai**, `bytecodeHash ipfs`, and upstream's five remappings (they enter the metadata hash).
`forge build` in this directory gives the same logic bytecode but a different IPFS hash (different remappings);
`script/verify_eth_l1_verifier_bytecode.sh` compiles with the exact settings and also re-derives
`test/Ethereum/mocks/BatchAtmSP1Verifier{Plonk,Groth16}_v6.1.0.creation.hex` (now byte-identical to the mainnet
creation code). Both mainnet verifiers have no owner / storage; the gateways `0x3B6041…185e` (PLONK) and
`0x397A5f…dA9B` (Groth16) are `Ownable` (owner = Safe 1.3.0 `0xCafEf00d348Adbd57c37d1B77e0619C6244C6878`, 2-of-3)
with `addRoute` / `freezeRoute` — the atm must take the raw verifier, never a gateway.

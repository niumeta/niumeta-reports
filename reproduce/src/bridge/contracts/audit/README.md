# NiuMeta Ethereum bridge contracts — external audit package

Status: **pre-audit, not deployed on any network.** Unit-level tests only (mock and real verifiers on a local EVM).
Prepared 2026-11-10 from the internal design / ruling / review records listed in §8. Where those records and
the code disagree, the code is authoritative; the disagreements found while preparing this package are listed in
§9 and were resolved the same day (records, NatSpec comments, test names, deployment script; contract runtime
bytecode unchanged).

Contents of this directory:

| File | Purpose |
|---|---|
| `README.md` | this document |
| `SHA256SUMS` | sha256 of every in-scope source file, the deployment script and the build configuration (`sha256sum -c audit/SHA256SUMS` from `contracts/`) |
| `run_tests.sh` | the two test commands of §5 (cancun profile, then Prague) with separate `out` / `cache` directories |

All paths below are relative to `NiuMeta-Open-Source-Gateway/contracts/` unless they start with `docs/`,
`params/`, `scripts/` or `NiuMeta-Open-Source-Gateway/`, which are relative to the repository root.

---

## 1. Scope

### 1.1 Source files

**2026-11-11 audit fixes (see §10):** contract logic changed in `NiuMetaL1Vault` / `NiuMetaGovernanceExecutor` (H-1),
`NiuMetaBatchAtm` constructor (M-1) and `NiuMetaPauseAuthority` (Info-1); the hashes, lines and sizes below are the
post-fix values. Before that: contract logic was last changed in commit `1ef444ce2`. On 2026-11-10 (§9 follow-up) only NatSpec / comments
changed in `NiuMetaL1Vault.sol`, `NiuMetaBatchAtm.sol` and `NiuMetaGovernanceExecutor.sol`: the runtime bytecode of
all seven contracts is byte-identical with the metadata (CBOR) tail removed, and the only init-code differences
of `NiuMetaBatchAtm` are the two embedded 32-byte IPFS metadata hashes (its own runtime and the `NiuMetaBatchAtmPv`
creation code, whose metadata covers the imported atm source). Runtime and init-code sizes are unchanged (§1.3).
The hashes in `SHA256SUMS` are the binding identification.

| File | Lines | sha256 | Role |
|---|---:|---|---|
| `src/Ethereum/NiuMetaL1Vault.sol` | 887 | `b4abf541…8f95` | Holds USDC; deposits (per-deposit storage commitment); pays out only on the current atm's call; pause / unpause; atm replacement (3-day timelock); solvency check; payout budget |
| `src/Ethereum/NiuMetaBatchAtm.sol` | 1 576 | `fbf5c8c0…724e` | Withdrawal terminal ("atm"): dual-proof batch submission, keep-alive / committee anchors, shard activation, claims, 44/129 guard actions, halt |
| `src/Ethereum/NiuMetaBatchAtmPv.sol` | 348 | `0bb77e9a…4245` | Stateless public-values decoder and leaf / Merkle / guard-intent checks, created by the atm constructor, called by STATICCALL only |
| `src/Ethereum/NiuMetaBatchAtmLens.sol` | 127 | `8b51b59a…6bb7` | Stateless read-only mirror of atm internal views for watchtowers / provers / tests (not on any payment or authorization path) |
| `src/Ethereum/NiuMetaPauseAuthority.sol` | 294 | `9511e26d…610d` | Stateless BLS12-381 co-signature check (EIP-2537) against the committee committed in the atm anchors; stop DST |
| `src/Ethereum/NiuMetaGovernanceAuthority.sol` | 18 | `26563d0a…4799` | Same code as the pause authority with a governance-only hash-to-curve DST |
| `src/Ethereum/NiuMetaGovernanceExecutor.sol` | 251 | `b31bae4a…391e` | The only `governance` of vault and atm: five actions authorized by ≥ 99/129 committee co-signature of a committed NiuMeta DAO record; 3-day timelock |
| `src/Ethereum/IL1VaultPayout.sol` | 89 | `c7895f31…b38f` | atm → vault interface |
| `src/Ethereum/IL1PauseAuthority.sol` | 28 | `9e941982…6bf7` | authority interface |
| `src/Ethereum/IL1AtmConfig.sol` | 24 | `b396ad1c…f1b3` | configuration an atm must expose to be installable |
| `src/verifiers/ISP1Verifier.sol` | 29 | `a8546619…4adb` | SP1 verifier interface |
| `src/verifiers/IRiscZeroVerifier.sol` | 23 | `363dd6f2…abc4ab` | RISC Zero verifier interface |

Library code compiled in: OpenZeppelin Contracts **v5.0.2** (`foundry.lock`: rev `dbb6104c`) — `IERC20`,
`SafeERC20`, `IERC20Permit`, `Address` (hashes in `SHA256SUMS`). `lib/` is not committed; it is installed by
`forge install` from `foundry.lock`.

### 1.2 Compiler and settings (`foundry.toml`, also `SHA256SUMS`)

| Setting | Value |
|---|---|
| solc | 0.8.24 (all files `pragma solidity 0.8.24`) |
| via_ir | true |
| optimizer / runs | true / 1 |
| evm_version (build profile = deployment compile target) | `cancun` — the highest target solc 0.8.24 supports (the contracts use `TLOAD` / `TSTORE` for reentrancy locks) |
| evm_version for EIP-2537 tests | `prague` passed on the command line (`--evm-version prague`); Foundry clamps the solc target to cancun (artifact metadata `evmVersion = cancun`, identical bytecode) and only the test EVM runs Prague; the authorities call the BLS12-381 precompiles 0x0b / 0x0d / 0x0f / 0x11, which exist on mainnet since Pectra |
| metadata | foundry default (`bytecode_hash = ipfs`) |
| forge | 1.7.1 (`4072e487`) |

**Deployment EVM decision (2026-11-10, recorded in C-8):** compile target `cancun` (unchanged; Prague / Osaka add
no opcode these contracts need, EIP-2537 is reached by address with plain STATICCALL; changing solc would change
the audited bytecode). The target chain must have Dencun (EIP-1153) and Pectra (EIP-2537) active — mainnet does.
The deployment script refuses to deploy if G1ADD (0x0b) does not answer. Under Osaka (EIP-7825) a transaction is
capped at 2^24 gas: every deployment step fits (§7.2); `sealVoidedLeaves` / `claimMany` must be chunked below it.

### 1.3 Runtime code sizes (cancun profile, EIP-170 limit 24 576 B)

Measured from the `out-audit` artifacts of the §5.3 run (`forge build --sizes --skip test --skip script`, re-run 2026-11-10
after the comment-only changes; identical):

| Contract | Runtime B | Margin to 24 576 B | Init code B |
|---|---:|---:|---:|
| `NiuMetaBatchAtm` | 22 839 | 1 737 | 35 307 |
| `NiuMetaL1Vault` | 13 489 | 11 087 | 17 011 |
| `NiuMetaBatchAtmPv` | 7 147 | 17 429 | 7 373 |
| `NiuMetaGovernanceExecutor` | 4 987 | 19 589 | 5 269 |
| `NiuMetaBatchAtmLens` | 4 579 | 19 997 | 4 606 |
| `NiuMetaGovernanceAuthority` | 4 372 | 20 204 | 4 399 |
| `NiuMetaPauseAuthority` | 4 252 | 20 324 | 4 279 |

(2026-11-11, after the H-1 / M-1 / Info-1 / H-2 fixes; previous values: atm 22 337 / init 34 719, vault 13 768 / 17 603, executor
5 026 / 5 308, governance authority 4 241 / 4 268, pause authority 4 121 / 4 148.)

`NiuMetaBatchAtm` init code is below EIP-3860's 49 152 B (it embeds the `NiuMetaBatchAtmPv` creation code).

### 1.4 External contracts the system calls

**Proof verifiers** (user ruling 2026-11-10, batch 11 item 6: the atm points directly at the official *bare*
verifiers — no owner, no storage, no stop switch — and NiuMeta deploys no copy). Bytecode equality with the
vendored sources was established by recompilation with the upstream settings (`docs/交接班/节点/bridge-eth-p3/P3-C-验证器对齐与可复现构建.md` §1) and is re-checked by release gate `G-ZK-VERIFIER-VENDOR-PIN` (§7.4).

| Use | Address | Runtime keccak (pinned in `params/zk/zk-stack-pins.toml`) | Source |
|---|---|---|---|
| atm `sp1Verifier` — SP1 `SP1Verifier` PLONK v6.1.0 | `0xc3c6dDDAc8829b233Dc6536Ec024775a57b0AF2A` | `0xa5c9448eec43538d11533b207300fd13277c14c0800d33549a9492e7e8bdf84b` | `vendor/sp1-contracts-v6.1.0` (commit `2ac5ecbb`), Apache-2.0 / MIT |
| atm `riscZeroVerifier` — `RiscZeroGroth16Verifier` (risc0-ethereum **3.1.0**, selector `0xe71e6620`) | `0x8c915b5071206C6E328BC18529586c513408aB3b` | `0x8639f10cacfaa87a9e4f18db3a357ae496a9c835e74ab43ac0c63143226bc59a` | `vendor/risc0-ethereum-v3.1.0` (commit `ff30da77`), GPL-3.0 (`Groth16Verifier.sol`) |
| spare, not in the atm — SP1 Groth16 v6.1.0 | `0xb69f2584CBcFf99a58C4e7002E8b89Af54a6f4e2` | `0xcceb864cd8a5a36b2073a8f2b32a773835cd2dd2c78a56f8e6fdb942feff04dd` | same as SP1 |

Owned wrappers that must **not** be used (each fails the vault's structural check, test
`L1VaultC1.test_nm3_officialMainnetBareVerifiers_pass_wrappersFail`): RISC Zero router
`0x8EaB2D97Dfce405A1692a21b3ff3A172d593D319` (3-day timelock owned by an EOA), RISC Zero EmergencyStop
`0x5144A37e65fd032F628663Cb21E16490378a8630` (3.1.0 wrapper; EOA can `estop`), SP1 gateways
`0x3B6041173B80E77f038f3F2C0f9744f04837185e` / `0x397A5f7f3dBd538f23DE225B51f532c34448dA9B` (2/3 Safe).

**RISC Zero verifier replaced (2026-11-17, ZKETH; GHSA-mm6c-35cm-g4x2 / risc0 GHSA-g6qg-9j8p-7j87, critical).** Every
`RiscZeroGroth16Verifier` ≤ 3.0.0 accepts a Groth16 receipt with a substituted claim digest (any image id / journal).
The previously pinned 3.0.0 verifier `0x2a098988600d87650Fb061FfAff08B97149Fa84D` (selector `0x73c457ba`) is a **bare**
contract and can never be stopped, so it must never be referenced again; P-13 is now the fixed 3.1.0 verifier, and the
RISC Zero image ids are the 3.1.0 reproducible builds below. 3.0.x seals are refused by it
(`BatchAtmRealProof.test_legacyR0_3_0_6_seal_rejected`). The vault / atm code is unchanged: the verifier address and
image ids are atm constructor parameters, and `script/DeployEthL1.s.sol` pins the runtime keccak and now also reads
back `SELECTOR() == 0xe71e6620`.

**USDC** (FiatToken proxy `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48`). The contracts use `balanceOf`,
`transfer`, `transferFrom` (via SafeERC20) and EIP-3009 `receiveWithAuthorization` (v, r, s overload; it
requires `to == msg.sender`, i.e. the vault). Facts read on mainnet 2026-11-09
(`docs/交接班/节点/bridge-eth-p1/P1-C-PLONK与USDC槽位核实.md`):

- Implementation slot is the **zeppelinos** slot `0x7050c9e0f4ca769c69bd3a8ef740bc37934f8e2c036e5a723fd8ee048ed3f8c3`
  (= `0x43506849D7C04F9138D1A2050bbF3A0c054402dd`, `version() == "2"`, FiatTokenV2_2); the EIP-1967 slot is zero.
- `balanceAndBlacklistStates` is slot 9: bit 255 = blacklisted, low 255 bits = balance; `_authorizationStates` slot 16.
- These slot facts are used only by NiuMeta-side storage proofs (vault reconciliation, design §15), not by the
  contracts. The contracts assume only standard ERC-20 return semantics and that a successful transfer moves
  exactly the requested amount (deposits check the balance delta).

### 1.5 Out of scope

- **zk guests** (`NiuMeta-Open-Source-Gateway/niumeta-zk-public/programs/eth-v10` SP1, `…/eth-r0` RISC Zero,
  and the deposit-finality guests `eth-fin-sp1` / `eth-fin-r0`). Per ruling O-6 the two implementations are
  written separately and are audited separately, by different auditors. This audit should treat every
  public-values field (§2.4) as "proven by both guests" and focus on whether the contracts use them soundly.
- **NiuMeta chain logic** (L3 `mc-bridge` `eth_l1` deposit claim / egress / reconciliation / governance-record /
  co-signing pipeline, release gates, tools in `tools/`).
- **Vendored verifiers and USDC** themselves (audited upstream; we only pin bytecode and check structure).
- The other `script/` files (dry-run and bytecode-parity helpers). The Arbitrum-era contracts, verifiers, scripts
  and runbooks were deleted from this directory on 2026-11-11. `script/DeployEthL1.s.sol` (§7) and its library
  `script/EthL1GenesisCommittee.sol` are in scope as the deployment procedure: review that it deploys what §7.1 says
  and that its post-deployment checks are sufficient.
- Lens (`NiuMetaBatchAtmLens`) is in scope only as a read-only mirror: a divergence from the atm's internal
  function is a monitoring bug, not a funds bug.

---

## 2. System overview and trust model

### 2.1 Components

```
 user / relayer ──deposit*──▶ NiuMetaL1Vault ◀──payout / payoutMany / markVoided── NiuMetaBatchAtm (current atm)
                               ▲   ▲  pause/unpause/proposeAtm                       ▲  │ view calls
            pauseWithThreshold │   │                                       unfreeze, │  ├─▶ NiuMetaBatchAtmPv (stateless)
         checkInvariant (any)  │   └──────── NiuMetaGovernanceExecutor ──── unhalt   │  ├─▶ SP1 PLONK verifier (bare)
                               │                │ checkQuorum (≥99, gov DST)          │  └─▶ RISC Zero Groth16 verifier (bare)
            NiuMetaPauseAuthority ◀─────────────┼── guardWithThreshold (44/129) ──────┘
              (stop DST, 44/129)        NiuMetaGovernanceAuthority ── committeeRole(shard, anchor, endpoint) ──▶ atm
```

- **Deposit**: `deposit(amount, principal)` (approve + transferFrom) or `depositWithAuthorization` (EIP-3009,
  user without ETH; the nonce is recomputed from `(from, principal, maxRelayerFee, salt)` so a relayer cannot
  change them). Each deposit stores `depositCommit[id]` (slot 0) which NiuMeta verifies with an MPT storage proof
  against a finalized execution-layer state root. Deposits are irreversible; minimum 2 USDC net (C-8 P-11).
- **Withdrawal**: NiuMeta seals withdrawal leaves into its `burn_egress_root`, signed 99/129 by the shard committee.
  A prover submits `submitBatch(sp1Proof, r0Seal, publicValues, anchorState)`; both proofs over the same bytes
  attest the committee hand-off chain from the atm's effective anchor and the inclusion of every leaf; the atm
  stores the batch meta hash. After the claim delay anyone `claim`s / `claimMany`s per leaf (keccak Merkle path);
  the atm calls the vault, which pays net to the recipient and the fee (≤ the user-signed `maxFee`) to the caller.
- **Anchors**: one storage slot per shard holds `keccak256(AnchorState)` (effective, at most one pending, and
  the previous effective anchor). A new committee endpoint becomes *pending* and matures by time
  (`anchorDelay` ≥ 6 h, growing with anchor age, D-13); `keepAlive` advances anchors without withdrawals;
  `activateShard` creates the first anchor of a new shard from an existing shard's committee (C-5).
- **Stop powers** (stop-only, never move funds): 44/129 co-signature of an acceptable committee → vault
  `pauseWithThreshold`, atm `guardWithThreshold` (FREEZE / VOID_PENDING / VOID_BATCH / ROLLBACK); automatic
  `halt` from proven NiuMeta status; permissionless `checkInvariant`. A FREEZE stops the shard's claims, batch
  submissions and shard activations only; committee hand-off (pending → maturity → promotion) continues so that a
  freeze can never age the anchors out (H-2, user ruling 2026-11-11, option B; see P8).
- **Governance**: the executor accepts a committed NiuMeta DAO record co-signed by ≥ 99/129 of the *effective*
  committee of one shard of the current atm; PAUSE executes at queue time, UNPAUSE / PROPOSE_ATM / UNFREEZE /
  UNHALT after 3 days, within 7 days.

### 2.2 No-admin principle (user ruling 2026-11-09, mandatory)

No proxy, no upgradability, no owner, no setter, no rescue / sweep, no emergency withdraw, no generic call.
Every parameter is immutable. The deployer has no power after construction (the vault can install its first atm
in its own constructor). Misdirected USDC or other tokens are locked forever (C-9). The complete privileged
surface:

| Contract | Function | Caller | Why it cannot be removed |
|---|---|---|---|
| Vault | `pause()` | governance | last-line stop when no honest 44/129 quorum exists |
| Vault | `unpause()` | governance | otherwise every (including griefing) pause is permanent; does not check solvency (C-3), records `shortfallAck` |
| Vault | `proposeAtm(newAtm)` | governance | D-19 recovery / replacement of the withdrawal terminal; 3-day vault timelock |
| Vault | `pauseWithThreshold` | anyone with ≥ 44/129 co-signature | honest-minority stop |
| Vault | `executeAtm`, `checkInvariant` | anyone | permissionless completion / accounting stop |
| atm | `unfreeze(shard)`, `unhalt()` | governance | otherwise a threshold freeze / automatic halt is permanent |
| atm | `guardWithThreshold` | anyone with ≥ 44/129 co-signature | stop-only guard |
| atm | `submitBatch`, `keepAlive`, `activateShard`, `claim`, `claimMany`, `sealVoidedLeaves` | anyone | authority comes from proofs / leaf data |
| Executor | `queue`, `execute` | anyone | authority comes from the ≥ 99/129 co-signature |
| Authorities, Pv, Lens | — | — | stateless, no privileged function |

Removed during review: vault `cancelAtm` (a new proposal replaces the pending one; any qualifying pause voids it),
atm `guardByGovernance` (governance stop = vault `pause`).

### 2.3 Roles and thresholds

| Role | Who | Power |
|---|---|---|
| Effective committee of shard s | 129 BLS keys committed in s's effective anchor (`pkRoot`), within the age fence | ≥ 44: pause vault, FREEZE any shard, VOID_PENDING / VOID_BATCH on s; ≥ 99: governance actions |
| Previous committee of shard s (G-4) | the effective committee before the last promotion, within its own age fence + 1 h | ≥ 44: same stop rights as above, plus ROLLBACK of s (only it); never governance |
| Pending committee | — | nothing (never accepted, even matured but not promoted) |
| Shard with only a pending activation anchor | — | its pending activation can be voided by any shard's committee (G-16 exception) |
| Atm-replacement voiding (R-H1) | any acceptable committee | 1st / 2nd / 3rd-and-later void of the same config hash needs 44 / 66 / 99 signers; below the bar the pause still pauses but keeps the proposal |
| Provers, keepers, relayers, watchtower submitters | anyone | submit proofs, claims, co-signatures; pay their own gas (no reimbursement, C-16) |
| Proof-bound `fee_recipient` | from public values | exclusive claim priority for `priorityWindow` (≤ 1 h) after each leaf's readyAt (D-20) |

BLS: min-pk, RFC 9380 `BLS12381G2_XMD:SHA-256_SSWU_RO_`, same-message aggregation. Stop DST
`NIUMETA_ETH_L1_PAUSE_V1_20261109_BLS_SIG`; governance DST `NIUMETA_ETH_L1_GOV_V1_20261109_BLS_SIG`
(G10-L3: separate instance so a stop signature can never be governance and vice versa). Membership is opened
against `pkRoot`, a width-256 keccak tree over the 129 EIP-2537 keys; signer keys + non-signer leaf hashes are
supplied. Committee keys passed PoP inside the hand-off guests; genesis keys are checked at deployment by the script
(audit 2026-11-11 M-1: both roots recomputed from the 129 keys, every PoP verified; §7.3) — not on-chain (§4, K-11).

### 2.4 Dual proofs (D-26) and what the contracts trust from them

`submitBatch`, `keepAlive` and `activateShard` always require **both** an SP1 PLONK proof and a RISC Zero Groth16
seal over byte-identical public values (logical AND; no single-proof path, threshold or sub-cap). The RISC Zero
journal digest is `sha256(publicValues)` computed by the atm. Batch and keep-alive programs have distinct vkeys
and image ids; activation uses the keep-alive programs with its own tag and `ver_mode`.

Public values v3 (layout SSoT `docs/交接班/节点/bridge-eth-p3/P3-A-出金批与保活guest.md` §10; all words 32 B):

| PV | Words | Fields the contracts rely on |
|---|---|---|
| common header | 0–4 | tag, `ver_mode` (0x0301 / 0x0302 / 0x0303), `chain_id` (= immutable = `block.chainid`), `network_id` = `keccak256("NiuMeta" ‖ genesis_hash)`, `atm` (= the atm) |
| batch | 23 | shard ≤ 39, `batch_seq`, `prev_anchor` (must equal effective anchor), `prev_start_height`, endpoint (epoch, committee_root, pk_root, start_height, start_time), `leaf_root`, `leaf_count` 1–4096, `total_amount`, `fee_recipient`, `sealed_total` (R2-a), `status_flags` (bit 0 halt), `status_height`, `status_time`, `policy_digest` (must equal the atm's) |
| keep-alive | 6 + 12/shard | per shard: prev anchor / start height, endpoint, `sealed_total`, `status_flags`, `status_time`, `committee_unchanged` (U-7) |
| activation | 14 | sponsor shard / anchor / start height, new shard ≠ sponsor, endpoint |

What the guests guarantee and the contracts do **not** re-check (beyond structure): that each hop of the hand-off
chain is 99/129-signed with PoP-checked incoming keys; that every leaf is in the signed `burn_egress_root`; per
leaf `min ≤ amount ≤ hourlyCapOf(d − 1)`, `maxFee < amount`, `status_time < claim_not_after ≤ status_time + 30 d`;
`sealed_total` / `halt` from the 99/129-signed status leaf; `committee_unchanged` (same-root hand-offs only).
The contract re-checks the leaf amount floor, `maxFee < amount`, `claimNotAfter ≤ statusTime + 30 d` and the
span `prev ≤ new ≤ prev + 201 600` independently.

The anchor's committee commitment `committeeRoot` is BLAKE3 over 129 compressed keys (NiuMeta consensus
format) and is only compared, never opened, on Ethereum; `pkRoot` is what the authorities open.

### 2.5 USDC-specific risks

- **Blacklist**: a blacklisted recipient makes its `claim` revert and makes a `claimMany` that contains it revert
  as a whole (I-2); the leaf is refunded on NiuMeta after `claimNotAfter`. A blacklisted *vault* stops all
  payouts and relayed deposits; there is no recovery path other than unblacklisting.
- **Seizure / burn from the vault**: creates a shortfall; `checkInvariant` pauses; governance `unpause` accepts the
  current shortfall as `shortfallAck` without checking it (C-3: with no recovery path a check would lock
  everyone forever). Monitoring and public notice are the mitigation.
- **USDC pause**: deposits and payouts revert while paused; no state is corrupted.
- **Implementation upgrade**: could change transfer / balance semantics. Deposits check the received delta
  (`L1V_ReceivedMismatch`); payouts re-check solvency after transfers. The NiuMeta side pins the implementation
  address (design §15, V-2 / V-3) and treats an upgrade as "stop first, DAO review, re-pin".
- **EIP-3009 front-running**: the authorization requires `to == msg.sender` (the vault) and the nonce binds the
  target principal and relayer fee cap; the relayer fee is `≤ maxRelayerFee` and `< value`.

---

## 3. Invariants

"Tests" name the main covering tests (file : function); "R" = `test/review/`.

**Vault accounting (slots: 0 commits, 1 count/total, 2 paid, 8 paid-nullifier, 12 paid-by-shard, 13 void set, 14 stop nonce)**

| # | Invariant | Where enforced | Tests |
|---|---|---|---|
| V1 | `totalPaidOut ≤ totalDeposited`; each payout books gross `amount + fee` | `payout` / `payoutMany` | `L1VaultFuzz.invariant_conservation`, `L1Vault.testFuzz_payoutMany_conservation`, `L1Vault.test_payout_capIgnoresDonations` |
| V2 | After every payout `outstanding − balanceOf ≤ shortfallAck`, else revert; any NEW shortfall can be turned into a pause by anyone; donations cannot trip it | `_checkSolvent`, `checkInvariant` | `L1VaultR2.test_r2c_*` (3) |
| V3 | A `withdrawalId` is paid at most once, across all atms ever installed (slot 8) | vault | `L1Vault.test_payout_duplicateId_rejected`, `…idSurvivesAtmSwitch`, `…crossAtmReplay_rejected`, `BatchAtm.test_atmReplacement_vaultNullifierBlocksReplay` |
| V4 | Slots 8 and 13 are exclusive: a paid id is never recorded voided; a voided id is never paid | `markVoided`, `payout*` | R `ReviewFix4.test_regress_NM2_sealSkipsPaidLeaf` |
| V5 | Refund soundness (NiuMeta side, G-1): slot 8 == 0 in a finalized block with timestamp > `claimNotAfter` ⇒ never payable; early refund requires slot 8 == 0 **and** slot 13 == 1 in the same finalized block | atm leaf expiry + V3/V4 | `BatchAtmR2.test_g1_*`, `L1VaultCommit.test_withdrawalPaidSlot` |
| V6 | Gross paid per NiuMeta shard (all atms) ≤ max proven `sealed_total` (slot 12 vs atm `shardSealed`, which never decreases) | vault `_bookShard`, atm `_take` | `BatchAtmR2.test_r2a_*`, `L1VaultR2.test_r2a_paidByShard_survivesAtmSwap` |
| V7 | Payout budget (G-2): leaky bucket, capacity `max(2 × dailyCurve, outstanding × 25 %)`, refill capacity/2 per day; ≤ 1.5 C in any 24 h whatever the atm does | `_spendBudget` | `L1VaultR2.test_g2_*` |
| V8 | Deposit commitment layout and slot positions are normative for NiuMeta proofs | storage order | `L1VaultCommit.*`, `L1VaultR2.test_layout_appendedSlots` |
| V9 | Net deposit ≥ `minDeposit`; received balance delta equals the requested amount | `deposit*` | `L1Vault.test_deposit_minimum`, `test_auth_*` |

**Claims (atm)**

| # | Invariant | Tests |
|---|---|---|
| A1 | A leaf is paid at most once per batch (bitmap) and per id globally (V3); duplicates in one `claimMany` pay once | `BatchAtm.test_doubleClaim_sameLeaf`, `…claimMany_duplicateLeafInCall_paysOnce`, `BatchAtmC1.test_c13_claimMany_skipsPaidElsewhere` |
| A2 | Claim only if `block.timestamp ≤ claimNotAfter` and `claimNotAfter ≤ statusTime + 30 d` | `BatchAtmR2.test_g1_*`, R `ReviewFix4.test_regress_NM1_*` |
| A3 | Not before `readyAt` = max(submit + `claimDelay` (≥ 1 h), pending maturity); leaves ≥ `largeThreshold` not before submit + `largeClaimDelay` (≥ 1 d); fee recipient priority ≤ 1 h | `BatchAtm.test_largeLeaf_TPlus1`, `…priorityWindow*`, `BatchAtmR2.test_g3prime_*` |
| A4 | Fixed-window caps: day ≤ min(curve(day), (outstanding + spentToday) × `tvlCapBps`), hour ≤ hourly curve; hourly ≤ daily pointwise; `claim` reverts, `claimMany` skips | `BatchAtm.test_dailyCap_*`, `…hourlyCap_*`, `BatchAtmC1.test_c7_*` |
| A5 | `fee ≤ maxFee < amount` ⇒ net > 0; amount ≥ `minWithdrawal` | `BatchAtm.test_feeMustBeBelowAmount`, `…feeAboveMax_reverts`, `…minimumAmount` |
| A6 | Claims stop on halted atm, frozen shard, voided batch, voided transition the batch depends on, vault paused | `BatchAtm.test_freeze_*`, `…vaultPause_blocksClaims`, `BatchAtmR2.test_r2b_*`, `…test_g4_rollback_killsAllBatchesOfRolledBackAnchor` |

**Proofs and anchors**

| # | Invariant | Tests |
|---|---|---|
| P1 | Both verifiers must accept the same pv bytes; batch vs keep-alive keys not interchangeable | `BatchAtm.test_d26_*` (8), `BatchAtmRealProof.*` (real proofs) |
| P2 | PV header binds tag, version, chain, network, atm; batch PV binds `policy_digest` | `BatchAtm.test_domainBinding`, `BatchAtmR2.test_pvVersionWord_enforced`, `…test_g7_policyDigestBound` |
| P3 | `prev_anchor` = effective anchor (after lazy promotion); epoch strictly increasing; start time clamped ≤ now and not regressing; span ≤ 201 600 blocks; anchor age ≤ `maxAnchorAge` | `BatchAtm.test_prevAnchorMismatch`, `…epochMustIncrease`, `…anchorTooOld_rejectsEverything`, `BatchAtmC1.test_c12_*` |
| P4 | Concurrency (a)–(d): one pending at a time; a batch records the transition it depends on (`pendSeq`) | `BatchAtm.test_pendingAnchor_lifecycle`, `…voidPending_killsTiedBatches_keepsOthers` |
| P5 | Pending maturity ≤ unbonding (14 d) − margin; D-13 delay grows past 24 h at slope ≥ 1:1 | `BatchAtm.test_d13_*`, `BatchAtmFuzz.testFuzz_d13Bounds` |
| P6 | A voided / rolled-back / superseded anchor commitment can never be re-created by replaying its proof | `BatchAtmR2.test_voidedAnchor_cannotBeRecreatedByReplay`, `…rolledBackAnchor_…` |
| P7 | `(shard, batch_seq)` used once (incl. VOIDED and halt batches) | `BatchAtm.test_duplicateBatch`, `BatchAtmR2.test_r2b_haltBatch_*` |
| P8 | Frozen shard (H-2 option B): no claims / batches / activations; keep-alive hand-offs continue as on a live shard (pending, `anchorDelay` / D-13 maturity, voidable, lazy promotion); while frozen a promotion keeps a previous committee that still has stop rights in the previous slot (ROLLBACK target pinned; the superseded effective commitment is recorded voided), and ROLLBACK voids every transition after the previous one; `committee_unchanged = 1` entries still refresh in place (U-7) | `BatchAtmR2.test_u7_*`, `…test_h2_*`, `FrozenShardHandoff.*` |
| P9 | New shard anchors only via dual-proof activation, starting pending | `BatchAtmC1.test_c5_*` |
| P10 | Halt: a proven `halt = 1` with `status_time > lastUnhaltAt` (and ≤ now + 15 min) halts all claims; the halt batch is never claimable | `BatchAtmR2.test_r2b_*`, R `ReviewAtm.test_regress_RL2_futureStatusTime_rejected` |

**Stop / guard / void**

| # | Invariant | Tests |
|---|---|---|
| G1 | Acceptable committee = effective (age ≤ `maxAnchorAge + anchorDelay`, + 1 h if a matured pending exists) or previous (+ 1 h grace); never pending | `BatchAtmC1.test_c1_committeeRole`, `PauseAuthority.test_g4_*`, R `ReviewFix6.test_probe_effectiveGrace_*` |
| G2 | Rights: FREEZE any shard; VOID_* only target shard (except activation-only shards); ROLLBACK only previous of target; every action freezes the target | `BatchAtmR2.test_g16_voidRequiresTargetShardCommittee`, `…test_g4_*` |
| G3 | Each `alertId` triggers once per contract; intent window ≤ 1 200 s; bodies bind chain, contract, alert, window | `PauseAuthority.test_pause_replay_rejected`, `L1Vault.test_pause_threshold_*`, `…crossVaultReplay_fails` |
| G4 | VOID_BATCH is permanent: voided ids are sealable into vault slot 13; `unfreeze` needs all voided batches sealed or past their expiry; per-batch counters | R `ReviewAtm.test_regress_RM3_voidBatch_permanent`, R `ReviewFix5.test_regress_F5M1_*`, R `ReviewFix6.test_probe_mixedVoids_bookkeeping` |
| G5 | R-H1: voiding a pending atm proposal of config hash h needs 44 / 66 / 99 signers for the 1st / 2nd / ≥3rd void; a "keep" pause does not consume its `alertId` | R `ReviewVault.*`, `L1VaultR2.test_rH1_*` |
| G6 | Membership: bitmap bits ≥ 129 rejected, popcount = distinct signers, root must equal endpoint `pkRoot`, keys on curve (G1ADD), aggregate subgroup via pairing; identity signer key / aggregate key / signature refused (Info-1) | `PauseAuthority.*` (19, real EIP-2537 under Prague), `PauseAuthority.test_blst_knownAnswer`, `…test_info1_*` |

**atm installation (C-11, N-M3)**

| # | Invariant | Tests |
|---|---|---|
| C1 | Installed atm: `vault() == this`, same governance and pause authority, non-zero `genesisAnchorsDigest`, distinct non-zero vkeys / image ids, two distinct verifiers with code, Pv distinct with code | `L1VaultC1.test_c11_proposeChecksConfig` |
| C2 | No EIP-7702 designator for atm, verifiers, Pv, governance, pause authority, USDC | R `ReviewC11Prague.test_regress_7702_*` |
| C3 | No reachable DELEGATECALL / CALLCODE / SELFDESTRUCT in atm and verifiers; additionally no reachable SLOAD / SSTORE / TLOAD / TSTORE / CREATE / CREATE2 in verifiers and Pv (one branch-free sweep per code since H-1, decision-identical to the previous scanner) | `L1VaultC1.test_c11_noDelegatecallAnywhere`, `…test_nm3_*`, R `ReviewFix5.test_regress_F5L1_transientStorageVerifier_refused`, `VaultScanEquivalence.*` (differential vs the pre-H-1 scanner) |
| C4 | Config hash (addresses + code hashes of atm, verifiers, Pv; vkeys; image ids; genesis anchors digest) pinned at proposal and re-checked at execution; any qualifying pause after the proposal voids it | `L1VaultC1.test_c11_configPinned_verifierCodeChange_rejected`, `L1Vault.test_atm_*` |

**Governance executor**

| # | Invariant | Tests |
|---|---|---|
| E1 | Only five actions with fixed targets; no generic call, no ETH, no owner | `GovernanceExecutor.test_noGenericCall_noEth`, `…wrongTarget_badKind_badArg` |
| E2 | ≥ 99 signers of the **effective** committee of `a.shard` of the current atm, governance DST | `…test_threshold_98_and_43_rejected`, `…previousCommittee_cannotGovern_effectiveCan`, `…pendingCommittee_cannotGovern` |
| E3 | Body binds chain, executor, vault, shard, seq, kind, target, arg, nonce, codeHash, configHash, prevValidUntil, validUntil (14 words, golden vector `0x970a…4271` shared with Rust) | `…test_bodyHash_layout_and_golden`, `GovCosignRustParity.test_rust_calldata_end_to_end` |
| E4 | Per shard `seq == last + 1`, or a jump only when `now > prevValidUntil` | `…test_G10L1_seqJump_onlyOverDeadRecords`, R `ReviewG10.test_regress_G10L1_*` |
| E5 | Lifting actions name the stop they lift (vault `stopNonce`, atm `freezeNonce[shard]`, `haltNonce`), checked at queue **and** execution | `…test_G10M1_*`, R `ReviewG10.test_regress_G10M1_*` |
| E6 | PROPOSE_ATM binds the new atm's code hash and its C-11 config hash (H-1: the hash `vault.proposeAtm` pins and returns; mismatch reverts the whole call — one structural scan per transaction, < 2^24 gas); then the vault's own 3 days and R-H1 apply (≈ 6 days total) | `…test_G10L2_proposeAtm_bindsCode`, `…test_proposeAtm_goesThroughVaultTimelock_andRH1`, `DeployGasCap` (real `execute(PROPOSE_ATM)`) |
| E7 | PAUSE executes at queue; others after 3 days, within 7 days, once; UNPAUSE only if current shortfall ≤ DAO-accepted maximum | `…test_pause_99_executesAtQueue`, `…test_unpause_*` |

**Reentrancy** (`test/Ethereum/Reentrancy.t.sol`, real vault + real atm with a hook token; executor with call-back
doubles). Locks: vault and atm each hold an EIP-1153 transient lock on every state-changing non-governance entry;
verifier / authority / Pv calls are STATICCALL; the executor has no lock and relies on checks-effects-interactions.

| # | Invariant | Tests |
|---|---|---|
| R1 | A token callback during `deposit` / `depositWithAuthorization` cannot enter any locked vault function (`deposit*`, `payout*`, `markVoided`, `checkInvariant`, `pauseWithThreshold`, `executeAtm`); a claim through the (unlocked) atm fails at the vault lock and the leaf stays claimable | `Reentrancy.test_deposit_*` |
| R2 | A token callback during a payout cannot enter any locked atm function (`claim`, `claimMany`, `submitBatch`, `keepAlive`, `activateShard`, `guardWithThreshold`, `sealVoidedLeaves`) or vault function; each outer claim pays exactly once | `Reentrancy.test_claim_*`, `…test_claimMany_*` |
| R3 | A verifier or pause / guard authority that calls back is refused (lock, or static context for the unlocked contract) and its proof / quorum is rejected | `Reentrancy.test_verifier_*`, `…test_guardAuthority_*`, `…test_pauseAuthority_*` |
| R4 | Executor: `lastSeq` / `executed` are written before the vault / atm call, so a call-back re-`queue`s or re-`execute`s nothing | `ExecutorReentrancyTest.*` |

Governance-only vault / atm functions (`pause`, `unpause`, `proposeAtm`, `unfreeze`, `unhalt`) are not lock-protected;
a non-governance re-entry is refused by access control (`test_deposit_hookCallsGovernanceOnly_refusedByAccessControl`),
and governance itself can only reach them through the executor (≥ 99/129) with stop-only or timelocked effects. Mainnet
USDC has no transfer callbacks; the hook token models a malicious token / upgrade.

---

## 4. Known issues and accepted residuals

Each item was either ruled on by the project owner ("user ruling", date and batch in
`docs/交接班/节点/bridge-eth-p1/P1-合约待裁定清单.md`) or is an informational item of the internal review
(`P1-合约独立安全复核.md`). Residual-behaviour tests are named `test_residual_*` and pass by demonstrating the
behaviour.

**K-1 (G10-M2) Governance dies if every anchor ages out.** Governance needs an acceptable *effective* committee
of the current atm. Since H-2 (option B, 2026-11-11) a freeze no longer stops keep-alive hand-offs, so frozen shards
do not age out by themselves; a 44/129 minority that re-stops every < 3 days keeps every queued UNPAUSE / UNFREEZE
stale (G10-M1 unchanged) only for as long as it keeps signing new stops — liveness, not permanent loss; governance,
keep-alive and the D-19 PROPOSE_ATM path stay available throughout (test
`FrozenShardHandoff.test_h2_repeatedStops_anchorsKeepAdvancing_vaultRecovers`). If no batch / keep-alive is accepted for `maxAnchorAge + anchorDelay` (≈ 13 d with C-8
parameters) on every shard, `queue` always fails: no UNPAUSE / UNFREEZE / UNHALT / PROPOSE_ATM ever again; if the
vault is paused at that moment the USDC is locked forever. Accepted without any long-range fallback (user ruling
2026-11-09, batch 10), because a fallback re-opens long-range key-purchase attacks. **Operational preconditions
(part of the accepted risk):** daily keep-alive; alert at anchor age 2 days; several independent provers; start the
atm-replacement (D-19) procedure from anchor age 5 days. Note the genesis anchor's clock starts at the genesis
endpoint's start time, clamped to the deployment time (M-1, 2026-11-11; the deployment script requires an endpoint
at most 2 h old).
Test: R `ReviewG10.test_residual_G10M2_allAnchorsAgedOut_governanceGoneForever`.

**K-2 (R-H1 residual, I-N1, I-G2, I-G3) ≥ 99/129 is the security bar.** A committee whose ≥ 99 keys are
controlled can void every atm-replacement proposal forever, and on a frozen shard it can keep its role alive by
same-committee refreshes (U-7) — since H-2 so can any honest committee through ordinary hand-offs. Conversely, from the 3rd void of the same config hash, a malicious governance
proposal passes if 31 members do not sign. A frozen shard's effective committee can govern, including unfreezing
itself (otherwise one 44-signature freeze would kill Phase 0's single shard); with several shards the weakest shard's
committee governs globally. Accepted: ≥ 99 means NiuMeta consensus is broken (user ruling 2026-11-09, batch 5).
Tests: R `ReviewVault.test_residual_RH1_99signers_stillVoid`, R `ReviewAtm.test_residual_frozenShard_selfRefresh_needs99Keys`,
R `ReviewG10.test_note_frozenShardCommittee_unfreezesItself`.

**K-3 (N-M3 / F5-L1 b, I-F5-1, I-F5-2) The verifier check is structural, not a statelessness proof.** Verifier
and Pv code must not contain reachable SLOAD / SSTORE / TLOAD / TSTORE / DELEGATECALL / CALLCODE / SELFDESTRUCT /
CREATE / CREATE2 and must not be a 7702 designator (user ruling batch 5 replaced exact code-hash pins so that
future direct verifier releases can be installed through D-19). Not excluded: a forwarder that keeps a mutable
registry address in an immutable and STATICCALLs it (it can swap routes during the 3-day timelock with an unchanged
config hash); behaviour driven by TIMESTAMP / NUMBER / BALANCE / SELFBALANCE / EXTCODE* / BLOCKHASH / PREVRANDAO /
BLOBHASH. These are left to public review of each proposal (codehashes are in the config hash) and to the release gate
for the initial deployment. The linear scanner can produce false positives on data / metadata (requires recompilation),
never false negatives on reachable code. A verifier that STATICCALLs an unassigned low address and checks only success
would change behaviour if a fork assigns a precompile there. Test: R `ReviewFix5.test_residual_F5L1_immutablePointerRouter_routeSwapDuringTimelock`.

**K-4 (EIP-7702)** Designators (`0xef0100 ‖ addr`, 23 bytes) are refused for atm, verifiers, Pv, governance,
pause authority and USDC (vault side) and for governance / verifiers / guard authority (atm side). The executor
constructor checks neither address (the vault address is predicted), and nothing on-chain checks that the
executor's authority is a `NiuMetaGovernanceAuthority`: deployment verification must (§7.3).

**K-5 (R-L4) Frozen-shard in-place refresh trusts `committee_unchanged`.** Zero-delay replacement of the effective
anchor on a frozen shard relies on both guests' same-root check (D-26 AND). Kept by design (batch 4); since H-2 any
other frozen-shard hand-off takes the ordinary pending path.

**K-18 (H-2 option B residuals, 2026-11-11).** (a) A 44/129 minority can keep the vault paused and shards frozen
indefinitely while it keeps re-stopping every < 3 days (G10-M1 nonce binding kept: a lift must name the stop it lifts);
no funds move, nothing is lost, recovery follows the first quiet 3-day window. (b) On a frozen shard a matured pending
is promoted after its delay unless voided: a forged hand-off (both guests broken) must be voided within its pending
window as on a live shard; if one is missed, the previous committee — kept in the previous slot while it still has
stop rights — can roll back everything promoted during the freeze. (c) The pinned previous committee's ROLLBACK can
restore an anchor older than `maxAnchorAge` (dead shard, as L-2 / before H-2). (d) ROLLBACK writes one void marker per
transition id since the previous one; ids grow only by dual-proof pending creations.

**K-6 (L-N1) Voids do not cross an atm replacement until sealed.** A voided batch's leaves can be re-proven on a new
atm until that batch's expiry (≤ 30 d + 15 min) unless sealed first. Runbook: seal before replacing.

**K-7 (I-2) `claimMany` is all-or-nothing on vault-level failures** (blacklisted recipient, budget exceeded).
Keepers simulate off-chain; leaves are refunded after expiry.

**K-8 (I-3) TVL cap and vault budget grow with same-day deposits**, so an attacker can raise them cheaply; the fixed
curves bind first except at small TVL. Accepted by design.

**K-9 (I-4, C-3) `shortfallAck` is set at each `unpause` and never decreases** with later donations; losses up to the
acknowledged amount do not trip `checkInvariant`. `unpause` never checks solvency.

**K-10 (I-5) Refund soundness depends on every future atm enforcing `claimNotAfter`.** The vault cannot enforce it;
D-19 review checklist item.

**K-11 (I-6) Genesis committee keys are not PoP-checked on-chain.** One rogue genesis key r = x·G − Σ others makes the
full 129-key aggregate x·G, so its holder alone could forge stop **and ≥ 99 governance** co-signatures (corrected by
audit M-1, 2026-11-11). Mitigation since M-1: `script/DeployEthL1.s.sol` refuses to deploy (and `verify(address)`
fails) unless the 129 genesis keys recompute both `committeeRoot` (BLAKE3) and `pkRoot` (keccak tree) and every key's
PoP verifies (`checkGenesisCommittee`, `script/EthL1GenesisCommittee.sol`); comparing the key file with NiuMeta's
committed roster remains an operator step (§7.3). Residual: the check is off-chain tooling — a deployment made without
the script is not protected; a D-19 replacement atm's genesis set must be reviewed the same way.

**K-12 (I-7) `unhalt` immediately releases matured pre-halt batches.** Governance has no batch-void path; runbook:
committee voids suspicious batches before UNHALT.

**K-13 (I-8) Budget-day boundary** may roll back minutes of budget when `step > initial`; not with C-8 parameters.

**K-14 (I-N2, I-N3)** A proposal-keeping pause bundle can be replayed within its ≤ 1 200 s window (re-pause only).
Halt evidence may lead Ethereum time by ≤ 15 min; unhalting within 15 min of a halt allows a replay re-halt.
Runbook: wait 15 min after a halt before UNHALT.

**K-15 Governance co-signature forgery leaves no on-chain slashing evidence** (the co-signed body is not a NiuMeta
block header). Off-chain pipeline (L3 `gov_cosign`) only signs committed records, once per `(shard, seq)`.

**K-16 Product decisions:** deposits are irreversible (no refund path); misdirected tokens are locked (C-9);
relayed deposits support only v, r, s EOA signatures, no EIP-1271 (C-10); no address blacklist in the bridge (D-21);
pause / guard submitters are not reimbursed (C-16).

**K-17 Code-size headroom**: see §1.3 — further fixes to the atm may require another split.

---

## 5. Tests

### 5.1 Inventory

| Suite | Tests | Content |
|---|---:|---|
| `test/Ethereum/L1Vault.t.sol` | 50 | deposits (direct, EIP-3009 tamper / replay / window), payout / payoutMany, atm replacement, threshold pause |
| `test/Ethereum/L1VaultR2.t.sol` | 11 | solvency check (R2-c), budget (G-2), escalating void threshold, appended slots, per-shard paid counter |
| `test/Ethereum/L1VaultC1.t.sol` | 8 | atm installation checks (C-11 / N-M3), real and mainnet verifier bytecode, privilege surface |
| `test/Ethereum/L1VaultCommit.t.sol` | 6 | normative storage layout read with `vm.load` |
| `test/Ethereum/L1VaultFuzz.t.sol` | 2 | invariant + fuzz conservation |
| `test/Ethereum/L1VaultGas.t.sol` | 5 + 5 | gas probes (mock and FiatToken-like USDC) |
| `test/Ethereum/BatchAtm.t.sol` | 58 | submit / claim / anchors / D-13 / caps / guard / D-26 dual proof |
| `test/Ethereum/BatchAtmR2.t.sol` | 26 | expiry, sealed total, halt, anchor delay, rollback, replay, frozen-shard keep-alive, policy digest, C-8 parameters |
| `test/Ethereum/BatchAtmC1.t.sol` | 13 | activation, span, TVL cap, C-13 skip, anchor packing, committee role |
| `test/Ethereum/BatchAtmGolden.t.sol` | 19 | guest golden vectors (11 batch, 6 keep-alive, 2 activation) decoded byte for byte |
| `test/Ethereum/BatchAtmRealProof.t.sol` | 11 | real SP1 PLONK + RISC Zero Groth16 (3.1.0) proofs, tamper cases, fixed-verifier selector, 3.0.6 seal refused |
| `test/Ethereum/BatchAtmFuzz.t.sol` | 2 | fuzz conservation, D-13 bounds |
| `test/Ethereum/BatchAtmGas.t.sol` | 8 | gas probes incl. real-verifier deltas |
| `test/Ethereum/PauseAuthority.t.sol` | 19 | membership, threshold, roles, blst known answer, pkRoot reference tree, identity points refused (Info-1) |
| `test/Ethereum/GovernanceExecutor.t.sol` | 23 | executor (real atm, vault, authority) |
| `test/Ethereum/GovCosignRustParity.t.sol` | 1 | Rust-produced calldata end to end |
| `test/review/ReviewVault.t.sol` / `ReviewAtm.t.sol` | 3 / 6 | review regressions R-H1, R-M1, R-M3, R-L1..R-L3, I-1 and residuals |
| `test/review/ReviewFix4.t.sol` / `ReviewFix5.t.sol` / `ReviewFix6.t.sol` | 5 / 4 / 3 | N-M1..N-M3, R-L3 grace, F5-M1 / F5-L1 / F5-L2, bookkeeping probes |
| `test/review/ReviewG10.t.sol` | 5 (+23 inherited) | G10-M1 / L1 regressions, G10-M2 residual; inherits the executor suite |
| `test/review/ReviewC11Prague.t.sol` | 5 | EIP-7702 and router-verifier refusals, R-L1 pins (Prague only) |
| `test/Ethereum/Reentrancy.t.sol` | 11 + 2 | reentrancy R1–R4 (§3): hook token on deposit / payout, re-entering verifier / authority, executor call-backs |
| `test/Ethereum/DeployEthL1Script.t.sol` | 4 | `script/DeployEthL1.s.sol` in-process: documented order, C-8 values, all post-deploy checks against the real mainnet bare-verifier runtimes; wrapper verifier / wrong chain / missing EIP-2537 / wrong genesis refused |
| `test/Ethereum/DeployGasCap.t.sol` | 1 | EIP-7825 gate: every deployment tx and the REAL `executor.queue` + `executor.execute(PROPOSE_ATM)` path ≤ 85 % of 2^24 (H-1) |
| `test/Ethereum/GenesisCommitteeCheck.t.sol` | 10 | M-1: BLAKE3 / compression known answers, genesis committee roots + PoP check (mismatch, order, bad PoP, rogue key), freshness, genesis anchor age from start time |
| `test/Ethereum/FrozenShardHandoff.t.sol` | 2 (+23 inherited) | H-2: audit PoC (44/129 re-stop every 3 days vs 99/129 DAO) — anchors keep advancing while frozen, governance and PROPOSE_ATM stay alive, vault recovers; frozen-period pending voidable / rightless |
| `test/Ethereum/VaultScanEquivalence.t.sol` | 4 | H-1: differential of the vault's scan against the verbatim pre-H-1 scanner (adversarial cases, pinned bytecodes, 2 × 4 096 fuzz runs) |

The cancun run uses etched precompile stand-ins for EIP-2537 in `PauseAuthority`-dependent suites; tests that need
real curve arithmetic are reported as **skipped** there (`vm.skip`, L-3), never silently passed. Prague runs the same
suites against the real precompiles with `NIUMETA_REQUIRE_EIP2537=1` (a suite that would fall back to the stand-ins
fails in setUp), including a blst 0.3.16 known-answer vector; release gate `G-ETH-BRIDGE-PRAGUE-SUITE` (485) runs
`audit/run_tests.sh prague` and fails on any failed or skipped test. `BatchAtmGolden` checks the
contract decoding of 19 guest golden vectors byte for byte (`test/Ethereum/fixtures/guest/`). `BatchAtmRealProof`
verifies a real SP1 PLONK proof and a real RISC Zero Groth16 seal of the same public values (`batch_b1_h0`), made
from reproducible guest builds, on runtime bytecode identical to the mainnet verifiers. `GovCosignRustParity`
replays calldata produced by the NiuMeta Rust co-signing pipeline. `L1VaultC1.test_nm3_officialMainnetBareVerifiers_pass_wrappersFail`
etches the seven mainnet runtimes (`test/Ethereum/mocks/mainnet/`) at their addresses.

### 5.2 How to run

From `NiuMeta-Open-Source-Gateway/contracts/` (needs `forge` 1.7.1 and `lib/` from `foundry.lock`; the first
via-IR compile takes several minutes):

```bash
# cancun profile: everything except the Prague-only file
FOUNDRY_OUT=out-audit FOUNDRY_CACHE_PATH=cache-audit \
  forge test --offline --match-path 'test/{Ethereum,review}/*' --no-match-path 'test/review/ReviewC11Prague.t.sol'

# Prague: real EIP-2537 / EIP-7702 suites (list = PRAGUE_SUITES in audit/run_tests.sh)
NIUMETA_REQUIRE_EIP2537=1 FOUNDRY_OUT=out-audit-prague FOUNDRY_CACHE_PATH=cache-audit-prague \
  forge test --offline --evm-version prague --match-path \
  'test/{review/ReviewC11Prague,review/ReviewG10,Ethereum/PauseAuthority,Ethereum/GovernanceExecutor,Ethereum/BatchAtmGolden,Ethereum/GovCosignRustParity,Ethereum/BatchAtmRealProof,Ethereum/DeployEthL1Script,Ethereum/DeployGasCap,Ethereum/GenesisCommitteeCheck,Ethereum/FrozenShardHandoff}.t.sol'
```

`audit/run_tests.sh [all|cancun|prague]` runs them (default both). Gas probes: add `--isolate` and match `BatchAtmGas` / `L1VaultGas`.

### 5.3 Results (2026-11-10, this package's source hashes)

Run on the source machine, forge 1.7.1, `--offline`, `out-audit*` directories (re-run after the §9 follow-up):

| Profile | Suites | Passed | Failed | Skipped |
|---|---:|---:|---:|---:|
| cancun (`test/{Ethereum,review}/*` minus `ReviewC11Prague`) | 32 | **363** | 0 | 8 (real-curve tests, visible since L-3) |
| Prague (11 files listed in `PRAGUE_SUITES`, `NIUMETA_REQUIRE_EIP2537=1`) | 11 | **144** | 0 | 0 |

(2026-11-11 after the H-1 / M-1 / L-3 / Info-1 / H-2 fixes. Before: cancun 28 suites 328, Prague 8 suites 106.)

(First package run, before the reentrancy and deployment-script suites: cancun 25 suites 311, Prague 7 files 102.)

The six keep-alive golden vectors that earlier records report as skipped are now regenerated and pass.
Fuzz: 256 runs per fuzz test; invariant: 64 runs × depth 32 (`foundry.toml`).

### 5.4 Coverage

Not available. `forge coverage --ir-minimum --report summary` (same path filter as the cancun run) fails at compile
time: `Yul exception: Cannot swap Variable value17 with Slot 0x01: too deep in the stack by 3 slots` (coverage disables
the optimizer; the code needs via-IR with optimization). Other coverage modes were not attempted. No coverage figure is claimed; the invariant tables in §3 map behaviour to tests instead.

---

## 6. Threat model and questions for auditors

### 6.1 Threat table

| Adversary / failure | Capability assumed | Intended containment | Where |
|---|---|---|---|
| Bug in one zkVM / one guest | forge one proof system's proof | D-26 AND of SP1 and RISC Zero over the same bytes | P1 |
| Bug in both guests / both zkVMs | arbitrary public values | pending-anchor delay (≥ 6 h) + 44/129 VOID / FREEZE / ROLLBACK by honest effective or previous committee; batch delay 1 h / T+1; hourly / daily / TVL caps; vault budget; sealed-total cap (only vs guest bugs); vault pause | P3–P6, A3, A4, V6, V7, G1–G4 |
| ≥ 44 malicious committee members | stop signatures | can only stop (pause, freeze, void, rollback by previous); liveness loss; R-H1 escalation protects atm replacement | G2, G5 |
| ≥ 99 malicious committee members | forge withdrawals (via honest proofs), governance | out of model (NiuMeta consensus broken); caps and delays limit the rate; K-2 | — |
| Malicious governance proposal | DAO record with ≥ 99 signatures | 3 d executor + 3 d vault timelock; honest 44 / 66 / 99 can void replacements; lifting actions bound to nonces | E5–E7, G5 |
| Malicious relayer / keeper / prover | front-run, reorder, grief | relayer cannot change principal or fee cap; fee ≤ user `maxFee`; priority window only; claims permissionless; anyone can submit proofs | V9, A5 |
| Upgradeable verifier infrastructure | owner changes routes | only bare verifiers; structural scan; release gate pins code | C2, C3, K-3 |
| EIP-7702 accounts posing as contracts | EOA key acts as atm / governance / verifier | designator refused | C2, K-4 |
| USDC issuer actions | blacklist, seize, pause, upgrade | solvency check and pause; acknowledged shortfall; NiuMeta-side implementation pin | V2, §2.5 |
| Long-range / aged keys | buy old committee keys | anchor age fence ≤ unbonding − margin; previous committee bounded; no long-range governance fallback | P5, G1, K-1 |
| Replay across chains / contracts / atms | reuse signatures or proofs | chain id, network id, atm, contract addresses in every body / PV; per-contract `alertId`; voided commitments recorded | P2, P6, G3, E3 |

### 6.2 Where we are least sure (please focus here)

1. **Anchor state machine** (`_loadAndPromote`, `_createPending`, `committeeRole`, guard actions, U-7 in-place
   refresh): can any sequence of submit / keep-alive / activation / guard / unfreeze leave a batch claimable that
   depends on a voided or rolled-back transition, or let a pending or aged committee act? Are the grace windows
   (`PREV_GRACE`, F5-L2) still strictly inside the unbonding period in all branches?
2. **R-H1 accounting** (`pauseWithThreshold`): any way for ≤ 98 signers to void a third proposal of the same config,
   or to make a "keep" pause void, or to exhaust `alertId`s of honest signers?
3. **Void permanence and unfreeze** (`VOID_BATCH`, `sealVoidedLeaves`, `voidExpiry`, `batchUnsealed`): can sealing,
   dropping expired batches or atm replacement unfreeze a shard while a non-expired voided leaf is still claimable?
4. **Structural scanner** (`_hasReachable`): correctness of the reachability rule vs EVM jumpdest analysis (PUSH data,
   trailing metadata, PUSH0); other upgradeable patterns that avoid all forbidden opcodes (beyond K-3).
5. **BLS / EIP-2537 code** in `NiuMetaPauseAuthority` (`hashToG2`, `expand_message_xmd`, Fp2 / mod-p reduction,
   G1ADD-based on-curve checks, pairing input layout, subgroup assumptions for signer keys and signature).
6. **Merkle trees**: the leaf tree uses keccak(l ‖ r) without leaf / node domain separation and a depth fixed by
   `leafCount`; the `pkRoot` tree uses zero leaves for 129..255. Is a non-leaf value ever acceptable as a leaf, or a
   non-member as a signer?
7. **Governance executor**: nonce binding (stale lifts), `seq` / `prevValidUntil` jump rule, PROPOSE_ATM
   code / config binding under CREATE2 / redeploy-at-same-address scenarios, interaction with R-H1.
8. **Vault budget and caps** (`_spendBudget`, `_roll`, TVL cap): overflow / truncation at extreme parameters, window
   edge cases, claims straddling day / hour boundaries.
9. **Deposits**: EIP-3009 nonce binding, fee handling, balance-delta assumption, `depositCount` / `totalDeposited`
   bounds; anything in `depositCommit` that NiuMeta's storage proof could mis-attribute.
10. **USDC interactions** under blacklist / pause / upgrade beyond §2.5.

---

## 7. Deployment parameters and procedure

Deployment script: `script/DeployEthL1.s.sol` (no mainnet broadcast has been made). Parameter SSoT: `docs/交接班/节点/bridge-eth-p1/P1-C8-构造参数表.md`; the script carries P-1..P-16
as constants and takes only the network id and the genesis endpoint from the environment.

### 7.1 Constructor parameters (C-8; all immutable)

| # | Parameter | Value | Contract field |
|---|---|---|---|
| P-1 | base claim delay | 1 h (floor 1 h) | atm `claimDelay` |
| P-2 | large threshold | 10 000 USDC | atm → Pv `largeThreshold` |
| P-3 | large claim delay (T+1) | 24 h (floor 1 d) | atm → Pv `largeClaimDelay` |
| P-4 | daily cap curve | 100 000 + 5 000 / day, max 1 000 000 (day 180) | atm `dailyCap*` |
| P-5 | hourly cap curve | 20 000 + 1 000 / day, max 200 000 | atm `hourlyCap*` |
| P-6 | TVL ratio | 1 250 bps (12.5 %) | atm `tvlCapBps` |
| P-7 | minimum withdrawal | 10 USDC | atm → Pv `minWithdrawal` |
| P-8 | D-13 slope | 1:1 (10 000 bps) | atm `d13SlopeBps` |
| P-9 | margin | 1 d ⇒ horizon 13 d, `maxAnchorAge` = 13 d − P-15 = 12 d 18 h | atm `unbondingSafetyMargin` |
| P-10 | fee priority window | 1 h | atm `priorityWindow` |
| P-11 | vault minimum deposit | 50 USDC (`50_000_000`; owner ruling 2026-11-24) | vault `minDeposit` |
| P-12 | SP1 verifier | `0xc3c6dDDAc8829b233Dc6536Ec024775a57b0AF2A` | atm `sp1Verifier` |
| P-13 | RISC Zero verifier | `0x8c915b5071206C6E328BC18529586c513408aB3b` (3.1.0, selector `0xe71e6620`) | atm `riscZeroVerifier` |
| P-15 | pending-anchor delay | 6 h (user ruling U-1; contract floor 6 h, ≥ P-1) | atm `anchorDelay` |
| P-16 | vault payout budget curve | `dailyInitial` 100 000, `dailyStep` 5 000 / day, `dailyFinal` 1 000 000 USDC (= P-4, batch-2 G-2: the tightest curve that never limits an atm respecting its own caps) | vault `BudgetParams` |
| — | chain id | 1 | atm `chainId` |
| — | network id | `keccak256("NiuMeta" ‖ genesis_hash)` of the production genesis | atm `networkId` |
| — | genesis shards / endpoints | Phase 0: shard 0, committee endpoint from NiuMeta committed state (epoch, committeeRoot, pkRoot, startHeight, startTime) | atm constructor |
| — | USDC | `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48` | vault `usdc` |

Program identities (SP1: candidates from two clean reproducible builds of commit `df92841b9`; RISC Zero: rebuilt for
risc0-zkvm 3.1.0 — ZKFIX reproducible build of `0201db03c`, re-derived by ZKETH from `3e92b4aaa`, same ids; see
`docs/交接班/节点/bridge-eth-p3/P3-C-验证器对齐与可复现构建.md` §3.3 / §9 — must be rebuilt if the guests, lock files,
CLI or images change):

| Field | Value |
|---|---|
| `batchProgramVKey` (SP1) | `0x0081f11fbb1d89614ef2fec4f47eb9c02702764564f34a5a1af6772027ac94c2` |
| `keepAliveProgramVKey` (SP1) | `0x000763b2adc188177fdc3689b295b42f7e1fa7880196917ab7f73ea05d879f52` |
| `batchImageId` (RISC Zero 3.1.0) | `0xeeadbc5b0e50368ef194849b495f0cfec79810d3ef175184db0dd3248151fb2e` |
| `keepAliveImageId` (RISC Zero 3.1.0) | `0x2ae285a4c698dd29196c7924730f12cbde02933863aaab74a10b6e7c493785c3` |

Build images: SP1 `ghcr.io/succinctlabs/sp1@sha256:9363a700…99f1` plus a derived layer adding the RISC-V C toolchain
(`succinctlabs/riscv-gnu-toolchain 2026.02.13`, pinned by sha256; `programs/eth-v10/docker/Dockerfile.sp1-cc`), sp1-cli
6.10.0; RISC Zero builder `risczero/risc0-guest-builder:r0.1.97.0` (`sha256:7ae0a27f…4468`). Repro script:
`NiuMeta-Open-Source-Gateway/niumeta-zk-public/programs/eth-r0/repro-build.sh`.

### 7.2 Order (single deployer EOA, CREATE addresses predicted from its nonce)

1. `NiuMetaPauseAuthority` (no arguments).
2. `NiuMetaGovernanceAuthority` (no arguments).
3. `NiuMetaGovernanceExecutor(vault = predicted address of step 5, authority = step 2)`.
4. `NiuMetaBatchAtm(params with vault = predicted step 5, guardAuthority = step 1, governance = step 3, …, genesis shards / endpoints)`
   — its constructor creates `NiuMetaBatchAtmPv`.
5. `NiuMetaL1Vault(usdc, governance = step 3, pauseAuthority = step 1, initialAtm = step 4, budget = P-4, minDeposit = P-11)`
   — `initialAtm` is mandatory (without it no committee can authenticate governance).

Then, before any funds or public announcement: §7.3, then the first `keepAlive` well within `maxAnchorAge` of step 4
(the genesis anchor's age starts at deployment, K-1).

`script/DeployEthL1.s.sol` implements exactly this order (`deploy`), refuses before broadcasting unless chain id = 1,
G1ADD (EIP-2537) answers, the two verifier addresses hold the pinned bare runtimes and USDC has code (`preflight`),
and then runs `check` (§7.3). `--sig 'verify(address)' <vault>` re-runs every check against an existing deployment.
The script's local simulation must run the chain's EVM (`--evm-version prague`), else its EIP-2537 pre-flight refuses.

Dry run (`script/dry_run_eth_l1_anvil.sh prague`: anvil `--chain-id 1 --hardfork prague`, the two mainnet bare
verifier runtimes installed at their addresses from the pinned fixtures, placeholder USDC code, test genesis values):
| Step | Contract | Gas used |
|---|---|---:|
| 1 | `NiuMetaPauseAuthority` | 944 021 |
| 2 | `NiuMetaGovernanceAuthority` | 969 927 |
| 3 | `NiuMetaGovernanceExecutor` | 1 141 138 |
| 4 | `NiuMetaBatchAtm` (+ `NiuMetaBatchAtmPv`) | 6 564 520 |
| 5 | `NiuMetaL1Vault` (installs the atm: structural scan of atm, both real verifiers, Pv) | 13 066 396 |

All five `check` assertions passed on the broadcast result and again via `verify(address)` from chain state. Step 5 is
the largest and is below the Osaka per-transaction cap (2^24 = 16 777 216) by about 3.7 M; the cost is dominated by
the byte-by-byte opcode scan, so a future `proposeAtm` of a larger atm / verifier set must be measured against that
cap before it is proposed (the scan runs inside `proposeAtm` too).

#### 7.2.1 Osaka per-transaction gas cap (EIP-7825) regression gate — measured 2026-11-10

`test/Ethereum/DeployGasCap.t.sol` (run: `forge test --evm-version prague --match-contract DeployGasCap -vv`; in the
Prague list since L-3) measures each transaction as `gasleft` execution gas + analytic intrinsic gas (21 000 base,
32 000 create, EIP-2028 calldata, EIP-3860 initcode words, EIP-7623 floor) with the real mainnet bare verifier
runtimes etched, C-8 parameters, and asserts every figure <= 85 % of 2^24 (14 260 633), i.e. >= 15 % headroom
(the figure is not a node receipt; cold/warm access, address-dependent zero bytes and later compiler or library bumps
move it, and the gate must trip long before the cap). The anvil dry run of §7.2 gives execution-only receipts that
agree with the in-test execution gas.

| Tx | Total gas | % of 2^24 | Headroom to cap |
|---|---:|---:|---:|
| `NiuMetaPauseAuthority` create | 1 075 017 | 6.4 | 15.7 M |
| `NiuMetaGovernanceAuthority` create | 1 103 819 | 6.6 | 15.7 M |
| `NiuMetaGovernanceExecutor` create | 1 254 742 | 7.5 | 15.5 M |
| `NiuMetaBatchAtm` create (+ Pv) | 7 371 054 | 43.9 | 9.4 M |
| `NiuMetaL1Vault` create (installs atm: one scan of atm, both real verifiers, Pv) | 7 474 214 | 44.5 | 9.3 M |
| second `NiuMetaBatchAtm` create (+ Pv) for a replacement | 7 381 008 | 44.0 | 9.4 M |
| `vault.proposeAtm(newAtm)` (pranked as governance) | 4 902 436 | 29.2 | 11.9 M |
| `executor.queue(PROPOSE_ATM)` (real 99/129 co-signature, Prague) | 959 051 | 5.7 | 15.8 M |
| **`executor.execute(PROPOSE_ATM)`** (the real D-19 governance path) | **4 890 448** | 29.1 | 11.9 M |
| `vault.executeAtm()` after the 3-day timelock (no scan) | 36 280 | 0.2 | — |

(2026-11-11, after H-1. Audit H-1 found that this gate measured only a pranked `vault.proposeAtm` and missed the real
path: `executor.execute(PROPOSE_ATM)` scanned the candidate twice (executor `atmConfigHash` pre-check + vault
`proposeAtm`) and cost **20 406 249** gas (> 2^24 = 16 777 216, i.e. D-19 could never execute on Osaka). Fix: the vault
returns the pinned config hash and the executor compares it (one scan), the scanner sweeps each code once with a
branch-free loop (decision-identical, `VaultScanEquivalence`). Pre-fix values: vault create 13 455 938, pranked
`proposeAtm` 10 244 661. The anvil receipts in §7.2 are pre-fix.)

Conclusion: every step fits with ≥ 55 % headroom; the binding steps are now the atm / vault creations (~44 %). Any
change that grows atm / Pv / verifier code or the vault scan must re-run this gate (it is part of release gate
`G-ETH-BRIDGE-PRAGUE-SUITE`).

### 7.3 Post-deployment verification

- Wiring: `executor.vault() == vault`, `executor.authority() == govAuthority`, `govAuthority.dst() ==
  "NIUMETA_ETH_L1_GOV_V1_20261109_BLS_SIG"`, `vault.governance() == executor`, `vault.pauseAuthority() ==
  pauseAuthority`, `vault.atm() == atm`, `atm.vault() == vault`, `atm.governance() == executor`,
  `atm.guardAuthority() == pauseAuthority`, `vault.usdc()` = USDC proxy (I-G4).
- Code: each deployed runtime equals a build of the audited sources with §1.2 settings (immutables substituted);
  `pvCodec` code hash; `vault.atmConfigHash(atm)` recomputed off-chain. The script compares each runtime with the
  build artifact after masking the artifact's `immutableReferences`, re-runs the vault's structural scan
  (`atmConfigHash(atm)`) and recomputes that hash from the observed code hashes.
- Parameters: every value of §7.1 read back; `atm.chainId() == 1`; `networkId` recomputed from the production genesis;
  `policyDigest` recomputed from `deployedAt` and P-5 / P-7; `genesisAnchorsDigest` equals the NiuMeta committed
  committee; `anchorHash(0)` recomputed with `effTime = min(startTime, deployedAt)` (M-1).
- Genesis committee (M-1, before broadcasting and in `verify(address)`): `checkGenesisCommittee` reads
  `NIUMETA_GENESIS_COMMITTEE` (JSON: 129 EIP-2537 keys in canonical order, principals, EIP-2537 G2 PoPs; the file must
  lie inside `contracts/` because of Foundry `fs_permissions`), recomputes `committeeRoot` = BLAKE3 over the canonical
  compressed keys (strictly ascending) and `pkRoot` = width-256 keccak tree, and verifies every PoP (BLS over
  `"NIUMETA_POP_V1" ‖ principal`, consensus DST `NIUMETA_CHAIN_20260415_BLS_SIG_PROTOCOL_V1`, EIP-2537 pairing, identity
  key / signature refused); any mismatch refuses. `checkGenesisFresh` (broadcast only) requires the endpoint start time
  ≤ now and ≥ now − 2 h (current ~100-min committee epoch + slack). Operator step that stays off-chain: the key /
  principal / PoP file is taken from NiuMeta committed state and compared with the committed Working roster.
- Verifiers: release gate **`G-ZK-VERIFIER-VENDOR-PIN`** (sequence 483,
  `scripts/release-gate/checks/check_g_zk_verifier_vendor_pin.sh`, pin list `params/zk/zk-stack-pins.toml`):
  offline mode checks vendor source / config / creation-fixture sha256, runtime keccak of the seven mainnet runtimes,
  that SP1 creation fixtures contain the mainnet runtimes, that the C-8 table lists the bare addresses and no wrapper;
  run additionally with `G_ZK_VERIFIER_NETWORK=1` (re-reads `eth_getCode` of the seven addresses) and
  `G_ZK_VERIFIER_REBUILD=1` (re-runs `script/verify_eth_l1_verifier_bytecode.sh`, recompilation with upstream settings).
- NiuMeta side: feature-112 genesis pin (vault address, chain id 1, USDC, implementation) and tag-4 atm code hash equal
  the deployed values; NiuMeta per-leaf bounds use the same P-5 / P-7 values and the committed `deployedAt`.

---

## 8. Source records

- Design: `docs/交接班/节点/2026-11-08-跨链桥迁以太坊主网ZK入出金设计稿.md` (§11.5 anchor rules, §12 fees, §14 rulings
  D-19..D-26 and ZK stack pins, §15 reconciliation / halt).
- `docs/交接班/节点/bridge-eth-p1/`: `P1-A-L1金库合约.md`, `P1-B-批量出金合约.md`, `P1-C-PLONK与USDC槽位核实.md`,
  `P1-C8-构造参数表.md`, `P1-合约待裁定清单.md` (all rulings and implementation batches 1–11),
  `P1-合约独立安全复核.md` (internal review: R-*, N-*, F5-*, G10-* findings, fixes and regression tests).
- `docs/交接班/节点/bridge-eth-p3/P3-A-出金批与保活guest.md` §10 (public values v3 SSoT),
  `P3-C-验证器对齐与可复现构建.md` (verifier bytecode equality, reproducible ids, real proofs).

Internal review history: Critical 0 / High 1 / Medium 3 / Low 4 (first round), then five follow-up rounds on the
fixes (N-M1..N-M3, L-N1/2, F5-M1, F5-L1/2) and one on the governance executor (G10-M1/M2, G10-L1..L3). All are fixed
with regression tests except the accepted residuals of §4. The internal reviewer was the same model family as the
authors; treat it as a self-review.

---

## 9. Inconsistencies between records and code — resolved 2026-11-10

Found while preparing this package; all fixed the same day (主会话代定，待用户知悉 where a value was chosen). Code was
authoritative in every case; no contract behaviour changed (runtime bytecode identical without metadata, §1.1).

1. **C-8 P-9 `maxAnchorAge`** — the table said "12 d 23 h"; corrected to `13 d − anchorDelay` = **12 d 18 h**
   (`BatchAtmR2.test_g7_c8Parameters_andLeafCap`).
2. **C-8 missing inputs** — added P-15 atm `anchorDelay` = 6 h (user ruling U-1; ≥ 2 × the ~102 min deterministic
   finality interval so the slow watchtower path fits the pending window; a larger value would delay the first
   withdrawal after every committee change and shorten `maxAnchorAge` without a ruling) and P-16 vault
   `BudgetParams` = P-4 (batch-2 G-2 record; the tightest curve that never limits an atm respecting its own caps —
   the vault's budget clock starts a few blocks after the atm's, so for those seconds after each atm day boundary
   the budget lags one step; worst case a transient `L1V_BudgetExceeded`, retry succeeds).
3. **Vault NatSpec header** — now states the N-M3 scan sets (atm: DELEGATECALL / CALLCODE / SELFDESTRUCT;
   verifiers and Pv additionally SLOAD / SSTORE / TLOAD / TSTORE / CREATE / CREATE2; no 7702 designator) and that
   only a governance pause or a threshold pause meeting the R-H1 44 / 66 / 99 threshold voids a proposal
   (`checkInvariant` and below-threshold pauses keep it); same correction in the `pauseWithThreshold` `@dev`.
4. **atm NatSpec header** — `payout` / `payoutMany` shown with their 7 arguments (`…, shard, sealedCap`).
5. **Executor NatSpec** — G10-M2 recorded as accepted residual (user ruling 2026-11-09, batch 10, with the
   operational preconditions of K-1); deployment order now includes the pause authority.
6. **CLAUDE.md** feature-118 line — corrected by the main session (commit `5c5e42d1e`).
7. **P1-B §11 item 1** — now `minWithdrawal ≤ amount ≤ hourlyCapOf(d − 1)` (P3-A §10.8, `policyDigest`).
8. **Old test counts / names** — the batch notes in the ruling list keep their historical counts with an added dated
   "current count" line; tests renamed: `test_atm_cancel` → `test_atm_noCancel_laterProposalReplaces_govPauseInvalidates`,
   `test_pause_threshold_windowAndEpoch` → `test_pause_threshold_intentWindow_committeeNotAcceptable_zeroAlertId`,
   `test_u9_*` → `test_rH1_secondVoidOfSameConfigNeeds66` / `test_rH1_66InvalidatesAgain_andOtherConfigCountsFresh`.
9. **Deployment EVM version** — decided in §1.2 (compile target cancun; chain must have Dencun + Pectra);
   `script/DeployEthL1.s.sol` + anvil Prague dry run (§7.2).
10. **Reentrancy** — dedicated suite `test/Ethereum/Reentrancy.t.sol` (§3, R1–R4).

---

## 10. External-audit fixes — 2026-11-11

Findings: `docs/交接班/节点/2026-11-11-以太坊桥合约安全审计报告.md` (§8 there records commits, gas and tests).

| Finding | Fix | Commit |
|---|---|---|
| M-1 genesis trust root unchecked | `DeployEthL1.checkGenesisCommittee` (both roots from the 129 keys + every PoP; `script/EthL1GenesisCommittee.sol`), `checkGenesisFresh` (≤ 2 h); atm genesis anchor `effTime = min(startTime, now)` | `716f72e42` |
| H-1 PROPOSE_ATM over the EIP-7825 cap | `vault.proposeAtm` returns the pinned config hash, executor compares (one scan); branch-free single-sweep scanner; DeployGasCap measures the real executor path (20.41 M → 4.89 M) | `6519c3605` |
| L-3 real EIP-2537 tests could be skipped silently | `NIUMETA_REQUIRE_EIP2537`, `vm.skip`, release gate `G-ETH-BRIDGE-PRAGUE-SUITE` (485) | `7130b4eb8`, `9d3cd8f91` |
| Info-1 identity points | identity signer key / aggregate key / signature refused | `cb788bc15` |
| H-2 44/129 minority vetoes every lift, anchors age out (option B, user ruling 2026-11-11) | freeze stops claims / batches / activations only; frozen-shard hand-off continues (pending → maturity → promotion, voidable); previous committee pinned while it has stop rights; ROLLBACK voids every transition since the previous one; G10-M1 nonces unchanged | H-2 commit (audit report §8.1) |

// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IL1PauseAuthority} from "./IL1PauseAuthority.sol";
import {NiuMetaBatchAtm} from "./NiuMetaBatchAtm.sol";

/// @title NiuMetaPauseAuthority — immutable, stateless threshold stop authority (C-1 / C-2)
///
/// @notice Answers "did ≥ 44 of the 129 members of an ACCEPTABLE anchor committee of one shard of
///         atm `anchorSource` BLS-sign `bodyHash`, and which committee was it?" for the vault pause
///         and the atm guard. Acceptable = the shard's effective anchor committee, or its previous
///         effective committee within the anchor-age fence (G-4 / U-2; `NiuMetaBatchAtm.committeeRole`).
///         No storage, no owner, no constructor argument, no roster, no governance entry: the
///         signer set is whatever committee the atm's anchors hold (they advance only through dual
///         ZK proofs, D-26), so it follows NiuMeta's committee automatically. The caller applies its
///         own rights rules on the returned (shard, role, signerCount) (G-16 / U-9).
///
/// @dev Committee opening (user ruling 2026-11-09, "pubkey Merkle root"): every anchor endpoint
///      commits `pkRoot` (P3-A §10.2), a keccak Merkle tree of width 256 whose leaf i (i < 129) is
///      `keccak256(pk_i)` with `pk_i` the 128-byte EIP-2537 uncompressed G1 key of the i-th member in
///      canonical (`committeeRoot`) order, leaves 129..255 = bytes32(0), node = keccak256(l ‖ r). The
///      guests compute it from the same 129 keys as `committeeRoot` (on-curve, canonical, distinct).
///      The co-signature carries the signer keys and the leaf hashes of the NON-signers; the
///      authority recomputes the root (≤ 135 keccak, zero subtrees precomputed) — no BLAKE3, no full
///      key set. Distinct indices ⇒ distinct members (committee keys are distinct by construction).
///
/// @dev Signature scheme: BLS12-381 min-pk (pk ∈ G1, sig ∈ G2), RFC 9380 hash_to_curve
///      `BLS12381G2_XMD:SHA-256_SSWU_RO_` with DST `DST` over the 32-byte message `bodyHash`;
///      same-message aggregation (keys are rogue-key safe: every committee key passed PoP in the
///      hand-off guest, genesis keys are deploy-time trusted). Verified with the EIP-2537 precompiles
///      (Prague; addresses fixed by the EIP): G1ADD 0x0b, G2ADD 0x0d, PAIRING 0x0f, MAP_FP2_TO_G2
///      0x11, plus SHA-256 0x02 and MODEXP 0x05. On-curve of every signer key is checked by G1ADD,
///      subgroup of the aggregate by the pairing precompile; identity (all-zero) signer keys, aggregate
///      key and signature are refused (Info-1, defence in depth).
///
/// @dev `cosign = abi.encode(CoSign)`:
///      shard        any shard of the atm
///      end          the committee endpoint; `anchorCommitOf(shard, end)` must be the shard's stored
///                   effective or previous anchor commitment (`committeeRole`)
///      st           current packed anchor preimage of `shard` (`anchorHash[shard]`)
///      signers      bitmap, bit i ⇒ member i signed (bits ≥ 129 must be zero); popcount = signer count
///      signerKeys   popcount × 128 B EIP-2537 G1 keys, ascending index order
///      otherLeaves  (129 − popcount) leaf hashes of the non-signers, ascending index order
///      signature    256 B uncompressed G2 aggregate signature
contract NiuMetaPauseAuthority is IL1PauseAuthority {
    uint256 public constant COMMITTEE_SIZE = 129;
    /// @notice C-2: 44 / 129 (> 1/3). Stop-only, so a low bar lets an honest minority stop early.
    uint256 public constant THRESHOLD = 44;
    /// @notice pkRoot tree depth (width 256 ≥ 129).
    uint256 public constant PK_TREE_DEPTH = 8;
    bytes public constant DST = "NIUMETA_ETH_L1_PAUSE_V1_20261109_BLS_SIG";

    uint8 internal constant STATUS_OK = 0;
    uint8 internal constant STATUS_COMMITTEE_NOT_ACCEPTABLE = 1;
    uint8 internal constant STATUS_BELOW_THRESHOLD = 2;

    struct CoSign {
        uint16 shard;
        NiuMetaBatchAtm.Endpoint end;
        NiuMetaBatchAtm.AnchorState st;
        uint256 signers;
        bytes signerKeys;
        bytes32[] otherLeaves;
        bytes signature;
    }

    error PA_PkRootMismatch();
    error PA_BadSignerBitmap();
    error PA_BadSignerKeys();
    error PA_BadSignature();
    error PA_PrecompileFailed();

    /// @notice Hash-to-curve DST actually used by this instance (`DST` here; G10-L3: the governance
    ///         instance `NiuMetaGovernanceAuthority` overrides it so stop and governance co-signatures are
    ///         domain-separated at the BLS layer, not only by the body preimage).
    function dst() external pure returns (bytes memory) {
        return _dst();
    }

    function _dst() internal pure virtual returns (bytes memory) {
        return DST;
    }

    /// @inheritdoc IL1PauseAuthority
    function checkQuorum(address anchorSource, bytes32 bodyHash, bytes calldata cosign)
        external
        view
        returns (uint8, uint16, uint8, uint256)
    {
        CoSign memory c = abi.decode(cosign, (CoSign));
        if (anchorSource.code.length == 0) return (STATUS_COMMITTEE_NOT_ACCEPTABLE, c.shard, 0, 0);
        uint8 role = NiuMetaBatchAtm(anchorSource).committeeRole(c.shard, c.st, c.end);
        if (role == 0) return (STATUS_COMMITTEE_NOT_ACCEPTABLE, c.shard, 0, 0);
        if (c.signers >> COMMITTEE_SIZE != 0) revert PA_BadSignerBitmap();
        uint256 n = _popcount(c.signers);
        if (n < THRESHOLD) return (STATUS_BELOW_THRESHOLD, c.shard, role, n);
        if (
            c.signerKeys.length != n * 128 || c.otherLeaves.length != COMMITTEE_SIZE - n
                || c.signature.length != 256
        ) revert PA_BadSignerKeys();
        (bytes memory agg, bytes32 root) = _openAndAggregate(c.signers, c.signerKeys, c.otherLeaves);
        if (root != c.end.pkRoot) revert PA_PkRootMismatch();
        if (!_pairingOk(agg, hashToG2(bodyHash), c.signature)) revert PA_BadSignature();
        return (STATUS_OK, c.shard, role, n);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // membership
    // ─────────────────────────────────────────────────────────────────────────

    function _popcount(uint256 x) internal pure returns (uint256 n) {
        unchecked {
            while (x != 0) {
                x &= x - 1;
                n++;
            }
        }
    }

    /// @notice pkRoot of 129 leaf hashes (width-256 tree, zero padding leaves). Public for tooling.
    function pkRootOfLeaves(bytes32[] memory leaves) public pure returns (bytes32) {
        if (leaves.length != COMMITTEE_SIZE) revert PA_BadSignerKeys();
        return _root(leaves);
    }

    /// @notice Leaf of one EIP-2537 G1 key (128 B).
    function pkLeaf(bytes memory pk) public pure returns (bytes32) {
        if (pk.length != 128) revert PA_BadSignerKeys();
        return keccak256(pk);
    }

    /// @dev Root of `lv` (length 129), padded to 256 with bytes32(0) leaves; destroys `lv`.
    function _root(bytes32[] memory lv) internal pure returns (bytes32 r) {
        assembly ("memory-safe") {
            let n := mload(lv)
            let base := add(lv, 0x20)
            let z := 0 // zero-subtree hash at the current level
            for { let d := 0 } lt(d, 8) { d := add(d, 1) } {
                let m := shr(1, add(n, 1))
                for { let j := 0 } lt(j, m) { j := add(j, 1) } {
                    let i := shl(1, j)
                    mstore(0x00, mload(add(base, shl(5, i))))
                    switch lt(add(i, 1), n)
                    case 1 { mstore(0x20, mload(add(base, shl(5, add(i, 1))))) }
                    default { mstore(0x20, z) }
                    mstore(add(base, shl(5, j)), keccak256(0x00, 0x40))
                }
                n := m
                mstore(0x00, z)
                mstore(0x20, z)
                z := keccak256(0x00, 0x40)
            }
            r := mload(base)
        }
    }

    /// @dev For every index i < 129: signer ⇒ next 128-byte key (EIP-2537 padding checked), leaf =
    ///      keccak256(key), key G1ADD-ed into the aggregate (on-curve checked by the precompile);
    ///      non-signer ⇒ next supplied leaf hash. Returns (aggregate pk, recomputed pkRoot).
    function _openAndAggregate(uint256 signers, bytes memory pks, bytes32[] memory others)
        internal
        view
        returns (bytes memory agg, bytes32 root)
    {
        agg = new bytes(128);
        bytes32[] memory leaves = new bytes32[](COMMITTEE_SIZE);
        bool okKey = true;
        bool okAdd = true;
        assembly ("memory-safe") {
            let pp := add(pks, 0x20)
            let op := add(others, 0x20)
            let lp := add(leaves, 0x20)
            let acc := add(agg, 0x20)
            let buf := mload(0x40) // 256-byte scratch for G1ADD input (not allocated)
            let first := 1
            for { let i := 0 } lt(i, 129) { i := add(i, 1) } {
                switch and(shr(i, signers), 1)
                case 1 {
                    // EIP-2537 field elements: 16 zero bytes ‖ 48-byte big-endian value (x, y)
                    if or(shr(128, mload(pp)), shr(128, mload(add(pp, 0x40)))) {
                        okKey := 0
                        break
                    }
                    // Info-1 (audit 2026-11-11): the identity (all-zero encoding) is never a valid key
                    if iszero(or(or(mload(pp), mload(add(pp, 0x20))), or(mload(add(pp, 0x40)), mload(add(pp, 0x60))))) {
                        okKey := 0
                        break
                    }
                    mstore(add(lp, shl(5, i)), keccak256(pp, 128))
                    switch first
                    case 1 {
                        mcopy(acc, pp, 128)
                        first := 0
                    }
                    default {
                        mcopy(buf, acc, 128)
                        mcopy(add(buf, 128), pp, 128)
                        if iszero(staticcall(gas(), 0x0b, buf, 256, acc, 128)) { okAdd := 0 }
                        if iszero(eq(returndatasize(), 128)) { okAdd := 0 }
                        if iszero(okAdd) { break }
                    }
                    pp := add(pp, 128)
                }
                default {
                    mstore(add(lp, shl(5, i)), mload(op))
                    op := add(op, 0x20)
                }
            }
        }
        if (!okKey) revert PA_BadSignerKeys();
        if (!okAdd) revert PA_PrecompileFailed();
        root = _root(leaves);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // BLS (EIP-2537)
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice RFC 9380 hash_to_curve(BLS12381G2_XMD:SHA-256_SSWU_RO_, DST) of the 32-byte `m`,
    ///         EIP-2537 G2 encoding (256 B). MAP_FP2_TO_G2 already clears the cofactor, and
    ///         clear_cofactor is linear, so map(u0) + map(u1) = clear_cofactor(Q0 + Q1).
    function hashToG2(bytes32 m) public view returns (bytes memory h) {
        bytes memory d = _dst();
        bytes memory dstPrime = abi.encodePacked(d, uint8(d.length));
        // expand_message_xmd(m, DST, 256): ell = 8 SHA-256 blocks
        bytes32 b0 = sha256(abi.encodePacked(bytes32(0), bytes32(0), m, uint16(256), uint8(0), dstPrime));
        bytes32[8] memory b;
        b[0] = sha256(abi.encodePacked(b0, uint8(1), dstPrime));
        for (uint256 i = 1; i < 8; i++) {
            b[i] = sha256(abi.encodePacked(b0 ^ b[i - 1], uint8(i + 1), dstPrime));
        }
        bytes memory u0 = abi.encodePacked(_modP(b[0], b[1]), _modP(b[2], b[3]));
        bytes memory u1 = abi.encodePacked(_modP(b[4], b[5]), _modP(b[6], b[7]));
        bytes memory q0 = _call(address(0x11), u0, 256);
        bytes memory q1 = _call(address(0x11), u1, 256);
        h = _call(address(0x0d), abi.encodePacked(q0, q1), 256);
    }

    /// @dev 64-byte big-endian integer mod p, as a 64-byte EIP-2537 field element (16 zero ‖ 48).
    function _modP(bytes32 hi, bytes32 lo) internal view returns (bytes memory) {
        bytes memory r = _call(
            address(0x05),
            abi.encodePacked(
                uint256(64),
                uint256(1),
                uint256(48),
                hi,
                lo,
                uint8(1),
                bytes16(0x1a0111ea397fe69a4b1ba7b6434bacd7),
                bytes32(0x64774b84f38512bf6730d2a0f6b0f6241eabfffeb153ffffb9feffffffffaaab)
            ),
            48
        );
        return abi.encodePacked(bytes16(0), r);
    }

    /// @dev EIP-2537 encodes the point at infinity as all-zero bytes (128 B in G1, 256 B in G2).
    function _isIdentity(bytes memory p) internal pure returns (bool z) {
        assembly ("memory-safe") {
            let acc := 0
            let q := add(p, 0x20)
            for { let e := add(q, mload(p)) } lt(q, e) { q := add(q, 0x20) } { acc := or(acc, mload(q)) }
            z := iszero(acc)
        }
    }

    function _call(address pc, bytes memory input, uint256 outLen) internal view returns (bytes memory out) {
        (bool ok, bytes memory r) = pc.staticcall(input);
        if (!ok || r.length != outLen) revert PA_PrecompileFailed();
        out = r;
    }

    /// @dev e(aggPk, H(m)) == e(G1, sig)  ⇔  e(aggPk, H(m)) · e(−G1, sig) == 1.
    ///      Info-1 (audit 2026-11-11, defence in depth): an identity aggregate key or identity signature is
    ///      rejected before the pairing — e(O, H) · e(−G1, O) == 1 would accept any message.
    function _pairingOk(bytes memory aggPk, bytes memory hm, bytes memory sig) internal view returns (bool) {
        if (_isIdentity(aggPk) || _isIdentity(sig)) return false;
        bytes memory input = abi.encodePacked(
            aggPk,
            hm,
            // −G1 generator: (x, p − y), each 16 zero bytes ‖ 48-byte field element
            bytes32(0x0000000000000000000000000000000017f1d3a73197d7942695638c4fa9ac0f),
            bytes32(0xc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb),
            bytes32(0x00000000000000000000000000000000114d1d6855d545a8aa7d76c8cf2e21f2),
            bytes32(0x67816aef1db507c96655b9d5caac42364e6f38ba0ecb751bad54dcd6b939c2ca),
            sig
        );
        if (input.length != 768) revert PA_PrecompileFailed();
        (bool ok, bytes memory r) = address(0x0f).staticcall(input);
        if (!ok || r.length != 32) return false; // invalid point / not in subgroup ⇒ reject
        return abi.decode(r, (uint256)) == 1;
    }
}

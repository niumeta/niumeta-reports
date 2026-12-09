// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @title Blake3 — BLAKE3 hash (32-byte output, unkeyed) for deployment tooling only
/// @notice Used by `DeployEthL1` to recompute the genesis `committeeRoot` = BLAKE3(129 × 48-byte canonical
///         compressed keys) exactly as the guests' `compute_committee_root` (niumeta-zk-crypto `hash.rs`).
///         Off-chain simulation only (never deployed as part of the bridge); gas is irrelevant, so the code
///         follows the reference implementation literally (chunk state + chaining-value stack).
///         Known-answer vectors from the reference implementation: `test/Ethereum/GenesisCommitteeCheck.t.sol`.
library Blake3 {
    uint32 internal constant CHUNK_START = 1;
    uint32 internal constant CHUNK_END = 2;
    uint32 internal constant PARENT = 4;
    uint32 internal constant ROOT = 8;

    function _iv() private pure returns (uint32[8] memory iv) {
        iv = [
            uint32(0x6A09E667),
            0xBB67AE85,
            0x3C6EF372,
            0xA54FF53A,
            0x510E527F,
            0x9B05688C,
            0x1F83D9AB,
            0x5BE0CD19
        ];
    }

    function _rotr(uint32 x, uint32 n) private pure returns (uint32) {
        unchecked {
            return (x >> n) | (x << (32 - n));
        }
    }

    function _g(uint32[16] memory s, uint256 a, uint256 b, uint256 c, uint256 d, uint32 mx, uint32 my) private pure {
        unchecked {
            s[a] = s[a] + s[b] + mx;
            s[d] = _rotr(s[d] ^ s[a], 16);
            s[c] = s[c] + s[d];
            s[b] = _rotr(s[b] ^ s[c], 12);
            s[a] = s[a] + s[b] + my;
            s[d] = _rotr(s[d] ^ s[a], 8);
            s[c] = s[c] + s[d];
            s[b] = _rotr(s[b] ^ s[c], 7);
        }
    }

    /// @dev BLAKE3 compression; returns the full 16-word output.
    function _compress(uint32[8] memory cv, uint32[16] memory m, uint64 counter, uint32 blockLen, uint32 flags)
        private
        pure
        returns (uint32[16] memory s)
    {
        uint32[8] memory iv = _iv();
        for (uint256 i = 0; i < 8; i++) {
            s[i] = cv[i];
        }
        s[8] = iv[0];
        s[9] = iv[1];
        s[10] = iv[2];
        s[11] = iv[3];
        s[12] = uint32(counter);
        s[13] = uint32(counter >> 32);
        s[14] = blockLen;
        s[15] = flags;
        uint8[16] memory perm = [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8];
        uint32[16] memory w = m;
        for (uint256 r = 0; r < 7; r++) {
            _g(s, 0, 4, 8, 12, w[0], w[1]);
            _g(s, 1, 5, 9, 13, w[2], w[3]);
            _g(s, 2, 6, 10, 14, w[4], w[5]);
            _g(s, 3, 7, 11, 15, w[6], w[7]);
            _g(s, 0, 5, 10, 15, w[8], w[9]);
            _g(s, 1, 6, 11, 12, w[10], w[11]);
            _g(s, 2, 7, 8, 13, w[12], w[13]);
            _g(s, 3, 4, 9, 14, w[14], w[15]);
            if (r < 6) {
                uint32[16] memory p;
                for (uint256 i = 0; i < 16; i++) {
                    p[i] = w[perm[i]];
                }
                w = p;
            }
        }
        for (uint256 i = 0; i < 8; i++) {
            s[i] ^= s[i + 8];
            s[i + 8] ^= cv[i];
        }
    }

    function _cv(uint32[16] memory s) private pure returns (uint32[8] memory o) {
        for (uint256 i = 0; i < 8; i++) {
            o[i] = s[i];
        }
    }

    /// @dev 64-byte block `data[off .. off + len)` (len ≤ 64), zero padded, as 16 little-endian words.
    function _words(bytes memory data, uint256 off, uint256 len) private pure returns (uint32[16] memory m) {
        for (uint256 i = 0; i < len; i++) {
            m[i / 4] |= uint32(uint8(data[off + i])) << uint32(8 * (i % 4));
        }
    }

    function _parentWords(uint32[8] memory l, uint32[8] memory r) private pure returns (uint32[16] memory m) {
        for (uint256 i = 0; i < 8; i++) {
            m[i] = l[i];
            m[i + 8] = r[i];
        }
    }

    /// @notice BLAKE3(data), 32-byte output.
    function hash(bytes memory data) internal pure returns (bytes32 out) {
        uint32[8] memory key = _iv();
        uint256 n = data.length;
        uint256 chunks = n == 0 ? 1 : (n + 1023) / 1024;
        uint32[8][] memory stack = new uint32[8][](64);
        uint256 sp;
        uint32[16] memory last; // output words of the root compression
        for (uint256 c = 0; c < chunks; c++) {
            uint256 cOff = c * 1024;
            uint256 cLen = n - cOff < 1024 ? n - cOff : 1024;
            uint256 blocks = cLen == 0 ? 1 : (cLen + 63) / 64;
            uint32[8] memory cv = key;
            bool finalChunk = c + 1 == chunks;
            for (uint256 b = 0; b < blocks; b++) {
                uint256 bOff = cOff + b * 64;
                uint256 bLen = cLen - b * 64 < 64 ? cLen - b * 64 : 64;
                uint32 flags = (b == 0 ? CHUNK_START : 0) | (b + 1 == blocks ? CHUNK_END : 0);
                if (finalChunk && chunks == 1 && b + 1 == blocks) flags |= ROOT;
                uint32[16] memory s = _compress(cv, _words(data, bOff, bLen), uint64(c), uint32(bLen), flags);
                cv = _cv(s);
                if (finalChunk && b + 1 == blocks) last = s;
            }
            if (!finalChunk) {
                // merge completed subtrees (total chunks so far = c + 1)
                uint256 total = c + 1;
                while (total & 1 == 0) {
                    sp--;
                    cv = _cv(_compress(key, _parentWords(stack[sp], cv), 0, 64, PARENT));
                    total >>= 1;
                }
                stack[sp++] = cv;
            }
        }
        if (chunks > 1) {
            // fold the stack into the final chunk's chaining value; the last parent is the root
            uint32[8] memory right = _cv(last);
            while (sp > 0) {
                sp--;
                uint32 flags = PARENT | (sp == 0 ? ROOT : 0);
                last = _compress(key, _parentWords(stack[sp], right), 0, 64, flags);
                right = _cv(last);
            }
        }
        uint256 acc;
        for (uint256 i = 0; i < 8; i++) {
            uint32 w = last[i];
            // little-endian word bytes, big-endian bytes32
            for (uint256 j = 0; j < 4; j++) {
                acc |= uint256(uint8(w >> uint32(8 * j))) << (8 * (31 - (4 * i + j)));
            }
        }
        out = bytes32(acc);
    }
}

/// @title EthL1GenesisCommittee — deploy-time checks of the genesis committee (audit M-1)
/// @notice Recomputes, from the 129 genesis keys, both commitments the atm stores for the genesis endpoint and
///         checks every key's proof of possession, so a wrong `committeeRoot` / `pkRoot` pair or a rogue
///         genesis key refuses the deployment instead of becoming the trust root:
///           committeeRoot = BLAKE3(compress(k_0) ‖ … ‖ compress(k_128)), keys strictly ascending by their
///                           48-byte compressed (ZCash / IETF) encoding — guests' `compute_committee_root` and
///                           `assert_committee_keys_canonical`;
///           pkRoot        = width-256 keccak tree, leaf i = keccak256(k_i) (128-byte EIP-2537), zero leaves
///                           129..255, node = keccak256(l ‖ r) — `NiuMetaPauseAuthority`, guest `abi::pk_root`;
///           PoP           = BLS min-pk signature by k_i over `"NIUMETA_POP_V1" ‖ principal_i` with the
///                           consensus DST `NIUMETA_CHAIN_20260415_BLS_SIG_PROTOCOL_V1` (niumeta-zk-crypto
///                           `bls.rs` `verify_committee_pop_proofs`), verified with the EIP-2537 pairing
///                           precompile (subgroup checks on key and signature); identity points refused.
///         Needs the EIP-2537 precompiles (run the script with `--evm-version prague`).
library EthL1GenesisCommittee {
    uint256 internal constant COMMITTEE_SIZE = 129;
    bytes internal constant POP_DST = "NIUMETA_CHAIN_20260415_BLS_SIG_PROTOCOL_V1";
    bytes internal constant POP_PREFIX = "NIUMETA_POP_V1";
    /// (p − 1) / 2 as 32 high bytes ‖ 16 low bytes of the 48-byte big-endian value
    bytes32 internal constant HALF_P_HI = 0x0d0088f51cbff34d258dd3db21a5d66bb23ba5c279c2895fb39869507b587b12;
    bytes16 internal constant HALF_P_LO = 0x0f55ffff58a9ffffdcff7fffffffd555;

    /// @dev 64-byte big-endian word pair at `off` of `b` (no bounds check; callers check lengths).
    function _w(bytes memory b, uint256 off) private pure returns (bytes32 w) {
        assembly ("memory-safe") {
            w := mload(add(add(b, 0x20), off))
        }
    }

    /// @notice 48-byte compressed encoding of a 128-byte EIP-2537 G1 key (x with flags 0b100 / 0b101).
    function compress(bytes memory pk) internal pure returns (bytes memory c) {
        require(pk.length == 128, "genesis: key length != 128");
        require(_w(pk, 0) >> 128 == 0 && _w(pk, 64) >> 128 == 0, "genesis: EIP-2537 padding");
        bytes32 x0 = _w(pk, 16);
        bytes16 x1 = bytes16(_w(pk, 48));
        bytes32 y0 = _w(pk, 80);
        bytes16 y1 = bytes16(_w(pk, 112));
        require(uint256(x0) >> 253 == 0, "genesis: x out of range");
        bool big = uint256(y0) > uint256(HALF_P_HI) || (y0 == HALF_P_HI && uint128(y1) > uint128(HALF_P_LO));
        c = abi.encodePacked(x0 | bytes32(uint256(big ? 0xa0 : 0x80) << 248), x1);
    }

    /// @notice committeeRoot (BLAKE3) of 129 keys; requires canonical (strictly ascending compressed) order.
    function committeeRoot(bytes[] memory pks) internal pure returns (bytes32) {
        require(pks.length == COMMITTEE_SIZE, "genesis: committee must have 129 keys");
        bytes memory flat;
        bytes32 prev0;
        bytes16 prev1;
        for (uint256 i = 0; i < COMMITTEE_SIZE; i++) {
            bytes memory c = compress(pks[i]);
            bytes32 c0 = _w(c, 0);
            bytes16 c1 = bytes16(_w(c, 32));
            if (i > 0) {
                require(
                    uint256(c0) > uint256(prev0) || (c0 == prev0 && uint128(c1) > uint128(prev1)),
                    "genesis: keys not strictly ascending (canonical order)"
                );
            }
            (prev0, prev1) = (c0, c1);
            flat = bytes.concat(flat, c);
        }
        return Blake3.hash(flat);
    }

    /// @notice pkRoot (width-256 keccak tree) of 129 EIP-2537 keys.
    function pkRoot(bytes[] memory pks) internal pure returns (bytes32) {
        require(pks.length == COMMITTEE_SIZE, "genesis: committee must have 129 keys");
        bytes32[] memory lv = new bytes32[](256);
        for (uint256 i = 0; i < COMMITTEE_SIZE; i++) {
            require(pks[i].length == 128, "genesis: key length != 128");
            lv[i] = keccak256(pks[i]);
        }
        for (uint256 w = 256; w > 1; w /= 2) {
            for (uint256 j = 0; j < w / 2; j++) {
                lv[j] = keccak256(abi.encodePacked(lv[2 * j], lv[2 * j + 1]));
            }
        }
        return lv[0];
    }

    function _isZero(bytes memory b) private pure returns (bool z) {
        z = true;
        for (uint256 i = 0; i < b.length; i += 32) {
            if (_w(b, i) != bytes32(0)) return false;
        }
    }

    function _call(address pc, bytes memory input, uint256 outLen) private view returns (bytes memory out) {
        (bool ok, bytes memory r) = pc.staticcall(input);
        require(ok && r.length == outLen, "genesis: EIP-2537 precompile failed");
        out = r;
    }

    /// @dev 64-byte big-endian integer mod p as a 64-byte EIP-2537 field element.
    function _modP(bytes32 hi, bytes32 lo) private view returns (bytes memory) {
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

    /// @notice RFC 9380 hash_to_curve(BLS12381G2_XMD:SHA-256_SSWU_RO_) of an arbitrary message (EIP-2537 G2,
    ///         256 B). Same construction as `NiuMetaPauseAuthority.hashToG2` with a variable-length message.
    function hashToG2(bytes memory msg_, bytes memory dst) internal view returns (bytes memory) {
        require(dst.length <= 255, "genesis: DST too long");
        bytes memory dstPrime = abi.encodePacked(dst, uint8(dst.length));
        bytes32 b0 = sha256(abi.encodePacked(bytes32(0), bytes32(0), msg_, uint16(256), uint8(0), dstPrime));
        bytes32[8] memory b;
        b[0] = sha256(abi.encodePacked(b0, uint8(1), dstPrime));
        for (uint256 i = 1; i < 8; i++) {
            b[i] = sha256(abi.encodePacked(b0 ^ b[i - 1], uint8(i + 1), dstPrime));
        }
        bytes memory q0 = _call(address(0x11), abi.encodePacked(_modP(b[0], b[1]), _modP(b[2], b[3])), 256);
        bytes memory q1 = _call(address(0x11), abi.encodePacked(_modP(b[4], b[5]), _modP(b[6], b[7])), 256);
        return _call(address(0x0d), abi.encodePacked(q0, q1), 256);
    }

    /// @notice PoP message of a principal.
    function popMessage(bytes32 principal) internal pure returns (bytes memory) {
        return abi.encodePacked(POP_PREFIX, principal);
    }

    /// @notice e(pk, H(POP_PREFIX ‖ principal)) == e(G1, pop); identity key / signature refused.
    function popOk(bytes memory pk, bytes32 principal, bytes memory pop) internal view returns (bool) {
        if (pk.length != 128 || pop.length != 256 || _isZero(pk) || _isZero(pop)) return false;
        bytes memory input = abi.encodePacked(
            pk,
            hashToG2(popMessage(principal), POP_DST),
            // −G1 generator (x, p − y)
            bytes32(0x0000000000000000000000000000000017f1d3a73197d7942695638c4fa9ac0f),
            bytes32(0xc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb),
            bytes32(0x00000000000000000000000000000000114d1d6855d545a8aa7d76c8cf2e21f2),
            bytes32(0x67816aef1db507c96655b9d5caac42364e6f38ba0ecb751bad54dcd6b939c2ca),
            pop
        );
        (bool ok, bytes memory r) = address(0x0f).staticcall(input);
        if (!ok || r.length != 32) return false; // invalid point / not in subgroup
        return abi.decode(r, (uint256)) == 1;
    }

    /// @notice Full genesis committee check (reverts with a reason on any mismatch).
    function check(
        bytes32 expectCommitteeRoot,
        bytes32 expectPkRoot,
        bytes[] memory pks,
        bytes32[] memory principals,
        bytes[] memory pops
    ) internal view {
        require(
            pks.length == COMMITTEE_SIZE && principals.length == COMMITTEE_SIZE && pops.length == COMMITTEE_SIZE,
            "genesis: committee must have 129 keys / principals / PoPs"
        );
        require(committeeRoot(pks) == expectCommitteeRoot, "genesis: committeeRoot != BLAKE3(keys)");
        require(pkRoot(pks) == expectPkRoot, "genesis: pkRoot != keccak tree(keys)");
        for (uint256 i = 0; i < COMMITTEE_SIZE; i++) {
            require(principals[i] != bytes32(0), "genesis: zero principal");
            require(popOk(pks[i], principals[i], pops[i]), "genesis: PoP invalid");
        }
    }
}

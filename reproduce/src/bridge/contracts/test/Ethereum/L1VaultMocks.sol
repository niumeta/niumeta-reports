// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NiuMetaBatchAtmPv} from "../../src/Ethereum/NiuMetaBatchAtmPv.sol";

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {EIP712} from "@openzeppelin/contracts/utils/cryptography/EIP712.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {IL1VaultPayout} from "../../src/Ethereum/IL1VaultPayout.sol";

/// @dev C-8 P-11 vault minimum deposit (50 USDC; owner ruling 2026-11-24). Mirrors the Rust constant
///      `mc_bridge_types::eth_l1::ETH_L1_VAULT_MIN_DEPOSIT_USDC6`; the Rust test
///      `vault_min_deposit_covers_claim_floor` reads this line and pins the claim floor ≤ it.
uint256 constant MIN_DEPOSIT_USDC6 = 50_000_000;

/// @notice Mock following Circle FiatTokenV2 EIP-3009 semantics (v, r, s overload):
///         `receiveWithAuthorization` requires caller == to, validAfter < now < validBefore,
///         per-authorizer one-shot nonce, ECDSA over EIP-712 `ReceiveWithAuthorization`.
contract L1VaultMockFiatToken is ERC20, EIP712 {
    bytes32 public constant RECEIVE_WITH_AUTHORIZATION_TYPEHASH = keccak256(
        "ReceiveWithAuthorization(address from,address to,uint256 value,uint256 validAfter,uint256 validBefore,bytes32 nonce)"
    );
    bytes32 public constant TRANSFER_WITH_AUTHORIZATION_TYPEHASH = keccak256(
        "TransferWithAuthorization(address from,address to,uint256 value,uint256 validAfter,uint256 validBefore,bytes32 nonce)"
    );

    mapping(address => mapping(bytes32 => bool)) public authorizationState;

    event AuthorizationUsed(address indexed authorizer, bytes32 indexed nonce);

    constructor() ERC20("USD Coin", "USDC") EIP712("USD Coin", "2") {}

    function decimals() public pure override returns (uint8) {
        return 6;
    }

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }

    function DOMAIN_SEPARATOR() external view returns (bytes32) {
        return _domainSeparatorV4();
    }

    function receiveAuthDigest(
        address from,
        address to,
        uint256 value,
        uint256 validAfter,
        uint256 validBefore,
        bytes32 nonce
    ) public view returns (bytes32) {
        return _hashTypedDataV4(
            keccak256(abi.encode(RECEIVE_WITH_AUTHORIZATION_TYPEHASH, from, to, value, validAfter, validBefore, nonce))
        );
    }

    function receiveWithAuthorization(
        address from,
        address to,
        uint256 value,
        uint256 validAfter,
        uint256 validBefore,
        bytes32 nonce,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external {
        require(to == msg.sender, "FiatTokenV2: caller must be the payee");
        require(block.timestamp > validAfter, "FiatTokenV2: authorization is not yet valid");
        require(block.timestamp < validBefore, "FiatTokenV2: authorization is expired");
        require(!authorizationState[from][nonce], "FiatTokenV2: authorization is used or canceled");
        bytes32 digest = receiveAuthDigest(from, to, value, validAfter, validBefore, nonce);
        require(ECDSA.recover(digest, v, r, s) == from, "FiatTokenV2: invalid signature");
        authorizationState[from][nonce] = true;
        emit AuthorizationUsed(from, nonce);
        _transfer(from, to, value);
    }

    /// @dev Present so tests can show a ReceiveWithAuthorization signature cannot be replayed here.
    function transferWithAuthorization(
        address from,
        address to,
        uint256 value,
        uint256 validAfter,
        uint256 validBefore,
        bytes32 nonce,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external {
        require(block.timestamp > validAfter, "FiatTokenV2: authorization is not yet valid");
        require(block.timestamp < validBefore, "FiatTokenV2: authorization is expired");
        require(!authorizationState[from][nonce], "FiatTokenV2: authorization is used or canceled");
        bytes32 digest = _hashTypedDataV4(
            keccak256(abi.encode(TRANSFER_WITH_AUTHORIZATION_TYPEHASH, from, to, value, validAfter, validBefore, nonce))
        );
        require(ECDSA.recover(digest, v, r, s) == from, "FiatTokenV2: invalid signature");
        authorizationState[from][nonce] = true;
        _transfer(from, to, value);
    }
}

/// @notice M-of-N ecrecover authority mirroring BridgeLightKeyRegistry.verifyThreshold semantics
///         (exact bitfield length, ascending seat order, no extra signatures, chainid+self bound digest).
contract L1VaultMockPauseAuthority {
    address[] public keys;
    uint256 public m;
    uint64 public currentEpoch = 1;

    constructor(address[] memory keys_, uint256 m_) {
        keys = keys_;
        m = m_;
    }

    function setEpoch(uint64 e) external {
        currentEpoch = e;
    }

    function seatDigest(bytes memory dst, bytes32 bodyHash, uint64 epoch, uint8 idx) public view returns (bytes32) {
        return keccak256(abi.encode(keccak256(dst), bodyHash, epoch, idx, block.chainid, address(this)));
    }

    /// @dev IL1PauseAuthority surface. cosign = abi.encode(uint64 epoch, bytes bitfield, bytes[] sigs);
    ///      a stale epoch maps to "committee not acceptable" (status 1), < m to status 2.
    /// @dev U-9 tests: when non-zero, reported as the signer count of a successful quorum (models
    ///      "these m seats stand for N of 129").
    uint256 public reportedSigners;

    function setReportedSigners(uint256 n) external {
        reportedSigners = n;
    }

    function checkQuorum(address, bytes32 bodyHash, bytes calldata cosign)
        external
        view
        returns (uint8, uint16, uint8, uint256)
    {
        (uint64 epoch, bytes memory bitfield, bytes[] memory sigs) = abi.decode(cosign, (uint64, bytes, bytes[]));
        if (epoch != currentEpoch) return (1, 0, 0, 0);
        uint256 valid = verifyThreshold(epoch, bytes("NiuMeta_L1VaultPauseCoSign_v1"), bodyHash, bitfield, sigs);
        if (!(valid >= m && m != 0)) return (2, 0, 1, valid);
        return (0, 0, 1, reportedSigners != 0 ? reportedSigners : 129);
    }

    function verifyThreshold(
        uint64 epoch,
        bytes memory dst,
        bytes32 bodyHash,
        bytes memory bitfield,
        bytes[] memory sigs
    ) public view returns (uint256 valid) {
        require(epoch == currentEpoch, "epoch");
        uint256 n = keys.length;
        require(bitfield.length == (n + 7) / 8, "bitfield len");
        uint256 j;
        for (uint256 i = 0; i < bitfield.length * 8; i++) {
            bool set = (uint8(bitfield[i / 8]) >> (i % 8)) & 1 == 1;
            if (!set) continue;
            require(i < n, "bit beyond");
            require(j < sigs.length, "missing sig");
            require(ECDSA.recover(seatDigest(dst, bodyHash, epoch, uint8(i)), sigs[j]) == keys[i], "sig");
            j++;
            valid++;
        }
        require(j == sigs.length, "extra sig");
    }

    function epochAcceptableForPauseRevoke(uint64 epoch) external view returns (bool) {
        return epoch == currentEpoch;
    }

    function ladderMForEpoch(uint64) external view returns (uint256) {
        return m;
    }
}

/// @notice Placeholder governance contract (tests prank as its address).
contract L1VaultMockGovernance {
    function ping() external pure returns (bool) {
        return true;
    }
}

/// @notice Stand-in verifier contract (code only; never called by the vault).
contract L1VaultMockVerifier {
    uint256 public immutable id;

    constructor(uint256 id_) {
        id = id_;
    }
}

interface IL1VaultPauseAuthorityView {
    function pauseAuthority() external view returns (address);
    function governance() external view returns (address);
}

/// @notice C-11 config surface every installable atm exposes (shared by the vault-test mocks).
abstract contract L1VaultMockAtmConfig {
    address public immutable sp1Verifier;
    address public immutable riscZeroVerifier;
    bytes32 public constant batchProgramVKey = keccak256("mock batch vkey");
    bytes32 public constant keepAliveProgramVKey = keccak256("mock keepalive vkey");
    bytes32 public constant batchImageId = keccak256("mock batch image");
    bytes32 public constant keepAliveImageId = keccak256("mock keepalive image");

    constructor() {
        sp1Verifier = address(new L1VaultMockVerifier(1));
        riscZeroVerifier = address(new L1VaultMockVerifier(2));
    }

    function _vaultAddr() internal view virtual returns (address);

    /// @dev Same authority as the vault (C-11 requires `guardAuthority() == vault.pauseAuthority()`).
    function guardAuthority() external view returns (address) {
        return IL1VaultPauseAuthorityView(_vaultAddr()).pauseAuthority();
    }

    /// @dev R-L1: same governance as the vault.
    function governance() external view returns (address) {
        return IL1VaultPauseAuthorityView(_vaultAddr()).governance();
    }

    bytes32 public constant genesisAnchorsDigest = keccak256("mock genesis anchors");
    /// @dev code-size split: real stateless decoder (vault scans + pins it)
    address public immutable pvCodec = address(new NiuMetaBatchAtmPv(1, 1, 1, 1));
}

/// @notice Minimal atm that forwards payouts.
contract L1VaultMockAtm is L1VaultMockAtmConfig {
    IL1VaultPayout public immutable vault;

    constructor(IL1VaultPayout v) {
        vault = v;
    }

    function _vaultAddr() internal view override returns (address) {
        return address(vault);
    }

    uint256 public nextId;

    /// @dev Auto-assigns a fresh id (global counter shared via vault-independent hash).
    function pay(address to, uint256 amount) external {
        vault.payout(keccak256(abi.encode("auto", address(this), ++nextId)), to, amount, address(0), 0, 0, type(uint256).max);
    }

    function payShard(bytes32 id, address to, uint256 amount, uint16 shard, uint256 cap) external {
        vault.payout(id, to, amount, address(0), 0, shard, cap);
    }

    function payId(bytes32 id, address to, uint256 amount) external {
        vault.payout(id, to, amount, address(0), 0, 0, type(uint256).max);
    }

    function payFee(bytes32 id, address to, uint256 amount, address feeTo, uint256 fee) external {
        vault.payout(id, to, amount, feeTo, fee, 0, type(uint256).max);
    }

    function payMany(
        bytes32[] calldata ids,
        address[] calldata tos,
        uint256[] calldata amounts,
        address feeTo,
        uint256 totalFee
    ) external {
        vault.payoutMany(ids, tos, amounts, feeTo, totalFee, 0, type(uint256).max);
    }
}

/// @notice Second atm with different bytecode (codehash tests).
contract L1VaultMockAtm2 is L1VaultMockAtmConfig {
    IL1VaultPayout public immutable vault;
    uint256 public tag = 2;

    constructor(IL1VaultPayout v) {
        vault = v;
    }

    function _vaultAddr() internal view override returns (address) {
        return address(vault);
    }

    uint256 public nextId;

    /// @dev Auto-assigns a fresh id (global counter shared via vault-independent hash).
    function pay(address to, uint256 amount) external {
        vault.payout(keccak256(abi.encode("auto", address(this), ++nextId)), to, amount, address(0), 0, 0, type(uint256).max);
    }

    function payShard(bytes32 id, address to, uint256 amount, uint16 shard, uint256 cap) external {
        vault.payout(id, to, amount, address(0), 0, shard, cap);
    }

    function payId(bytes32 id, address to, uint256 amount) external {
        vault.payout(id, to, amount, address(0), 0, 0, type(uint256).max);
    }

    function payFee(bytes32 id, address to, uint256 amount, address feeTo, uint256 fee) external {
        vault.payout(id, to, amount, feeTo, fee, 0, type(uint256).max);
    }

    function payMany(
        bytes32[] calldata ids,
        address[] calldata tos,
        uint256[] calldata amounts,
        address feeTo,
        uint256 totalFee
    ) external {
        vault.payoutMany(ids, tos, amounts, feeTo, totalFee, 0, type(uint256).max);
    }
}

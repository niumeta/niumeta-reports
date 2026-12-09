// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IL1VaultPayout} from "../../../src/Ethereum/IL1VaultPayout.sol";

/// @notice Approval store for the mock verifiers. N-M3: an installable verifier's own code must not
///         contain SLOAD / SSTORE, so the mocks keep their approvals here and read them via STATICCALL
///         through an immutable address (the "indirect routing" residual the vault documents).
contract BatchAtmMockApprovals {
    mapping(bytes32 => bool) public approved;
    bool public rejectAll;

    function set(bytes32 k, bool v) external {
        approved[k] = v;
    }

    function setRejectAll(bool r) external {
        rejectAll = r;
    }
}

/// @notice Mock SP1 verifier: accepts a proof iff keccak(vkey, publicValues) was approved
///         ("按公开值哈希放行") and the proof bytes equal the registered tag.
contract BatchAtmMockSP1 {
    BatchAtmMockApprovals public immutable store;
    error MockProofRejected();

    constructor() {
        store = new BatchAtmMockApprovals();
    }

    function approved(bytes32 k) external view returns (bool) {
        return store.approved(k);
    }

    function approve(bytes32 vkey, bytes calldata pv) external {
        store.set(keccak256(abi.encode(vkey, pv)), true);
    }

    function revoke(bytes32 vkey, bytes calldata pv) external {
        store.set(keccak256(abi.encode(vkey, pv)), false);
    }

    function verifyProof(bytes32 vkey, bytes calldata pv, bytes calldata proof) external view {
        if (!store.approved(keccak256(abi.encode(vkey, pv))) || keccak256(proof) != keccak256("ok")) {
            revert MockProofRejected();
        }
    }
}

/// @notice Mock RISC Zero verifier (D-26), official `IRiscZeroVerifier.verify(seal, imageId,
///         journalDigest)` semantics: accepts iff (imageId, journalDigest) was approved and the seal
///         equals the registered tag "r0ok"; otherwise reverts. Configurable pass / fail per pair,
///         plus a global kill switch to force failure. State lives in `store` (see above).
contract BatchAtmMockRiscZero {
    BatchAtmMockApprovals public immutable store;
    error MockSealRejected();

    constructor() {
        store = new BatchAtmMockApprovals();
    }

    function approved(bytes32 k) external view returns (bool) {
        return store.approved(k);
    }

    function rejectAll() external view returns (bool) {
        return store.rejectAll();
    }

    function approveDigest(bytes32 imageId, bytes32 journalDigest) public {
        store.set(keccak256(abi.encode(imageId, journalDigest)), true);
    }

    /// @dev Convenience: approve the journal `j` (digest = sha256(j), as the official verifier expects).
    function approve(bytes32 imageId, bytes calldata j) external {
        approveDigest(imageId, sha256(j));
    }

    function revoke(bytes32 imageId, bytes calldata j) external {
        store.set(keccak256(abi.encode(imageId, sha256(j))), false);
    }

    function setRejectAll(bool r) external {
        store.setRejectAll(r);
    }

    function verify(bytes calldata seal, bytes32 imageId, bytes32 journalDigest) external view {
        if (
            store.rejectAll() || !store.approved(keccak256(abi.encode(imageId, journalDigest)))
                || keccak256(seal) != keccak256("r0ok")
        ) revert MockSealRejected();
    }
}

/// @notice Minimal ERC-20 (6 dp) for unit tests.
contract BatchAtmMockUSDC {
    mapping(address => uint256) public balanceOf;
    uint256 public totalSupply;
    mapping(address => bool) public blacklisted;

    function mint(address to, uint256 v) external {
        balanceOf[to] += v;
        totalSupply += v;
    }

    function setBlacklisted(address a, bool b) external {
        blacklisted[a] = b;
    }

    function transfer(address to, uint256 v) external returns (bool) {
        require(!blacklisted[to] && !blacklisted[msg.sender], "bl");
        require(balanceOf[msg.sender] >= v, "bal");
        balanceOf[msg.sender] -= v;
        balanceOf[to] += v;
        return true;
    }
}

interface IBatchAtmTransfer {
    function transfer(address to, uint256 v) external returns (bool);
}


/// @notice Mock vault implementing the revised payout surface: only the registered atm, pausable,
///         single call per leaf (net + fee), GLOBAL nullifier on withdrawalId, cumulative payout accounting, transient reentrancy
///         lock (gas-shaped like NiuMetaL1Vault.payout plus one nullifier SSTORE).
contract BatchAtmMockVault is IL1VaultPayout {
    mapping(bytes32 => bool) public paidWithdrawal;
    IBatchAtmTransfer public immutable usdc;
    address public atm;
    bool public paused;
    uint256 public totalPaidOut;

    constructor(address usdc_) {
        usdc = IBatchAtmTransfer(usdc_);
    }

    function setAtm(address a) external {
        atm = a;
    }

    function setPaused(bool p) external {
        paused = p;
    }

    /// @dev C-13 read-only nullifier view (same semantics as NiuMetaL1Vault.withdrawalPaid).
    function withdrawalPaid(bytes32 id) external view returns (bool) {
        return paidWithdrawal[id];
    }

    /// @dev C-7 TVL input; huge by default so the TVL-ratio cap never binds unless a test sets it.
    uint256 public outstandingValue = 1e30;

    function setOutstanding(uint256 v) external {
        outstandingValue = v;
    }

    function outstanding() external view returns (uint256) {
        return outstandingValue;
    }

    /// @dev Test helper: mark an id as paid by "another atm".
    function markPaid(bytes32 id) external {
        paidWithdrawal[id] = true;
    }

    /// @dev R2-a (global per shard, like NiuMetaL1Vault.paidByShard)
    mapping(uint16 => uint256) public paidByShard;

    mapping(bytes32 => bool) public withdrawalVoided;

    function withdrawalBlocked(bytes32 id) external view returns (bool) {
        return paidWithdrawal[id] || withdrawalVoided[id];
    }

    function markVoided(bytes32[] calldata ids) external {
        require(msg.sender == atm, "not atm");
        for (uint256 i = 0; i < ids.length; i++) {
            if (!paidWithdrawal[ids[i]]) withdrawalVoided[ids[i]] = true; // N-M2 (same as NiuMetaL1Vault)
        }
    }

    function markShardPaid(uint16 shard, uint256 v) external {
        paidByShard[shard] += v;
    }

    function _book(uint16 shard, uint256 gross, uint256 cap) internal {
        paidByShard[shard] += gross;
        require(paidByShard[shard] <= cap, "sealed");
    }

    function payout(
        bytes32 withdrawalId,
        address to,
        uint256 amount,
        address feeTo,
        uint256 fee,
        uint16 shard,
        uint256 sealedCap
    ) external {
        _book(shard, amount + fee, sealedCap);
        uint256 locked;
        assembly {
            locked := tload(0)
        }
        require(locked == 0, "reentrant");
        assembly {
            tstore(0, 1)
        }
        require(msg.sender == atm, "not atm");
        require(!paused, "paused");
        require(to != address(0) && amount > 0, "bad");
        require(!paidWithdrawal[withdrawalId], "nullified");
        require(!withdrawalVoided[withdrawalId], "voided");
        paidWithdrawal[withdrawalId] = true;
        require(fee == 0 || feeTo != address(0), "feeTo");
        totalPaidOut += amount + fee;
        require(usdc.transfer(to, amount), "xfer");
        if (fee != 0) require(usdc.transfer(feeTo, fee), "xfer fee");
        emit Payout(withdrawalId, msg.sender, to, amount, feeTo, fee);
        assembly {
            tstore(0, 0)
        }
    }

    uint256 public payoutManyCalls;

    function payoutMany(
        bytes32[] calldata ids,
        address[] calldata tos,
        uint256[] calldata amounts,
        address feeTo,
        uint256 totalFee,
        uint16 shard,
        uint256 sealedCap
    ) external {
        uint256 g = totalFee;
        for (uint256 i = 0; i < amounts.length; i++) {
            g += amounts[i];
        }
        _book(shard, g, sealedCap);
        uint256 locked;
        assembly {
            locked := tload(0)
        }
        require(locked == 0, "reentrant");
        assembly {
            tstore(0, 1)
        }
        require(msg.sender == atm, "not atm");
        require(!paused, "paused");
        require(ids.length > 0 && ids.length == tos.length && ids.length == amounts.length, "len");
        require(totalFee == 0 || feeTo != address(0), "feeTo");
        payoutManyCalls++;
        for (uint256 i = 0; i < ids.length; i++) {
            require(ids[i] != bytes32(0), "zero id");
            require(!paidWithdrawal[ids[i]], "nullified");
            paidWithdrawal[ids[i]] = true;
            require(tos[i] != address(0) && amounts[i] > 0, "bad");
            totalPaidOut += amounts[i];
            require(usdc.transfer(tos[i], amounts[i]), "xfer");
            emit Payout(ids[i], msg.sender, tos[i], amounts[i], address(0), 0);
        }
        totalPaidOut += totalFee;
        if (totalFee != 0) {
            require(usdc.transfer(feeTo, totalFee), "xfer fee");
            emit PayoutManyFee(msg.sender, feeTo, totalFee, ids.length);
        }
        assembly {
            tstore(0, 0)
        }
    }
}

/// @notice Mock threshold authority (IL1PauseAuthority surface): cosign = abi.encode(bytes[] sigs,
///         uint16 signingShard); each signature must equal abi.encode(intentBodyHash,
///         "NiuMeta_L1BatchAtmGuardCoSign_v1"); status 0 iff ≥ m such signatures (2 otherwise);
///         `epochOk == false` ⇒ status 1. Reported role = `role` (default 1 = effective).
contract BatchAtmMockGuardAuthority {
    uint8 public role = 1;

    function setRole(uint8 r) external {
        role = r;
    }

    function checkQuorum(address, bytes32 bodyHash, bytes calldata cosign)
        external
        view
        returns (uint8, uint16, uint8, uint256)
    {
        if (!epochOk) return (1, 0, 0, 0);
        (bytes[] memory sigs, uint16 shard) = abi.decode(cosign, (bytes[], uint16));
        bytes32 want = keccak256(abi.encode(bodyHash, bytes("NiuMeta_L1BatchAtmGuardCoSign_v1")));
        uint256 n;
        for (uint256 i = 0; i < sigs.length; i++) {
            if (keccak256(sigs[i]) == want) n++;
        }
        return n >= m && m != 0 ? (0, shard, role, 129) : (2, shard, role, n);
    }

    uint256 public m;
    bool public epochOk = true;

    constructor(uint256 m_) {
        m = m_;
    }

    function setEpochOk(bool ok) external {
        epochOk = ok;
    }

    function verifyThreshold(uint64, bytes calldata dst, bytes32 bodyHash, bytes calldata, bytes[] calldata sigs)
        external
        pure
        returns (uint256 n)
    {
        bytes32 want = keccak256(abi.encode(bodyHash, dst));
        for (uint256 i = 0; i < sigs.length; i++) {
            if (keccak256(sigs[i]) == want) n++;
        }
    }

    function epochAcceptableForPauseRevoke(uint64) external view returns (bool) {
        return epochOk;
    }

    function ladderMForEpoch(uint64) external view returns (uint256) {
        return m;
    }
}

contract BatchAtmMockGovernance {
    function ping() external pure returns (bool) {
        return true;
    }
}

/// @notice Approximation of Circle FiatTokenV2_2 behind an AdminUpgradeabilityProxy (copied from the
///         P0-C gas probe for comparable numbers): proxy SLOADs + DELEGATECALL, blacklist bit packed
///         with balance, pause check.
contract BatchAtmRealisticUSDCImpl {
    uint256 internal _unused0;
    bool public paused;
    mapping(address => uint256) internal balanceAndBlacklistStates;
    mapping(address => mapping(address => uint256)) internal allowed;
    uint256 internal totalSupply_;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    modifier whenNotPaused() {
        require(!paused, "paused");
        _;
    }

    modifier notBlacklisted(address a) {
        require(balanceAndBlacklistStates[a] >> 255 == 0, "bl");
        _;
    }

    function decimals() external pure returns (uint8) {
        return 6;
    }

    function balanceOf(address a) external view returns (uint256) {
        return balanceAndBlacklistStates[a] & ((1 << 255) - 1);
    }

    function allowance(address o, address s) external view returns (uint256) {
        return allowed[o][s];
    }

    function totalSupply() external view returns (uint256) {
        return totalSupply_;
    }

    function mint(address to, uint256 v) external {
        balanceAndBlacklistStates[to] += v;
        totalSupply_ += v;
        emit Transfer(address(0), to, v);
    }

    function approve(address s, uint256 v) external whenNotPaused notBlacklisted(msg.sender) notBlacklisted(s) returns (bool) {
        allowed[msg.sender][s] = v;
        emit Approval(msg.sender, s, v);
        return true;
    }

    function transfer(address to, uint256 v) external whenNotPaused notBlacklisted(msg.sender) notBlacklisted(to) returns (bool) {
        _t(msg.sender, to, v);
        return true;
    }

    function transferFrom(address from, address to, uint256 v)
        external
        whenNotPaused
        notBlacklisted(msg.sender)
        notBlacklisted(from)
        notBlacklisted(to)
        returns (bool)
    {
        require(v <= allowed[from][msg.sender], "allow");
        allowed[from][msg.sender] -= v;
        _t(from, to, v);
        return true;
    }

    function _t(address from, address to, uint256 v) internal {
        require(to != address(0), "0");
        uint256 fb = balanceAndBlacklistStates[from];
        require(v <= fb, "bal");
        balanceAndBlacklistStates[from] = fb - v;
        balanceAndBlacklistStates[to] = balanceAndBlacklistStates[to] + v;
        emit Transfer(from, to, v);
    }
}

contract BatchAtmRealisticUSDCProxy {
    bytes32 internal constant IMPL = 0x7050c9e0f4ca769c69bd3a8ef740bc37934f8e2c036e5a723fd8ee048ed3f8c3;
    bytes32 internal constant ADMIN = 0x10d6a54a4754c8869d6886b5f5d7fbfa5b4522237ea5c60d11bc4e7a1ff9390b;

    constructor(address impl) {
        assembly {
            sstore(IMPL, impl)
            sstore(ADMIN, address())
        }
    }

    fallback() external payable {
        assembly {
            if eq(caller(), sload(ADMIN)) { revert(0, 0) }
            let i := sload(IMPL)
            calldatacopy(0, 0, calldatasize())
            let r := delegatecall(gas(), i, 0, calldatasize(), 0, 0)
            returndatacopy(0, 0, returndatasize())
            switch r
            case 0 { revert(0, returndatasize()) }
            default { return(0, returndatasize()) }
        }
    }
}

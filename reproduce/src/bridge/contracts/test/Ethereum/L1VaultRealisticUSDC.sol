// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

/// @notice Gas-fidelity approximation of Circle FiatTokenV2_2 behind AdminUpgradeabilityProxy
///         (extends the P0-C approximation with EIP-3009 `receiveWithAuthorization`):
///         proxy admin+impl SLOAD + DELEGATECALL; whenNotPaused SLOAD; blacklist bit packed in the
///         balance slot; allowance on transferFrom; EIP-712 domain separator recomputed per call
///         (v2.2 behaviour); per-authorizer nonce state. ABI-compatible with L1VaultMockFiatToken
///         for the functions the tests call. Gas-only; not a semantic reference.
contract L1VaultRealisticUSDCImpl {
    uint256 internal _owner; // slot0
    bool public paused; // slot1
    mapping(address => uint256) internal balanceAndBlacklistStates;
    mapping(address => mapping(address => uint256)) internal allowed;
    uint256 internal totalSupply_;
    mapping(address => mapping(bytes32 => bool)) internal _authorizationStates;

    bytes32 internal constant RECEIVE_WITH_AUTHORIZATION_TYPEHASH = keccak256(
        "ReceiveWithAuthorization(address from,address to,uint256 value,uint256 validAfter,uint256 validBefore,bytes32 nonce)"
    );

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);
    event AuthorizationUsed(address indexed authorizer, bytes32 indexed nonce);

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

    function _domainSeparator() internal view returns (bytes32) {
        return keccak256(
            abi.encode(
                keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
                keccak256("USD Coin"),
                keccak256("2"),
                block.chainid,
                address(this)
            )
        );
    }

    function receiveAuthDigest(address from, address to, uint256 value, uint256 va, uint256 vb, bytes32 nonce)
        public
        view
        returns (bytes32)
    {
        return keccak256(
            abi.encodePacked(
                "\x19\x01",
                _domainSeparator(),
                keccak256(abi.encode(RECEIVE_WITH_AUTHORIZATION_TYPEHASH, from, to, value, va, vb, nonce))
            )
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
    ) external whenNotPaused notBlacklisted(from) notBlacklisted(to) {
        require(to == msg.sender, "FiatTokenV2: caller must be the payee");
        require(block.timestamp > validAfter, "FiatTokenV2: authorization is not yet valid");
        require(block.timestamp < validBefore, "FiatTokenV2: authorization is expired");
        require(!_authorizationStates[from][nonce], "FiatTokenV2: authorization is used or canceled");
        require(
            ECDSA.recover(receiveAuthDigest(from, to, value, validAfter, validBefore, nonce), v, r, s) == from,
            "FiatTokenV2: invalid signature"
        );
        _authorizationStates[from][nonce] = true;
        emit AuthorizationUsed(from, nonce);
        _t(from, to, value);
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

contract L1VaultRealisticUSDCProxy {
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

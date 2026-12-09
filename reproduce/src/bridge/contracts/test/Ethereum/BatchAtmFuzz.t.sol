// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {BatchAtmBase} from "./BatchAtmBase.sol";

contract BatchAtmFuzzTest is BatchAtmBase {
    /// @notice Conservation: Σ net to recipients + Σ fees to callers == Σ claimed gross ==
    ///         vault outflow == spentToday; every leaf pays at most once; fee ≤ maxFee.
    function testFuzz_conservation(uint256 seed, uint8 nRaw, uint8 splitRaw) public {
        uint256 n = bound(nRaw, 1, 64);
        NiuMetaBatchAtm.Leaf[] memory ls = new NiuMetaBatchAtm.Leaf[](n);
        uint256[] memory fees = new uint256[](n);
        uint256 gross;
        for (uint256 i = 0; i < n; i++) {
            uint256 r = uint256(keccak256(abi.encode(seed, i)));
            // Σ ≤ 64 × 1 500 USDC < day-1 hourly cap (110 000 USDC) ⇒ no cap skips
            uint128 amt = uint128(bound(r, MIN_OUT, 1_500e6));
            uint128 maxFee = uint128(bound(r >> 64, 0, amt - 1));
            ls[i] = NiuMetaBatchAtm.Leaf({
                index: uint32(i),
                withdrawalId: bytes32(r),
                recipient: address(uint160(uint256(keccak256(abi.encode("r", seed, i))) | 1)),
                amount: amt,
                maxFee: maxFee,
                claimNotAfter: uint64(vm.getBlockTimestamp() + 30 days)
            });
            fees[i] = bound(r >> 128, 0, maxFee);
            gross += amt;
        }
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 days);
        uint256 vaultBefore = usdc.balanceOf(address(vault));

        // part single claims, rest via claimMany (which also re-sees the single-claimed ones)
        uint256 split = bound(splitRaw, 0, n);
        for (uint256 i = 0; i < split; i++) {
            vm.prank(keeper);
            atm.claim(m, ls[i], fees[i], pr[i]);
        }
        vm.prank(keeper);
        uint256 got = atm.claimMany(m, ls, fees, _flat(pr, 0, n));
        assertEq(got, n - split, "claimMany skips exactly the already-claimed leaves");
        vm.prank(keeper);
        assertEq(atm.claimMany(m, ls, fees, _flat(pr, 0, n)), 0, "nothing pays twice");

        uint256 toRecipients;
        uint256 feeSum;
        for (uint256 i = 0; i < n; i++) {
            feeSum += fees[i];
        }
        for (uint256 i = 0; i < n; i++) {
            bool dupEarlier;
            for (uint256 j = 0; j < i; j++) {
                if (ls[j].recipient == ls[i].recipient) dupEarlier = true;
            }
            if (!dupEarlier) toRecipients += usdc.balanceOf(ls[i].recipient);
        }
        assertEq(toRecipients + usdc.balanceOf(keeper), gross, "net + fees == gross");
        assertEq(usdc.balanceOf(keeper), feeSum);
        assertEq(vaultBefore - usdc.balanceOf(address(vault)), gross, "vault outflow == gross");
        assertEq(vault.totalPaidOut(), gross);
        assertEq(lens.spentToday(atm), gross);
    }

    /// @notice D-13: the delay is ≥ claimDelay, keeps maturity within the horizon, and ages past
    ///         maxAnchorAge always revert.
    function testFuzz_d13Bounds(uint256 age) public {
        age = bound(age, 0, 30 days);
        uint256 maxAge = atm.maxAnchorAge();
        if (age > maxAge) {
            // external call so the revert is observable
            try this.delayOf(age) returns (uint256) {
                fail();
            } catch {}
            return;
        }
        uint256 d = lens.pendingDelayForAge(atm, age);
        assertGe(d, atm.claimDelay());
        assertLe(age + d, atm.UNBONDING_SECONDS() - atm.unbondingSafetyMargin());
    }

    function delayOf(uint256 age) external view returns (uint256) {
        return lens.pendingDelayForAge(atm, age);
    }
}

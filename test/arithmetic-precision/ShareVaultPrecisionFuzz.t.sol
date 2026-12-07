// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {
    SecureShareVault
} from "../../src/arithmetic-precision/SecureShareVault.sol";

contract ShareVaultPrecisionFuzzTest is Test {
    SecureShareVault vault;

    address attacker = makeAddr("attacker");
    address victim = makeAddr("victim");

    function setUp() public {
        vault = new SecureShareVault();

        vm.deal(attacker, 200 ether);
        vm.deal(victim, 100 ether);
    }

    function testFuzz_VirtualOffsetsHandleDonation(
        uint96 rawDonation,
        uint96 rawVictimDeposit
    ) public {
        uint256 donation = bound(rawDonation, 1, 100 ether);
        uint256 victimDeposit = bound(rawVictimDeposit, 1, 100 ether);

        // Attacker becomes the first shareholder.
        vm.prank(attacker);
        vault.deposit{value: 1 wei}();

        // Attacker donates ETH without receiving shares.
        vm.prank(attacker);
        (bool success, ) = address(vault).call{value: donation}("");
        assertTrue(success);

        // Calculate the expected shares independently.
        uint256 expectedShares = (victimDeposit * 2) / (donation + 2);

        uint256 victimBalanceBefore = victim.balance;

        if (expectedShares == 0) {
            // A zero-share deposit must revert.
            vm.expectRevert(bytes("Deposit too small"));

            vm.prank(victim);
            vault.deposit{value: victimDeposit}();

            // Reverted transaction must preserve victim's ETH.
            assertEq(victim.balance, victimBalanceBefore);
            assertEq(vault.shares(victim), 0);
        } else {
            vm.prank(victim);
            uint256 actualShares = vault.deposit{value: victimDeposit}();

            assertEq(actualShares, expectedShares);
            assertEq(vault.shares(victim), expectedShares);
        }
    }
}

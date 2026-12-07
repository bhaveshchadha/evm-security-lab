// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {
    SecureShareVault
} from "../../src/arithmetic-precision/SecureShareVault.sol";

contract ShareVaultOperationsFuzzTest is Test {
    SecureShareVault vault;

    address alice = makeAddr("alice");
    address bob = makeAddr("bob");

    function setUp() public {
        vault = new SecureShareVault();

        vm.deal(alice, 100 ether);
        vm.deal(bob, 100 ether);

        // Establish an initial exchange rate.
        vm.prank(alice);
        vault.deposit{value: 10 ether}();
    }

    function testFuzz_MintRoundsAssetsUp(
        uint96 rawDonation,
        uint96 rawShares
    ) public {
        uint256 donation = bound(rawDonation, 0, 10 ether);
        uint256 sharesToMint = bound(rawShares, 1, 10 ether);

        // Change the exchange rate through a direct donation.
        vm.prank(alice);
        (bool success, ) = address(vault).call{value: donation}("");
        assertTrue(success);

        uint256 numerator = sharesToMint * (address(vault).balance + 1);

        uint256 denominator = vault.totalShares() + 1;

        // Calculate ceiling division independently.
        uint256 expectedAssets = numerator / denominator;

        if (numerator % denominator != 0) {
            expectedAssets++;
        }

        uint256 bobBalanceBefore = bob.balance;

        vm.prank(bob);
        uint256 actualAssets = vault.mint{value: expectedAssets}(sharesToMint);

        assertEq(actualAssets, expectedAssets);
        assertEq(vault.shares(bob), sharesToMint);
        assertEq(bobBalanceBefore - bob.balance, expectedAssets);

        // Verify that the result is the smallest sufficient payment.
        assertGe(expectedAssets * denominator, numerator);

        if (expectedAssets > 0) {
            assertLt((expectedAssets - 1) * denominator, numerator);
        }
    }

    function testFuzz_WithdrawRoundsSharesUp(
        uint96 rawDonation,
        uint96 rawWithdrawal
    ) public {
        uint256 donation = bound(rawDonation, 0, 10 ether);
        uint256 assetsToWithdraw = bound(rawWithdrawal, 1, 10 ether);

        // Change the exchange rate through a direct donation.
        vm.prank(alice);
        (bool success, ) = address(vault).call{value: donation}("");
        assertTrue(success);

        uint256 numerator = assetsToWithdraw * (vault.totalShares() + 1);

        uint256 denominator = address(vault).balance + 1;

        // Calculate ceiling division independently.
        uint256 expectedShares = numerator / denominator;

        if (numerator % denominator != 0) {
            expectedShares++;
        }

        uint256 aliceSharesBefore = vault.shares(alice);
        uint256 aliceBalanceBefore = alice.balance;

        vm.prank(alice);
        uint256 actualShares = vault.withdraw(assetsToWithdraw);

        assertEq(actualShares, expectedShares);

        assertEq(aliceSharesBefore - vault.shares(alice), expectedShares);

        assertEq(alice.balance - aliceBalanceBefore, assetsToWithdraw);

        // Verify that the shares burned are sufficient.
        assertGe(expectedShares * denominator, numerator);

        if (expectedShares > 0) {
            assertLt((expectedShares - 1) * denominator, numerator);
        }
    }

    function testFuzz_DepositRoundsSharesDown(
        uint96 rawDonation,
        uint96 rawDeposit
    ) public {
        uint256 donation = bound(rawDonation, 0, 10 ether);
        uint256 depositAmount = bound(rawDeposit, 1, 10 ether);

        vm.prank(alice);
        (bool success, ) = address(vault).call{value: donation}("");
        assertTrue(success);

        uint256 numerator = depositAmount * (vault.totalShares() + 1);

        uint256 denominator = address(vault).balance + 1;

        uint256 expectedShares = numerator / denominator;

        // This test only exercises deposits that mint positive shares.
        vm.assume(expectedShares > 0);

        uint256 totalSharesBefore = vault.totalShares();

        vm.prank(bob);
        uint256 actualShares = vault.deposit{value: depositAmount}();

        assertEq(actualShares, expectedShares);
        assertEq(vault.shares(bob), expectedShares);

        assertEq(vault.totalShares(), totalSharesBefore + expectedShares);

        // Floor division properties.
        assertLe(expectedShares * denominator, numerator);
        assertGt((expectedShares + 1) * denominator, numerator);
    }

    function testFuzz_RedeemRoundsAssetsDown(
        uint96 rawDonation,
        uint96 rawShares
    ) public {
        uint256 donation = bound(rawDonation, 0, 10 ether);

        uint256 sharesToRedeem = bound(rawShares, 1, vault.shares(alice));

        vm.prank(alice);
        (bool success, ) = address(vault).call{value: donation}("");
        assertTrue(success);

        uint256 numerator = sharesToRedeem * (address(vault).balance + 1);

        uint256 denominator = vault.totalShares() + 1;

        uint256 expectedAssets = numerator / denominator;

        uint256 aliceBalanceBefore = alice.balance;
        uint256 aliceSharesBefore = vault.shares(alice);

        vm.prank(alice);
        uint256 actualAssets = vault.redeem(sharesToRedeem);

        assertEq(actualAssets, expectedAssets);
        assertEq(alice.balance - aliceBalanceBefore, expectedAssets);

        assertEq(aliceSharesBefore - vault.shares(alice), sharesToRedeem);

        // Floor division properties.
        assertLe(expectedAssets * denominator, numerator);
        assertGt((expectedAssets + 1) * denominator, numerator);
    }
}

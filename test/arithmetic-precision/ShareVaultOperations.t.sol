
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {SecureShareVault} from "../../src/arithmetic-precision/SecureShareVault.sol";

contract ShareVaultOperationsTest is Test {
    SecureShareVault vault;

    address alice = makeAddr("alice");
    address bob = makeAddr("bob");

    function setUp() public {
        vault = new SecureShareVault();

        vm.deal(alice, 100 ether);
        vm.deal(bob, 100 ether);
    }

    function test_MintChargesExactRequiredAssets() public {
        vm.prank(alice);
        vault.deposit{value: 10 ether}();

        vm.prank(bob);
        uint256 assetsRequired = vault.mint{value: 5 ether}(5 ether);

        assertEq(assetsRequired, 5 ether);
        assertEq(vault.shares(bob), 5 ether);
    }

    function test_MintRoundsRequiredAssetsUp() public {
        // Alice deposits 10 ETH.
        vm.prank(alice);
        vault.deposit{value: 10 ether}();

        // Alice donates 1 wei without receiving shares.
        vm.prank(alice);
        (bool success, ) = address(vault).call{value: 1 wei}("");
        assertTrue(success);

        // Minting 1 share requires 2 wei after rounding up.
        vm.prank(bob);
        uint256 assetsRequired = vault.mint{value: 2 wei}(1);

        assertEq(assetsRequired, 2 wei);
        assertEq(vault.shares(bob), 1);
    }

    function test_WithdrawBurnsRequiredShares() public {
        vm.prank(alice);
        vault.deposit{value: 10 ether}();

        vm.prank(alice);
        uint256 sharesBurned = vault.withdraw(5 ether);

        assertEq(sharesBurned, 5 ether);
        assertEq(vault.shares(alice), 5 ether);
    }

    function test_WithdrawRoundsSharesUp() public {
        vm.prank(alice);
        vault.deposit{value: 10 ether}();

        // Donate 1 wei directly to the vault.
        vm.prank(alice);
        (bool success, ) = address(vault).call{value: 1 wei}("");
        assertTrue(success);

        // The exact fraction is slightly below 1.
        // Ceiling therefore produces 1 share, not 2.
        vm.prank(alice);
        uint256 sharesBurned = vault.withdraw(1 wei);

        assertEq(sharesBurned, 1);
    }

    function test_WithdrawCannotExceedUserShares() public {
        vm.prank(alice);
        vault.deposit{value: 10 ether}();

        vm.prank(bob);
        vm.expectRevert(bytes("Insufficient shares"));
        vault.withdraw(1 ether);
    }
}

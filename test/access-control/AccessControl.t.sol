// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";

import {
    VulnerableTreasury
} from "../../src/access-control/VulnerableTreasury.sol";
import {SecureTreasury} from "../../src/access-control/SecureTreasury.sol";

contract AccessControlTest is Test {
    VulnerableTreasury public vulnerableTreasury;
    SecureTreasury public secureTreasury;

    address public alice;
    address public bob;

    function setUp() public {
        vulnerableTreasury = new VulnerableTreasury();
        secureTreasury = new SecureTreasury();

        alice = makeAddr("alice");
        bob = makeAddr("bob");

        // Alice needs 20 ETH to deposit 10 ETH into each treasury.
        vm.deal(alice, 20 ether);

        // Alice deposits 10 ETH into the vulnerable treasury.
        vm.prank(alice);
        vulnerableTreasury.deposit{value: 10 ether}();

        // Alice deposits 10 ETH into the secure treasury.
        vm.prank(alice);
        secureTreasury.deposit{value: 10 ether}();
    }

    function test_UnauthorizedUserCanDrainVulnerableTreasury() public {
        assertEq(address(vulnerableTreasury).balance, 10 ether);
        assertEq(vulnerableTreasury.deposits(alice), 10 ether);
        assertEq(vulnerableTreasury.deposits(bob), 0);

        // Bob has deposited nothing, but can withdraw Alice's ETH.
        vm.prank(bob);
        vulnerableTreasury.withdraw(10 ether);

        assertEq(bob.balance, 10 ether);
        assertEq(address(vulnerableTreasury).balance, 0);

        // Alice's recorded claim was never reduced.
        assertEq(vulnerableTreasury.deposits(alice), 10 ether);
    }

    function test_UnauthorizedUserCannotWithdrawFromSecureTreasury() public {
        assertEq(address(secureTreasury).balance, 10 ether);
        assertEq(secureTreasury.deposits(alice), 10 ether);
        assertEq(secureTreasury.deposits(bob), 0);

        vm.expectRevert(bytes("Insufficient user balance"));
        vm.prank(bob);
        secureTreasury.withdraw(10 ether);

        // Verify that the failed attack changed nothing.
        assertEq(bob.balance, 0);
        assertEq(address(secureTreasury).balance, 10 ether);
        assertEq(secureTreasury.deposits(alice), 10 ether);
        assertEq(secureTreasury.deposits(bob), 0);
    }

    function test_UserCanWithdrawOwnDepositFromSecureTreasury() public {
        vm.prank(alice);
        secureTreasury.withdraw(4 ether);

        assertEq(alice.balance, 4 ether);
        assertEq(secureTreasury.deposits(alice), 6 ether);
        assertEq(address(secureTreasury).balance, 6 ether);
    }
}

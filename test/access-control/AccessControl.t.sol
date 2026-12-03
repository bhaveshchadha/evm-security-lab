// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {
    VulnerableTreasury
} from "../../src/access-control/VulnerableTreasury.sol";

contract AccessControlTest is Test {
    VulnerableTreasury public treasury;

    address public alice;
    address public bob;

    function setUp() public {
        treasury = new VulnerableTreasury();

        alice = makeAddr("alice");
        bob = makeAddr("bob");

        vm.deal(alice, 10 ether);

        vm.prank(alice);
        treasury.deposit{value: 10 ether}();
    }

    function test_UnauthorizedUserCannotWithdraw() public {
        assertEq(address(treasury).balance, 10 ether);
        assertEq(treasury.deposits(alice), 10 ether);
        assertEq(treasury.deposits(bob), 0);

        vm.expectRevert(bytes("Insufficient user balance"));
        vm.prank(bob);
        treasury.withdraw(10 ether);

        // Verify the failed attack changed nothing.
        assertEq(bob.balance, 0);
        assertEq(address(treasury).balance, 10 ether);
        assertEq(treasury.deposits(alice), 10 ether);
        assertEq(treasury.deposits(bob), 0);
    }

    function test_UserCanWithdrawOwnDeposit() public {
        vm.prank(alice);
        treasury.withdraw(4 ether);

        assertEq(alice.balance, 4 ether);
        assertEq(treasury.deposits(alice), 6 ether);
        assertEq(address(treasury).balance, 6 ether);
    }
}

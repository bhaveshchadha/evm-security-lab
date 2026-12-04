// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";

import {
    VulnerableOwnable
} from "../../src/access-control/VulnerableOwnable.sol";

import {
    SecureOwnable
} from "../../src/access-control/SecureOwnable.sol";

contract OwnershipEscalationTest is Test {
    VulnerableOwnable public vulnerableTarget;
    SecureOwnable public secureTarget;

    address public alice;
    address public bob;

    function setUp() public {
        alice = makeAddr("alice");
        bob = makeAddr("bob");

        vm.prank(alice);
        vulnerableTarget = new VulnerableOwnable();

        vm.prank(alice);
        secureTarget = new SecureOwnable();

        vm.deal(address(vulnerableTarget), 10 ether);
        vm.deal(address(secureTarget), 10 ether);
    }

    function test_UnauthorizedUserCanBecomeOwnerAndWithdraw() public {
        assertEq(vulnerableTarget.owner(), alice);

        vm.prank(bob);
        vulnerableTarget.changeOwner(bob);

        assertEq(vulnerableTarget.owner(), bob);

        vm.prank(bob);
        vulnerableTarget.withdraw(payable(bob), 10 ether);

        assertEq(bob.balance, 10 ether);
        assertEq(address(vulnerableTarget).balance, 0);
    }

    function test_UnauthorizedUserCannotChangeSecureOwner() public {
        assertEq(secureTarget.owner(), alice);

        vm.expectRevert(bytes("Not owner"));
        vm.prank(bob);
        secureTarget.changeOwner(bob);

        assertEq(secureTarget.owner(), alice);
    }

    function test_OwnerCanTransferSecureOwnership() public {
        vm.prank(alice);
        secureTarget.changeOwner(bob);

        assertEq(secureTarget.owner(), bob);
    }

    function test_SecureOwnershipCannotBeTransferredToZeroAddress() public {
        vm.expectRevert(bytes("Invalid new owner"));
        vm.prank(alice);
        secureTarget.changeOwner(address(0));

        assertEq(secureTarget.owner(), alice);
    }

    function test_OnlyNewOwnerCanWithdrawAfterOwnershipTransfer() public {
        vm.prank(alice);
        secureTarget.changeOwner(bob);

        vm.expectRevert(bytes("Not owner"));
        vm.prank(alice);
        secureTarget.withdraw(payable(alice), 10 ether);

        vm.prank(bob);
        secureTarget.withdraw(payable(bob), 10 ether);

        assertEq(bob.balance, 10 ether);
        assertEq(address(secureTarget).balance, 0);
    }
}

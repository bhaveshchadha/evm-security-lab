
 // SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {SecureOwnable} from "../../src/access-control/SecureOwnable.sol";

contract OwnershipFuzzTest is Test {
    SecureOwnable public target;

    address public alice;

    function setUp() public {
        alice = makeAddr("alice");

        vm.prank(alice);
        target = new SecureOwnable();

        // Fund the contract so withdrawal authorization can be tested.
        vm.deal(address(target), 10 ether);
    }

    // Property 1:
    // An arbitrary non-owner cannot transfer ownership.
    function testFuzz_UnauthorizedCallerCannotTransferOwnership(
        address caller,
        address newOwner
    ) public {
        vm.assume(caller != alice);
        vm.assume(caller != address(0));

        vm.prank(caller);

        (bool success, ) = address(target).call(
            abi.encodeWithSelector(
                SecureOwnable.changeOwner.selector,
                newOwner
            )
        );

        assertFalse(success);
        assertEq(target.owner(), alice);
    }

    // Property 2:
    // The owner can transfer ownership to any nonzero address.
    function testFuzz_OwnerCanTransferOwnership(
        address newOwner
    ) public {
        vm.assume(newOwner != address(0));

        vm.prank(alice);
        target.changeOwner(newOwner);

        assertEq(target.owner(), newOwner);
    }

    // Property 3:
    // An arbitrary non-owner cannot withdraw treasury funds.
    function testFuzz_UnauthorizedCallerCannotWithdraw(
        address caller,
        uint256 rawAmount
    ) public {
        vm.assume(caller != alice);
        vm.assume(caller != address(0));

        uint256 amount = bound(rawAmount, 1 wei, 10 ether);

        uint256 contractBalanceBefore = address(target).balance;
        uint256 recipientBalanceBefore = caller.balance;

        vm.prank(caller);

        (bool success, ) = address(target).call(
            abi.encodeWithSelector(
                SecureOwnable.withdraw.selector,
                payable(caller),
                amount
            )
        );

        assertFalse(success);

        assertEq(target.owner(), alice);
        assertEq(address(target).balance, contractBalanceBefore);
        assertEq(caller.balance, recipientBalanceBefore);
    }
}

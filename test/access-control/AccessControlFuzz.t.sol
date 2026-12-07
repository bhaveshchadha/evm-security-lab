// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {SecureTreasury} from "../../src/access-control/SecureTreasury.sol";

contract RejectingDepositor {
    SecureTreasury public immutable treasury;

    constructor(SecureTreasury _treasury) {
        treasury = _treasury;
    }

    function deposit() external payable {
        treasury.deposit{value: msg.value}();
    }

    function withdraw(uint256 amount) external {
        treasury.withdraw(amount);
    }

    receive() external payable {
        revert("Reject ETH");
    }
}

contract AccessControlFuzzTest is Test {
    SecureTreasury public treasury;

    address public alice;
    address public bob;

    function setUp() public {
        treasury = new SecureTreasury();

        alice = makeAddr("alice");
        bob = makeAddr("bob");
    }

    // Property 1:
    // A user can withdraw any valid amount up to their deposit.
    function testFuzz_UserCanWithdrawValidAmount(
        uint256 rawDeposit,
        uint256 rawWithdrawal
    ) public {
        uint256 depositAmount = bound(rawDeposit, 1, 100 ether);

        uint256 withdrawalAmount = bound(rawWithdrawal, 1, depositAmount);

        vm.deal(alice, depositAmount);

        vm.prank(alice);
        treasury.deposit{value: depositAmount}();

        vm.prank(alice);
        treasury.withdraw(withdrawalAmount);

        assertEq(treasury.deposits(alice), depositAmount - withdrawalAmount);

        assertEq(address(treasury).balance, depositAmount - withdrawalAmount);

        assertEq(alice.balance, withdrawalAmount);
    }

    // Property 2:
    // An attacker cannot withdraw another user's deposit.
    function testFuzz_UnauthorizedUserCannotWithdraw(
        uint256 rawDeposit,
        uint256 rawWithdrawal
    ) public {
        uint256 depositAmount = bound(rawDeposit, 1, 100 ether);

        uint256 withdrawalAmount = bound(rawWithdrawal, 1, depositAmount);

        vm.deal(alice, depositAmount);

        vm.prank(alice);
        treasury.deposit{value: depositAmount}();

        vm.expectRevert(bytes("Insufficient user balance"));
        vm.prank(bob);
        treasury.withdraw(withdrawalAmount);

        assertEq(bob.balance, 0);
        assertEq(address(treasury).balance, depositAmount);
        assertEq(treasury.deposits(alice), depositAmount);
        assertEq(treasury.deposits(bob), 0);
    }

    // Property 3:
    // A failed ETH transfer must preserve user accounting.
    function testFuzz_FailedTransferPreservesAccounting(
        uint256 rawDeposit,
        uint256 rawWithdrawal
    ) public {
        uint256 depositAmount = bound(rawDeposit, 1, 100 ether);

        uint256 withdrawalAmount = bound(rawWithdrawal, 1, depositAmount);

        RejectingDepositor rejectingUser = new RejectingDepositor(treasury);

        // Fund the test contract, which sends ETH to rejectingUser.deposit().
        vm.deal(address(this), depositAmount);

        rejectingUser.deposit{value: depositAmount}();

        vm.expectRevert(bytes("Transfer failed"));
        rejectingUser.withdraw(withdrawalAmount);

        assertEq(treasury.deposits(address(rejectingUser)), depositAmount);

        assertEq(address(treasury).balance, depositAmount);
        assertEq(address(rejectingUser).balance, 0);
    }
}

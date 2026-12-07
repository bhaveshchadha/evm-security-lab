
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {SecureOwnable} from "../../src/access-control/SecureOwnable.sol";

contract OwnershipHandler is Test {
    SecureOwnable public immutable target;

    address[3] public actors;

    // Independent expected owner.
    address public ghostOwner;

    constructor(SecureOwnable _target) {
        target = _target;

        actors[0] = makeAddr("alice");
        actors[1] = makeAddr("bob");
        actors[2] = makeAddr("charlie");

        ghostOwner = actors[0];
    }

    // Action 1: The current owner transfers ownership.
    function transferOwnership(uint256 candidateSeed) external {
        address newOwner = actors[bound(candidateSeed, 0, 2)];

        // No need to test transferring ownership to itself.
        if (newOwner == ghostOwner) return;

        vm.prank(ghostOwner);
        target.changeOwner(newOwner);

        // Update ghost state only after successful transfer.
        ghostOwner = newOwner;
    }

    // Action 2: A non-owner attempts to transfer ownership.
    function attemptUnauthorizedTransfer(
        uint256 callerSeed,
        uint256 candidateSeed
    ) external {
        address caller = actors[bound(callerSeed, 0, 2)];
        address newOwner = actors[bound(candidateSeed, 0, 2)];

        // The current owner is authorized, so this action
        // specifically targets unauthorized callers.
        if (caller == ghostOwner) return;

        vm.prank(caller);

        (bool success, ) = address(target).call(
            abi.encodeWithSelector(
                SecureOwnable.changeOwner.selector,
                newOwner
            )
        );

        assertFalse(success);

        // Failed unauthorized transfer must not change ownership.
        assertEq(target.owner(), ghostOwner);
    }

    // Action 3: The current owner attempts to set zero address.
    function attemptZeroAddressTransfer() external {
        vm.prank(ghostOwner);

        (bool success, ) = address(target).call(
            abi.encodeWithSelector(
                SecureOwnable.changeOwner.selector,
                address(0)
            )
        );

        assertFalse(success);

        // Zero address must never become the owner.
        assertEq(target.owner(), ghostOwner);
    }
}

contract OwnershipInvariantTest is Test {
    SecureOwnable public target;
    OwnershipHandler public handler;

    function setUp() public {
        address alice = makeAddr("alice");

        // Deploy the contract as Alice, making Alice its initial owner.
        vm.prank(alice);
        target = new SecureOwnable();

        handler = new OwnershipHandler(target);

        targetContract(address(handler));
    }

    // Invariant 1: Actual owner must match independent ghost state.
    function invariant_OwnerMatchesGhostOwner() public view {
        assertEq(target.owner(), handler.ghostOwner());
    }

    // Invariant 2: Ownership must never become the zero address.
    function invariant_OwnerIsNeverZero() public view {
        assertTrue(target.owner() != address(0));
    }
}

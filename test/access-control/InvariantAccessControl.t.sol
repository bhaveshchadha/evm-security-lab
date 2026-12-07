// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {SecureTreasury} from "../../src/access-control/SecureTreasury.sol";

contract AccessControlHandler is Test {
    SecureTreasury public immutable treasury;

    address[3] public actors;

    // Independent expected balance for each user.
    mapping(address => uint256) public ghostBalances;

    // Aggregate expected user liabilities.
    uint256 public ghostTotal;

    constructor(SecureTreasury _treasury) {
        treasury = _treasury;

        actors[0] = makeAddr("alice");
        actors[1] = makeAddr("bob");
        actors[2] = makeAddr("charlie");
    }

    // Action 1: A simulated user deposits ETH.
    function deposit(uint256 actorSeed, uint256 rawAmount) external {
        address actor = actors[bound(actorSeed, 0, 2)];

        uint256 amount = bound(rawAmount, 1 wei, 10 ether);

        vm.deal(actor, actor.balance + amount);

        vm.prank(actor);
        treasury.deposit{value: amount}();

        // Update independent accounting after successful deposit.
        ghostBalances[actor] += amount;
        ghostTotal += amount;
    }

    // Action 2: A user withdraws a valid amount.
    function withdraw(uint256 actorSeed, uint256 rawAmount) external {
        address actor = actors[bound(actorSeed, 0, 2)];

        uint256 userBalance = ghostBalances[actor];

        if (userBalance == 0) return;

        uint256 amount = bound(rawAmount, 1 wei, userBalance);

        vm.prank(actor);
        treasury.withdraw(amount);

        ghostBalances[actor] -= amount;
        ghostTotal -= amount;
    }

    // Action 3: A user attempts to withdraw more than their entitlement.
    function attemptExcessWithdrawal(uint256 actorSeed) external {
        address actor = actors[bound(actorSeed, 0, 2)];

        uint256 userBalance = ghostBalances[actor];

        // Avoid overflow and skip users without deposits.
        if (userBalance == 0 || userBalance == type(uint256).max) {
            return;
        }

        uint256 amount = userBalance + 1;

        vm.prank(actor);

        (bool success, ) = address(treasury).call(
            abi.encodeWithSelector(SecureTreasury.withdraw.selector, amount)
        );

        assertFalse(success);

        // Failed withdrawal must not change accounting.
        assertEq(treasury.deposits(actor), userBalance);
        assertEq(ghostBalances[actor], userBalance);
    }

    // Action 4: One user attempts to withdraw another user's funds.
    function attemptUnauthorizedWithdrawal(
        uint256 attackerSeed,
        uint256 victimSeed
    ) external {
        address attacker = actors[bound(attackerSeed, 0, 2)];
        address victim = actors[bound(victimSeed, 0, 2)];

        if (attacker == victim) return;

        uint256 attackerBalance = ghostBalances[attacker];
        uint256 victimBalance = ghostBalances[victim];

        if (victimBalance == 0) return;

        // Attempt to withdraw an amount equal to the victim's
        // recorded deposit, using the attacker's own identity.
        vm.prank(attacker);

        (bool success, ) = address(treasury).call(
            abi.encodeWithSelector(
                SecureTreasury.withdraw.selector,
                victimBalance
            )
        );

        if (attackerBalance >= victimBalance) {
            // Withdrawal succeeds, but must debit the attacker.
            assertTrue(success);

            ghostBalances[attacker] = attackerBalance - victimBalance;

            ghostTotal -= victimBalance;
        } else {
            // Insufficient attacker entitlement must cause a revert.
            assertFalse(success);

            assertEq(ghostBalances[attacker], attackerBalance);
        }

        // The victim's entitlement must never change.
        assertEq(treasury.deposits(victim), victimBalance);

        // The attacker's recorded balance must match ghost accounting.
        assertEq(treasury.deposits(attacker), ghostBalances[attacker]);
    }
}

contract AccessControlInvariantTest is Test {
    SecureTreasury public treasury;
    AccessControlHandler public handler;

    function setUp() public {
        treasury = new SecureTreasury();
        handler = new AccessControlHandler(treasury);

        targetContract(address(handler));
    }

    // Invariant 1:
    // Actual ETH must cover all recorded user liabilities.
    function invariant_TreasuryRemainsSolvent() public view {
        assertGe(address(treasury).balance, handler.ghostTotal());
    }

    // Invariant 2:
    // Every user's recorded balance must match independent ghost accounting.
    function invariant_UserAccountingRemainsConsistent() public view {
        for (uint256 i = 0; i < 3; i++) {
            address actor = handler.actors(i);

            assertEq(treasury.deposits(actor), handler.ghostBalances(actor));
        }
    }

    // Invariant 3:
    // Aggregate ghost accounting must equal the sum of individual balances.
    function invariant_AggregateGhostAccountingIsConsistent() public view {
        uint256 total;

        for (uint256 i = 0; i < 3; i++) {
            address actor = handler.actors(i);
            total += handler.ghostBalances(actor);
        }

        assertEq(total, handler.ghostTotal());
    }
}

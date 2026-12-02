// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {SecureVault} from "../../src/reentrancy/SecureVault.sol";

contract VaultHandler is Test {
    SecureVault public immutable vault;

    // Independent test-side accounting used to verify vault state.
    uint256 public ghostBalance;

    constructor(SecureVault _vault) {
        vault = _vault;
    }

    function deposit(uint256 amount) external {
        amount = bound(amount, 1 wei, 10 ether);

        vm.deal(address(this), address(this).balance + amount);

        vault.deposit{value: amount}();

        ghostBalance += amount;
    }

    function withdraw() external {
        if (ghostBalance == 0) return;

        vault.withdraw();

        ghostBalance = 0;
    }

    receive() external payable {}
}

contract MultiUserVaultHandler is Test {
    SecureVault public immutable vault;

    address[3] public actors;

    // Expected balances tracked independently for each simulated user.
    mapping(address => uint256) public ghostBalances;

    // Aggregate expected liabilities across all simulated users.
    uint256 public ghostTotal;

    constructor(SecureVault _vault) {
        vault = _vault;

        actors[0] = makeAddr("alice");
        actors[1] = makeAddr("bob");
        actors[2] = makeAddr("charlie");
    }

    function deposit(uint256 actorSeed, uint256 amount) external {
        address actor = actors[bound(actorSeed, 0, 2)];

        amount = bound(amount, 1 wei, 10 ether);

        vm.deal(actor, actor.balance + amount);

        vm.prank(actor);
        vault.deposit{value: amount}();

        ghostBalances[actor] += amount;
        ghostTotal += amount;
    }

    function withdraw(uint256 actorSeed) external {
        address actor = actors[bound(actorSeed, 0, 2)];

        uint256 amount = ghostBalances[actor];

        if (amount == 0) return;

        vm.prank(actor);
        vault.withdraw();

        ghostBalances[actor] = 0;
        ghostTotal -= amount;
    }

    function forceSurplus(uint256 amount) external {
        amount = bound(amount, 1 wei, 10 ether);

        // Give the handler ETH for this test action.
        vm.deal(address(this), address(this).balance + amount);

        // Create a helper funded with ETH, then force that ETH into the vault.
        ForceEther helper = new ForceEther{value: amount}();
        helper.force(payable(address(vault)));
    }
}

contract InvariantReentrancyTest is Test {
    SecureVault public vault;
    VaultHandler public handler;

    function setUp() public {
        vault = new SecureVault();
        handler = new VaultHandler(vault);

        targetContract(address(handler));
    }

    function invariant_VaultBalanceMatchesGhostBalance() public view {
        assertEq(address(vault).balance, handler.ghostBalance());

        assertEq(vault.balances(address(handler)), handler.ghostBalance());
    }
}

contract MultiUserInvariantTest is Test {
    SecureVault public vault;
    MultiUserVaultHandler public handler;

    function setUp() public {
        vault = new SecureVault();
        handler = new MultiUserVaultHandler(vault);

        targetContract(address(handler));
    }

    function invariant_MultiUserAccountingRemainsConsistent() public view {
        assertGe(address(vault).balance, handler.ghostTotal());
        for (uint256 i = 0; i < 3; i++) {
            address actor = handler.actors(i);

            assertEq(vault.balances(actor), handler.ghostBalances(actor));
        }
    }
}

contract ForceEther {
    constructor() payable {}

    function force(address payable target) external {
        selfdestruct(target);
    }
}

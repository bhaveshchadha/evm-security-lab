// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import "../../src/reentrancy/SecureVault.sol";

contract SecureVictimActor {
    SecureVault public immutable vault;

    constructor(SecureVault _vault) {
        vault = _vault;
    }

    function deposit() external payable {
        vault.deposit{value: msg.value}();
    }

    receive() external payable {}
}

contract SecureReentrantActor {
    SecureVault public immutable vault;

    bool public attacking;
    bool public attackAttempted;
    bool public reentryBlocked;

    uint256 public totalDeposited;
    uint256 public totalReceived;

    constructor(SecureVault _vault) {
        vault = _vault;
    }

    function deposit() external payable {
        vault.deposit{value: msg.value}();
        totalDeposited += msg.value;
    }

    function attack() external {
        require(vault.balances(address(this)) > 0, "Nothing deposited");

        attacking = true;
        attackAttempted = true;

        vault.withdraw();

        attacking = false;
    }

    receive() external payable {
        totalReceived += msg.value;

        if (attacking) {
            try vault.withdraw() {
            // Unexpected: the nested withdrawal succeeded.
            }
            catch {
                // Expected: SecureVault rejects the reentrant withdrawal.
                reentryBlocked = true;
            }
        }
    }
}

contract SecureVaultReentrancyHarness {
    SecureVault public immutable vault;

    SecureVictimActor public immutable victim;
    SecureReentrantActor public immutable attacker;

    uint256 public ghostVictimBalance;
    uint256 public ghostAttackerBalance;
    uint256 public ghostTotal;

    constructor() {
        vault = new SecureVault();

        victim = new SecureVictimActor(vault);
        attacker = new SecureReentrantActor(vault);
    }

    function depositVictim() external payable {
        victim.deposit{value: msg.value}();

        ghostVictimBalance += msg.value;
        ghostTotal += msg.value;
    }

    function depositAttacker() external payable {
        attacker.deposit{value: msg.value}();

        ghostAttackerBalance += msg.value;
        ghostTotal += msg.value;
    }

    function attack() external {
        uint256 amount = ghostAttackerBalance;

        if (amount == 0) {
            return;
        }

        attacker.attack();

        ghostAttackerBalance = 0;
        ghostTotal -= amount;
    }

    function echidna_vault_is_solvent() external view returns (bool) {
        return address(vault).balance >= ghostTotal;
    }

    function echidna_victim_accounting_matches_ghost() external view returns (bool) {
        return vault.balances(address(victim)) == ghostVictimBalance;
    }

    function echidna_attacker_accounting_matches_ghost() external view returns (bool) {
        return vault.balances(address(attacker)) == ghostAttackerBalance;
    }

    function echidna_attacker_cannot_overwithdraw() external view returns (bool) {
        return attacker.totalReceived() <= attacker.totalDeposited();
    }

    function echidna_reentry_is_blocked_after_attack() external view returns (bool) {
        return !attacker.attackAttempted() || attacker.reentryBlocked();
    }
}

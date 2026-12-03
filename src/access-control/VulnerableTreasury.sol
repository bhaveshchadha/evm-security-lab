// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

contract VulnerableTreasury {
    mapping(address => uint256) public deposits;

    function deposit() external payable {
        deposits[msg.sender] += msg.value;
    }

    function withdraw(uint256 amount) external {
        require(amount > 0, "Amount must be greater than zero");

        uint256 userBalance = deposits[msg.sender];

        require(userBalance >= amount, "Insufficient user balance");

        // EFFECTS: reduce the user's claim before transferring ETH.
        deposits[msg.sender] = userBalance - amount;

        // INTERACTIONS: transfer ETH.
        (bool success, ) = msg.sender.call{value: amount}("");

        require(success, "Transfer failed");
    }
}

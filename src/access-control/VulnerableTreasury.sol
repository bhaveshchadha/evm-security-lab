// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

contract VulnerableTreasury {
    mapping(address => uint256) public deposits;

    function deposit() external payable {
        deposits[msg.sender] += msg.value;
    }

    function withdraw(uint256 amount) external {
        require(amount > 0, "Amount must be greater than zero");
        require(address(this).balance >= amount, "Insufficient treasury funds");

        (bool success, ) = msg.sender.call{value: amount}("");

        require(success, "Transfer failed");
    }
}

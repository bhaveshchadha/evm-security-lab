// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

contract VulnerableShareVault {
    mapping(address => uint256) public shares;

    uint256 public totalShares;

    function deposit() external payable returns (uint256 mintedShares) {
        require(msg.value > 0, "Zero deposit");

        uint256 assetsBeforeDeposit = address(this).balance - msg.value;

        if (totalShares == 0) {
            mintedShares = msg.value;
        } else {
            mintedShares = (msg.value * totalShares) / assetsBeforeDeposit;
        }

        shares[msg.sender] += mintedShares;
        totalShares += mintedShares;
    }

    function redeem(uint256 sharesToRedeem) external returns (uint256 assets) {
        require(sharesToRedeem > 0, "Zero shares");
        require(shares[msg.sender] >= sharesToRedeem, "Insufficient shares");

        assets = (sharesToRedeem * address(this).balance) / totalShares;

        shares[msg.sender] -= sharesToRedeem;
        totalShares -= sharesToRedeem;

        (bool success, ) = payable(msg.sender).call{value: assets}("");
        require(success, "Transfer failed");
    }

    receive() external payable {}
}

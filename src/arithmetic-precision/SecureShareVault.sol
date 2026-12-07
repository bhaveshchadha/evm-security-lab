// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

contract SecureShareVault {
    mapping(address => uint256) public shares;

    uint256 public totalShares;

    uint256 private constant VIRTUAL_SHARES = 1;
    uint256 private constant VIRTUAL_ASSETS = 1;

    function deposit() external payable returns (uint256 mintedShares) {
        require(msg.value > 0, "Zero deposit");

        uint256 assetsBeforeDeposit = address(this).balance - msg.value;

        mintedShares = Math.mulDiv(
            msg.value,
            totalShares + VIRTUAL_SHARES,
            assetsBeforeDeposit + VIRTUAL_ASSETS,
            Math.Rounding.Floor
        );

        require(mintedShares > 0, "Deposit too small");

        shares[msg.sender] += mintedShares;
        totalShares += mintedShares;
    }

    function redeem(uint256 sharesToRedeem) external returns (uint256 assets) {
        require(sharesToRedeem > 0, "Zero shares");
        require(shares[msg.sender] >= sharesToRedeem, "Insufficient shares");

        assets = Math.mulDiv(
            sharesToRedeem,
            address(this).balance + VIRTUAL_ASSETS,
            totalShares + VIRTUAL_SHARES,
            Math.Rounding.Floor
        );

        shares[msg.sender] -= sharesToRedeem;
        totalShares -= sharesToRedeem;

        (bool success, ) = payable(msg.sender).call{value: assets}("");
        require(success, "Transfer failed");
    }

    function mint(
        uint256 sharesToMint
    ) external payable returns (uint256 assetsRequired) {
        require(sharesToMint > 0, "Zero shares");

        uint256 assetsBeforeDeposit = address(this).balance - msg.value;

        assetsRequired = Math.mulDiv(
            sharesToMint,
            assetsBeforeDeposit + VIRTUAL_ASSETS,
            totalShares + VIRTUAL_SHARES,
            Math.Rounding.Ceil
        );

        require(msg.value == assetsRequired, "Incorrect ETH amount");

        shares[msg.sender] += sharesToMint;
        totalShares += sharesToMint;
    }

    function withdraw(
        uint256 assetsToWithdraw
    ) external returns (uint256 sharesBurned) {
        require(assetsToWithdraw > 0, "Zero assets");
        require(
            address(this).balance >= assetsToWithdraw,
            "Insufficient vault assets"
        );

        sharesBurned = Math.mulDiv(
            assetsToWithdraw,
            totalShares + VIRTUAL_SHARES,
            address(this).balance + VIRTUAL_ASSETS,
            Math.Rounding.Ceil
        );

        require(shares[msg.sender] >= sharesBurned, "Insufficient shares");

        // EFFECTS
        shares[msg.sender] -= sharesBurned;
        totalShares -= sharesBurned;

        // INTERACTIONS
        (bool success, ) = payable(msg.sender).call{value: assetsToWithdraw}(
            ""
        );

        require(success, "Transfer failed");
    }
    receive() external payable {}
}

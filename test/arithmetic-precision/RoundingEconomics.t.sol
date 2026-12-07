// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

contract RoundingEconomicsTest is Test {
    function test_WithdrawRoundsSharesUp() public pure {
        uint256 assetsToWithdraw = 10;
        uint256 totalShares = 3;
        uint256 totalAssets = 10;

        uint256 sharesBurned = Math.mulDiv(
            assetsToWithdraw,
            totalShares,
            totalAssets,
            Math.Rounding.Ceil
        );

        assertEq(sharesBurned, 3);
    }

    function test_RedeemRoundsAssetsDown() public pure {
        uint256 sharesToRedeem = 1;
        uint256 totalAssets = 10;
        uint256 totalShares = 3;

        uint256 assetsReceived = Math.mulDiv(
            sharesToRedeem,
            totalAssets,
            totalShares,
            Math.Rounding.Floor
        );

        assertEq(assetsReceived, 3);
    }
}

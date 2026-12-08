// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {
    SecureShareVault
} from "../../src/arithmetic-precision/SecureShareVault.sol";

contract ShareVaultHandler is Test {
    SecureShareVault public immutable vault;

    address[3] public actors;

    mapping(address => uint256) public ghostShares;
    uint256 public ghostTotalShares;

    uint256 public ghostTotalInflow;
    uint256 public ghostTotalOutflow;

    constructor(SecureShareVault _vault) {
        vault = _vault;

        actors[0] = address(0xA11CE);
        actors[1] = address(0xB0B);
        actors[2] = address(0xCAFE);

        for (uint256 i; i < actors.length; i++) {
            vm.deal(actors[i], type(uint128).max);
        }
    }

    function deposit(uint256 rawActor, uint256 rawAmount) external {
        address actor = actors[bound(rawActor, 0, 2)];
        uint256 amount = bound(rawAmount, 1, 10 ether);

        uint256 expectedShares = Math.mulDiv(
            amount,
            vault.totalShares() + 1,
            address(vault).balance + 1,
            Math.Rounding.Floor
        );

        if (expectedShares == 0) return;

        vm.prank(actor);
        uint256 minted = vault.deposit{value: amount}();

        ghostShares[actor] += minted;
        ghostTotalShares += minted;
        ghostTotalInflow += amount;
    }

    function donate(uint256 rawActor, uint256 rawDonation) external {
        address actor = actors[bound(rawActor, 0, 2)];
        uint256 amount = bound(rawDonation, 1, 10 ether);

        vm.prank(actor);
        (bool success, ) = address(vault).call{value: amount}("");

        require(success, "Donation failed");

        ghostTotalInflow += amount;
    }

    function mint(uint256 rawActor, uint256 rawShares) external {
        address actor = actors[bound(rawActor, 0, 2)];
        uint256 sharesToMint = bound(rawShares, 1, 10 ether);

        uint256 assetsRequired = Math.mulDiv(
            sharesToMint,
            address(vault).balance + 1,
            vault.totalShares() + 1,
            Math.Rounding.Ceil
        );

        if (assetsRequired > actor.balance) return;

        vm.prank(actor);
        vault.mint{value: assetsRequired}(sharesToMint);

        ghostShares[actor] += sharesToMint;
        ghostTotalShares += sharesToMint;
        ghostTotalInflow += assetsRequired;
    }

    function withdraw(uint256 rawActor, uint256 rawAssets) external {
        address actor = actors[bound(rawActor, 0, 2)];
        uint256 assetsToWithdraw = bound(rawAssets, 1, 10 ether);

        if (assetsToWithdraw > address(vault).balance) return;

        uint256 sharesBurned = Math.mulDiv(
            assetsToWithdraw,
            vault.totalShares() + 1,
            address(vault).balance + 1,
            Math.Rounding.Ceil
        );

        if (sharesBurned > ghostShares[actor]) return;

        vm.prank(actor);
        uint256 actualSharesBurned = vault.withdraw(assetsToWithdraw);

        ghostShares[actor] -= actualSharesBurned;
        ghostTotalShares -= actualSharesBurned;
        ghostTotalOutflow += assetsToWithdraw;
    }

    function redeem(uint256 rawActor, uint256 rawShares) external {
        address actor = actors[bound(rawActor, 0, 2)];

        uint256 ownedShares = ghostShares[actor];

        if (ownedShares == 0) return;

        uint256 sharesToRedeem = bound(rawShares, 1, ownedShares);

        vm.prank(actor);
        uint256 assetsOut = vault.redeem(sharesToRedeem);

        ghostShares[actor] -= sharesToRedeem;
        ghostTotalShares -= sharesToRedeem;
        ghostTotalOutflow += assetsOut;
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {
    SecureShareVault
} from "../../src/arithmetic-precision/SecureShareVault.sol";
import {ShareVaultHandler} from "./ShareVaultHandler.sol";

contract InvariantShareVaultTest is Test {
    SecureShareVault vault;
    ShareVaultHandler handler;

    function setUp() public {
        vault = new SecureShareVault();
        handler = new ShareVaultHandler(vault);

        targetContract(address(handler));
    }

    function invariant_TotalSharesMatchGhostTotal() public view {
        assertEq(vault.totalShares(), handler.ghostTotalShares());
    }

    function invariant_ActorSharesMatchGhostAccounting() public view {
        for (uint256 i; i < 3; i++) {
            address actor = handler.actors(i);
            assertEq(vault.shares(actor), handler.ghostShares(actor));
        }
    }

    function invariant_GhostTotalEqualsSumOfActorShares() public view {
        uint256 sum;

        for (uint256 i; i < 3; i++) {
            address actor = handler.actors(i);
            sum += handler.ghostShares(actor);
        }

        assertEq(sum, handler.ghostTotalShares());
    }

    function invariant_AssetsAreConserved() public view {
        assertEq(
            address(vault).balance + handler.ghostTotalOutflow(),
            handler.ghostTotalInflow()
        );
    }
}

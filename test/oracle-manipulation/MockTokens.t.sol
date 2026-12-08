// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {MockWETH} from "../../src/oracle-manipulation/MockWETH.sol";
import {MockUSDC} from "../../src/oracle-manipulation/MockUSDC.sol";

contract MockTokensTest is Test {
    MockWETH internal weth;
    MockUSDC internal usdc;

    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");

    function setUp() public {
        weth = new MockWETH();
        usdc = new MockUSDC();
    }

    function test_WETHMetadata() public view {
        assertEq(weth.name(), "Mock Wrapped Ether");
        assertEq(weth.symbol(), "WETH");
        assertEq(weth.decimals(), 18);
    }

    function test_USDCMetadata() public view {
        assertEq(usdc.name(), "Mock USD Coin");
        assertEq(usdc.symbol(), "USDC");
        assertEq(usdc.decimals(), 18);
    }

    function test_WETHMintUpdatesBalanceAndSupply() public {
        weth.mint(alice, 10 ether);

        assertEq(weth.balanceOf(alice), 10 ether);
        assertEq(weth.totalSupply(), 10 ether);
    }

    function test_USDCMintUpdatesBalanceAndSupply() public {
        usdc.mint(alice, 20_000 ether);

        assertEq(usdc.balanceOf(alice), 20_000 ether);
        assertEq(usdc.totalSupply(), 20_000 ether);
    }

    function test_TransfersUpdateBalances() public {
        weth.mint(alice, 10 ether);

        vm.prank(alice);
        assertTrue(weth.transfer(bob, 3 ether));

        assertEq(weth.balanceOf(alice), 7 ether);
        assertEq(weth.balanceOf(bob), 3 ether);
    }

    function test_TransferCannotExceedBalance() public {
        weth.mint(alice, 1 ether);

        vm.prank(alice);
        vm.expectRevert();
        // forge-lint: disable-next-line(erc20-unchecked-transfer)
        weth.transfer(bob, 2 ether);
    }
}

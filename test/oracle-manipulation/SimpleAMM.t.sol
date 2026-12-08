// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {MockWETH} from "../../src/oracle-manipulation/MockWETH.sol";
import {MockUSDC} from "../../src/oracle-manipulation/MockUSDC.sol";
import {SimpleAMM} from "../../src/oracle-manipulation/SimpleAMM.sol";

contract SimpleAMMTest is Test {
    MockWETH internal weth;
    MockUSDC internal usdc;
    SimpleAMM internal amm;

    function setUp() public {
        weth = new MockWETH();
        usdc = new MockUSDC();
        amm = new SimpleAMM(address(weth), address(usdc));

        weth.mint(address(this), 100 ether);
        usdc.mint(address(this), 200_000 ether);

        weth.approve(address(amm), type(uint256).max);
        usdc.approve(address(amm), type(uint256).max);

        amm.addLiquidity(100 ether, 200_000 ether);
    }

    function test_InitialSpotPriceIs2000USDCPerWETH() public view {
        assertEq(amm.getSpotPrice(), 2_000 ether);
    }

    function test_SwapUSDCForWETHUpdatesReserves() public {
        uint256 wethBalanceBefore = weth.balanceOf(address(this));

        usdc.mint(address(this), 2_000 ether);
        amm.swapUSDCForWETH(2_000 ether, 0);

        assertGt(weth.balanceOf(address(this)), wethBalanceBefore);
        assertEq(amm.reserveUSDC(), 202_000 ether);
        assertLt(amm.reserveWETH(), 100 ether);
    }

    function test_EmptyPoolRejectsWETHForUSDC() public {
        SimpleAMM emptyAMM = new SimpleAMM(address(weth), address(usdc));

        vm.expectRevert(bytes("Insufficient liquidity"));
        emptyAMM.swapWETHForUSDC(1 ether, 0);
    }

    function test_EmptyPoolRejectsUSDCForWETH() public {
        SimpleAMM emptyAMM = new SimpleAMM(address(weth), address(usdc));

        vm.expectRevert(bytes("Insufficient liquidity"));
        emptyAMM.swapUSDCForWETH(1 ether, 0);
    }

    function test_ZeroOutputSwapIsRejected() public {
        usdc.mint(address(this), 1);
        usdc.approve(address(amm), 1);

        vm.expectRevert(bytes("Zero output"));
        amm.swapUSDCForWETH(1, 0);
    }
}

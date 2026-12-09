// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";

import {MockWETH} from "../../src/oracle-manipulation/MockWETH.sol";
import {MockUSDC} from "../../src/oracle-manipulation/MockUSDC.sol";
import {SimpleAMM} from "../../src/oracle-manipulation/SimpleAMM.sol";

contract AMMCumulativePriceTest is Test {
    MockWETH internal weth;
    MockUSDC internal usdc;
    SimpleAMM internal amm;

    uint256 internal constant INITIAL_PRICE = 2_000 ether;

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

    function test_CumulativePriceAccumulatesOverTime() public {
        uint256 initialCumulative = amm.currentCumulativePrice();

        vm.warp(block.timestamp + 10);

        uint256 currentCumulative = amm.currentCumulativePrice();

        assertEq(currentCumulative - initialCumulative, INITIAL_PRICE * 10);

        // A view call must not modify the stored accumulator.
        assertEq(amm.priceCumulativeLast(), 0);
    }

    function test_SwapAccumulatesOldPriceBeforeChangingReserves() public {
        vm.warp(block.timestamp + 10);

        uint256 expectedOldCumulative = INITIAL_PRICE * 10;

        // Give the test contract USDC to perform the swap.
        usdc.mint(address(this), 10_000 ether);
        usdc.approve(address(amm), type(uint256).max);

        amm.swapUSDCForWETH(10_000 ether, 0);

        // The old price must have been accumulated before the swap.
        assertEq(amm.priceCumulativeLast(), expectedOldCumulative);

        uint256 newSpotPrice = amm.getSpotPrice();

        assertGt(newSpotPrice, INITIAL_PRICE);

        vm.warp(block.timestamp + 5);

        uint256 expectedCurrentCumulative = expectedOldCumulative + (newSpotPrice * 5);

        assertEq(amm.currentCumulativePrice(), expectedCurrentCumulative);
    }
}

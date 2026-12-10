// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";

import {MockWETH} from "../../src/oracle-manipulation/MockWETH.sol";
import {MockUSDC} from "../../src/oracle-manipulation/MockUSDC.sol";
import {SimpleAMM} from "../../src/oracle-manipulation/SimpleAMM.sol";
import {SimpleTWAPOracle} from "../../src/oracle-manipulation/SimpleTWAPOracle.sol";

contract SimpleTWAPOracleTest is Test {
    MockWETH internal weth;
    MockUSDC internal usdc;
    SimpleAMM internal amm;
    SimpleTWAPOracle internal oracle;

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

        oracle = new SimpleTWAPOracle(address(amm));
    }

    function test_ConsultRevertsBeforeFirstCompletedObservation() public {
        vm.warp(block.timestamp + 9 minutes);

        vm.expectRevert("TWAP not initialized");
        oracle.consult();
    }

    function test_ConsultReturnsTimeWeightedAveragePrice() public {
        // First five minutes: price remains at $2,000.
        vm.warp(block.timestamp + 5 minutes);

        // Manipulate the spot price by buying WETH with USDC.
        usdc.mint(address(this), 10_000 ether);
        amm.swapUSDCForWETH(10_000 ether, 0);

        uint256 newSpotPrice = amm.getSpotPrice();

        assertGt(newSpotPrice, INITIAL_PRICE);

        // Second five minutes: the new price remains in effect.
        vm.warp(block.timestamp + 5 minutes);

        uint256 expectedTwap = ((INITIAL_PRICE * 5 minutes) + (newSpotPrice * 5 minutes)) / 10 minutes;

        // Complete the first observation window.
        oracle.update();

        uint256 actualTwap = oracle.consult();

        assertEq(actualTwap, expectedTwap);
        assertGt(actualTwap, INITIAL_PRICE);
        assertLt(actualTwap, newSpotPrice);
    }

    function testFuzz_TWAPMatchesWeightedAverage(uint256 firstDuration) public {
        // Keep the total observation period at exactly 10 minutes.
        firstDuration = bound(firstDuration, 1, 10 minutes - 1);

        uint256 secondDuration = 10 minutes - firstDuration;

        // First period: the initial price remains unchanged.
        vm.warp(block.timestamp + firstDuration);

        // Change the AMM spot price.
        usdc.mint(address(this), 10_000 ether);
        amm.swapUSDCForWETH(10_000 ether, 0);

        uint256 newSpotPrice = amm.getSpotPrice();

        // Second period: the new spot price remains unchanged.
        vm.warp(block.timestamp + secondDuration);

        // Calculate the expected time-weighted average independently.
        uint256 expectedTwap = ((INITIAL_PRICE * firstDuration) + (newSpotPrice * secondDuration)) / 10 minutes;

        // Complete the observation and retrieve the cached TWAP.
        oracle.update();

        uint256 actualTwap = oracle.consult();

        assertEq(actualTwap, expectedTwap);
        assertGt(actualTwap, INITIAL_PRICE);
        assertLt(actualTwap, newSpotPrice);
    }

    function test_UpdateRevertsBeforeMinimumObservationPeriod() public {
        vm.warp(block.timestamp + 9 minutes);

        vm.expectRevert("Observation too recent");
        oracle.update();
    }

    function test_AnyoneCanUpdateWithoutInterruptingConsultations() public {
        address attacker = makeAddr("attacker");

        // Complete the first observation window.
        vm.warp(block.timestamp + 10 minutes);

        vm.prank(attacker);
        oracle.update();

        // The completed TWAP remains immediately available.
        assertEq(oracle.consult(), INITIAL_PRICE);

        // The next observation window has started, but the cached
        // TWAP remains available while that window accumulates.
        vm.warp(block.timestamp + 9 minutes);

        assertEq(oracle.consult(), INITIAL_PRICE);
    }

    function test_ConsultRevertsWhenCachedTwapIsStale() public {
        // First create a completed TWAP.
        vm.warp(block.timestamp + 10 minutes);
        oracle.update();

        // Move beyond the maximum permitted price age.
        vm.warp(block.timestamp + oracle.MAX_TWAP_AGE() + 1);

        vm.expectRevert("TWAP is stale");
        oracle.consult();
    }

    function test_CachedTwapIsAvailableAtMaximumAgeBoundary() public {
        vm.warp(block.timestamp + 10 minutes);
        oracle.update();

        vm.warp(block.timestamp + oracle.MAX_TWAP_AGE());

        assertEq(oracle.consult(), INITIAL_PRICE);
    }
}

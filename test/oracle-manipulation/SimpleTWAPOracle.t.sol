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

    function test_ConsultRevertsBeforeMinimumObservationPeriod() public {
        vm.warp(block.timestamp + 9 minutes);

        vm.expectRevert("Insufficient observation period");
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

    function test_AnyoneCanResetObservationAndDelayConsult() public {
        address attacker = makeAddr("attacker");

        // Wait until the original observation is old enough.
        vm.warp(block.timestamp + 10 minutes);

        // The attacker is not the oracle owner or a trusted party.
        vm.prank(attacker);
        oracle.update();

        // The observation timestamp has been reset.
        assertEq(oracle.observationTimestamp(), block.timestamp);

        // The oracle is immediately unavailable again.
        vm.expectRevert("Insufficient observation period");
        oracle.consult();

        // Even after nine minutes, it is still unavailable.
        vm.warp(block.timestamp + 9 minutes);

        vm.expectRevert("Insufficient observation period");
        oracle.consult();
    }
}

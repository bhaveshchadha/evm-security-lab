// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";

import {MockWETH} from "../../src/oracle-manipulation/MockWETH.sol";
import {MockUSDC} from "../../src/oracle-manipulation/MockUSDC.sol";
import {SimpleAMM} from "../../src/oracle-manipulation/SimpleAMM.sol";
import {SimpleTWAPOracle} from "../../src/oracle-manipulation/SimpleTWAPOracle.sol";
import {SecureLending} from "../../src/oracle-manipulation/SecureLending.sol";

contract SecureLendingTest is Test {
    MockWETH internal weth;
    MockUSDC internal usdc;
    SimpleAMM internal amm;
    SimpleTWAPOracle internal oracle;
    SecureLending internal lending;

    address internal attacker = makeAddr("attacker");

    uint256 internal constant INITIAL_PRICE = 2_000 ether;
    uint256 internal constant ATTACK_CAPITAL = 100_000 ether;

    function setUp() public {
        weth = new MockWETH();
        usdc = new MockUSDC();

        amm = new SimpleAMM(address(weth), address(usdc));

        weth.mint(address(this), 100 ether);
        usdc.mint(address(this), 200_000 ether);

        weth.approve(address(amm), type(uint256).max);
        usdc.approve(address(amm), type(uint256).max);

        amm.addLiquidity(100 ether, 200_000 ether);

        // Create the initial TWAP observation at the fair price.
        oracle = new SimpleTWAPOracle(address(amm));

        // Allow the oracle to accumulate its minimum observation period.
        vm.warp(block.timestamp + 10 minutes);

        lending = new SecureLending(address(oracle));

        // Provide liquidity for borrowers.
        usdc.mint(address(lending), 100_000 ether);

        // Give the attacker temporary capital.
        usdc.mint(attacker, ATTACK_CAPITAL);
    }

    function test_SpotPriceManipulationDoesNotAllowOverborrowing() public {
        vm.startPrank(attacker);

        // Step 1: Buy WETH using 100,000 USDC.
        usdc.approve(address(amm), type(uint256).max);

        amm.swapUSDCForWETH(ATTACK_CAPITAL, 0);

        uint256 acquiredWETH = weth.balanceOf(attacker);

        // Step 2: Confirm that the spot price has increased.
        uint256 manipulatedPrice = amm.getSpotPrice();

        assertGt(manipulatedPrice, INITIAL_PRICE);

        // Step 3: Deposit all acquired WETH as collateral.
        weth.approve(address(lending), type(uint256).max);

        lending.depositCollateral(acquiredWETH);

        // Step 4: Attempt to borrow all lending liquidity.
        vm.expectRevert("Exceeds borrow limit");
        lending.borrow(100_000 ether);

        vm.stopPrank();

        // The TWAP remains at the original fair price because
        // the manipulation happened immediately before borrowing.
        assertEq(oracle.consult(), INITIAL_PRICE);

        // The attacker has not recovered the USDC spent on the swap.
        assertEq(usdc.balanceOf(attacker), 0);

        // The collateral remains deposited.
        assertEq(lending.collateralDeposited(attacker), acquiredWETH);

        // No debt was created.
        assertEq(lending.debt(attacker), 0);
    }
}

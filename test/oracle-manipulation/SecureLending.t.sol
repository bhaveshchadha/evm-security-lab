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

        oracle = new SimpleTWAPOracle(address(amm));

        // Accumulate the first observation window.
        vm.warp(block.timestamp + 10 minutes);

        // Initialize the first completed TWAP.
        oracle.update();

        lending = new SecureLending(address(oracle));

        usdc.mint(address(lending), 100_000 ether);
        usdc.mint(attacker, ATTACK_CAPITAL);
    }

    function test_SpotPriceManipulationDoesNotAllowOverborrowing() public {
        vm.startPrank(attacker);

        usdc.approve(address(amm), type(uint256).max);
        amm.swapUSDCForWETH(ATTACK_CAPITAL, 0);

        uint256 acquiredWETH = weth.balanceOf(attacker);
        uint256 manipulatedPrice = amm.getSpotPrice();

        assertGt(manipulatedPrice, INITIAL_PRICE);

        weth.approve(address(lending), type(uint256).max);
        lending.depositCollateral(acquiredWETH);

        vm.expectRevert("Exceeds borrow limit");
        lending.borrow(100_000 ether);

        vm.stopPrank();

        assertEq(oracle.consult(), INITIAL_PRICE);
        assertEq(usdc.balanceOf(attacker), 0);
        assertEq(lending.collateralDeposited(attacker), acquiredWETH);
        assertEq(lending.debt(attacker), 0);
    }

    function test_PermissionlessUpdateDoesNotBlockBorrowing() public {
        weth.mint(attacker, 1 ether);

        vm.startPrank(attacker);

        weth.approve(address(lending), type(uint256).max);
        lending.depositCollateral(1 ether);

        // Wait until another update is permitted.
        vm.warp(block.timestamp + 10 minutes);

        // The attacker updates the oracle.
        oracle.update();

        // The cached TWAP remains available.
        assertEq(oracle.consult(), INITIAL_PRICE);

        // Borrowing should still work.
        lending.borrow(1 ether);

        assertEq(lending.debt(attacker), 1 ether);

        vm.stopPrank();
    }

    function test_PermissionlessUpdateDoesNotBlockCollateralWithdrawal() public {
        weth.mint(attacker, 1 ether);

        vm.startPrank(attacker);

        weth.approve(address(lending), type(uint256).max);
        lending.depositCollateral(1 ether);

        vm.warp(block.timestamp + 10 minutes);

        // The attacker updates the oracle.
        oracle.update();

        // The cached TWAP remains available.
        assertEq(oracle.consult(), INITIAL_PRICE);

        // A user with no debt can still withdraw collateral.
        lending.withdrawCollateral(1 ether);

        assertEq(lending.collateralDeposited(attacker), 0);
        assertEq(weth.balanceOf(attacker), 1 ether);

        vm.stopPrank();
    }

    function test_StaleTwapBlocksBorrowingAndCollateralWithdrawal() public {
        weth.mint(attacker, 2 ether);

        vm.startPrank(attacker);

        weth.approve(address(lending), type(uint256).max);
        lending.depositCollateral(2 ether);

        // Establish an existing debt position while the TWAP is fresh.
        lending.borrow(1 ether);

        assertEq(lending.debt(attacker), 1 ether);
        assertEq(lending.collateralDeposited(attacker), 2 ether);

        // Let the cached TWAP exceed its maximum permitted age.
        vm.warp(block.timestamp + oracle.MAX_TWAP_AGE() + 1);

        // Borrowing must fail because the price is stale.
        vm.expectRevert("TWAP is stale");
        lending.borrow(1 ether);

        // Withdrawal must also fail because collateralisation
        // cannot safely be evaluated without a fresh price.
        vm.expectRevert("TWAP is stale");
        lending.withdrawCollateral(1 ether);

        vm.stopPrank();

        // Both failed operations must preserve the user's position.
        assertEq(lending.debt(attacker), 1 ether);
        assertEq(lending.collateralDeposited(attacker), 2 ether);
        assertEq(weth.balanceOf(address(lending)), 2 ether);
        assertEq(weth.balanceOf(attacker), 0);
    }

    function test_RepaymentRemainsAvailableWhenTwapIsStale() public {
        weth.mint(attacker, 2 ether);
        usdc.mint(attacker, 1 ether);

        vm.startPrank(attacker);

        weth.approve(address(lending), type(uint256).max);
        usdc.approve(address(lending), type(uint256).max);

        lending.depositCollateral(2 ether);
        lending.borrow(1 ether);

        assertEq(lending.debt(attacker), 1 ether);

        // Make the cached TWAP stale.
        vm.warp(block.timestamp + oracle.MAX_TWAP_AGE() + 1);

        // Repayment must remain possible without consulting the oracle.
        lending.repay(1 ether);

        assertEq(lending.debt(attacker), 0);
        assertEq(usdc.balanceOf(address(lending)), 100_000 ether);
        vm.stopPrank();
    }

    function test_CollateralDepositRemainsAvailableWhenTwapIsStale() public {
        // Make the cached TWAP stale.
        vm.warp(block.timestamp + oracle.MAX_TWAP_AGE() + 1);

        // Give the attacker collateral.
        weth.mint(attacker, 2 ether);

        vm.startPrank(attacker);

        weth.approve(address(lending), type(uint256).max);

        // Depositing collateral must not require an oracle consultation.
        lending.depositCollateral(2 ether);

        assertEq(lending.collateralDeposited(attacker), 2 ether);
        assertEq(weth.balanceOf(address(lending)), 2 ether);
        assertEq(weth.balanceOf(attacker), 0);

        vm.stopPrank();
    }

    function testFuzz_BorrowCannotExceedCollateralBasedLimit(uint256 rawCollateral, uint256 rawBorrow) public {
        // Fuzz collateral between 1 and 10 WETH.
        uint256 collateralAmount = bound(rawCollateral, 1 ether, 10 ether);

        // At $2,000 per WETH and 70% LTV, the limit is $1,400 per WETH.
        uint256 maxBorrow = collateralAmount * 1_400;

        // Test values below, at, and above the borrowing limit.
        uint256 borrowAmount = bound(rawBorrow, 1, maxBorrow + 1);

        weth.mint(attacker, collateralAmount);

        uint256 initialUsdcBalance = usdc.balanceOf(attacker);

        vm.startPrank(attacker);

        weth.approve(address(lending), type(uint256).max);
        lending.depositCollateral(collateralAmount);

        if (borrowAmount <= maxBorrow) {
            lending.borrow(borrowAmount);

            assertEq(lending.debt(attacker), borrowAmount);
            assertEq(usdc.balanceOf(attacker), initialUsdcBalance + borrowAmount);
        } else {
            vm.expectRevert("Exceeds borrow limit");
            lending.borrow(borrowAmount);

            assertEq(lending.debt(attacker), 0);
            assertEq(usdc.balanceOf(attacker), initialUsdcBalance);
        }

        vm.stopPrank();
    }

    function testFuzz_WithdrawalCannotUndercollateralizePosition(
        uint256 rawCollateral,
        uint256 rawBorrow,
        uint256 rawWithdrawal
    ) public {
        // Fuzz collateral between 1 and 10 WETH.
        uint256 collateralAmount = bound(rawCollateral, 1 ether, 10 ether);

        // Maximum borrowing at the 70% LTV limit.
        uint256 maxBorrow = collateralAmount * 1_400;

        uint256 borrowAmount = bound(rawBorrow, 1, maxBorrow);

        // Select a withdrawal between 1 wei and all deposited collateral.
        uint256 withdrawalAmount = bound(rawWithdrawal, 1, collateralAmount);

        weth.mint(attacker, collateralAmount);

        vm.startPrank(attacker);

        weth.approve(address(lending), type(uint256).max);

        lending.depositCollateral(collateralAmount);
        lending.borrow(borrowAmount);

        uint256 remainingCollateral = collateralAmount - withdrawalAmount;

        // Calculate the remaining collateral value at the known $2,000 price.
        uint256 remainingValue = remainingCollateral * 2_000;

        // Maximum permitted debt after withdrawal: 85% of remaining value.
        uint256 maxDebtAfterWithdrawal = (remainingValue * 8_500) / 10_000;

        if (borrowAmount <= maxDebtAfterWithdrawal) {
            lending.withdrawCollateral(withdrawalAmount);

            assertEq(lending.collateralDeposited(attacker), remainingCollateral);

            assertEq(weth.balanceOf(attacker), withdrawalAmount);
        } else {
            vm.expectRevert("Undercollateralized");
            lending.withdrawCollateral(withdrawalAmount);

            // Failed withdrawal must preserve the entire position.
            assertEq(lending.collateralDeposited(attacker), collateralAmount);

            assertEq(weth.balanceOf(attacker), 0);
        }

        // Withdrawal must never change outstanding debt.
        assertEq(lending.debt(attacker), borrowAmount);

        vm.stopPrank();
    }
}

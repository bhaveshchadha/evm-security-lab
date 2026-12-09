// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";

import {MockWETH} from "../../src/oracle-manipulation/MockWETH.sol";
import {MockUSDC} from "../../src/oracle-manipulation/MockUSDC.sol";
import {SimpleAMM} from "../../src/oracle-manipulation/SimpleAMM.sol";
import {VulnerableLending} from "../../src/oracle-manipulation/VulnerableLending.sol";

contract VulnerableLendingTest is Test {
    MockWETH internal weth;
    MockUSDC internal usdc;
    SimpleAMM internal amm;
    VulnerableLending internal lending;

    address internal alice = makeAddr("alice");

    function setUp() public {
        weth = new MockWETH();
        usdc = new MockUSDC();

        amm = new SimpleAMM(address(weth), address(usdc));

        weth.mint(address(this), 100 ether);
        usdc.mint(address(this), 200_000 ether);

        weth.approve(address(amm), type(uint256).max);
        usdc.approve(address(amm), type(uint256).max);

        amm.addLiquidity(100 ether, 200_000 ether);

        lending = new VulnerableLending(address(amm));

        // Provide USDC liquidity for borrowers.
        usdc.mint(address(lending), 100_000 ether);

        // Give Alice collateral and approve the lending contract.
        weth.mint(alice, 10 ether);

        vm.prank(alice);
        weth.approve(address(lending), type(uint256).max);
    }

    function test_DepositCollateral() public {
        vm.prank(alice);
        lending.depositCollateral(10 ether);

        assertEq(lending.collateralDeposited(alice), 10 ether);
        assertEq(weth.balanceOf(address(lending)), 10 ether);
    }

    function test_BorrowWithinLimit() public {
        vm.startPrank(alice);

        lending.depositCollateral(10 ether);
        lending.borrow(14_000 ether);

        vm.stopPrank();

        assertEq(lending.debt(alice), 14_000 ether);
        assertEq(usdc.balanceOf(alice), 14_000 ether);
    }

    function test_BorrowAboveLimitReverts() public {
        vm.startPrank(alice);

        lending.depositCollateral(10 ether);

        vm.expectRevert(bytes("Exceeds borrow limit"));
        lending.borrow(14_001 ether);

        vm.stopPrank();
    }

    function test_RepayReducesDebt() public {
        vm.startPrank(alice);

        lending.depositCollateral(10 ether);
        lending.borrow(5_000 ether);

        usdc.approve(address(lending), type(uint256).max);
        lending.repay(2_000 ether);

        vm.stopPrank();

        assertEq(lending.debt(alice), 3_000 ether);
    }

    function test_WithdrawCollateralWithoutDebt() public {
        vm.prank(alice);
        lending.depositCollateral(10 ether);

        vm.prank(alice);
        lending.withdrawCollateral(10 ether);

        assertEq(lending.collateralDeposited(alice), 0);
        assertEq(weth.balanceOf(alice), 10 ether);
    }

    function test_WithdrawAllowedAboveLiquidationThreshold() public {
        vm.startPrank(alice);

        lending.depositCollateral(10 ether);
        lending.borrow(14_000 ether);

        lending.withdrawCollateral(1 ether);

        vm.stopPrank();

        assertEq(lending.collateralDeposited(alice), 9 ether);
        assertEq(lending.debt(alice), 14_000 ether);
    }

    function test_WithdrawBlockedBelowLiquidationThreshold() public {
        vm.startPrank(alice);

        lending.depositCollateral(10 ether);
        lending.borrow(14_000 ether);

        vm.expectRevert(bytes("Undercollateralized"));
        lending.withdrawCollateral(2 ether);

        vm.stopPrank();
    }
}

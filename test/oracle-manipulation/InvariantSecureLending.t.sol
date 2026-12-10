// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";

import {MockWETH} from "../../src/oracle-manipulation/MockWETH.sol";
import {MockUSDC} from "../../src/oracle-manipulation/MockUSDC.sol";
import {SimpleAMM} from "../../src/oracle-manipulation/SimpleAMM.sol";
import {SimpleTWAPOracle} from "../../src/oracle-manipulation/SimpleTWAPOracle.sol";
import {SecureLending} from "../../src/oracle-manipulation/SecureLending.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

contract SecureLendingHandler is Test {
    MockWETH public immutable weth;
    MockUSDC public immutable usdc;
    SecureLending public immutable lending;

    address[3] public actors;

    mapping(address => uint256) public ghostCollateral;
    mapping(address => uint256) public ghostDebt;

    uint256 public ghostTotalCollateral;
    uint256 public ghostTotalDebt;

    uint256 public ghostTotalBorrowed;
    uint256 public ghostTotalRepaid;

    constructor(MockWETH _weth, MockUSDC _usdc, SecureLending _lending) {
        weth = _weth;
        usdc = _usdc;
        lending = _lending;

        actors[0] = makeAddr("alice");
        actors[1] = makeAddr("bob");
        actors[2] = makeAddr("charlie");

        for (uint256 i = 0; i < actors.length; i++) {
            vm.prank(actors[i]);
            weth.approve(address(lending), type(uint256).max);

            vm.prank(actors[i]);
            usdc.approve(address(lending), type(uint256).max);
        }
    }

    function deposit(uint256 actorSeed, uint256 rawAmount) external {
        address actor = actors[bound(actorSeed, 0, 2)];

        uint256 amount = bound(rawAmount, 1, 10 ether);

        weth.mint(actor, amount);

        vm.prank(actor);
        lending.depositCollateral(amount);

        ghostCollateral[actor] += amount;
        ghostTotalCollateral += amount;
    }

    function borrow(uint256 actorSeed, uint256 rawAmount) external {
        address actor = actors[bound(actorSeed, 0, 2)];

        uint256 amount = bound(rawAmount, 1, 30_000 ether);

        vm.prank(actor);

        try lending.borrow(amount) {
            ghostDebt[actor] += amount;
            ghostTotalDebt += amount;
            ghostTotalBorrowed += amount;
        } catch {}
    }

    function repay(uint256 actorSeed, uint256 rawAmount) external {
        address actor = actors[bound(actorSeed, 0, 2)];

        uint256 currentDebt = ghostDebt[actor];

        if (currentDebt == 0) return;

        uint256 amount = bound(rawAmount, 1, currentDebt);

        // Fund the actor so repayment can be exercised.
        usdc.mint(actor, amount);

        vm.prank(actor);

        try lending.repay(amount) {
            ghostDebt[actor] -= amount;
            ghostTotalDebt -= amount;
            ghostTotalRepaid += amount;
        } catch {}
    }

    function withdraw(uint256 actorSeed, uint256 rawAmount) external {
        address actor = actors[bound(actorSeed, 0, 2)];

        uint256 currentCollateral = ghostCollateral[actor];

        if (currentCollateral == 0) return;

        uint256 amount = bound(rawAmount, 1, currentCollateral);

        vm.prank(actor);

        try lending.withdrawCollateral(amount) {
            ghostCollateral[actor] -= amount;
            ghostTotalCollateral -= amount;
        } catch {}
    }
}

contract InvariantSecureLendingTest is Test {
    MockWETH internal weth;
    MockUSDC internal usdc;
    SimpleAMM internal amm;
    SimpleTWAPOracle internal oracle;
    SecureLending internal lending;

    SecureLendingHandler internal handler;

    uint256 internal constant INITIAL_LENDING_LIQUIDITY = 100_000 ether;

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

        // Complete the first TWAP observation window.
        vm.warp(block.timestamp + 10 minutes);
        oracle.update();

        lending = new SecureLending(address(oracle));

        usdc.mint(address(lending), INITIAL_LENDING_LIQUIDITY);

        handler = new SecureLendingHandler(weth, usdc, lending);

        targetContract(address(handler));
    }

    function invariant_CollateralAccountingMatchesGhostAccounting() public view {
        for (uint256 i = 0; i < 3; i++) {
            address actor = handler.actors(i);

            assertEq(lending.collateralDeposited(actor), handler.ghostCollateral(actor));

            assertEq(lending.debt(actor), handler.ghostDebt(actor));
        }
    }

    function invariant_TotalCollateralIsFullyBacked() public view {
        assertEq(weth.balanceOf(address(lending)), handler.ghostTotalCollateral());
    }

    function invariant_TotalDebtMatchesAggregateGhostDebt() public view {
        uint256 totalDebt;

        for (uint256 i = 0; i < 3; i++) {
            address actor = handler.actors(i);
            totalDebt += lending.debt(actor);
        }

        assertEq(totalDebt, handler.ghostTotalDebt());
    }

    function invariant_LendingUsdcBalanceMatchesBorrowingAndRepayment() public view {
        uint256 expectedBalance = INITIAL_LENDING_LIQUIDITY + handler.ghostTotalRepaid() - handler.ghostTotalBorrowed();

        assertEq(usdc.balanceOf(address(lending)), expectedBalance);
    }

    function invariant_AllPositionsRemainAboveLiquidationThreshold() public view {
        uint256 price = oracle.consult();

        for (uint256 i = 0; i < 3; i++) {
            address actor = handler.actors(i);

            uint256 collateralValue = Math.mulDiv(lending.collateralDeposited(actor), price, 1e18);

            uint256 maxDebt =
                Math.mulDiv(collateralValue, lending.LIQUIDATION_THRESHOLD_BPS(), lending.BPS_DENOMINATOR());

            assertLe(lending.debt(actor), maxDebt);
        }
    }
}

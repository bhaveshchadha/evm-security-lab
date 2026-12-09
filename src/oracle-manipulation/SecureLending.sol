// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

import {SimpleAMM} from "./SimpleAMM.sol";
import {SimpleTWAPOracle} from "./SimpleTWAPOracle.sol";

contract SecureLending is ReentrancyGuard {
    using SafeERC20 for IERC20;

    IERC20 public immutable weth;
    IERC20 public immutable usdc;

    SimpleTWAPOracle public immutable oracle;

    uint256 public constant LTV_BPS = 7_000;
    uint256 public constant LIQUIDATION_THRESHOLD_BPS = 8_500;
    uint256 public constant BPS_DENOMINATOR = 10_000;

    mapping(address => uint256) public collateralDeposited;
    mapping(address => uint256) public debt;

    event CollateralDeposited(address indexed user, uint256 amount);
    event CollateralWithdrawn(address indexed user, uint256 amount);
    event Borrowed(address indexed user, uint256 amount);
    event Repaid(address indexed user, uint256 amount);

    constructor(address _oracle) {
        require(_oracle != address(0), "Zero oracle address");

        oracle = SimpleTWAPOracle(_oracle);

        SimpleAMM amm = oracle.amm();

        weth = amm.weth();
        usdc = amm.usdc();
    }

    function depositCollateral(uint256 amount) external nonReentrant {
        require(amount > 0, "Zero amount");

        collateralDeposited[msg.sender] += amount;

        weth.safeTransferFrom(msg.sender, address(this), amount);

        emit CollateralDeposited(msg.sender, amount);
    }

    function borrow(uint256 amount) external nonReentrant {
        require(amount > 0, "Zero amount");

        uint256 collateralValue = _getCollateralValue(msg.sender);

        uint256 maxBorrow = Math.mulDiv(collateralValue, LTV_BPS, BPS_DENOMINATOR);

        require(debt[msg.sender] + amount <= maxBorrow, "Exceeds borrow limit");

        require(usdc.balanceOf(address(this)) >= amount, "Insufficient lending liquidity");

        debt[msg.sender] += amount;

        usdc.safeTransfer(msg.sender, amount);

        emit Borrowed(msg.sender, amount);
    }

    function repay(uint256 amount) external nonReentrant {
        require(amount > 0, "Zero amount");
        require(amount <= debt[msg.sender], "Repay exceeds debt");

        usdc.safeTransferFrom(msg.sender, address(this), amount);

        debt[msg.sender] -= amount;

        emit Repaid(msg.sender, amount);
    }

    function withdrawCollateral(uint256 amount) external nonReentrant {
        require(amount > 0, "Zero amount");
        require(amount <= collateralDeposited[msg.sender], "Insufficient collateral");

        uint256 remainingCollateral = collateralDeposited[msg.sender] - amount;

        uint256 remainingValue = Math.mulDiv(remainingCollateral, oracle.consult(), 1e18);

        uint256 maxDebtAfterWithdrawal = Math.mulDiv(remainingValue, LIQUIDATION_THRESHOLD_BPS, BPS_DENOMINATOR);

        require(debt[msg.sender] <= maxDebtAfterWithdrawal, "Undercollateralized");

        collateralDeposited[msg.sender] = remainingCollateral;

        weth.safeTransfer(msg.sender, amount);

        emit CollateralWithdrawn(msg.sender, amount);
    }

    function _getCollateralValue(address user) internal view returns (uint256) {
        uint256 collateralAmount = collateralDeposited[user];
        uint256 price = oracle.consult();

        return Math.mulDiv(collateralAmount, price, 1e18);
    }
}

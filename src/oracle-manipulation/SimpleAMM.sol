// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

contract SimpleAMM {
    using SafeERC20 for IERC20;

    IERC20 public immutable weth;
    IERC20 public immutable usdc;

    uint256 public reserveWETH;
    uint256 public reserveUSDC;

    uint256 public constant FEE_BPS = 30;
    uint256 public constant BPS_DENOMINATOR = 10_000;

    constructor(address _weth, address _usdc) {
        require(_weth != address(0), "Zero WETH address");
        require(_usdc != address(0), "Zero USDC address");
        require(_weth != _usdc, "Identical tokens");

        weth = IERC20(_weth);
        usdc = IERC20(_usdc);
    }

    function addLiquidity(uint256 wethAmount, uint256 usdcAmount) external {
        require(wethAmount > 0 && usdcAmount > 0, "Zero liquidity");

        weth.safeTransferFrom(msg.sender, address(this), wethAmount);
        usdc.safeTransferFrom(msg.sender, address(this), usdcAmount);

        reserveWETH += wethAmount;
        reserveUSDC += usdcAmount;
    }

    function swapWETHForUSDC(uint256 wethIn, uint256 minUSDCOut) external {
        require(reserveWETH > 0 && reserveUSDC > 0, "Insufficient liquidity");
        require(wethIn > 0, "Zero input");

        uint256 wethInAfterFee = (wethIn * (BPS_DENOMINATOR - FEE_BPS)) / BPS_DENOMINATOR;

        uint256 usdcOut = (reserveUSDC * wethInAfterFee) / (reserveWETH + wethInAfterFee);

        require(usdcOut > 0, "Zero output");
        require(usdcOut >= minUSDCOut, "Insufficient output");

        weth.safeTransferFrom(msg.sender, address(this), wethIn);
        usdc.safeTransfer(msg.sender, usdcOut);

        reserveWETH += wethIn;
        reserveUSDC -= usdcOut;
    }

    function swapUSDCForWETH(uint256 usdcIn, uint256 minWETHOut) external {
        require(reserveWETH > 0 && reserveUSDC > 0, "Insufficient liquidity");
        require(usdcIn > 0, "Zero input");

        uint256 usdcInAfterFee = (usdcIn * (BPS_DENOMINATOR - FEE_BPS)) / BPS_DENOMINATOR;

        uint256 wethOut = (reserveWETH * usdcInAfterFee) / (reserveUSDC + usdcInAfterFee);

        require(wethOut > 0, "Zero output");
        require(wethOut >= minWETHOut, "Insufficient output");

        usdc.safeTransferFrom(msg.sender, address(this), usdcIn);
        weth.safeTransfer(msg.sender, wethOut);

        reserveUSDC += usdcIn;
        reserveWETH -= wethOut;
    }

    function getSpotPrice() external view returns (uint256) {
        require(reserveWETH > 0, "No WETH liquidity");
        require(reserveUSDC > 0, "No USDC liquidity");

        return (reserveUSDC * 1e18) / reserveWETH;
    }
}

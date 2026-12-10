// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {SimpleAMM} from "./SimpleAMM.sol";

contract SimpleTWAPOracle {
    SimpleAMM public immutable amm;

    uint256 public constant MIN_TWAP_PERIOD = 10 minutes;
    uint256 public constant MAX_TWAP_AGE = 1 hours;

    uint256 public observationCumulativePrice;
    uint256 public observationTimestamp;

    uint256 public lastCompletedTwap;
    uint256 public lastTwapTimestamp;

    constructor(address _amm) {
        require(_amm != address(0), "Zero AMM address");

        amm = SimpleAMM(_amm);

        // Require the AMM to have initialized liquidity.
        amm.getSpotPrice();

        observationCumulativePrice = amm.currentCumulativePrice();
        observationTimestamp = block.timestamp;
    }

    function update() external {
        uint256 elapsed = block.timestamp - observationTimestamp;

        require(elapsed >= MIN_TWAP_PERIOD, "Observation too recent");

        uint256 currentCumulative = amm.currentCumulativePrice();

        // Calculate and cache the completed TWAP.
        lastCompletedTwap = (currentCumulative - observationCumulativePrice) / elapsed;
        lastTwapTimestamp = block.timestamp;

        // Start the next observation window.
        observationCumulativePrice = currentCumulative;
        observationTimestamp = block.timestamp;
    }

    function consult() external view returns (uint256 twapPrice) {
        require(lastTwapTimestamp != 0, "TWAP not initialized");

        require(block.timestamp - lastTwapTimestamp <= MAX_TWAP_AGE, "TWAP is stale");

        return lastCompletedTwap;
    }
}

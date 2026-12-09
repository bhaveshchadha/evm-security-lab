// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {SimpleAMM} from "./SimpleAMM.sol";

contract SimpleTWAPOracle {
    SimpleAMM public immutable amm;

    uint256 public constant MIN_TWAP_PERIOD = 10 minutes;

    uint256 public observationCumulativePrice;
    uint256 public observationTimestamp;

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

        observationCumulativePrice = amm.currentCumulativePrice();
        observationTimestamp = block.timestamp;
    }

    function consult() external view returns (uint256 twapPrice) {
        uint256 elapsed = block.timestamp - observationTimestamp;

        require(elapsed >= MIN_TWAP_PERIOD, "Insufficient observation period");

        uint256 currentCumulative = amm.currentCumulativePrice();

        twapPrice = (currentCumulative - observationCumulativePrice) / elapsed;
    }
}

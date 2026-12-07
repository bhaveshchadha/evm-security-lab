// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

contract RoundingTest is Test {
    function test_FloorRoundsDown() public pure {
        uint256 result = Math.mulDiv(10, 1, 3, Math.Rounding.Floor);

        assertEq(result, 3);
    }

    function test_CeilRoundsUp() public pure {
        uint256 result = Math.mulDiv(10, 1, 3, Math.Rounding.Ceil);

        assertEq(result, 4);
    }

    function test_ExactDivisionHasSameResult() public pure {
        uint256 floorResult = Math.mulDiv(12, 1, 3, Math.Rounding.Floor);

        uint256 ceilResult = Math.mulDiv(12, 1, 3, Math.Rounding.Ceil);

        assertEq(floorResult, 4);
        assertEq(ceilResult, 4);
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

contract ArithmeticComparison {
    function ordinaryMulDiv(
        uint256 a,
        uint256 b,
        uint256 denominator
    ) external pure returns (uint256) {
        return (a * b) / denominator;
    }

    function fullPrecisionMulDiv(
        uint256 a,
        uint256 b,
        uint256 denominator
    ) external pure returns (uint256) {
        return Math.mulDiv(a, b, denominator);
    }
}

contract MulDivTest is Test {
    ArithmeticComparison comparison;

    function setUp() public {
        comparison = new ArithmeticComparison();
    }

    function test_MulDivSucceedsWhenIntermediateProductOverflows() public {
        uint256 a = 2 ** 200;
        uint256 b = 2 ** 100;
        uint256 denominator = 2 ** 100;

        // Ordinary multiplication overflows uint256.
        vm.expectRevert(abi.encodeWithSignature("Panic(uint256)", 0x11));

        comparison.ordinaryMulDiv(a, b, denominator);

        // Full-precision multiplication succeeds.
        uint256 result = comparison.fullPrecisionMulDiv(a, b, denominator);

        assertEq(result, a);
    }
}

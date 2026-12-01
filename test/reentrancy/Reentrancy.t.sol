// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {VulnerableVault} from "../../src/reentrancy/VulnerableVault.sol";
import {Attacker} from "../../src/reentrancy/Attacker.sol";

contract ReentrancyTest is Test {
    VulnerableVault public vault;
    Attacker public attacker;

    address public depositor;

    function setUp() public {
        vault = new VulnerableVault();

        attacker = new Attacker(payable(address(vault)));

        depositor = makeAddr("depositor");

        // Fund the legitimate depositor.
        vm.deal(depositor, 10 ether);

        // Legitimate depositor deposits 10 ETH.
        vm.prank(depositor);
        vault.deposit{value: 10 ether}();

        // Fund the test contract to initiate the attack.
        vm.deal(address(this), 1 ether);
    }

    function test_ReentrancyDrainsVault() public {
        attacker.attack{value: 1 ether}();

        // The vault has been completely drained.
        assertEq(address(vault).balance, 0);

        // Attacker receives 11 ETH.
        assertEq(address(attacker).balance, 11 ether);

        // Attacker's recorded balance is eventually reset.
        assertEq(vault.balances(address(attacker)), 0);

        // Depositor's accounting still claims 10 ETH.
        assertEq(vault.balances(depositor), 10 ether);

        // But the depositor's claim is no longer backed by ETH.
        assertEq(address(vault).balance, 0);

        // Attacker's net profit is 10 ETH.
        assertEq(address(attacker).balance - 1 ether, 10 ether);
    }
}

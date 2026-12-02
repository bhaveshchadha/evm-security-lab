// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {VulnerableVault} from "../../src/reentrancy/VulnerableVault.sol";
import {Attacker} from "../../src/reentrancy/Attacker.sol";
import {SecureVault} from "../../src/reentrancy/SecureVault.sol";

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

    function test_SecureVaultPreventsReentrancy() public {
        SecureVault secureVault = new SecureVault();

        Attacker secureAttacker = new Attacker(payable(address(secureVault)));

        // Fund the depositor again for this independent test.
        vm.deal(depositor, 10 ether);

        // Legitimate depositor deposits 10 ETH.
        vm.prank(depositor);
        secureVault.deposit{value: 10 ether}();

        // Expect the outer vault call to revert.
        vm.expectRevert(
            abi.encodeWithSignature("Error(string)", "Transfer failed")
        );

        secureAttacker.attack{value: 1 ether}();

        // The attack transaction was completely rolled back.
        assertEq(address(secureVault).balance, 10 ether);

        // Depositor's accounting remains intact.
        assertEq(secureVault.balances(depositor), 10 ether);

        // Attacker received nothing.
        assertEq(address(secureAttacker).balance, 0);
    }

    function test_SecureVaultAllowsNormalWithdrawal() public {
        SecureVault secureVault = new SecureVault();

        address user = makeAddr("normalUser");
        vm.deal(user, 5 ether);

        vm.prank(user);
        secureVault.deposit{value: 5 ether}();

        vm.prank(user);
        secureVault.withdraw();

        assertEq(address(secureVault).balance, 0);
        assertEq(secureVault.balances(user), 0);
        assertEq(user.balance, 5 ether);
    }

    function test_SecureVaultPreservesBalanceWhenTransferFails() public {
        SecureVault secureVault = new SecureVault();
        RejectingReceiver receiver = new RejectingReceiver(secureVault);

        vm.deal(address(this), 1 ether);

        receiver.deposit{value: 1 ether}();

        vm.expectRevert(
            abi.encodeWithSignature("Error(string)", "Transfer failed")
        );

        receiver.withdraw();

        assertEq(address(secureVault).balance, 1 ether);
        assertEq(secureVault.balances(address(receiver)), 1 ether);
    }

    function testFuzz_SecureVaultDepositWithdraw(uint256 amount) public {
        amount = bound(amount, 1 wei, 100 ether);

        SecureVault secureVault = new SecureVault();

        address user = makeAddr("fuzzUser");
        vm.deal(user, amount);

        vm.prank(user);
        secureVault.deposit{value: amount}();

        assertEq(address(secureVault).balance, amount);
        assertEq(secureVault.balances(user), amount);

        vm.prank(user);
        secureVault.withdraw();

        assertEq(address(secureVault).balance, 0);
        assertEq(secureVault.balances(user), 0);
        assertEq(user.balance, amount);
    }
}

contract RejectingReceiver {
    SecureVault public immutable vault;

    constructor(SecureVault vaultAddress) {
        vault = vaultAddress;
    }

    function deposit() external payable {
        vault.deposit{value: msg.value}();
    }

    function withdraw() external {
        vault.withdraw();
    }

    receive() external payable {
        revert("Rejecting ETH");
    }
}

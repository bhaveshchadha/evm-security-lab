# Reentrancy Lab — Test Report

## 1. Environment

- Framework: Foundry
- Solidity compiler: 0.8.35
- Solidity pragma: ^0.8.25
- Test file: test/reentrancy/Reentrancy.t.sol
- Invariant file: test/reentrancy/InvariantReentrancy.t.sol

## 2. Deterministic tests

| Test | Purpose | Result |
|---|---|---|
| test_ReentrancyDrainsVault | Demonstrate vulnerable vault drain | PASS |
| test_SecureVaultPreventsReentrancy | Verify CEI mitigation | PASS |
| test_SecureVaultAllowsNormalWithdrawal | Verify normal withdrawal | PASS |
| test_SecureVaultPreservesBalanceWhenTransferFails | Verify rollback preserves accounting | PASS |

## 3. Fuzz testing

Test:
testFuzz_SecureVaultDepositWithdraw

Property:
A user depositing and withdrawing the same amount should recover
the full deposit, with the vault and recorded user balance returning
to zero.

Input range:
1 wei to 100 ETH.

Results:
- Default fuzz runs: 256
- Extended fuzz runs: 1,000
- All runs passed.

## 4. Invariant testing

### Single-user invariant

Property:
- Vault ETH balance equals the handler's ghost balance.
- Vault recorded user balance equals the handler's ghost balance.

Results:
- 256 invariant runs.
- 128,000 handler calls.
- 0 reverts.

### Multi-user invariant

Simulated users:
- Alice
- Bob
- Charlie

Properties:
- Vault ETH balance equals aggregate ghost liabilities.
- Each user's recorded balance equals their individual ghost balance.

Results:
- 256 invariant runs.
- 128,000 handler calls.
- 0 reverts.

## 5. Mutation testing

A deliberate accounting defect was introduced:

balances[msg.sender] += msg.value / 2;

The multi-user invariant detected the mismatch between the vault's
recorded balance and the independent ghost balance.

Foundry reduced the failing sequence from five calls to one.

The correct implementation was restored, and both invariants
passed again.

## 6. Complete test-suite result

Command:

forge test -vv

Results:
- 5 tests in Reentrancy.t.sol passed.
- 2 invariant tests passed.
- 7 test functions passed overall.
- 0 failures.
- 0 skipped tests.

Each invariant executed 256 sequences.

## 7. Conclusion

The lab demonstrates:
- Reentrancy exploit reproduction.
- Checks-Effects-Interactions mitigation.
- Regression testing.
- Failed-transfer rollback testing.
- Fuzz testing.
- Single-user and multi-user invariant testing.
- Mutation testing to validate invariant effectiveness.

These results establish the tested properties under the stated
test assumptions. They do not constitute a complete security audit.

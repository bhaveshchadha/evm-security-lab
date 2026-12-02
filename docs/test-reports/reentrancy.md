# Reentrancy Lab — Test Report

## 1. Environment

- Framework: Foundry
- Solidity compiler: 0.8.35
- Solidity pragma: ^0.8.25
- Test file: `test/reentrancy/Reentrancy.t.sol`
- Invariant file: `test/reentrancy/InvariantReentrancy.t.sol`

## 2. Deterministic tests

| Test | Purpose | Result |
|---|---|---|
| `test_ReentrancyDrainsVault` | Demonstrate vulnerable vault drain | PASS |
| `test_SecureVaultPreventsReentrancy` | Verify CEI mitigation | PASS |
| `test_SecureVaultAllowsNormalWithdrawal` | Verify normal withdrawal | PASS |
| `test_SecureVaultPreservesBalanceWhenTransferFails` | Verify rollback preserves accounting | PASS |

## 3. Fuzz testing

Test:

`testFuzz_SecureVaultDepositWithdraw`

Property:

A user depositing and withdrawing the same amount should recover the full deposit, with the vault and recorded user balance returning to zero.

Input range:

1 wei to 100 ETH.

Results:
- Default fuzz runs: 256
- Extended fuzz runs: 1,000
- All runs passed.

## 4. Invariant testing

### Single-user invariant

Properties:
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
- Vault ETH balance is greater than or equal to aggregate ghost liabilities.
- Each user's recorded balance equals their individual ghost balance.

The solvency condition uses `>=` rather than equality because the vault can receive unsolicited ETH that does not create additional user liabilities.

### Forced ETH testing

A `ForceEther` helper uses `SELFDESTRUCT` to transfer ETH directly to the vault without invoking its receive or fallback function.

The multi-user handler includes a `forceSurplus` action that generates these transfers.

The test verifies that:
- Forced ETH increases the vault's actual balance.
- Forced ETH does not increase user liabilities.
- The vault remains solvent despite holding surplus ETH.
- Individual user accounting remains consistent.

Results:
- 256 invariant runs.
- 128,000 handler calls.
- 0 reverts.
- The handler exercised deposits, withdrawals, and forced-surplus transfers.

Note: The compiler emits a deprecation warning for `SELFDESTRUCT`. The helper is test-only and demonstrates its post-Cancun ETH-transfer behaviour.

## 5. Mutation testing

Two deliberate accounting defects were introduced to evaluate whether the invariants could detect incorrect behaviour.

### Mutation 1 — Incorrect deposit accounting

Defect:

`balances[msg.sender] += msg.value / 2;`

The multi-user invariant detected the mismatch between the vault's recorded balance and the independent ghost balance.

Foundry reduced the failing sequence from five calls to one.

The correct implementation was restored, and the invariants passed again.

### Mutation 2 — Withdrawal overpayment

Defect:

`uint256 amount = balances[msg.sender] + 1 wei;`

The withdrawal transferred one wei more than the user's recorded claim.

The multi-user solvency invariant detected that:

`actual vault balance < total user liabilities`

The resulting insolvency was exactly one wei.

Foundry reduced the failing sequence from six calls to three, consisting of two deposits and one withdrawal.

The correct implementation was restored, and the complete test suite passed again.

## 6. Complete test-suite result

Command:

`forge test -vv`

Results:
- 5 tests in `Reentrancy.t.sol` passed.
- 2 invariant tests passed.
- 7 test functions passed overall.
- 0 failures.
- 0 skipped tests.

Each invariant executed:
- 256 runs.
- 128,000 handler calls.

## 7. Conclusion

The lab demonstrates:
- Reentrancy exploit reproduction.
- Checks-Effects-Interactions mitigation.
- Regression testing.
- Failed-transfer rollback testing.
- Fuzz testing.
- Single-user and multi-user invariant testing.
- Forced ETH and surplus accounting.
- Solvency verification.
- Mutation testing to validate invariant effectiveness.

The mutation experiments demonstrate that the invariants detect both incorrect deposit accounting and a one-wei withdrawal overpayment that makes the vault insolvent.

These results establish the tested properties under the stated test assumptions. They do not constitute a complete security audit.

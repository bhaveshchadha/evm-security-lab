# Arithmetic and Precision Test Report

## 1. Summary

This report records the testing performed for the arithmetic and precision security lab.

The lab examines integer arithmetic, rounding behaviour, multiplication overflow, share accounting, and donation-based inflation attacks.

Testing includes:

- Deterministic unit tests.
- Fuzz testing.
- Stateful invariant testing.
- Mutation testing.
- Full project regression testing.

### Full regression result

The recorded full project regression completed with:

| Metric | Result |
|---|---:|
| Test suites | 11 |
| Tests passed | 29 |
| Tests failed | 0 |
| Tests skipped | 0 |

The arithmetic invariant suite contained four properties, each executed with 256 runs and 128,000 handler calls.

## 2. Test Environment

| Component | Configuration |
|---|---|
| Framework | Foundry |
| Solidity compiler | 0.8.35 |
| Solidity pragma | ^0.8.25 |
| Arithmetic library | OpenZeppelin Contracts |
| Library version | 5.4.0 |
| Library commit | c64a1edb67b6e3f4a15cca8909c9482ad33a02b0 |
| Test environment | Local Foundry execution |

## 3. Deterministic Test Results

### 3.1 Donation and inflation attack

File: `ShareVaultInflation.t.sol`

| Test | Result |
|---|---|
| `test_DonationAttackStealsVictimDeposit` | PASS |
| `test_VirtualOffsetsPreventZeroShareAttack` | PASS |

The vulnerable vault test demonstrates that an attacker can manipulate the share price through a direct donation and cause a victim's deposit to mint zero shares.

The protected vault test demonstrates the effect of virtual offsets and verifies that the victim receives shares in the tested scenario.

The protected implementation also rejects deposits that calculate to zero shares.

### 3.2 Multiplication overflow

File: `MulDiv.t.sol`

| Test | Result |
|---|---|
| `test_MulDivSucceedsWhenIntermediateProductOverflows` | PASS |

This test verifies that OpenZeppelin's `Math.mulDiv` can calculate a quotient when the intermediate multiplication would overflow a normal uint256 operation, provided the final result is representable.

### 3.3 Rounding behaviour

File: `Rounding.t.sol`

| Test | Result |
|---|---|
| `test_CeilRoundsUp` | PASS |
| `test_ExactDivisionHasSameResult` | PASS |
| `test_FloorRoundsDown` | PASS |

File: `RoundingEconomics.t.sol`

| Test | Result |
|---|---|
| `test_RedeemRoundsAssetsDown` | PASS |
| `test_WithdrawRoundsSharesUp` | PASS |

These tests verify the basic rounding rules and their economic application.

### 3.4 Vault operations

File: `ShareVaultOperations.t.sol`

| Test | Result |
|---|---|
| `test_MintChargesExactRequiredAssets` | PASS |
| `test_MintRoundsRequiredAssetsUp` | PASS |
| `test_WithdrawBurnsRequiredShares` | PASS |
| `test_WithdrawCannotExceedUserShares` | PASS |
| `test_WithdrawRoundsSharesUp` | PASS |

## 4. Fuzz Testing Results

### 4.1 Donation and inflation handling

File: `ShareVaultPrecisionFuzz.t.sol`

| Test | Runs | Result |
|---|---:|---|
| `testFuzz_VirtualOffsetsHandleDonation` | 256 | PASS |

This test explores combinations of donation amounts and victim deposits.

It verifies the expected share calculation and checks that deposits producing zero shares revert without consuming the victim's ETH.

### 4.2 Operation rounding

File: `ShareVaultOperationsFuzz.t.sol`

| Test | Runs | Result |
|---|---:|---|
| `testFuzz_DepositRoundsSharesDown` | 256 | PASS |
| `testFuzz_MintRoundsAssetsUp` | 256 | PASS |
| `testFuzz_RedeemRoundsAssetsDown` | 256 | PASS |
| `testFuzz_WithdrawRoundsSharesUp` | 256 | PASS |

These tests check the four conversion operations across fuzzed input combinations.

## 5. Stateful Invariant Testing

File: `InvariantShareVault.t.sol`

The `ShareVaultHandler` performs five operations:

- Deposit.
- Direct ETH donation.
- Mint.
- Withdraw.
- Redeem.

It uses three actors and tracks their share balances and aggregate asset flows through ghost variables.

### Invariant results

| Invariant | Runs | Calls | Reverts | Result |
|---|---:|---:|---:|---|
| `invariant_ActorSharesMatchGhostAccounting` | 256 | 128,000 | 0 | PASS |
| `invariant_AssetsAreConserved` | 256 | 128,000 | 0 | PASS |
| `invariant_GhostTotalEqualsSumOfActorShares` | 256 | 128,000 | 0 | PASS |
| `invariant_TotalSharesMatchGhostTotal` | 256 | 128,000 | 0 | PASS |

### Properties verified

1. Contract total shares equal the independently tracked ghost total.
2. Each actor's contract share balance equals the handler's ghost balance.
3. The sum of actor ghost balances equals the aggregate ghost share total.
4. ETH entering the vault equals ETH remaining in the vault plus ETH paid out.

Each invariant completed 128,000 handler calls.

Across all four invariant properties, this represents 512,000 invariant calls.

### Handler limitations

The handler uses the same conversion formulas as the vault to determine whether certain operations are valid before executing them.

Ghost accounting independently tracks the resulting share balances and asset flows, but this is not a fully independent economic pricing oracle.

The invariant results should be interpreted within that scope.

## 6. Mutation Testing

Mutation testing deliberately introduces defects to verify that tests detect incorrect behaviour.

Two mutations were performed against `SecureShareVault.sol`.

### Mutation 1: Deposit rounding

Original behaviour:

    Math.Rounding.Floor

Mutation:

    Math.Rounding.Ceil

Targeted test:

    testFuzz_DepositRoundsSharesDown

Result: FAIL, as expected.

Foundry reported the following assertion mismatch:

    4264337593543949996 != 4264337593543949995

The mutated implementation issued one additional share compared with the expected floor-rounded result.

After restoring the original implementation, the targeted test passed with 256 fuzz runs.

### Mutation 2: Withdrawal rounding

Original behaviour:

    Math.Rounding.Ceil

Mutation:

    Math.Rounding.Floor

Targeted test:

    testFuzz_WithdrawRoundsSharesUp

Result: FAIL, as expected.

Foundry reported:

    11730 != 11731

The mutated implementation burned one fewer share than required.

After restoring the original implementation, the targeted test passed with 256 fuzz runs.

### Mutation testing conclusion

Both deliberate rounding defects were detected by their corresponding fuzz tests.

The original production implementation was restored after each experiment, and both targeted tests passed again.

## 7. Full Project Regression

The full regression command was:

    forge test -vv

Recorded result:

    Ran 11 test suites:
    29 tests passed
    0 failed
    0 skipped

The regression included both the arithmetic lab and previously completed reentrancy tests.

The four arithmetic invariants passed, as did the existing reentrancy invariants.

## 8. Known Limitations and Untested Areas

The test results do not establish that the vault is production-ready or free of all vulnerabilities.

The following areas remain outside the scope of the recorded tests:

- Full ERC-4626 compliance.
- Exhaustive testing of uint256 boundary conditions.
- Every possible interaction between donations and extreme share supplies.
- Independent economic oracle verification for all handler operations.
- Fee accounting.
- Pausing and emergency mechanisms.
- Access control and administrative behaviour.
- Integration with external protocols and tokens.

The current implementation uses ETH directly and is intended as an educational model.

## 9. Final Assessment

The arithmetic and precision lab demonstrates that the implemented tests detect the specific arithmetic and economic vulnerabilities covered by the test suite.

The vulnerable donation/inflation scenario was reproduced.

The protected implementation passed the recorded deterministic, fuzz, and invariant tests.

Both incorrect rounding mutations were detected and the original implementation was restored.

The full project regression completed successfully with 29 passing tests and no failures.

These results provide evidence for the tested properties, but they should not be interpreted as a formal proof of security or production readiness.

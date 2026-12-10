# Oracle Manipulation Lab — Test Report

## 1. Environment

- Framework: Foundry
- Solidity compiler: 0.8.35
- Solidity pragma: ^0.8.25
- AMM: `src/oracle-manipulation/SimpleAMM.sol`
- Oracle: `src/oracle-manipulation/SimpleTWAPOracle.sol`
- Vulnerable lending: `src/oracle-manipulation/VulnerableLending.sol`
- Secure lending: `src/oracle-manipulation/SecureLending.sol`
- Oracle tests: `test/oracle-manipulation/SimpleTWAPOracle.t.sol`
- Lending tests: `test/oracle-manipulation/SecureLending.t.sol`
- Lending invariant tests:
  `test/oracle-manipulation/InvariantSecureLending.t.sol`

## 2. Oracle deterministic and fuzz tests

Test file:

`test/oracle-manipulation/SimpleTWAPOracle.t.sol`

| Test | Purpose |
|---|---|
| `test_ConsultRevertsBeforeFirstCompletedObservation` | Reject consultation before a completed TWAP exists |
| `test_ConsultReturnsTimeWeightedAveragePrice` | Verify a price average across two different price durations |
| `testFuzz_TWAPMatchesWeightedAverage` | Fuzz the duration of the first price interval and verify the weighted average |
| `test_UpdateRevertsBeforeMinimumObservationPeriod` | Reject an update before the minimum observation period |
| `test_AnyoneCanUpdateWithoutInterruptingConsultations` | Verify permissionless updates and continued access to the cached TWAP |
| `test_ConsultRevertsWhenCachedTwapIsStale` | Reject a cached TWAP after its maximum permitted age |
| `test_CachedTwapIsAvailableAtMaximumAgeBoundary` | Accept consultation exactly at the maximum-age boundary |

Results at the verified checkpoint:

- 7 tests passed.
- 0 failures.
- 0 skipped.
- TWAP fuzz test: 256 runs.

The deterministic weighted-average test holds the initial price for
five minutes, changes the AMM spot price, and holds the new price for
another five minutes. It compares the oracle result with an independently
calculated duration-weighted average.

The fuzz test varies the first interval from one second to one second
less than the full ten-minute observation period. The second interval
fills the remainder of the ten-minute window.

## 3. Secure lending tests

Test file:

`test/oracle-manipulation/SecureLending.t.sol`

| Test | Purpose |
|---|---|
| `test_SpotPriceManipulationDoesNotAllowOverborrowing` | Demonstrate that a manipulated AMM spot price does not raise the lending limit |
| `test_PermissionlessUpdateDoesNotBlockBorrowing` | Verify borrowing remains possible after a valid permissionless update |
| `test_PermissionlessUpdateDoesNotBlockCollateralWithdrawal` | Verify a debt-free user can withdraw after an update |
| `test_StaleTwapBlocksBorrowingAndCollateralWithdrawal` | Verify stale prices block valuation-dependent operations |
| `test_RepaymentRemainsAvailableWhenTwapIsStale` | Verify repayment remains possible with a stale TWAP |
| `test_CollateralDepositRemainsAvailableWhenTwapIsStale` | Verify collateral deposits remain possible with a stale TWAP |
| `testFuzz_BorrowCannotExceedCollateralBasedLimit` | Fuzz borrowing amounts around the 70% LTV limit |
| `testFuzz_WithdrawalCannotUndercollateralizePosition` | Fuzz withdrawals against the 85% collateralisation threshold |

Results at the verified checkpoint:

- 8 tests passed.
- 0 failures.
- 0 skipped.
- Borrowing fuzz test: 256 runs.
- Withdrawal fuzz test: 256 runs.

The stale-TWAP test establishes a position while the price is fresh,
advances time beyond `MAX_TWAP_AGE`, and verifies that both borrowing
and collateral withdrawal revert. It also checks that the user's debt,
collateral accounting, and token balances remain unchanged.

Separate tests verify that deposits and repayments remain available
without a fresh oracle consultation.

## 4. Lending invariant testing

Test file:

`test/oracle-manipulation/InvariantSecureLending.t.sol`

The handler simulates Alice, Bob, and Charlie and generates deposits,
borrowing, repayments, and collateral withdrawals.

It maintains per-user ghost collateral and debt, aggregate ghost totals,
and cumulative borrowed and repaid amounts.

The five invariants are:

| Invariant | Property |
|---|---|
| `invariant_CollateralAccountingMatchesGhostAccounting` | Per-user collateral and debt match ghost accounting |
| `invariant_TotalCollateralIsFullyBacked` | Lending contract WETH balance equals aggregate ghost collateral |
| `invariant_TotalDebtMatchesAggregateGhostDebt` | Aggregate recorded debt equals aggregate ghost debt |
| `invariant_LendingUsdcBalanceMatchesBorrowingAndRepayment` | Lending USDC balance matches initial liquidity, borrowing, and repayment |
| `invariant_AllPositionsRemainAboveLiquidationThreshold` | Each actor's debt remains within the 85% threshold of collateral value |

Results at the verified checkpoint:

- 5 invariants passed.
- 256 runs per invariant.
- 128,000 handler calls per invariant.
- 0 reverts.
- 0 discards.

An extended campaign was also run:

- 512 runs per invariant.
- 256,000 handler calls per invariant.
- All five invariants passed.
- 0 reverts.
- 0 discards.

### Invariant assumptions

The handler keeps the oracle price and freshness stable. It does not
advance time or manipulate AMM reserves during generated operations.

Consequently, these invariants exercise lending accounting and
collateralisation at a stable price. Oracle timing and stale-price
behavior are tested separately by the oracle and lending test suites.

The handler uses bounded inputs and catches expected lending-operation
reverts. Ghost state is updated only after successful operations.

## 5. Mutation testing

Three deliberate mutations were introduced independently. Each mutation
was tested and then restored before subsequent testing.

### Mutation 1 — Remove the 70% borrowing limit

Defect:

The check enforcing:

`debt[msg.sender] + amount <= maxBorrow`

was removed from `SecureLending.borrow()`.

Detection:

- The borrowing fuzz test failed because an above-limit borrow succeeded.
- The spot-price manipulation test failed because the expected borrow
  rejection did not occur.
- `invariant_AllPositionsRemainAboveLiquidationThreshold` failed after
  a generated borrow operation.

The accounting invariants not directly concerned with the borrowing
limit continued to pass, as expected.

The original contract was restored. The secure lending suite passed
8/8 tests and the invariant suite passed 5/5 invariants afterward.

### Mutation 2 — Remove the 85% withdrawal protection

Defect:

The check enforcing:

`debt[msg.sender] <= maxDebtAfterWithdrawal`

was removed from `SecureLending.withdrawCollateral()`.

Detection:

- `testFuzz_WithdrawalCannotUndercollateralizePosition` failed because
  a withdrawal that should have reverted succeeded.
- `invariant_AllPositionsRemainAboveLiquidationThreshold` failed after
  a generated sequence of deposits, borrowing, and withdrawals.

The accounting invariants continued to pass because the mutation did
not directly alter the accounting updates or token transfers.

The original contract was restored. The secure lending suite passed
8/8 tests and the invariant suite passed 5/5 invariants afterward.

### Mutation 3 — Remove the stale-TWAP freshness check

Defect:

The check enforcing:

`block.timestamp - lastTwapTimestamp <= MAX_TWAP_AGE`

was removed from `SimpleTWAPOracle.consult()`.

Detection:

`test_StaleTwapBlocksBorrowingAndCollateralWithdrawal` failed with:

`next call did not revert as expected`

The lending operation proceeded using the old cached TWAP instead of
being blocked by the stale-price check.

The original oracle was restored. The oracle suite passed 7/7 tests,
the secure lending suite passed 8/8 tests, and the invariant suite
passed 5/5 invariants afterward.

## 6. Full project regression checkpoint

Command:

`forge test -vv`

At the recorded full-regression checkpoint:

- 48 test functions passed.
- 0 failures.
- 0 skipped.
- 11 test suites ran.

The oracle/lending invariant campaign at that checkpoint included
five invariants, each with 256 runs and 128,000 handler calls.

The full regression was run before the three mutation experiments.
After each mutation, the affected contract was restored and its
relevant test suites were rerun.

## 7. Conclusion

The lab demonstrates:

- How AMM spot-price manipulation can affect collateral valuation.
- How a time-weighted average price can reduce sensitivity to brief
  spot-price movements.
- Why an oracle needs both observation-period and freshness checks.
- How permissionless updates can coexist with cached-price availability.
- How stale-price behavior affects lending availability.
- How fuzz tests exercise borrowing and withdrawal boundaries.
- How invariants check lending accounting and collateralisation.
- How mutation testing evaluates whether important protections are
  actually detected by the tests.

The mutation experiments detected removal of the borrowing limit,
withdrawal protection, and stale-price validation.

These results establish the tested properties under the stated
assumptions. They do not constitute a complete security audit or
demonstrate that the simplified oracle is suitable for production.

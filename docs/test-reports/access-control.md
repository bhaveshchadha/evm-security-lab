
# Access Control Lab — Test Report

## 1. Environment

- Framework: Foundry
- Solidity compiler: 0.8.35
- Solidity pragma: ^0.8.25

### Test files

- `test/access-control/AccessControl.t.sol`
- `test/access-control/OwnershipEscalation.t.sol`
- `test/access-control/AccessControlFuzz.t.sol`
- `test/access-control/OwnershipFuzz.t.sol`
- `test/access-control/InvariantAccessControl.t.sol`
- `test/access-control/InvariantOwnership.t.sol`

### Contracts

Vulnerable contracts:

- `VulnerableTreasury.sol`
- `VulnerableOwnable.sol`

Secure contracts:

- `SecureTreasury.sol`
- `SecureOwnable.sol`

## 2. Deterministic treasury authorization tests

Test file:

`test/access-control/AccessControl.t.sol`

| Test | Purpose | Result |
|---|---|---|
| `test_UnauthorizedUserCanDrainVulnerableTreasury` | Demonstrate unauthorized withdrawal from vulnerable treasury | PASS |
| `test_UnauthorizedUserCannotWithdrawFromSecureTreasury` | Verify unauthorized withdrawal is rejected | PASS |
| `test_UserCanWithdrawOwnDepositFromSecureTreasury` | Verify legitimate withdrawal of user deposits | PASS |

### Observations

The vulnerable treasury allows Bob to withdraw ETH deposited by Alice
because it does not verify the caller's recorded deposit balance.

The secure treasury rejects Bob's unauthorized withdrawal and preserves
the treasury balance and Alice's recorded deposit.

A legitimate withdrawal by Alice succeeds, and her recorded balance
decreases accordingly.

Results:

- 3 deterministic tests passed.
- 0 failures.
- 0 skipped tests.

## 3. Deterministic ownership authorization tests

Test file:

`test/access-control/OwnershipEscalation.t.sol`

| Test | Purpose | Result |
|---|---|---|
| `test_UnauthorizedUserCanBecomeOwnerAndWithdraw` | Demonstrate ownership privilege escalation | PASS |
| `test_UnauthorizedUserCannotChangeSecureOwner` | Verify unauthorized ownership transfer is rejected | PASS |
| `test_OwnerCanTransferSecureOwnership` | Verify legitimate ownership transfer | PASS |
| `test_SecureOwnershipCannotBeTransferredToZeroAddress` | Verify zero-address rejection | PASS |
| `test_OnlyNewOwnerCanWithdrawAfterOwnershipTransfer` | Verify former owner loses privileges and new owner gains them | PASS |

### Observations

The vulnerable ownership contract allows Bob to assign himself as
owner because changeOwner() has no authorization check.

Bob can subsequently pass the owner check in withdraw() and remove
the treasury funds.

The secure implementation restricts ownership transfers to the
current owner.

The tests also verify that:

- Unauthorized ownership transfers revert.
- The legitimate owner can transfer ownership.
- The zero address cannot become owner.
- The former owner cannot withdraw after ownership transfer.
- The new owner can withdraw successfully.

Results:

- 5 deterministic tests passed.
- 0 failures.
- 0 skipped tests.

## 4. Treasury fuzz tests

Test file:

`test/access-control/AccessControlFuzz.t.sol`

| Test | Purpose | Default result |
|---|---|---|
| `testFuzz_UserCanWithdrawValidAmount` | Verify valid withdrawals and accounting | PASS |
| `testFuzz_UnauthorizedUserCannotWithdraw` | Verify unauthorized withdrawal attempts fail | PASS |
| `testFuzz_FailedTransferPreservesAccounting` | Verify failed ETH transfers preserve accounting | PASS |

Each test passed the default 256-run campaign.

An additional campaign was run with:

`forge test --match-path 'test/access-control/AccessControlFuzz.t.sol' --fuzz-runs 1000 -vv`

Results:

- 3 fuzz tests passed.
- 1,000 runs per test.
- 3,000 total fuzz executions.
- 0 failures.

## 5. Ownership fuzz tests

Test file:

`test/access-control/OwnershipFuzz.t.sol`

| Test | Purpose | Default result |
|---|---|---|
| `testFuzz_OwnerCanTransferOwnership` | Verify authorized ownership transfers | PASS |
| `testFuzz_UnauthorizedCallerCannotTransferOwnership` | Verify arbitrary non-owners cannot transfer ownership | PASS |
| `testFuzz_UnauthorizedCallerCannotWithdraw` | Verify arbitrary non-owners cannot withdraw | PASS |

Each test passed the default 256-run campaign.

An additional campaign was run with:

`forge test --match-path 'test/access-control/OwnershipFuzz.t.sol' --fuzz-runs 1000 -vv`

Results:

- 3 fuzz tests passed.
- 1,000 runs per test.
- 3,000 total fuzz executions.
- 0 failures.

## 6. Treasury invariant tests

Test file:

`test/access-control/InvariantAccessControl.t.sol`

Handler:

`AccessControlHandler`

The handler simulates Alice, Bob, and Charlie and maintains
independent ghost accounting.

| Invariant | Property | Result |
|---|---|---|
| `invariant_TreasuryRemainsSolvent` | Treasury ETH covers recorded user liabilities | PASS |
| `invariant_UserAccountingRemainsConsistent` | Actual user balances match ghost balances | PASS |
| `invariant_AggregateGhostAccountingIsConsistent` | Aggregate ghost accounting matches individual balances | PASS |

Each invariant completed:

- 256 runs.
- 128,000 handler calls.
- 0 handler reverts.
- 0 discards.

Results:

- 3 invariants passed.
- 0 failures.

## 7. Ownership invariant tests

Test file:

`test/access-control/InvariantOwnership.t.sol`

Handler:

`OwnershipHandler`

The handler simulates ownership transfers, unauthorized transfer
attempts, and attempts to transfer ownership to the zero address.

It maintains an independent ghostOwner value.

| Invariant | Property | Result |
|---|---|---|
| `invariant_OwnerMatchesGhostOwner` | Actual owner matches independent ghost ownership | PASS |
| `invariant_OwnerIsNeverZero` | Ownership never becomes the zero address | PASS |

Each invariant completed:

- 256 runs.
- 128,000 handler calls.
- 0 handler reverts.
- 0 discards.

Results:

- 2 invariants passed.
- 0 failures.

## 8. Mutation testing

Three deliberate mutation experiments were performed.

### Mutation 1 — Remove ownership authorization

Change:

Remove the check:

`require(msg.sender == owner, "Not owner");`

Expected security defect:

Any address can call changeOwner() and take ownership.

Detection:

`testFuzz_UnauthorizedCallerCannotTransferOwnership`

Observed result:

- The fuzz test failed immediately.
- Foundry generated an unauthorized caller and a proposed new owner.
- The ownership transfer unexpectedly succeeded.
- The test detected the mutation through its failed assertion.

### Mutation 2 — Remove zero-address validation

Change:

Remove the check:

`require(newOwner != address(0), "Invalid new owner");`

Expected security defect:

The owner can transfer ownership to the zero address.

Detection:

- `test_SecureOwnershipCannotBeTransferredToZeroAddress`
- `invariant_OwnerIsNeverZero`
- `invariant_OwnerMatchesGhostOwner`

Observed result:

- The deterministic test failed because the transfer did not revert.
- Both ownership invariants failed.
- Foundry reduced the invariant failure to a single
  `attemptZeroAddressTransfer()` action.

### Mutation 3 — Remove treasury entitlement and accounting protections

Change:

Temporarily remove both the user entitlement validation and
the accounting decrement from SecureTreasury.withdraw().

Expected security defect:

Any caller can withdraw treasury ETH without having a recorded
deposit entitlement, and user accounting is not reduced.

Detection:

Treasury fuzz tests:

- `testFuzz_UnauthorizedUserCannotWithdraw`
- `testFuzz_UserCanWithdrawValidAmount`

Treasury invariants:

- `invariant_AggregateGhostAccountingIsConsistent`
- `invariant_TreasuryRemainsSolvent`
- `invariant_UserAccountingRemainsConsistent`

Observed result:

- The unauthorized withdrawal fuzz test failed because the
  withdrawal unexpectedly succeeded.
- The valid withdrawal fuzz test detected incorrect accounting.
- All three treasury invariants failed.
- Foundry produced a shortened sequence involving deposits
  followed by an excessive withdrawal attempt.
- The failed-transfer fuzz test still passed because its recipient
  rejected ETH and the transfer-failure check remained present.

Important limitation:

This was a combined mutation. It demonstrates that the tests
detect the resulting broken implementation, but does not
independently establish the detection effectiveness of each
removed protection.

### Mutation restoration

All three mutations were temporary.

The original secure implementations were restored.

The production contract diff was checked and produced no changes
relative to Git.

The full project regression suite passed after restoration.

## 9. Complete access-control test-suite result

Command:

`forge test --match-path 'test/access-control/*.t.sol' -vv`

Results:

- 8 deterministic tests passed.
- 6 fuzz test functions passed.
- 5 invariant test functions passed.
- 19 test functions passed overall.
- 0 failures.
- 0 skipped tests.

The six fuzz tests also completed separate 1,000-run campaigns,
for 6,000 total executions across those extended campaigns.

The five invariants each completed 256 runs and 128,000 calls.

## 10. Full project regression test

Command:

`forge test -vv`

Final recorded results:

| Test category | Passed |
|---|---:|
| Access-control deterministic tests | 8 |
| Access-control fuzz tests | 6 |
| Access-control invariants | 5 |
| Reentrancy tests, including fuzz | 5 |
| Reentrancy invariants | 2 |
| **Total** | **26** |

Overall:

- 26 test functions passed.
- 0 failures.
- 0 skipped tests.
- 5 invariant campaigns completed 256 runs and 128,000 calls each.

The reentrancy invariant campaigns belong to the reentrancy lab.
The access-control campaigns are separately documented above.

## 11. Limitations

- Fuzz testing explores generated inputs but cannot cover every
  possible input or execution path.
- Invariant testing is bounded by configured run counts and handler
  depth.
- Mutation testing covers selected defects rather than every
  possible mutation.
- The combined treasury mutation does not independently establish
  detection of each removed protection.
- Owner key compromise and malicious owner behaviour are outside
  the scope of this lab.
- The tests do not cover every possible authorization flaw or
  external-call interaction.

## 12. Conclusion

The lab demonstrates two access-control vulnerabilities:

1. Unauthorized withdrawal of another user's treasury deposits.
2. Ownership privilege escalation through an unrestricted
   ownership transfer.

The secure implementations enforce user-level withdrawal accounting
and owner-level authorization.

The completed test suite includes deterministic tests, fuzz tests,
invariant tests, and mutation experiments.

The final full project regression passed all 26 test functions,
with no failures or skipped tests.

These results establish the tested properties under the stated
assumptions. They do not constitute a complete security audit.

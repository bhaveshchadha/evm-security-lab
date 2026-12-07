
# Access Control Lab — Test Report

## 1. Environment

- Framework: Foundry
- Solidity compiler: 0.8.35
- Solidity pragma: ^0.8.25
- Treasury test file: `test/access-control/AccessControl.t.sol`
- Ownership test file: `test/access-control/OwnershipEscalation.t.sol`
- Vulnerable contracts:
  - `VulnerableTreasury.sol`
  - `VulnerableOwnable.sol`
- Secure contracts:
  - `SecureTreasury.sol`
  - `SecureOwnable.sol`

## 2. Treasury authorization tests

Test file:

`test/access-control/AccessControl.t.sol`

| Test | Purpose | Result |
|---|---|---|
| `test_UnauthorizedUserCanDrainVulnerableTreasury` | Demonstrate unauthorized withdrawal from vulnerable treasury | PASS |
| `test_UnauthorizedUserCannotWithdrawFromSecureTreasury` | Verify unauthorized withdrawal is rejected | PASS |
| `test_UserCanWithdrawOwnDepositFromSecureTreasury` | Verify legitimate withdrawal of user deposits | PASS |

### Observations

The vulnerable treasury allows Bob to withdraw ETH deposited by Alice because it does not verify the caller's recorded deposit balance.

The secure treasury rejects Bob's unauthorized withdrawal and preserves the treasury balance and Alice's recorded deposit.

A legitimate withdrawal by Alice succeeds, and her recorded balance decreases accordingly.

Results:
- 3 deterministic tests passed.
- 0 failures.
- 0 skipped tests.

## 3. Ownership authorization tests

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

The vulnerable ownership contract allows Bob to assign himself as owner because `changeOwner()` has no authorization check.

Bob can subsequently pass the owner check in `withdraw()` and remove the treasury funds.

The secure implementation restricts ownership transfers to the current owner.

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

## 4. Complete access-control test-suite result

Command:

`forge test --match-path 'test/access-control/*.t.sol' -vv`

Results:
- 3 treasury tests passed.
- 5 ownership tests passed.
- 8 tests passed overall.
- 0 failures.
- 0 skipped tests.

## 5. Full project regression test

Command:

`forge test -vv`

Results:
- 3 treasury tests passed.
- 5 ownership tests passed.
- 5 reentrancy tests passed.
- 2 invariant tests passed.
- 15 test functions passed overall.
- 0 failures.
- 0 skipped tests.

The existing reentrancy fuzz test executed 256 runs.

Each of the two reentrancy invariant tests executed:
- 256 invariant runs.
- 128,000 handler calls.
- 0 handler reverts.

These fuzz and invariant results belong to the reentrancy lab. They do not represent fuzz or invariant testing of the access-control contracts.

## 6. Testing limitations

- Access-control tests are deterministic.
- Only two simulated users, Alice and Bob, are used.
- Dedicated fuzz testing has not been implemented.
- Dedicated invariant testing has not been implemented.
- Mutation testing has not been performed.
- Owner key compromise and malicious owner behaviour are outside the scope of this lab.
- The tests do not cover every possible authorization flaw or external-call interaction.

## 7. Conclusion

The lab demonstrates two access-control vulnerabilities:

1. Unauthorized withdrawal of another user's treasury deposits.
2. Ownership privilege escalation through an unrestricted ownership transfer.

The secure implementations enforce user-level withdrawal accounting and owner-level authorization.

The eight deterministic access-control tests verify the demonstrated exploits and their corresponding mitigations.

The complete project regression suite also passes, confirming that the access-control changes have not broken the existing reentrancy tests.

These results establish the tested properties under the stated assumptions. They do not constitute a complete security audit.

# Reentrancy: Echidna Property-Based Testing

## Objective

Use Echidna to test whether a vault preserves solvency and user accounting
under generated sequences of deposits, withdrawals, and adversarial
reentrant calls.

The exercise compares the existing `VulnerableVault` and `SecureVault`
implementations.

## Assets

- ETH deposited by vault users.
- User withdrawal claims recorded in the vault's `balances` mapping.

## Trust boundaries

A vault withdrawal transfers control to the recipient through an external
ETH call. The recipient may be a contract whose `receive()` function
executes arbitrary code, including calling the vault again.

## Vulnerability

`VulnerableVault.withdraw()` performs the external call before clearing
the caller's recorded balance:

1. Read `balances[msg.sender]`.
2. Check that the amount is nonzero.
3. Transfer ETH to the caller.
4. Check that the transfer succeeded.
5. Set the caller's recorded balance to zero.

During step 3, the recipient can re-enter `withdraw()`. The original
recorded balance has not yet been cleared, so the nested call can withdraw
again.

This can allow an attacker to drain ETH belonging to other users.

## Impact

The vault can become insolvent: its actual ETH balance can fall below
the sum of the outstanding user withdrawal claims.

The vault's internal mapping can still be consistent with the test
harness's expected per-user accounting. Therefore, checking accounting
alone is insufficient; solvency must also be checked.

## Security properties

The Echidna harnesses test these properties:

1. **Solvency**

   The vault's ETH balance must be greater than or equal to the total
   outstanding liabilities tracked independently by the harness.

2. **User accounting**

   Each actor's recorded vault balance must match the harness's
   independently maintained ghost balance.

3. **No attacker over-withdrawal**

   In the reentrancy-specific secure harness, the attacker's cumulative
   ETH received must not exceed its cumulative deposits.

4. **Re-entry rejection**

   After an attack attempt, the secure vault must reject the nested
   withdrawal.

## Mitigation

`SecureVault.withdraw()` follows Checks-Effects-Interactions (CEI):

1. Read the caller's balance.
2. Check that the amount is nonzero.
3. Set the caller's recorded balance to zero.
4. Transfer ETH to the caller.
5. Revert if the transfer fails.

The state update occurs before external control is handed to the recipient.
A reentrant call therefore observes a zero balance and cannot withdraw
the same claim again.

## Scope and limitations

- These harnesses exercise the supplied vault implementations; they do
  not prove the absence of every possible vulnerability.
- The actor contracts model distinct users and a malicious recipient.
- Ghost accounting is maintained by the harness and is separate from
  the vault's own balance mapping.
- The reentrancy-specific secure harness catches the failed nested
  withdrawal so that the original legitimate withdrawal can complete.
- Echidna explores generated transaction sequences within the configured
  campaign limits. Passing campaigns are evidence for the tested
  properties and configurations, not a formal proof of correctness.

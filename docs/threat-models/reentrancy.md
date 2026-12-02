# Reentrancy Lab — Threat Model

## 1. Objective

Demonstrate how an external call before state updates can enable
reentrancy and drain a vault.

## 2. Assets

- ETH deposited by users.
- User withdrawal claims recorded in the vault.

## 3. Trust boundaries

The vault interacts with external addresses when transferring ETH
during withdrawals.

The recipient controls its fallback or receive behaviour.

## 4. Vulnerability

The vulnerable implementation transfers ETH before clearing the
caller's recorded balance.

A malicious recipient can recursively call withdraw() while the
original balance remains available.

## 5. Mitigation

The secure implementation follows Checks-Effects-Interactions:

1. Checks: validate the withdrawal amount.
2. Effects: clear the user's recorded balance.
3. Interactions: transfer ETH to the recipient.

## 6. Testing assumptions

The invariant tests use controlled handlers and three simulated users.

They verify accounting for interactions generated through those handlers.
The multi-user handler also models unsolicited ETH delivered through a
SELFDESTRUCT-based helper. This checks that surplus ETH does not invalidate
solvency or get mistaken for user liabilities.

The tests do not cover every possible mechanism for unsolicited ETH,
arbitrary users, or every possible cross-function interaction.

## 7. Security properties

- The vulnerable vault can be drained through reentrancy.
- The secure vault prevents the demonstrated recursive withdrawal.
- Legitimate withdrawals remain functional.
- Failed transfers preserve user accounting.
- Aggregate and individual accounting remain consistent
  across generated handler sequences.

## 8. Limitations

- The tests focus on single-function reentrancy through withdraw().
- Cross-function reentrancy has not been assessed.
- The invariant handlers simulate three users, not arbitrary users.
- The forced-ETH test covers one SELFDESTRUCT-based transfer path, not every possible mechanism for unsolicited ETH.
- Passing tests do not establish the absence of all vulnerabilities.

# Access Control Lab — Threat Model

## 1. Objective

Demonstrate how missing authorization checks can allow unauthorized
users to withdraw treasury funds or escalate their privileges by
changing contract ownership.

The lab compares vulnerable implementations with secure
implementations that enforce authorization and user-level accounting.

## 2. Assets

- ETH deposited by users into the treasury.
- User deposit balances recorded in the treasury.
- ETH held by the owner-controlled treasury.
- The ownership privilege that controls access to privileged operations.

## 3. Roles and trust boundaries

### Users

Users can deposit ETH into the treasury and should only be able to
withdraw their own recorded deposits.

### Owner

The owner of the ownership-controlled contract is authorized to
transfer ownership and withdraw treasury funds.

### External callers

Any address can interact with externally accessible functions.
The contracts must not assume that callers are authorized merely
because they invoke a function.

### External recipients

Withdrawal operations transfer ETH through an external call.
The recipient controls its receive or fallback behaviour.

## 4. Vulnerabilities

### 4.1 Unauthorized treasury withdrawal

The vulnerable treasury checks that the requested amount is positive
and that the contract holds sufficient ETH.

However, it does not verify that the caller has deposited enough ETH.

An arbitrary caller can therefore withdraw funds belonging to other
users.

The vulnerable implementation also does not reduce the recorded
deposit balance after withdrawal.

### 4.2 Ownership privilege escalation

The vulnerable ownership contract checks the caller's ownership
before allowing withdrawals.

However, its changeOwner() function does not restrict who can call it.

An attacker can assign ownership to themselves and subsequently
pass the owner check in withdraw().

## 5. Mitigations

### 5.1 Secure treasury

The secure treasury:

1. Checks that the requested amount is positive.
2. Reads the caller's recorded deposit balance.
3. Verifies that the caller has sufficient funds.
4. Reduces the caller's recorded balance before transferring ETH.
5. Reverts if the transfer fails.

### 5.2 Secure ownership

The secure ownership contract:

1. Requires the current owner to authorize ownership transfers.
2. Rejects the zero address as a new owner.
3. Restricts withdrawals to the current owner.
4. Allows the new owner to exercise privileges after a valid transfer.

## 6. Testing assumptions

The tests use two simulated users:

- Alice: the original depositor or contract owner.
- Bob: the unauthorized caller and attacker.

The tests use Foundry's prank cheatcode to simulate calls from
different addresses.

The treasury tests demonstrate unauthorized withdrawals and
legitimate user withdrawals.

The ownership tests demonstrate unauthorized ownership changes,
legitimate ownership transfers, zero-address rejection, and the
loss of privileges by a former owner.

These are deterministic tests. This lab does not currently include
dedicated fuzz testing, invariant testing, or mutation testing.

## 7. Security properties

- An unauthorized user can drain the vulnerable treasury.
- An unauthorized user cannot withdraw another user's deposits
  from the secure treasury.
- A user can withdraw their own recorded deposit.
- An arbitrary caller can exploit the vulnerable ownership contract
  by changing its owner.
- Only the current owner can transfer ownership in the secure contract.
- Ownership cannot be transferred to the zero address.
- A former owner cannot withdraw after a valid ownership transfer.
- The new owner can exercise the authorized withdrawal privilege.

## 8. Limitations

- The tests use two simulated users rather than arbitrary users.
- Treasury testing focuses on withdrawal authorization and
  recorded deposit accounting.
- Ownership testing focuses on ownership transfer authorization
  and owner-only withdrawals.
- Fuzz testing and invariant testing have not been implemented
  for this lab.
- Mutation testing has not been performed.
- Owner key compromise and malicious owner behaviour are outside
  the scope of this lab.
- The tests do not assess every possible authorization flaw or
  external-call interaction.
- Passing tests do not establish the absence of all vulnerabilities.

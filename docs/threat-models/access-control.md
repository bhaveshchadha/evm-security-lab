
# Access Control Lab — Threat Model

## 1. Objective

Demonstrate how missing authorization checks can allow unauthorized
users to withdraw treasury funds or escalate their privileges by
changing contract ownership.

The lab compares vulnerable implementations with secure
implementations that enforce authorization and user-level accounting.

Testing includes deterministic tests, fuzz testing, invariant testing,
and mutation experiments to evaluate whether the test suite detects
deliberately introduced security defects.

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

## 6. Testing assumptions and methodology

### Deterministic testing

The deterministic tests use simulated users:

- Alice: the original depositor or contract owner.
- Bob: the unauthorized caller and attacker.

Foundry's prank cheatcode simulates calls from different addresses.

The treasury tests demonstrate unauthorized withdrawals and
legitimate user withdrawals.

The ownership tests demonstrate unauthorized ownership changes,
legitimate ownership transfers, zero-address rejection, and the
loss of privileges by a former owner.

### Fuzz testing

Fuzz tests generate varying inputs to exercise the secure contracts.

Treasury fuzz tests cover:

- Valid user withdrawals.
- Unauthorized withdrawal attempts.
- Failed ETH transfers and preservation of accounting.

Ownership fuzz tests cover:

- Authorized ownership transfers.
- Unauthorized ownership transfer attempts.
- Unauthorized withdrawal attempts.

The ownership fuzz tests use generated addresses rather than relying
only on Alice and Bob.

Each of the six access-control fuzz tests passed a dedicated
1,000-run campaign.

### Invariant testing

Invariant tests use handler contracts to execute sequences of actions.

The treasury handler simulates three actors:

- Alice
- Bob
- Charlie

It maintains independent ghost accounting to compare expected
user balances with the actual treasury state.

Treasury invariants verify:

- Treasury ETH remains sufficient to cover recorded user liabilities.
- Each user's recorded balance matches independent ghost accounting.
- Aggregate ghost accounting equals the sum of individual balances.

The ownership handler simulates ownership transfers and invalid
transfer attempts. It maintains an independent ghostOwner value.

Ownership invariants verify:

- Actual ownership matches the independent ghost owner.
- Ownership never becomes the zero address.

Each of the five access-control invariants completed 256 runs and
128,000 handler calls in the recorded campaigns.

### Mutation testing

Deliberate code mutations were introduced temporarily to evaluate
whether the tests detected specific security defects.

The experiments included:

1. Removing the owner authorization check from changeOwner().
   The ownership fuzz test detected the unauthorized transfer.

2. Removing zero-address validation from changeOwner().
   The deterministic zero-address test and both ownership invariants
   detected the defect.

3. Removing both the treasury entitlement validation and the
   accounting decrement.
   Treasury fuzz tests and all three treasury invariants detected
   the resulting defects.

The third experiment combined two changes. It does not establish
the independent detection effectiveness of each protection.

All mutations were temporary. The original secure implementations
were restored and the full regression suite passed afterward.

## 7. Security properties

- An unauthorized user can drain the vulnerable treasury.
- An unauthorized user cannot withdraw another user's deposits
  from the secure treasury.
- A user can withdraw their own recorded deposit.
- Failed ETH transfers preserve the user's recorded accounting.
- Treasury ETH remains sufficient to cover recorded user liabilities.
- Each user's actual recorded balance matches independent ghost
  accounting.
- Aggregate ghost accounting matches the sum of individual balances.
- An arbitrary caller can exploit the vulnerable ownership contract
  by changing its owner.
- Only the current owner can transfer ownership in the secure contract.
- Ownership cannot be transferred to the zero address.
- A former owner cannot withdraw after a valid ownership transfer.
- The new owner can exercise the authorized withdrawal privilege.
- Actual ownership matches the independent ghost ownership model.

## 8. Limitations

- Deterministic tests use Alice and Bob; invariant handlers use three
  simulated actors.
- Fuzz testing explores generated inputs but does not cover every
  possible address, transaction sequence, or contract state.
- Invariant testing is bounded by the configured run count and
  handler depth.
- The combined treasury mutation does not independently establish
  detection of each removed protection.
- Mutation testing covers selected defects rather than every
  possible mutation.
- Owner key compromise and malicious owner behaviour are outside
  the scope of this lab.
- The tests do not assess every possible authorization flaw or
  external-call interaction.
- Passing tests do not establish the absence of all vulnerabilities.

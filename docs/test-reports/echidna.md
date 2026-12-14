# Echidna Property-Based Testing Report

## Objective

Use Echidna to test whether the vault preserves solvency and user accounting
under generated sequences of deposits, withdrawals, and adversarial
reentrant calls.

The campaigns cover:

1. A secure vault under ordinary user operations.
2. A vulnerable vault under adversarial reentrancy.
3. A secure vault under adversarial reentrancy.

## Test environment

| Component | Version / Configuration |
|---|---|
| Echidna | 2.4.0 |
| Solidity compiler | 0.8.39 |
| Foundry | 1.7.1 |
| Solidity pragma | `^0.8.25` |
| Test mode | Property |
| Sequence length | 30 |

Echidna automatically invokes Slither during compilation in this setup.

## Harness design

### Secure ordinary vault

File: `test/echidna/SecureVaultHarness.sol`

The harness deploys a `SecureVault` and two independent actors.

The actors perform deposits and withdrawals through the harness. Ghost
accounting tracks the expected balances and aggregate deposits independently
of the vault's public accounting.

Properties:

| Property | Purpose |
|---|---|
| `echidna_vault_is_solvent` | The vault must hold at least the total amount owed to users. |
| `echidna_user_accounting_matches_ghost` | Each user's vault balance must match the harness's ghost accounting. |

### Vulnerable vault

File: `test/echidna/VulnerableVaultHarness.sol`

The harness deploys a `VulnerableVault`, a victim actor, and a reentrant
attacker actor.

The attacker can deposit and initiate an attack. Its `receive()` function
reenters the vault's withdrawal function while the vault still records the
attacker's original balance.

Ghost accounting tracks the expected victim and attacker balances.

Properties:

| Property | Purpose |
|---|---|
| `echidna_vault_is_solvent` | The vault must hold enough ETH to cover recorded user liabilities. |
| `echidna_victim_accounting_matches_ghost` | The victim's recorded balance must match the expected balance. |
| `echidna_attacker_accounting_matches_ghost` | The attacker's recorded balance must match the expected balance. |

### Secure vault under reentrancy

File: `test/echidna/SecureVaultReentrancyHarness.sol`

This harness separately tests the secure vault with a malicious recipient.

The attacker attempts to reenter during the ETH transfer. The secure vault
uses Checks-Effects-Interactions, setting the attacker's balance to zero
before making the external call.

The malicious recipient catches the failed nested withdrawal so that the
outer withdrawal can complete. The harness tracks whether the reentry was
attempted and blocked.

Properties:

| Property | Purpose |
|---|---|
| `echidna_vault_is_solvent` | The vault must remain solvent. |
| `echidna_victim_accounting_matches_ghost` | Victim accounting must remain correct. |
| `echidna_attacker_accounting_matches_ghost` | Attacker accounting must remain correct. |
| `echidna_attacker_cannot_overwithdraw` | The attacker must not receive more ETH than deposited. |
| `echidna_reentry_is_blocked_after_attack` | The nested withdrawal attempt must be blocked. |

## Campaign configuration and results

### 1. Secure ordinary vault

Command configuration:

| Parameter | Value |
|---|---:|
| Test limit | 5,000 |
| Sequence length | 30 |
| Seed | `3486466890466819620` |

Results:

| Property | Result |
|---|---|
| `echidna_user_accounting_matches_ghost` | Passing |
| `echidna_vault_is_solvent` | Passing |

Campaign metrics:

| Metric | Result |
|---|---:|
| Total calls | 5,040 |
| Unique instructions | 1,775 |
| Code hashes | 3 |
| Corpus sequences | 6 |

### 2. Secure vault under reentrancy

Command configuration:

| Parameter | Value |
|---|---:|
| Test limit | 20,000 |
| Sequence length | 30 |
| Seed | `6105951243869971043` |

Results:

| Property | Result |
|---|---|
| `echidna_attacker_cannot_overwithdraw` | Passing |
| `echidna_victim_accounting_matches_ghost` | Passing |
| `echidna_reentry_is_blocked_after_attack` | Passing |
| `echidna_vault_is_solvent` | Passing |
| `echidna_attacker_accounting_matches_ghost` | Passing |

Campaign metrics:

| Metric | Result |
|---|---:|
| Total calls | 20,040 |
| Unique instructions | 2,654 |
| Code hashes | 4 |
| Corpus sequences | 9 |

### 3. Vulnerable vault

Command configuration:

| Parameter | Value |
|---|---:|
| Test limit | 20,000 |
| Sequence length | 30 |
| Seed | `8091952940399001675` |

Results:

| Property | Result |
|---|---|
| `echidna_victim_accounting_matches_ghost` | Passing |
| `echidna_vault_is_solvent` | Failed |
| `echidna_attacker_accounting_matches_ghost` | Passing |

The minimized counterexample was:

```text
VulnerableVaultHarness.depositAttacker() Value: 0x1
VulnerableVaultHarness.depositVictim() Value: 0x1
VulnerableVaultHarness.attack()
```

This sequence demonstrates that the attacker can withdraw more ETH than
their own deposit by reentering before the vulnerable vault updates its
accounting.

The solvency property detects the resulting deficit: the vault's ETH balance
is lower than the liabilities recorded in its user balances.

The two accounting properties still pass because the vault's recorded
balances can remain consistent with the harness's ghost accounting even
while the vault no longer holds enough ETH to satisfy those balances.

Campaign metrics:

| Metric | Result |
|---|---:|
| Total calls | 20,040 |
| Unique instructions | 2,811 |
| Code hashes | 4 |
| Corpus sequences | 12 |

The vulnerable campaign exits with code `1` because Echidna found the
expected property violation. This is an expected result, not a CI failure.

## Automated campaign runner

File: `scripts/run_echidna_campaigns.py`

The Python runner executes all three campaigns using fixed seeds.

It checks:

- The expected process exit code for each campaign.
- The exact expected property names.
- Whether each property is passing or failed.

The vulnerable campaign is considered successful for the runner when it
reproduces the expected solvency failure and the other two properties pass.

If the campaign results differ from expectations, the runner exits with
a non-zero status.

Fixed seeds make the campaigns reproducible. They do not prove that all
possible execution sequences have been explored.

## CI integration

The GitHub Actions security workflow runs the following checks:

1. Foundry formatting check.
2. Solidity compilation.
3. Foundry tests.
4. Slither static analysis.
5. Slither finding policy enforcement.
6. Echidna property campaigns.

Echidna is installed from its official v2.4.0 Linux release.

The Python runner is used instead of treating every non-zero Echidna exit
as a CI failure, because the vulnerable campaign is deliberately expected
to find a property violation.

## Limitations

- Fixed seeds make the campaigns reproducible but limit exploration to
  particular deterministic runs.
- A passing campaign does not prove the absence of vulnerabilities.
- The test limits and sequence lengths constrain the amount of exploration.
- Ghost accounting is useful for checking expected state against contract
  state, but its correctness depends on the harness implementation.
- The secure reentrancy harness catches the nested withdrawal failure so
  that the outer withdrawal can complete; it tests the intended CEI behavior
  rather than every possible malicious recipient behavior.
- These campaigns use a simplified vault model and do not represent a
  complete production protocol.

## Conclusion

The ordinary secure-vault campaign passed both accounting and solvency
properties.

The secure reentrancy campaign passed all five properties, including the
checks that the attacker cannot over-withdraw and that nested reentrancy
is blocked.

The vulnerable campaign reproduced a solvency violation through a
minimized reentrancy sequence.

Together, the campaigns demonstrate how Echidna can explore sequences
of state-changing operations and detect violations of properties that
may not be exposed by individual deterministic tests.
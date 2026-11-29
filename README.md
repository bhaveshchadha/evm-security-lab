# EVM Security Lab

A practical smart contract security engineering repository focused on identifying, reproducing, testing, and remediating vulnerabilities in Ethereum smart contracts.

## Objectives

- Reproduce common smart contract vulnerabilities using Foundry.
- Develop executable exploit and regression tests.
- Implement and evaluate secure contract designs.
- Apply fuzz testing and invariant testing.
- Document attack conditions, impact, root causes, and remediation.
- Build reproducible security testing workflows.

## Security Labs

| Area | Topics | Status |
|---|---|---|
| Reentrancy | External calls, state consistency, reentrant withdrawals | Planned |
| Access Control | Authorization failures, privilege escalation | Planned |
| Oracle Security | Price manipulation, stale data | Planned |
| Lending Security | Collateral accounting, liquidation, solvency | Planned |

## Repository Structure

- `src/` — Vulnerable and secure Solidity implementations.
- `test/` — Exploit, regression, fuzz, and invariant tests.
- `docs/` — Threat models, methodology, and test reports.
- `findings/` — Structured vulnerability findings.
- `lib/` — Solidity testing dependencies.

## Requirements

- Foundry
- Git

## Run the Tests

```bash
forge build
forge test -vvv
```

Run a specific test:

```bash
forge test --match-path test/reentrancy/*
```

## Testing Philosophy

A passing test is meaningful only when its assertions represent the intended security property.

Each substantial lab aims to include:

1. Vulnerable implementation.
2. Reproducible exploit test.
3. Secure implementation.
4. Regression tests.
5. Fuzz or invariant testing where appropriate.
6. Technical documentation explaining root cause, impact, and remediation.

## Disclaimer

Educational security research only. The contracts and exploits in this repository are intended for controlled local testing.
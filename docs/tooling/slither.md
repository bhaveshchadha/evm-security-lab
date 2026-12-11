# Slither Static Analysis

## 1. Purpose

Slither is a static analysis framework for Solidity smart contracts.

It examines contract code without executing transactions and identifies potentially unsafe patterns, security issues, and code-quality concerns.

This repository uses Slither alongside Foundry tests. Static analysis complements exploit tests, fuzz testing, and invariant testing; it does not replace them.

## 2. Tested Environment

The current tooling branch was tested with:

| Component | Version |
|---|---|
| Solidity compiler | 0.8.39 |
| Slither | 0.11.6 |
| Foundry | 1.7.1 |
| Python | 3.12.3 |

The Solidity compiler is pinned in `foundry.toml`.

```toml
[profile.default]
src = "src"
out = "out"
libs = ["lib"]
solc_version = "0.8.39"
```

The Solidity source files use compatible compiler pragmas.


## 3. Installation

Slither was installed using `uv`, a Python package and tool manager.

Install `uv`:

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
source "$HOME/.local/bin/env"
```

Verify:

```bash
uv --version
```

Install Slither:

```bash
uv tool install slither-analyzer
```

Verify the installation:

```bash
slither --version
```

The installed version used for this workflow is Slither 0.11.6.


## 4. Running Static Analysis

Run Slither against the Foundry project:

```bash
slither . --disable-color
```

Slither integrates with Foundry and invokes commands to obtain the project configuration and compile the contracts.

The initial analysis of this branch examined three contracts and ran 102 detectors.

### Running individual detectors

Run only the Ethereum reentrancy detector:

```bash
slither . --detect reentrancy-eth --disable-color
```

Run only the low-level-call detector:

```bash
slither . --detect low-level-calls --disable-color
```

Targeted detector execution is useful when investigating a specific class of vulnerability.

## 5. Understanding Findings

Slither reports findings with an impact level and a confidence level.

### Impact

Impact estimates the potential consequence of the detected issue.

### Confidence

Confidence indicates how certain Slither is that the reported pattern exists.

These are independent dimensions. A High-impact, Medium-confidence finding does not mean there is a 50% probability of exploitation.

An auditor must investigate the code, execution conditions, exploitability, and actual protocol impact before determining final severity.

## 6. Findings in the Reentrancy Lab

The baseline analysis produced three findings.

| Detector | Contract | Impact | Confidence |
|---|---|---|---|
| `reentrancy-eth` | VulnerableVault | High | Medium |
| `low-level-calls` | SecureVault | Informational | High |
| `low-level-calls` | VulnerableVault | Informational | High |

### reentrancy-eth

Slither identified `VulnerableVault.withdraw()`.

The function makes an external call before clearing the user's recorded balance.

This creates a reentrancy opportunity because recipient code executes while the original balance is still available.

The finding is consistent with the exploit demonstrated in the Foundry reentrancy tests.

### low-level-calls

Slither identifies the use of `.call()` in both vault implementations.

This detector is informational. A low-level call is not automatically vulnerable.

`SecureVault` follows Checks-Effects-Interactions: it clears the user's balance before making the external call and checks whether the transfer succeeded.

The low-level-call finding therefore requires manual review rather than automatic classification as an exploitable vulnerability.

## 7. Control Flow Graphs

A Control Flow Graph (CFG) represents the possible execution flow of a function.

Generate CFG files:

```bash
slither . --print cfg --disable-color
```

Slither exports DOT files for the analyzed functions.

These files have hidden filenames in the repository root. List them with:

```bash
ls -la .*.dot
```

The CFG comparison between the two withdrawal functions demonstrates the difference in execution order:

- VulnerableVault: external call, then balance update.
- SecureVault: balance update, then external call.

The generated DOT files are temporary analysis artifacts and should not be committed.

Remove them after inspection:

```bash
rm -- .-*.dot
```

## 8. JSON Reports

Generate a machine-readable JSON report:

```bash
slither . --json /tmp/slither-baseline.json --disable-color
```

The report contains:

- Analysis success status.
- Detector findings.
- Detector identifiers.
- Impact and confidence.
- Descriptions.
- Source mappings and affected code locations.

Inspect the JSON:

```bash
python3 -m json.tool /tmp/slither-baseline.json
```

Check the report summary:

```bash
python3 -c 'import json; d=json.load(open("/tmp/slither-baseline.json")); print("Success:", d["success"]); print("Findings:", len(d["results"]["detectors"]))'
```

Slither prevents overwriting an existing report at the same path. Remove the old report or choose a different output path before generating a fresh report.

## 9. JSON Policy Checker

The repository includes:

`scripts/check_slither.py`

It reads a Slither JSON report and evaluates findings against a simple impact-based policy.

Run it with:

```bash
python3 scripts/check_slither.py /tmp/slither-baseline.json
```

### Current policy

| Impact | Policy |
|---|---|
| High | Fail |
| Medium | Fail |
| Low | Report, do not fail |
| Informational | Report, do not fail |

### Exit codes

| Exit code | Meaning |
|---|---|
| 0 | Report passes the policy |
| 1 | High or Medium impact finding detected |
| 2 | Report missing, malformed, or unsuccessful |

The checker does not execute Slither itself. Slither must generate the JSON report first.

### Baseline test results

The checker was tested against four scenarios:

| Scenario | Expected exit code | Result |
|---|---:|---|
| Clean report | 0 | Passed |
| Report containing High-impact finding | 1 | Passed |
| Missing report | 2 | Passed |
| Unsuccessful analysis | 2 | Passed |

The actual project baseline produces one policy violation because `VulnerableVault` intentionally contains a reentrancy vulnerability.

This is expected for a security training repository. It should not be interpreted as a failure of the checker.

## 10. Limitations

Static analysis has limitations.

- A detector finding is not automatically a confirmed vulnerability.
- Some findings require manual investigation to establish exploitability.
- Informational findings can identify legitimate patterns that still deserve review.
- Impact and confidence ratings do not replace an auditor's severity assessment.
- The current policy checker uses impact only. It does not implement confidence thresholds, finding suppressions, or an allowlist.
- The repository intentionally includes vulnerable contracts for educational testing. A whole-project scan can therefore report expected vulnerabilities.

Slither results must be interpreted alongside source review, exploit tests, fuzzing, and invariant testing.

## 11. Role in the Security Workflow

The intended workflow is:

1. Compile contracts with Foundry.
2. Run Slither static analysis.
3. Investigate reported findings.
4. Reproduce relevant vulnerabilities through tests.
5. Evaluate secure implementations and regression tests.
6. Generate machine-readable reports.
7. Apply the repository's policy checker.
8. Integrate the process into continuous integration.

Static analysis is one part of the security review process, not proof that a contract is secure.

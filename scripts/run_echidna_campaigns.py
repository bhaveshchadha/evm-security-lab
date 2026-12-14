#!/usr/bin/env python3

import re
import subprocess
import sys


CAMPAIGNS = [
    {
        "name": "Secure ordinary vault",
        "file": "test/echidna/SecureVaultHarness.sol",
        "contract": "SecureVaultHarness",
        "test_limit": "5000",
        "seed": "3486466890466819620",
        "expected_exit": 0,
        "expected_properties": {
            "echidna_user_accounting_matches_ghost": "passing",
            "echidna_vault_is_solvent": "passing",
        },
    },
    {
        "name": "Secure reentrancy vault",
        "file": "test/echidna/SecureVaultReentrancyHarness.sol",
        "contract": "SecureVaultReentrancyHarness",
        "test_limit": "20000",
        "seed": "6105951243869971043",
        "expected_exit": 0,
        "expected_properties": {
            "echidna_attacker_cannot_overwithdraw": "passing",
            "echidna_victim_accounting_matches_ghost": "passing",
            "echidna_reentry_is_blocked_after_attack": "passing",
            "echidna_vault_is_solvent": "passing",
            "echidna_attacker_accounting_matches_ghost": "passing",
        },
    },
    {
        "name": "Vulnerable vault (expected failure)",
        "file": "test/echidna/VulnerableVaultHarness.sol",
        "contract": "VulnerableVaultHarness",
        "test_limit": "20000",
        "seed": "8091952940399001675",
        "expected_exit": 1,
        "expected_properties": {
            "echidna_victim_accounting_matches_ghost": "passing",
            "echidna_vault_is_solvent": "failed",
            "echidna_attacker_accounting_matches_ghost": "passing",
        },
    },
]


PROPERTY_PATTERN = re.compile(
    r"^(echidna_[A-Za-z0-9_]+):\s+(passing|failed)!?",
    re.MULTILINE,
)


def run_campaign(campaign):
    print(f"\n{'=' * 70}")
    print(f"Campaign: {campaign['name']}")
    print(f"Seed: {campaign['seed']}")
    print(f"{'=' * 70}")

    command = [
        "echidna",
        campaign["file"],
        "--contract",
        campaign["contract"],
        "--test-mode",
        "property",
        "--test-limit",
        campaign["test_limit"],
        "--seq-len",
        "30",
        "--seed",
        campaign["seed"],
        "--format",
        "text",
    ]

    result = subprocess.run(
        command,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        check=False,
    )

    print(result.stdout)

    if result.returncode != campaign["expected_exit"]:
        print(
            f"ERROR: Expected exit code {campaign['expected_exit']}, "
            f"got {result.returncode}."
        )
        return False

    actual_properties = dict(PROPERTY_PATTERN.findall(result.stdout))
    expected_properties = campaign["expected_properties"]

    if actual_properties != expected_properties:
        print("ERROR: Property results do not match expectations.")
        print("Expected:", expected_properties)
        print("Actual:", actual_properties)
        return False

    print(f"PASS: {campaign['name']}")
    return True


def main():
    failures = 0

    for campaign in CAMPAIGNS:
        if not run_campaign(campaign):
            failures += 1

    print(f"\n{'=' * 70}")
    print("ECHIDNA CAMPAIGN SUMMARY")
    print(f"{'=' * 70}")
    print(f"Campaigns: {len(CAMPAIGNS)}")
    print(f"Passed: {len(CAMPAIGNS) - failures}")
    print(f"Failed: {failures}")

    if failures:
        print("RESULT: FAIL")
        return 1

    print("RESULT: PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())

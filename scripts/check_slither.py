
import argparse
import json
import sys

FAIL_IMPACTS = {"High", "Medium"}


def main():
    parser = argparse.ArgumentParser(
        description="Check Slither findings against the security policy."
    )
    parser.add_argument(
        "report_path",
        help="Path to the Slither JSON report",
    )
    args = parser.parse_args()

    # 1. Load the Slither JSON report.
    try:
        with open(args.report_path) as report_file:
            report = json.load(report_file)
    except (OSError, json.JSONDecodeError) as error:
        print(f"ERROR: Cannot read valid Slither report: {error}")
        return 2

    # 2. Check whether Slither analysis succeeded.
    if not isinstance(report, dict) or report.get("success") is not True:
        print("ERROR: Slither analysis was unsuccessful.")
        return 2

    # 3. Extract detector findings.
    results = report.get("results")
    if not isinstance(results, dict):
        print("ERROR: Invalid report structure: missing results.")
        return 2

    findings = results.get("detectors")
    if not isinstance(findings, list):
        print("ERROR: Invalid report structure: missing detectors.")
        return 2

    # 4. Evaluate each finding against our policy.
    failures = []

    for finding in findings:
        if not isinstance(finding, dict):
            print("ERROR: Invalid detector entry.")
            return 2

        detector = finding.get("check")
        impact = finding.get("impact")
        confidence = finding.get("confidence")

        if not all(
            isinstance(value, str)
            for value in (detector, impact, confidence)
        ):
            print("ERROR: Detector entry has missing or invalid fields.")
            return 2

        print(
            f"Detector: {detector} | "
            f"Impact: {impact} | "
            f"Confidence: {confidence}"
        )

        if impact in FAIL_IMPACTS:
            failures.append(finding)

    # 5. Print summary and return the appropriate exit code.
    print(f"\nTotal findings: {len(findings)}")
    print(f"Policy violations: {len(failures)}")

    if failures:
        print("RESULT: FAIL")
        return 1

    print("RESULT: PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())

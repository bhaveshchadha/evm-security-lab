
import argparse
import json
import sys

FAIL_IMPACTS = {"High", "Medium"}
ALLOWLIST_FIELDS = {"check", "impact", "source", "function", "reason"}


def load_json(path, description):
    try:
        with open(path, encoding="utf-8") as file:
            return json.load(file)
    except (OSError, json.JSONDecodeError) as error:
        print(f"ERROR: Cannot read valid {description}: {error}")
        return None


def load_allowlist(path):
    allowlist = load_json(path, "allowlist")
    if allowlist is None:
        return None

    if not isinstance(allowlist, dict):
        print("ERROR: Allowlist must be a JSON object.")
        return None

    entries = allowlist.get("acknowledged_findings")
    if not isinstance(entries, list):
        print("ERROR: Allowlist must contain an acknowledged_findings list.")
        return None

    validated = {}

    for entry in entries:
        if not isinstance(entry, dict):
            print("ERROR: Invalid allowlist entry.")
            return None

        if set(entry) != ALLOWLIST_FIELDS:
            print("ERROR: Allowlist entry has missing or unexpected fields.")
            return None

        if not all(
            isinstance(entry[field], str) and entry[field].strip()
            for field in ALLOWLIST_FIELDS
        ):
            print("ERROR: Allowlist fields must be non-empty strings.")
            return None

        identity = (
            entry["check"],
            entry["impact"],
            entry["source"],
            entry["function"],
        )

        if identity in validated:
            print(f"ERROR: Duplicate allowlist entry: {identity}")
            return None

        validated[identity] = entry["reason"]

    return validated


def finding_function_identities(finding):
    elements = finding.get("elements")

    if not isinstance(elements, list):
        return None

    identities = set()

    for element in elements:
        if not isinstance(element, dict):
            continue

        if element.get("type") != "function":
            continue

        source_mapping = element.get("source_mapping")
        if not isinstance(source_mapping, dict):
            continue

        source = source_mapping.get("filename_relative")
        function = element.get("name")

        if isinstance(source, str) and isinstance(function, str):
            identities.add(
                (
                    finding.get("check"),
                    finding.get("impact"),
                    source,
                    function,
                )
            )

    return identities


def main():
    parser = argparse.ArgumentParser(
        description="Check Slither findings against the security policy."
    )
    parser.add_argument("report_path", help="Path to the Slither JSON report")
    parser.add_argument(
        "--allowlist",
        required=True,
        help="Path to the acknowledged findings JSON file",
    )
    args = parser.parse_args()

    report = load_json(args.report_path, "Slither report")
    if report is None:
        return 2

    if not isinstance(report, dict) or report.get("success") is not True:
        print("ERROR: Slither analysis was unsuccessful.")
        return 2

    results = report.get("results")
    if not isinstance(results, dict):
        print("ERROR: Invalid report structure: missing results.")
        return 2

    findings = results.get("detectors")
    if not isinstance(findings, list):
        print("ERROR: Invalid report structure: missing detectors.")
        return 2

    allowlist = load_allowlist(args.allowlist)
    if allowlist is None:
        return 2

    matched_allowlist = set()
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

        if impact not in FAIL_IMPACTS:
            continue

        identities = finding_function_identities(finding)
        if identities is None:
            print("ERROR: High/Medium finding has invalid elements.")
            return 2

        acknowledged = (
            identities.intersection(allowlist)
            if len(identities) == 1
            else set()
        )

        if acknowledged:
            for identity in acknowledged:
                matched_allowlist.add(identity)
                print(
                    f"ACKNOWLEDGED: {identity} | "
                    f"Reason: {allowlist[identity]}"
                )
        else:
            failures.append(finding)
            print("UNACKNOWLEDGED: High/Medium finding.")

    stale_entries = set(allowlist) - matched_allowlist

    print(f"\nTotal findings: {len(findings)}")
    print(f"Policy violations: {len(failures)}")
    print(f"Acknowledged findings: {len(matched_allowlist)}")

    if stale_entries:
        print("ERROR: Stale allowlist entries were not found in this report:")
        for entry in sorted(stale_entries):
            print(f"  {entry}")

    if failures:
        print("RESULT: FAIL")
        return 1

    if stale_entries:
        return 2

    print("RESULT: PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
import json
import sys
import argparse

DENYLISTED_RESOURCE_TYPES = {"aws_nat_gateway", "aws_eks_cluster"}
EXPENSIVE_INSTANCE_PREFIXES = ("db.r", "db.m", "db.x", "m5.", "r5.", "c5.", "p3.", "p4.")


def load_plan(plan_path: str) -> dict:
    with open(file=plan_path, mode="r") as handle:
        return json.load(fp=handle)


def find_violations(plan: dict) -> list[str]:
    violations = []
    for change in plan.get("resource_changes", []):
        actions = change.get("change", {}).get("actions", [])
        # Deletes cannot add cost, so only create and update actions are checked.
        if "create" not in actions and "update" not in actions:
            continue

        resource_type = change.get("type", "")
        address = change.get("address", "")

        if resource_type in DENYLISTED_RESOURCE_TYPES:
            violations.append(f"{address}: resource type '{resource_type}' is denylisted (high fixed hourly cost)")

        after = change.get("change", {}).get("after") or {}
        instance_class = after.get("instance_class") or after.get("instance_type")
        if instance_class and instance_class.startswith(EXPENSIVE_INSTANCE_PREFIXES):
            violations.append(f"{address}: instance class/type '{instance_class}' is larger than the Free-Tier-sized micro/small range this project targets")

        if resource_type == "aws_db_instance" and after.get("multi_az") is True:
            violations.append(f"{address}: multi_az=true roughly doubles RDS cost -- confirm this is intentional")

    return violations


def main() -> int:
    parser = argparse.ArgumentParser(description="Fail CI if a Terraform plan introduces a costly resource")
    parser.add_argument("--plan-json", required=True, help="path to a `terraform show -json <planfile>` output")
    parser.add_argument("--override-label", default="", help="if set to 'cost-override', violations are reported but do not fail the check")
    args = parser.parse_args()

    plan = load_plan(plan_path=args.plan_json)
    violations = find_violations(plan=plan)

    if not violations:
        print("Cost guardrail: no high-cost resources detected.")
        return 0

    print("Cost guardrail: potential high-cost resources detected:")
    for v in violations:
        print(f"  - {v}")

    # The override is a PR label, so anyone who can label a PR can bypass this. Treat it as a signal,
    # not a control.
    if args.override_label == "cost-override":
        print("'cost-override' label present -- not failing the check, but please double check the AWS bill.")
        return 0

    print("\nAdd the 'cost-override' label to this PR if this is intentional, or adjust the plan.")
    return 1


if __name__ == "__main__":
    sys.exit(main())

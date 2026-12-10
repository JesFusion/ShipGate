#!/usr/bin/env python3
import json
import sys
import argparse


def build_issue_body(plan: dict) -> str:
    changed = [
        c for c in plan.get("resource_changes", [])
        if c.get("change", {}).get("actions", ["no-op"]) != ["no-op"]
    ]

    if not changed:
        return ""

    lines = [
        "## Terraform drift detected",
        "",
        "The nightly scheduled `07-drift-detection.yml` run found that live AWS infrastructure",
        "no longer matches what Terraform expects. This usually means someone (or something)",
        "changed a resource directly in the AWS Console instead of through a Terraform PR.",
        "",
        "### Drifted resources",
        "",
    ]

    for c in changed:
        actions = "/".join(c.get("change", {}).get("actions", []))
        lines.append(f"- `{c.get('address')}` ({c.get('type')}) -- action needed: **{actions}**")

    lines += [
        "",
        "### Next steps",
        "1. Run `terraform plan` locally against `infra/` to see the full diff.",
        "2. If the drift was intentional, update the `.tf` files to match reality and open a PR.",
        "3. If it was NOT intentional, run `terraform apply` (via `05-terraform-apply.yml`) to",
        "   restore the infrastructure back to its code-defined state.",
    ]

    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description="Render a GitHub Issue body from a terraform plan -json drift check")
    parser.add_argument("--plan-json", required=True)
    args = parser.parse_args()

    with open(file=args.plan_json, mode="r") as handle:
        plan = json.load(fp=handle)

    body = build_issue_body(plan=plan)
    # Exit 1 signals drift. The workflow runs this inside BODY=$(...) under bash -e, so the step fails
    # and the drift-issue step is skipped. Fix the caller before relying on that path.
    if body:
        print(body)
        return 1
    print("No drift detected.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

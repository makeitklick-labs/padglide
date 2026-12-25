#!/bin/bash
# Switches on what a public repository of Padglide should have. GitHub refuses all three for a private repository
# on the free plan, so run this once after the repository is public:
#
#   scripts/github-settings.sh <owner>/<repository>
#
# - a rule for the default branch: changes come through a pull request, no force push, no deletion
# - private vulnerability reporting, which SECURITY.md points to
# - secret scanning with push protection
#
# The rule does not ask for a green CI run: CI skips changes to texts only, and a required check that never
# reports would block those pull requests for good.
set -euo pipefail
REPO="${1:?usage: scripts/github-settings.sh <owner>/<repository>}"

echo "== rule for the default branch"
if gh api "repos/$REPO/rulesets" --jq '.[].name' | grep -qx "main"; then
    echo "exists already"
else
    gh api "repos/$REPO/rulesets" -X POST --input - --jq '"created, id \(.id)"' <<'JSON'
{
  "name": "main",
  "target": "branch",
  "enforcement": "active",
  "conditions": { "ref_name": { "include": ["~DEFAULT_BRANCH"], "exclude": [] } },
  "rules": [
    { "type": "deletion" },
    { "type": "non_fast_forward" },
    { "type": "pull_request", "parameters": {
        "required_approving_review_count": 0,
        "dismiss_stale_reviews_on_push": false,
        "require_code_owner_review": false,
        "require_last_push_approval": false,
        "required_review_thread_resolution": false } }
  ]
}
JSON
fi

echo "== private vulnerability reporting"
gh api "repos/$REPO/private-vulnerability-reporting" -X PUT && echo "on"

echo "== secret scanning with push protection"
gh api "repos/$REPO" -X PATCH --input - --jq '.security_and_analysis | "scanning \(.secret_scanning.status), push protection \(.secret_scanning_push_protection.status)"' <<'JSON'
{"security_and_analysis": {"secret_scanning": {"status": "enabled"}, "secret_scanning_push_protection": {"status": "enabled"}}}
JSON

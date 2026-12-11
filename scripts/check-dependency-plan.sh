#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# Fails if a Renovate update would automerge and its plan changes resources.
# The admin's approval of the head commit makes the check pass. Nobody can
# bypass the ruleset that requires it.
#
# Usage: check-dependency-plan.sh <pull-request-json> <reviews-json> <plan-json>
#
# <pull-request-json> is the response to GET /repos/{owner}/{repo}/pulls/{number}.
# <reviews-json> is every review from GET .../pulls/{number}/reviews, in one array.
# <plan-json> is the output of terraform show -json.

set -euo pipefail
set -x

# A literal, because github.repository_owner is the organization.
readonly admin=alunduil

readonly pull_request="$1"
readonly reviews="$2"
readonly plan="$3"

# Every query starts with `input` because jq succeeds on an empty file without
# it.

# A plan can list data sources to read, and reading changes nothing.
count_changes() {
  jq -n 'input | [.resource_changes[]
    | select(.mode != "data" and .change.actions != ["no-op"])]
    | length' "$plan"
}

# The body quotes upstream release notes, which could contain the Disabled
# text, so Enabled overrides it.
is_held() {
  jq -ne 'input | .body // ""
    | contains("**Automerge**: Disabled")
      and (contains("**Automerge**: Enabled") | not)' "$pull_request"
}

is_approved() {
  local head
  head=$(jq -nr 'input | .head.sha' "$pull_request")
  jq -ne --arg admin "$admin" --arg head "$head" 'input
    | map(select(.user.login == $admin and .commit_id == $head
        and .state != "COMMENTED"))
    | (last | .state) == "APPROVED"' "$reviews"
}

# set -e misses a command that fails inside [[ ]].
changes=$(count_changes)

if [[ "$changes" == 0 ]]; then
  exit 0
fi

if is_held || is_approved; then
  echo "::notice::This update changes resources; read the plan comment before merging."
  exit 0
fi

echo "::error::This update changes resources. Read the plan comment, then approve the pull request and re-run the failed jobs."
exit 1

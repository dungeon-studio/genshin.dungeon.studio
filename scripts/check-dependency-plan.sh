#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# Fail a Renovate update that would automerge a plan that changes resources.
# An update Renovate holds passes, because only the admin can merge it. So
# does one whose head commit the admin has approved. Nobody can bypass the
# ruleset that requires this check, so it needs that way through.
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

# Each query reads with jq's `input`, which fails on an empty file, where a
# bare filter succeeds silently.

# Terraform plans a read for a data source it can't read until apply, and a
# read changes nothing.
count_changes() {
  jq -n 'input | [.resource_changes[]
    | select(.mode != "data" and .change.actions != ["no-op"])]
    | length' "$plan"
}

# The body quotes upstream release notes, which could contain the Disabled
# text. Requiring no Enabled text keeps such a release from passing as held.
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

# Assigned rather than tested inline, so a failed query stops the script.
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

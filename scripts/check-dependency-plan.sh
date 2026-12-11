#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# Fail a Renovate update that would automerge a plan that changes resources.
# An update Renovate holds passes, because only the admin can merge it. So
# does one whose planned commit the admin has approved. Nobody can bypass the
# ruleset that requires this check, so it needs that way through.
#
# Usage: check-dependency-plan.sh <pull-request-json> <reviews-json> <plan-json>
#
# <pull-request-json> is the response to GET /repos/{owner}/{repo}/pulls/{number}.
# <reviews-json> is every review from GET .../pulls/{number}/reviews, in one array.
# <plan-json> is the output of terraform show -json.
# HEAD_SHA is the pull request commit that was planned.

set -euo pipefail
set -x

# A literal, because github.repository_owner is the organization.
readonly admin=alunduil

pull_request="$1"
reviews="$2"
plan="$3"

# The body quotes upstream release notes, which could contain the Disabled
# text. Testing Enabled first keeps such a release from passing as held.
# jq's `input` fails on an empty file, where a bare filter succeeds silently.
automerge=$(jq -nr 'input | .body // "" |
  if contains("**Automerge**: Enabled") then "enabled"
  elif contains("**Automerge**: Disabled") then "disabled"
  else "unknown" end' "$pull_request")

approved=$(jq -n --arg admin "$admin" --arg head "${HEAD_SHA:?}" 'input
  | map(select(.user.login == $admin and .commit_id == $head
      and .state != "COMMENTED"))
  | (last | .state) == "APPROVED"' "$reviews")

# Terraform plans a read for a data source it can't read until apply, and a
# read changes nothing.
changes=$(jq -n 'input | [.resource_changes[]
  | select(.mode != "data" and .change.actions != ["no-op"])]
  | length' "$plan")

if [[ "$changes" == 0 ]]; then
  exit 0
fi

if [[ "$approved" == true || "$automerge" == disabled ]]; then
  echo "::notice::This update changes resources; read the plan comment before merging."
  exit 0
fi

echo "::error::This update changes resources. Read the plan comment, then approve the pull request and re-run the failed jobs."
exit 1

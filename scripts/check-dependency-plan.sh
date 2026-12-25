#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# Fails if a Renovate update would automerge and its plan changes resources in a
# way the base commit's plan doesn't.
# The admin's approval of the head commit makes the check pass. Nobody can
# bypass the ruleset that requires it.
#
# Usage: check-dependency-plan.sh <pull-request-json> <reviews-json> <plan-json> <base-plan-json>
#
# <pull-request-json> is the response to GET /repos/{owner}/{repo}/pulls/{number}.
# <reviews-json> is every review from GET .../pulls/{number}/reviews, in one array.
# <plan-json> is the output of terraform show -json.
# <base-plan-json> is the same for the base commit. If it's missing or empty,
# every change counts.

set -euo pipefail
set -x

# A literal, because github.repository_owner is the organization.
readonly admin=alunduil

readonly pull_request="$1"
readonly reviews="$2"
readonly plan="$3"
readonly base_plan="$4"

# The queries below start with `input` because jq succeeds on an empty file
# without it.

# Counts the changes that the base plan doesn't contain. Plans hold secrets in
# the clear, so only the count may leave jq: set -x would log anything more.
count_new_changes() {
  local base=/dev/null
  if [[ -e "$base_plan" ]]; then
    base="$base_plan"
  fi

  jq -n --slurpfile plan "$plan" --slurpfile base "$base" '
    # Terraform omits resource_changes for a configuration without resources,
    # so format_version tells that plan from an unreadable one.
    def resource_changes:
      if .format_version == null then error("not a plan") else . end
      | .resource_changes[]?;

    # A plan can list data sources to read, and reading changes nothing.
    def changes_resource:
      .mode != "data" and .change.actions != ["no-op"];

    # A provider update that adds an attribute to a schema adds it to the plan
    # as null or empty. Without those, an unchanged resource is equal under both
    # provider versions.
    def drop_empty_attributes:
      walk(if type == "object"
        then with_entries(select(.value | IN(null, [], {}) | not))
        else . end);

    def changes:
      [resource_changes
        | select(changes_resource)
        | {address, deposed, change}
        | drop_empty_attributes];

    ($plan[0] | changes) - [$base[] | changes[]] | length'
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
new_changes=$(count_new_changes)

if [[ "$new_changes" == 0 ]]; then
  exit 0
fi

if is_held || is_approved; then
  echo "::notice::This update changes resources; read the plan comment before merging."
  exit 0
fi

echo "::error::This update changes resources. Read the plan comment, then approve the pull request and re-run the failed jobs."
exit 1

#!/bin/bash
# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# Check, from inside the devcontainer, that a contributor can run the hooks and
# commit with the container's tools. Tests the checked-out commit, not
# uncommitted changes.

set -euo pipefail
set -x

REPO_ROOT=$(git rev-parse --show-toplevel)
cd "$REPO_ROOT"

# shellcheck source-path=SCRIPTDIR
# shellcheck source=../.devcontainer/lib.sh
source .devcontainer/lib.sh

# A clone keeps the hooks and the commit away from the caller's branches and
# files.
enter_scratch_clone() {
  step "Preparing a scratch clone"

  scratch=$(mktemp -d)
  trap 'rm -rf "$scratch"' EXIT
  git clone --quiet . "$scratch"
  cd "$scratch"
  export MISE_TRUSTED_CONFIG_PATHS="$scratch"

  # The no-commit-to-branch hook rejects develop.
  git switch --quiet --create smoke-test
  pnpm install --frozen-lockfile
}

check_hooks_pass() {
  step "Running the hooks on every file"

  pre-commit run --all-files --show-diff-on-failure
}

check_commit_succeeds() {
  step "Committing with the hooks installed"

  pre-commit install
  cat >smoke-test.md <<'MARKDOWN'
<!--
SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
SPDX-License-Identifier: MIT
-->

# Smoke test
MARKDOWN
  git add smoke-test.md
  # Background maintenance would write to the clone while the trap deletes it.
  git -c user.name='Smoke test' -c user.email=smoke-test@example.invalid \
    -c commit.gpgSign=false -c maintenance.auto=false \
    commit --message 'Smoke-test the commit hooks'
}

verify_toolchain
enter_scratch_clone
check_hooks_pass
check_commit_succeeds

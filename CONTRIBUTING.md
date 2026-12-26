<!--
SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
SPDX-License-Identifier: MIT
-->

# Contributing to genshin.dungeon.studio

Thank you for your interest in contributing. This project is a team building companion for Genshin Impact, and contributions of all kinds are welcome.

## Getting started

1. Open the repository in VS Code
2. Click **"Reopen in Container"** when prompted. DevContainers extension required.
3. Wait for container setup to finish

To check the container, run `scripts/smoke-test-devcontainer.sh` inside it. The script passes when every tool the container provides is installed, the pre-commit hooks pass on every file, and a commit succeeds in a scratch clone. It tests your latest commit, not uncommitted changes. CI runs it weekly and on pull requests that change the container's inputs.

Without DevContainers, follow the [Manual Setup Guide](docs/how-tos/manual-setup.md) instead.

### Quick start commands

```bash
git checkout develop
git pull origin develop
pnpm install

# Starts the dev servers and the Firebase emulators
pnpm dev
```

After a `pnpm-lock.yaml` change, restart any dev server that's already running.
Vite reads module resolution once at startup, so a server left running reports
`Cannot find module` for the new dependency.

## Code of conduct

Be respectful and constructive in all interactions.

## Workflow

1. Pick up an [existing issue](https://github.com/dungeon-studio/genshin.dungeon.studio/issues), or open one before starting larger work.
2. Write tests alongside or before the implementation.
3. Open a pull request into `develop` that references the issue. Its title follows the [commit message rules](#commit-messages). Its description follows the [pull request template](.github/pull_request_template.md).
4. Keep the description accurate as review changes the work.

Follow [Code conventions](docs/reference/code-conventions.md) for what no linter checks.

## Pass the checks

To reproduce CI locally:

- Run `pre-commit install` once so each commit runs the hooks CI runs over the whole tree. The first commit afterward builds each hook's environment and can take several minutes. `pre-commit run --all-files` reproduces the static checks CI runs. It expects Terraform, Trivy, and lychee on your `PATH`, which the DevContainer provides.
- `pnpm turbo run typecheck test build verify` runs the workspace suite.
- `pnpm turbo run test:integration` and `pnpm turbo run test:e2e` each start the Firebase emulators themselves. Stop any `pnpm dev` first, in this checkout or any other worktree, or the emulators fail to bind.

When a check fails:

- For a dependency range such as `^1.2.3`, run `pnpm exec syncpack fix` to pin it exactly.
- For a missing SPDX license header, follow [Add SPDX headers](docs/how-tos/add-spdx-headers.md).
- For lint errors, run `pnpm lint -- --fix`. The hook reports without rewriting.

Broken external URLs don't block a pull request. A weekly run files them as a GitHub issue instead. For which workflow runs what, see [workflow conventions](docs/reference/workflow-conventions.md).

## Testing

- **Test behavior, not values**: assert what code does, not what a constant equals.
- **Don't test what a library should encapsulate**: library behavior, language semantics, and configuration values are already tested by their authors.
- **Don't assert what's true by definition**: a test that can't fail when the code under test is wrong proves nothing. Rewrite or delete any test that still passes after you delete the implementation.
- **Assert only the necessary properties**: keep each assertion as close to the property under test as possible. Redundant assertions obscure what the test proves.
- **Use `satisfies` for fixture annotations**: it validates the fixture shape at the declaration site without changing the inferred type, avoiding index-signature assignability errors.
- **One schema assertion per route test, then field-level spot checks**: validate the response with AJV using the published JSON Schema, then assert one specific value. Don't re-test the schema field by field.
- **Reserve the emulator suite for what no route can produce**: an `*.integration.test.ts` earns its place only by planting a stored document the API itself would never write.

## Commit messages

Pull requests squash-merge, so the pull request title becomes the commit on `develop` and carries these rules:

- Format: `type(scope): subject`, per [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/)
- Types: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `revert`, from commitlint's [`config-conventional`](https://github.com/conventional-changelog/commitlint/tree/master/@commitlint/config-conventional)
- Write the subject in imperative mood, lowercase, under 50 characters, and with no trailing period: `add character filter`, not `added` or `adds`

Scope is optional and unchecked. When present, it names the one package or tool the change touches, such as `feat(web)` or `chore(renovate)`. Omit it for changes that span several.

Separate a commit body from the subject with a blank line and wrap it at 72 characters. Use it to explain what changed and why rather than how.

## Changelog

[CHANGELOG.md](CHANGELOG.md) is hand-curated and follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). GitHub Release notes are separate and build themselves from merged pull requests.

Add a changelog line for any change a user of the deployed app would notice. That covers a new or removed feature, a change to existing behavior, a user-facing bug fix, or a security fix. Put it under `### Added` in the `[Unreleased]` section, one bullet per change. Skip internal refactors, test-only changes, dependency bumps users don't perceive, and documentation fixes.

Name a technology—"zustand store," "TanStack Query"—only when the user interacts with that technology directly.

## Project consistency

**When updating project descriptions**, make sure these stay consistent:

- [package.json](package.json): `"description"` field
- [README.md](README.md): one-line tagline
- GitHub repository description. Maintainers update this via repo settings.

## Detailed guides

- [Configure Firestore credentials](docs/how-tos/configure-firestore-credentials.md): point the API at a real GCP project instead of the emulators
- [Build the API Docker image](docs/how-tos/build-api-docker-image.md): build and run the `apps/api` container locally
- [Add Terraform Environment](docs/how-tos/add-terraform-environment.md): bootstrap, scaffold, lock file, and workflow updates for new environments
- [Infrastructure branch flow](docs/reference/infrastructure-branch-flow.md): how branches map to environments and Terraform actions
- [REST API conventions](docs/reference/rest-api-conventions.md): route design, method semantics, status codes, error shape, and pagination

## Get help

- Open a [GitHub Discussion](https://github.com/dungeon-studio/genshin.dungeon.studio/discussions) for questions
- Report bugs via [GitHub Issues](https://github.com/dungeon-studio/genshin.dungeon.studio/issues)

## Licensing

<!-- vale Google.Parens = NO -->

By contributing to this project, you agree to license your contributions under the [Massachusetts Institute of Technology (MIT) License](LICENSE).

<!-- vale Google.Parens = YES -->

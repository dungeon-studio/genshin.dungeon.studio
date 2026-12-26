<!--
SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
SPDX-License-Identifier: MIT
-->

# Infrastructure branch flow

How infrastructure automation maps branches to environments and Terraform actions.

## Branch strategy

The branches follow the [git flow](https://nvie.com/posts/a-successful-git-branching-model/) release model. How each maps to an environment deployment is specific to this project.

`develop` and `main` are permanent. A `release/*` or `hotfix/*` branch lives from its cut until it merges.

- `develop`: integration branch
- `release/*`: release-train branches cut from `develop`
- `main`: release target branch, used when production flow is active
- `hotfix/*`: urgent production fixes cut from `main`

Hotfixes carry application changes only. An infrastructure change travels the
normal release train, which is why a `hotfix/*` push applies nothing.

## Terraform workflow routing

Plan and apply run only when a change touches `infrastructure/terraform/`, outside `bootstrap/`, or the Terraform workflows themselves.

| Trigger                                             | Action                    |
| --------------------------------------------------- | ------------------------- |
| push to `develop`                                   | applies `core` then `dev` |
| push to `release/*`                                 | applies `staging`         |
| push to `hotfix/*`                                  | applies nothing           |
| pull requests to `develop`, `release/*`, and `main` | run Terraform plan checks |

A `core` change made on a `release/*` branch applies once that branch merges
back to `develop`. `core` keeps every environment's DNS records in one state, so
applying it from a diverged release branch would let whichever branch pushed
last revert the other's records.

## Renovate updates

`Approve Terraform changes in dependency updates` waits for the admin when an
update changes a resource in `core` or `dev`. The next release applies the
update to `staging` without this check.

To approve a waiting update:

1. Read the plan comments for `core` and `dev`.
2. Open the workflow run, select **Review deployments**, and approve
   `terraform-plan-changes`. A new commit needs a new approval.

Renovate then merges the update, unless it already leaves that update for you to
merge by hand.

Merge these updates by hand:

- Provider updates in `bootstrap/` and `environments/prod/`, which CI doesn't plan
- Terraform version updates, which include `bootstrap/`

## Release-branch naming

Derive the name from the root `package.json` version using SemVer2 context, and include both the release date and short hash token:

```text
release/0.1.0-20260221.d24af0f
```

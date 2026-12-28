---
name: workspace-prs
description: List pull requests across every cloned workspace repo - the user's own open PRs and the PRs waiting for their review - as tables grouped by team. Use when the user asks about their PRs, what they need to review, or the PR status across repos.
---

# workspace-prs

PR overviews across all cloned repos. The script is [git.sh](../../scripts/git.sh). It is read-only: one `gh pr list` per cloned repo, run inside the repo so `gh` resolves the GitHub repo from its own remote. Requires `gh` (authenticated) and `yq`.

Optional filters, from the user's request: first a team path prefix (e.g. `my-team`), then a repo-name substring. Each must match `^[A-Za-z0-9][A-Za-z0-9._/-]*$`; otherwise stop and say why.

## Operations

Run from the workspace root with the relative path shown, passing `''` for a filter not given. When the user asks for a general overview, run both.

- **My open PRs**: `bash .agents/scripts/git.sh my-prs '<team>' '<repo>'`. Rows look like `  title  url  createdAt`.
- **Pending my review**: `bash .agents/scripts/git.sh pending-reviews '<team>' '<repo>'`. Rows look like `  title  url  createdAt  (requested by author)`.

## Presenting the output

The script prints one block per repo with results: the repo path on its own line, then one indented, two-space-separated row per PR. Repos with no PRs are omitted. When nothing matched it prints a single "No open PRs found." / "No pending reviews found." line; say so in one line.

Present one table per team (the path segments before `<category>/<repo>`), sorted by days open, descending:

| Repo | Title | URL | Created | Days open |
|---|---|---|---|---|

For pending reviews, add an `Author` column after `URL`. Truncate titles to ~60 characters. Days open counts from `createdAt` to today.

## Script behaviour

- Repos that are not cloned are skipped.
- A failed scan is reported as `FAIL <path>: <error>` and exits 1, never shown as "no results". Surface those lines too.
- PR titles are stripped of control characters before printing.

---
name: workspace-repos
description: Manage the team repos declared in the workspace meta.yaml files - clone all, pull one or all, add a new repo, delete local clones - and explain how repos are discovered. Use when the user wants to clone, update, pull, sync, add or clean up workspace repos, asks which repos exist or are cloned, or is changing or testing .agents/scripts/repo.sh.
---

# workspace-repos

Everything about the repos under the team folders. The script is [repo.sh](../../scripts/repo.sh), with shared helpers in [lib.sh](../../scripts/lib.sh). Arguments come from the user's request; ask for a required one that is missing.

## Operations

Run every command from the workspace root with the relative path shown, so the Claude Code allow rules in `.claude/settings.json` match. Pass each user-supplied value as one single-quoted argument, after checking it against the pattern given. Never build a command by interpolating unchecked text. Codex asks before network access under its `workspace-write` sandbox, so cloning and pulling prompt there.

### Clone all

Optional: a team filter that matches one path segment exactly (e.g. `my-team`), pattern `^[A-Za-z0-9][A-Za-z0-9._-]*$`.

1. Run `bash .agents/scripts/repo.sh clone-all '<team>'`, or with no team.
2. Report the `ok`, `skip` and `FAIL` lines grouped by result. For a failure, suggest the fix (a missing `git_base`, no access to the repo, ...).

### Update one repo

Required: the declared path (e.g. `my-team/web/my-service`), pattern `^[A-Za-z0-9][A-Za-z0-9._/-]*$` with no `..` segment.

1. Run `bash .agents/scripts/repo.sh update '<path>'`.
2. Report the result. On a pull failure (local changes, diverged branch), show the error and suggest the next step; do not stash, reset or rebase without asking.

### Update all

Optional: a team filter, same pattern as Clone all.

1. Run `bash .agents/scripts/repo.sh update-all '<team>'`, or with no team.
2. Report the `ok` and `FAIL` lines, handling failures as in Update one repo.

### Add a repo

Needs the repo name (the last segment of its clone URL, without `.git`, e.g. `my-service`), the team folder (e.g. `my-team`, `other-teams/other-team`) and the category (one of the root `meta.yaml` `categories`). Repo name and category use the Clone all pattern.

1. If the repo is not listed in that team's `meta.yaml` yet, show the entry that will be added under `repos.<category>` and ask for confirmation. If the file has no `git_base`, ask for it too. Then add it, creating the category key if needed.
2. Run `bash .agents/scripts/repo.sh add '<repo>' '<category>'`. It clones from `<git_base>/<repo>.git`.
3. Offer to add the repo to the team's `README.md` catalogue and to the components table of its `ARCHITECTURE.md`, and to update the dependency and runtime diagrams if the user says how it connects to the other repos. Never invent those connections.
4. Remind the user to commit the changed files.

### Clean up (destructive)

Optional: a team filter, same pattern as Clone all. Local branches, stashes and uncommitted work in the deleted repos are lost.

1. List the repos that would be deleted (cloned repos under the matching team folders), and for each one any uncommitted changes (`git -C <repo> status --porcelain`) or unpushed commits (`git -C <repo> log --branches --not --remotes --oneline`).
2. Show the list with a warning and ask for explicit confirmation. Stop unless the user says yes.
3. Run `printf 'y\n' | bash .agents/scripts/repo.sh cleanup '<team>'`, or with no team. The script reads its `y/N` answer on stdin; it is only piped `y` after the user confirms.
4. Report what was deleted and any `FAIL` lines.

## How repos are found

- Teams: any folder with a `meta.yaml` that has a non-empty `team:`, at depth 1 (`my-team/`) or depth 2 under a grouping folder (`other-teams/other-team/`).
- Repos: the team's `repos:` map, `category: [repo, ...]`. The local path is `<team dir>/<category>/<repo>`.
- Clone URL: `<git_base>/<repo>.git`, with `git_base` from the same team `meta.yaml` (e.g. `git@github.com:my-org`). A trailing `/` is ignored.
- Categories must be listed in the root `meta.yaml` `categories`, or discovery fails.
- A repo listed without `<path>/.git` is simply not cloned.

## Script behaviour

- `clone-all [team]`: `git clone` per repo, in parallel by team (sequential inside a team). Already cloned repos are skipped. A team without `git_base` fails per repo.
- `update <path>`: `git pull` on the one cloned repo whose declared path equals `<path>` exactly. A repo without `.git` is an error.
- `update-all [team]`: `git pull` on every cloned repo, in parallel by team. Never-cloned repos are skipped.
- `cleanup [team]`: deletes every matching cloned repo after the `y/N` prompt. Anything but `y` or `Y` aborts with exit 0 and deletes nothing.
- `add <repo> [category]`: clones one repo already listed in a team's `meta.yaml`.
- `[team]` matches a path segment exactly: `my-team` matches `my-team/...` but not `my-team-2/...`.
- Failures are listed per repo and the script exits 1 with a count.
- Requires `yq` (mikefarah, not the Python one) and `git`; without `yq` it fails fast with an install hint.

## Safety rules

- Repo names must match `[A-Za-z0-9][A-Za-z0-9._-]*` (no leading `-`, no `/`), repo paths cannot hold empty, `.` or `..` segments, and every destination is derived under the workspace root.
- `git_base` must be a string and must not start with `-`.
- No meta.yaml value is ever evaluated by the shell; every value is quoted and goes after `--` to `git`.
- Extra or unknown arguments are an error, not ignored.
- Clone, update and cleanup refuse any symlinked component between the workspace root and the repo dir. A team, git_base, category or repo value with a tab, newline or other control character is rejected, and a failed delete is a FAIL that counts in the exit status.

## Testing without touching real repos

- `WORKSPACE_ROOT=<scratch dir>` points discovery and every mutating operation at a disposable workspace. Copy the `meta.yaml` files there first; a local bare repo works as `git_base`.
- Never run clone-all, update-all or cleanup against the real workspace to test a change.

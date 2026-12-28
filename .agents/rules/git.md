# Git Rules

## Commit Messages

Always use [Conventional Commits](./conventional-commits.md). Additional conventions:

- **Subject**: imperative mood, lowercase, no trailing period, max 72 characters including the `<type>(<scope>):` prefix.
- **Body**: explain *what* changed and *why it matters*. Group related changes as bullets, one bullet per change. Keep every body line at 100 characters or fewer (commitlint's `body-max-line-length` rejects longer ones): wrap a long bullet onto continuation lines indented by two spaces.
- **No vague messages** like "update notes", "fix stuff", or "misc changes". The subject must describe the actual change.
- **No attribution trailers**. Do not append `Co-Authored-By:` lines, AI signatures, or auto-generated tool tags to commit messages.
- **Dev-tooling additions are `chore`**. New Makefile targets, helper scripts (e.g. smoke-test runners), task aliases, and other developer ergonomics that don't change product behavior use `chore`, not `feat`. `feat` is reserved for changes a user or downstream consumer would notice.

## Branching Models

Repos use one of three branching models. The repository's **default branch** identifies which one applies:

| Default branch | Model | Allowed prefixes | PR target |
|---|---|---|---|
| `main` | Normal (no branching model) | `feature/`, `fix/`, `hotfix/`, `chore/`, `docs/` | `main` |
| `master` | LibFlow | `feature/`, `fix/` | `master` |
| `develop` | GitFlow | `feature/`, `fix/` (plus `hotfix/` off `master`) | `develop` (`master` for hotfixes) |

These rules are strict. Never mix conventions between models: `chore/` and `docs/` branches exist **only** in normal repos, never in LibFlow or GitFlow. In those two models, classify the work as `feature` or `fix` instead.

If the default branch does not match any of the three, or the model is ambiguous, ask before creating a branch.

### Normal repos (default branch `main`)

The repo enforces no branching model: committing straight to `main` is technically allowed, and any branch name is accepted.

Team convention on top of that: always create a branch (`feature/`, `fix/`, `hotfix/`, `chore/`, `docs/`) and open a PR to `main`. Follow the convention by default; commit directly to `main` only when the user explicitly asks for it.

### LibFlow (default branch `master`)

- Never touch `master` directly. Always branch from it and open a PR back to it.
- Allowed prefixes: `feature/` and `fix/`, nothing else.

### GitFlow (default branch `develop`)

- Work is based on `develop`: branch from `develop`, open PRs to `develop`.
- Allowed prefixes off `develop`: `feature/` and `fix/`, nothing else.
- Production fixes are always `hotfix/`, branched from `master`, with a PR back to `master`.
- **Releases**: cut `release/x.y.z` (semver) from an up-to-date `develop` and open its PR to `master`. After the merge, merge `master` back into `develop` so the two branches stay aligned. A `release/` branch is never cut from anything else, never used for feature work, and is the only branch other than `hotfix/` that targets `master`.
- Never commit to `master`, `develop`, or a release branch. If a release needs a fix, create a `fix/` branch and open a PR into it, same as any other change.

If a change is requested while sitting on the default branch, always ask whether it should be done on a new branch before making any changes. Do not assume, ask explicitly.

## Branch Naming Convention

`<short-description>` must be lowercase kebab-case.

Before creating a branch, always ask if there is a related ticket. If there is, prepend it as `<TICKET>_<short-description>`:

- `feature/PROJ-123_user-auth`
- `fix/PROJ-456_null-payment-response`
- `hotfix/PROJ-789_token-expiry-crash`

If there is no ticket, omit the prefix:

- `feature/user-auth`
- `fix/null-payment-response`
- `hotfix/token-expiry-crash`

When creating a branch, confirm both the prefix and the base branch match the model's rules above. If they do not, raise it before proceeding.

## Protected Branches

The integration branches (`master`, `develop`, and any release branch) are protected. Never commit or push to them directly, no matter how trivial the change. In normal repos `main` is not protected by the repo itself, but the team convention above still applies, so treat it the same way unless the user says otherwise.

- **Never `git commit` on a protected branch.** If you find yourself there with pending changes, stop, create the appropriate branch (`git checkout -b <prefix>/<short-description>`), and only then stage and commit.
- **Never `git push` to a protected branch.** No exceptions for typos, "quick" fixes, or urgent rollbacks.
- **Never `git push --force` on a shared branch.** Force-push is only acceptable on a branch you alone own, and only after the user has confirmed the rebase.

"Commit and push" means stage, commit, and push **on the current working branch**. It never authorizes pushing to a protected branch. If the current branch is protected, stop, ask for (or suggest) a branch name, move the work there, then push.

If a protected branch has already accumulated local commits that belong on a branch: create a new branch at the current commit, reset the protected branch back to its remote (`git reset --hard origin/<branch>`), then push the new branch. Confirm with the user before resetting.

## Pull Requests

The agent prepares PRs; the user owns the decisions around them.

- **Ask before opening a PR.** Confirm the title, base branch, and any reviewers to tag.
- **Open PRs as drafts** (`gh pr create --draft`). Any PR the agent creates starts as a draft.
- **Never mark a PR ready for review and never merge it.** Both are the user's call, regardless of approval or CI status.

## Push/Pull Fails After Switching VPN or Network

**Symptom**: `git push`/`git pull` over SSH fails with an IP allow-list error, `Could not read from remote repository`, or a timeout, even though the network should be allowed.

**Root cause**: SSH connection multiplexing (`ControlMaster`/`ControlPath` in `~/.ssh/config`) keeps a cached TCP connection open and reuses it for every git operation. If the VPN or network changed *after* that connection was established, git keeps riding the **old** connection, bound to the **old** egress IP.

**Fix**: close the stale multiplexed connection to force a fresh SSH handshake, then retry. `<host>` is the Host alias from `~/.ssh/config` that the remote uses (`github.com` when there is no alias):

```bash
ssh -O check git@<host>   # is a master connection running?
ssh -O exit git@<host>    # close it
ssh -T git@<host>         # confirm a fresh connection authenticates
```

### Agent procedure

This applies to any agent whose `git fetch`, `git pull` or `git push` over SSH fails as above. Do not ask the user to check the VPN first, and do not report the failure before running these steps:

1. Read the remote's host alias with `git remote get-url origin`. Run `ssh -O check git@<host>`. If it reports no running master, the stale connection is not the cause: go to step 4.
2. If a master is running, run `ssh -O exit git@<host>`. Only this host. Never `kill` by pid, never `pkill ssh`, never delete the control socket.
3. Retry the failed git operation **once**.
4. If it still fails, stop and report the full error to the user. Do not switch the remote to HTTPS, do not edit `~/.ssh/config`, and do not retry again.
5. Tell the user that the SSH connection was restarted. Closing the master interrupts a fetch or push that another session is running at that moment, so never do it while one of your own git commands is in flight.

## GitHub Actions

When asked to perform any GitHub action (creating issues, pull requests, releases, workflows, etc.), always look up available templates under the `.github` directory at the root of the current project before proceeding. Use those templates as the basis for the action when they exist.

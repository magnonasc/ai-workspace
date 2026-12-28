# Command Rules

## Explaining Commands

Before asking the user to run **any** shell command — regardless of format (bash, sh, zsh, etc.) or perceived simplicity — always explain step by step what each part does. No exceptions.

Structure the explanation as follows:
1. One-sentence summary of what the command accomplishes overall.
2. A breakdown of each flag, argument, or pipe stage, explaining what it does.
3. Any side effects or assumptions (e.g. requires a specific working directory, modifies files, makes network calls).

Example format:
> This command refreshes the remote branches and shows the current branch state.
> - `git fetch --prune` — downloads new commits and branches from the remote, and removes local references to branches deleted there.
> - `&&` — only runs the next command if the previous one succeeded.
> - `git status -sb` — shows the current branch, how far it is ahead of or behind its remote, and changed files in short form.

If the command is destructive (e.g. `rm`, `git reset --hard`, `DROP TABLE`, force pushes), always prepend a **warning rendered in red** before the explanation.

## System-Wide Installs

Installing software with a package manager modifies the user's machine outside the current repository. Treat these the same as destructive commands: explain what would be installed and why, then **ask for confirmation before running**. The user may already have the tool under a different name, prefer a version manager, or want to install it manually.

### Prefer Homebrew

On macOS, **Homebrew (`brew`) is the default package manager** — reach for it first whenever a missing tool needs to be installed. Use other installers only when one of the following applies:

- The tool is not available as a Homebrew formula or cask.
- The user explicitly asked for a different manager (`npm -g`, `pipx`, `cargo install`, `gem install`, etc.).
- The tool ships as a project-local dependency that belongs in a lockfile rather than the global environment.

When `brew` itself is missing, never auto-install it; surface the gap and point the user at https://brew.sh so they can drive the install.

### Project-Local Installs Don't Need Confirmation

Per-project installs that stay inside the working directory (`npm install`, `go mod download`, `pip install -r requirements.txt` inside a virtualenv, etc.) do not need this confirmation, since they only touch the repo's own lockfile and dependency tree.

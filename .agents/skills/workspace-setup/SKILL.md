---
name: workspace-setup
description: Set up and initialize this workspace - check that git keeps the workspace symlinks (without them Claude Code loads no skills), customize a fresh copy of the template for a team (team folders, git_base, repos, placeholders, MCP servers), initialize a teammate's machine after they first clone the workspace (Homebrew prerequisites, pinned dev tools, MCP server checks, then cloning the repos), and install the Claude Code statusline. Use when the user has just created a repo from the template, has just cloned the workspace, or asks to set up, initialize, customize or onboard, install tools, check whether MCP servers work, or install the statusline, says workspace skills or instructions are not loading, or is changing or testing the setup scripts.
---

# workspace-setup

Workspace, machine and agent setup. The scripts live in [.agents/scripts/](../../scripts). Arguments come from the user's request; ask for a required one that is missing. Run every command from the workspace root with the relative path shown, passing each user-supplied value as one single-quoted argument after checking it.

Installs and changes outside the workspace (Homebrew, dev tools, statusline) follow the system-wide install rule in [commands.md](../../rules/commands.md): say what will change, ask, and stop unless the user says yes.

When the user asks to "set up the workspace" or "set up my machine" with no more detail:

0. Always start with [Symlinks](#symlinks). Everything Claude Code loads from this workspace goes through them.
1. If `my-team/` still exists or the README still has a "Using this template" section, run [Customize the template](#customize-the-template) first.
2. Then walk through the machine setup, one step at a time, skipping what is already done:
   1. [Homebrew prerequisites](#homebrew-prerequisites) for the user's team folder (ask which one when there are several).
   2. [Pinned dev tools](#pinned-dev-tools), only if the root or team `meta.yaml` declares any.
   3. [MCP servers](#mcp-servers): check them, and when a server needs credentials, give the exact terminal step for the tool in use and tell the user to restart the session afterwards. This is the only step that leaves the chat.
   4. Offer to clone the repos (the `workspace-repos` skill) and, for Claude Code, the [statusline](#statusline-claude-code-only).
3. Finish with a short checklist of what was done and what is left.

## Symlinks

The workspace commits four symlinks: `.claude/skills -> ../.agents/skills`, `.claude/agents -> ../.agents/agents`, `.codex/agents -> ../.agents/agents` and `CLAUDE.md -> AGENTS.md`. With `core.symlinks=false` (a global `~/.gitconfig` setting, or the default on Windows), git checks each one out as a small text file holding the target path. Claude Code then silently loads no skills, no agents and no workspace instructions, and Codex loads no agents. Codex still reads `AGENTS.md` and `.agents/skills/` directly, so it mostly keeps working, which is why this check is easy to miss.

1. Run `git config --show-origin core.symlinks` at the workspace root. It must print `true`, or nothing on macOS and Linux (git detected support when cloning). `false` is the problem; say which file set it.
2. Run `ls -la .claude/skills .claude/agents .codex/agents CLAUDE.md`. Each must show as a link (`l` in the mode, `->` and its target). A regular file of a few bytes means it was checked out as text.
3. If either check fails, explain the cause and ask before fixing. Never change the user's global git config without asking; prefer the local fix:
   1. `git config --local core.symlinks true`
   2. Restore the broken links from git: `git checkout -- .claude/skills .claude/agents .codex/agents CLAUDE.md`. Show `git status --short` for those paths first, so no local edits are lost. Before the first commit, when git has nothing to restore, recreate them instead: `ln -sfn ../.agents/skills .claude/skills`, `ln -sfn ../.agents/agents .claude/agents`, `ln -sfn ../.agents/agents .codex/agents`, `ln -sfn AGENTS.md CLAUDE.md`.
   3. Repeat step 2 to confirm, and tell the user to restart Claude Code or Codex so it picks up the skills, agents and instructions.
4. On Windows, symlinks also need Developer Mode (or an elevated shell), and the workspace is best cloned with `git clone -c core.symlinks=true <url>`.

## Customize the template

One-time setup of a fresh copy of this template. Run it only inside the workspace repo itself, never inside a cloned team repo.

### 1. Gather the answers

Ask in one message, offering a default where there is one, and wait for the answers:

- **Team**: the team's display name and its folder name (lowercase kebab-case, `^[a-z0-9][a-z0-9-]*$`; default: the kebab-case display name). The folder name is also the `team:` value.
- **Git base**: the clone URL prefix for the team's repos, e.g. `git@github.com:acme` or `https://gitlab.com/acme/platform`. It must not start with `-`.
- **Repos**: the team's repos by category (categories from the root `meta.yaml`). Optional; they can be added later with `workspace-repos`.
- **Other teams**: teams the user integrates with but does not own, each with a folder name, git base and optional repos; or none. Ask for the grouping folder name when there are some (default `other-teams`).
- **Primary language** for documentation code examples (no default: ask; "none" keeps examples language-neutral).
- **MCP servers**: each server's name, kind (remote URL or local command) and the secret variables it needs; or none yet.

### 2. Show the plan and confirm

List every file and folder that will change (step 3), and ask for confirmation. Stop unless the user says yes.

### 3. Apply

The workspace's own git history may be empty, so check `git status` first and mention any pre-existing changes. Use `git mv` when the workspace is a git repo, plain `mv` otherwise.

1. **Team folder**: rename `my-team/` to the folder name. In its `meta.yaml`, set `team:`, `git_base:` and `repos:` (keep the commented example when no repos were given). Fill in the placeholders of its `README.md` (repo catalogue) and `ARCHITECTURE.md` (components table, and the dependency diagram when the user described how the repos relate) with what is known, and leave the rest as `[...]` for the team. Never invent how the repos communicate.
2. **Other teams**: with none, delete `other-teams/`. Otherwise rename the grouping folder if asked, create one folder per team by copying `other-teams/other-team/` (then delete the example), and fill each `meta.yaml`, `README.md` and `ARCHITECTURE.md` the same way. Update the list in the grouping `README.md`.
3. **`.gitignore`**: replace the `my-team/*/*/` and `other-teams/*/*/*/` patterns with one per real folder (`<team>/*/*/`, or `<group>/*/*/*/` for grouped teams).
4. **Docs**: in `AGENTS.md`, `README.md`, `ONBOARDING.md`, `Brewfile` and the team Brewfiles, replace every `[my-team]`, `[other-teams]`, `[other-team]` and `[my-org]` placeholder with the real values, and every `my-team/`, `other-teams/` and `other-teams/other-team/` path. Update the Architecture list in `AGENTS.md` and the Structure table in `README.md` to the real team folders. Example values in `.agents/skills/`, `.agents/agents/` and `.agents/rules/` (like `my-team/web/my-service`) are illustrative: leave them.
5. **Primary language**: replace `[primary-language]` in `.agents/rules/docs.md` with the language. With none, reword that sentence to always use the language of the surrounding code or pseudocode.
6. **MCP servers**: replace the `example` server in both `.mcp.json` (Claude Code: `${VAR}` placeholders for secrets, under `env` for a local command or in `headers` for a remote one) and `.codex/config.toml` (Codex: `url` or `command`/`args`, secrets via `bearer_token_env_var`, `env_vars` or `env_http_headers`, `enabled = true`). Never write a secret value into either file. Update the MCP table in `AGENTS.md`. With no servers yet, leave the example in place.
7. **README**: delete the "Using this template" section; it no longer applies.
8. **Leftovers**: run `grep -rn '\[my-team\]\|\[other-teams\]\|\[other-team\]\|\[my-org\]\|\[primary-language\]\|\[example-mcp-host\]' --exclude-dir=.git .` and `grep -rln 'my-team\|other-teams' --exclude-dir=.git --exclude-dir=.agents .`, and list what is left. Placeholders such as `[link]` or `[What it does]` in the team `README.md` and `ARCHITECTURE.md` files and `ONBOARDING.md` are for the team to fill in: list those files rather than inventing content.

### 4. Hand off

Summarize what changed, then offer the next steps: Homebrew prerequisites (below), MCP credentials (below; this is a terminal step), cloning the repos (`workspace-repos`), and committing the result.

## Homebrew prerequisites

Argument: a team folder (e.g. `my-team`, `other-teams/other-team`) or `--all`. It must be `--all` or match `^[A-Za-z0-9][A-Za-z0-9._/-]*$` with no `..` segment.

1. List what would be installed: the root `Brewfile`, plus `<team>/Brewfile` (or every team `Brewfile` for `--all`). Mention anything `brew bundle check --file=<file>` reports as already installed.
2. Ask for confirmation.
3. Run `bash .agents/scripts/brew-install.sh '<team>'` (or `--all`). It needs Homebrew and nothing else, so it also bootstraps a fresh machine from a terminal.
4. Report the result and any follow-up the Brewfile comments mention (for example a runtime to install through a version manager).

## Pinned dev tools

`tools:` in the root and team `meta.yaml` files maps an installer to pinned specs. The script supports exactly these installers:

| Installer | Spec | Runs |
|---|---|---|
| `go` | `<module path>@<version>` | `go install` |
| `npm` | `<package>@<version>` | `npm install -g` |
| `cargo` | `<crate>@<version>` | `cargo install` |
| `pipx` | `<package>==<version>` | `pipx install` |
| `uv` | `<package>==<version>` | `uv tool install` |

Arguments: an installer from the table, or `all`, then an optional team name (the `team:` value in a team's `meta.yaml`, pattern `^[A-Za-z0-9][A-Za-z0-9._-]*$`). Default to `all` with the user's team.

1. List the specs that would be installed, grouped by installer: the root `meta.yaml` `tools`, plus the team's own when a team was given. Skip this whole step when nothing is declared.
2. Ask for confirmation.
3. Run `bash .agents/scripts/install-tools.sh <installer|all> '<team>'`, or with no team. It validates every spec first (known installer, pinned version, no leading `-`), fails when a needed installer is not on `PATH` (point the user at the team `Brewfile`), then installs in order and stops at the first failure. An unknown team exits 1.
4. Report what was installed, or the first failure.

To add a tool for the user, add its pinned spec under the right installer in the root `meta.yaml` (everyone) or the team's (team only). Look up the current version in the package registry rather than guessing it. A tool whose installer is not in the table belongs in a `Brewfile` instead.

## MCP servers

The MCP configuration differs per tool:

- **Claude Code** reads `.mcp.json`, with the variables in `.claude/settings.local.json`, written by [mcp-setup.sh](../../scripts/mcp-setup.sh).
- **Codex** reads `[mcp_servers]` in `.codex/config.toml` (loaded only for a trusted project), with tokens taken from environment variables.

Configuring servers or entering credentials never happens in the chat: both tools read their MCP configuration only at launch, and secrets must not pass through the conversation. `mcp-setup.sh` without `check` is interactive and asks for secrets, so never run it from an agent session. When a fix is needed, tell the user to quit, then either run `.agents/scripts/mcp-setup.sh` (Claude Code) or export the variables in their shell (Codex), and restart.

To check the servers (no prompts, no writes):

- **Claude Code**: run `bash .agents/scripts/mcp-setup.sh check`. Report each server's line (`✓` ok, `✗` failing, `-` disabled, `?` undecided) and the fix printed under each failing one.
- **Codex**: read `.codex/config.toml` and report each `[mcp_servers.<name>]`: whether `enabled` is false, and which environment variables it needs (`bearer_token_env_var`, `env_vars`, `env_http_headers`) that are not set in the current shell. Never print a variable's value. `codex mcp list` shows what Codex actually loaded.

`mcp-setup.sh` modes, for the user's terminal:

- `mcp-setup.sh`: asks about every server in `.mcp.json`, then for each `${VAR}` it needs (secrets without echo), saves them in `.claude/settings.local.json` (mode 600, previous copy kept as `.bkp`) and validates the enabled servers.
- `mcp-setup.sh update`: asks only about servers that are disabled, undecided or missing a variable.
- `mcp-setup.sh check`: validates only. An `http`/`sse` server is probed for reachability (no credential is sent, any HTTP answer counts); a `stdio` server needs its `command` on `PATH`.

## Statusline (Claude Code only)

Installs `.claude/statusline-command.sh` into the user's global config. In Codex, say it is a Claude Code feature and stop.

1. Tell the user what will change: `~/.claude/statusline-command.sh` and the `statusLine` key of `~/.claude/settings.json` (show its current value if there is one). Both are backed up with a timestamped `.bak` suffix first.
2. Ask for confirmation.
3. Run `bash .agents/scripts/install-statusline.sh`.
4. Report the backup paths it printed, and that Claude Code must be restarted. The statusline uses Nerd Font glyphs, so the terminal font must be one (the root `Brewfile` installs JetBrains Mono Nerd Font).

## Testing the setup scripts

- `MCP_SETUP_ROOT=<scratch dir>` points `mcp-setup.sh` at a disposable workspace; `WORKSPACE_ROOT=<scratch dir>` does the same for the other scripts.
- Run `install-statusline.sh` with `HOME=<scratch dir>` to test it without touching the real `~/.claude`.

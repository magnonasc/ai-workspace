# [my-team] Workspace

A meta-repository that groups all of [my-team]'s repos, organized by team and category, with a ready-made AI agent setup for **Claude Code** and **Codex**: shared rules, skills and MCP configuration. Clone once, ask the agent to clone the repos, work across them from a single root.

Repo directories are gitignored - each developer clones them locally on demand. No commit hashes are pinned; every clone pulls the latest HEAD of each repo's default branch.

See [AGENTS.md](./AGENTS.md) for the full directory layout, the agent workflow and conventions.

## Using this template

1. Create your repo from this template and clone it.
2. Check that git kept the workspace symlinks: see [Git symlinks](#git-symlinks).
3. Open it in Claude Code (`claude`) or Codex (`codex`, and trust the project when asked).
4. Ask the agent to **set up the workspace**, or invoke the skill directly: `/workspace-setup` in Claude Code, `$workspace-setup` in Codex.

The [workspace-setup](./.agents/skills/workspace-setup/SKILL.md) skill checks the symlinks again, then asks for your team name, git org, repos, the teams you work with, your primary language and your MCP servers. It shows the plan and waits for your confirmation, then:

- renames `my-team/` and fills in its `meta.yaml`, `README.md` and `ARCHITECTURE.md`
- sets up or removes `other-teams/`
- updates `.gitignore` to match your folders
- replaces the placeholders in the docs
- writes your MCP servers to both `.mcp.json` (Claude Code) and `.codex/config.toml` (Codex)
- removes this section

It finishes by listing what is still for you to fill in (team links, [ONBOARDING.md](./ONBOARDING.md)) and offers the next steps: installing the tools, configuring MCP credentials and cloning the repos.

## Prerequisites

- [Claude Code](https://claude.com/claude-code) or [Codex](https://developers.openai.com/codex) (or both)
- [Homebrew](https://brew.sh) for the tool installs
- Git access to your org's repos (SSH key or HTTPS credentials matching each team's `git_base`)

The tool list lives in the root `Brewfile` (general) plus an optional `Brewfile` inside each team folder.

## Getting started

1. Clone the workspace and check that git kept its symlinks: see [Git symlinks](#git-symlinks).
2. Open it in your agent: `claude`, or `codex` (trust the project when asked, so it loads `.codex/`).
3. Ask: **"set up my machine for this workspace"**. The [workspace-setup](./.agents/skills/workspace-setup/SKILL.md) skill re-checks the symlinks, installs the Homebrew tools from the root and team `Brewfile`, installs any pinned dev tools, and checks the MCP servers. It asks before installing anything. Entering MCP credentials is the one step it hands back to your terminal, because secrets never go through the chat. It tells you exactly what to run, then you restart the session.
4. Ask: **"clone all the repos"**. The [workspace-repos](./.agents/skills/workspace-repos/SKILL.md) skill clones every repo in parallel by team.

## Git symlinks

The workspace commits four symlinks: `.claude/skills`, `.claude/agents`, `.codex/agents` and `CLAUDE.md`. If git checks them out as plain text files, Claude Code silently loads none of the workspace skills or instructions, including the `workspace-setup` skill that would otherwise catch the problem, and Codex loads no workspace agents. So check this by hand once, right after cloning:

```bash
git config --show-origin core.symlinks   # must be true, or print nothing on macOS/Linux; false breaks the links
ls -la .claude/skills .claude/agents .codex/agents CLAUDE.md   # each must be a link (->), not a small regular file
```

If either check fails, enable symlinks for this repo only and restore the links:

```bash
git config --local core.symlinks true
git checkout -- .claude/skills .claude/agents .codex/agents CLAUDE.md
```

Then restart your agent. On Windows, symlinks also need Developer Mode, and it is simplest to clone with `git clone -c core.symlinks=true <url>`.

## MCP setup

Ask the agent to check the MCP servers: the [workspace-setup](./.agents/skills/workspace-setup/SKILL.md) skill reports what is missing. Credentials never go through the chat, so entering them is the one terminal step it hands back to you, described below. Both tools read their MCP configuration only at launch, so restart the session afterwards (`claude --continue` / `codex resume` brings the conversation back).

### Claude Code

Servers live in `.mcp.json`. Run the setup in your terminal:

```bash
.agents/scripts/mcp-setup.sh          # every server in .mcp.json
.agents/scripts/mcp-setup.sh update   # only servers that are disabled or missing a variable
.agents/scripts/mcp-setup.sh check    # validate only, no prompts or writes
```

The setup walks the servers in `.mcp.json`:

1. Asks whether you want each server (the default is its current state).
2. For each one you keep, asks for the `${VAR}` placeholders it needs. Tokens and passwords are typed without echo, and Enter keeps a value that is already set.
3. Saves them in `.claude/settings.local.json` (gitignored, mode 600): the values under `env`, your choices in `enabledMcpjsonServers` / `disabledMcpjsonServers`. The previous file is kept as `settings.local.json.bkp`.
4. Validates every enabled server and exits with an error when one fails: an HTTP server must answer (no credential is sent), and a stdio server's command must be on `PATH`.

A server in `.mcp.json` wins over one with the same name in your global `~/.claude.json`, so an MCP that works in other folders can still fail here: configure it with the setup script.

### Codex

Servers live under `[mcp_servers]` in `.codex/config.toml`, which Codex loads only for a trusted project. Codex takes secrets from environment variables, so export the ones each server names (`bearer_token_env_var`, `env_vars`, `env_http_headers`) in your shell profile, and set `enabled = true` on the servers you use. `codex mcp list` shows what it loaded.

See [AGENTS.md](./AGENTS.md#mcp-servers) for what each server does.

## Structure

Repos are organized as `<team>/<category>/<repo>`:

| Team | Path |
|---|---|
| [my-team] | `my-team/` |
| [other-team] | `other-teams/other-team/` |

Categories within each team: `web`, `apps`, `libs`, `demos`, `docs`, `infra`, `ai`, `freestyle`. See [AGENTS.md](./AGENTS.md#categories) for how each is defined.

## Skills

Workspace workflows are skills in [.agents/skills/](./.agents/skills), one per area. Ask in plain language and the agent picks the right one, or invoke it directly: `/workspace-repos` in Claude Code, `$workspace-repos` in Codex.

| Skill | What it does |
|---|---|
| [workspace-repos](./.agents/skills/workspace-repos/SKILL.md) | Clone all repos, pull one or all, add a repo to a team's `meta.yaml`, delete local clones (lists what would be lost, asks first) |
| [workspace-prs](./.agents/skills/workspace-prs/SKILL.md) | Your open PRs and PRs waiting for your review, across every cloned repo |
| [workspace-setup](./.agents/skills/workspace-setup/SKILL.md) | Customize a fresh copy of the template, or initialize the workspace after you first clone it: Homebrew prerequisites, pinned dev tools (go, npm, cargo, pipx, uv), MCP server checks, the Claude Code statusline (asks before changing or installing anything) |

Each skill runs scripts in [.agents/scripts/](./.agents/scripts), which also work from a terminal (`bash .agents/scripts/repo.sh clone-all`, ...).

## Statusline (Claude Code)

The workspace ships a recommended Claude Code statusline (`.claude/statusline-command.sh`) showing model, directory, git branch, skills/MCPs in use, token and cache usage, cost, and session time. It is **opt-in** - the workspace does not override your personal statusline. Ask the agent to install the statusline (the [workspace-setup](./.agents/skills/workspace-setup/SKILL.md) skill): it copies the script to `~/.claude/statusline-command.sh` and points your global `~/.claude/settings.json` at it, backing up any existing script and settings first. Restart Claude Code to pick it up.

## Commit hooks

Commits follow [Conventional Commits](./.agents/rules/conventional-commits.md), enforced by commitlint through pre-commit:

```bash
pre-commit install
```

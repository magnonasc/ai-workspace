# AGENTS.md

This is the [my-team] workspace - a meta-repository that groups all team repos, organized by team and category. Repo dirs are local-only (gitignored) and cloned on demand through the [workspace-repos](#skills) skill.

It works with both **Claude Code** and **Codex**: rules, skills, agents and scripts are shared, and each tool only has its own thin config (`.claude/`, `.codex/`). Write instructions here and in `.agents/` tool-neutrally.

See [README.md](./README.md) for setup instructions.

## Rules

**Always apply:**
- **[Communication](./.agents/rules/communication.md)** - tone, conciseness, no fabrication
- **[Commands](./.agents/rules/commands.md)** - explaining commands, destructive warnings, system-wide installs
- **[General code quality](./.agents/rules/code.md)** - language, comments, refactors, unclear actions
- **[Documentation](./.agents/rules/docs.md)** - rule references, code examples, Next Steps, em dashes, emojis, file naming
- **[Git & version control](./.agents/rules/git.md)** - commits (Conventional Commits + [conventional-commits.md](./.agents/rules/conventional-commits.md)), branches, PRs

**Apply when relevant:**
- **[Security](./.agents/rules/security.md)** - secrets, input validation, SQL injection, logging PII, dependencies, cryptography

## Context switching

When you identify from the user's prompt that you need to change context (work in another folder of the workspace), tell the user before doing it, in this form:

```
For processing that request, I'll need to `cd` to [folder path] and read the following files: `AGENTS.md`, `ARCHITECTURE.md`, etc.
```

Replace `[folder path]` with the target folder, and list only the files you will actually read.

## Agents

The workspace ships no subagents. `.agents/agents/` is their single home: `.claude/agents` and `.codex/agents` are both symlinks to it. To add one, put two files there:

- **`<name>.md`** is the definition: YAML frontmatter with `name` and `description`, then the instructions. Claude Code loads it as is; frontmatter fields such as `tools` and `model` are Claude Code options.
- **`<name>.toml`** is the Codex entry point: `name`, `description` and `developer_instructions` telling Codex to read and follow `.agents/agents/<name>.md`, so both tools share one definition.

Each tool reads only its own format from the folder: Claude Code the `.md` files, Codex the `.toml` files.

Write the instructions tool-neutrally, and have them link the rules in `.agents/rules/` rather than repeat them.

## Repo shape

```
workspace/
├── my-team/                    # [my-team]
│   ├── README.md               # what the team owns: repo catalogue, links
│   ├── ARCHITECTURE.md         # high-level design: how the projects fit together and communicate
│   ├── meta.yaml               # team name, git_base, repos by category
│   └── <category>/<repo>/      # cloned repos (gitignored)
├── other-teams/                # [other-teams] grouping folder - see other-teams/README.md
│   └── other-team/             # one folder per team: README.md, ARCHITECTURE.md (integration only), meta.yaml
├── .agents/
│   ├── agents/                 # Subagents, shared by both tools: <name>.md + <name>.toml (none shipped)
│   ├── rules/                  # Agent rules (communication, commands, code, docs, git, security)
│   ├── scripts/                # Bash behind the skills, including mcp-setup.sh
│   └── skills/                 # Workspace skills, read by Codex directly and by Claude Code via .claude/skills
├── .claude/                    # Claude Code only
│   ├── agents -> ../.agents/agents
│   ├── skills -> ../.agents/skills
│   ├── settings.json           # Shared permissions (committed)
│   ├── settings.local.json     # Local overrides and MCP credentials (gitignored)
│   └── statusline-command.sh   # Opt-in statusline (workspace-setup skill)
├── .codex/                     # Codex only (loaded when the project is trusted)
│   ├── agents -> ../.agents/agents
│   └── config.toml             # Approval/sandbox policy and MCP servers
├── .mcp.json                   # Claude Code MCP servers (reads env from settings.local.json)
├── CLAUDE.md -> AGENTS.md      # Claude Code reads CLAUDE.md, Codex reads AGENTS.md
├── Brewfile                    # General Homebrew tools
├── meta.yaml                   # Categories and the common dev tools
├── AGENTS.md
└── README.md
```

## Architecture

Every team folder carries two documents, side by side:

- **`README.md`** - what the team owns: a short description, the repo catalogue and links (tracker, dashboards, docs).
- **`ARCHITECTURE.md`** - the high-level design of the team's projects and how they communicate with each other: each repo's role, a dependency diagram, the runtime flows between them, the contracts and shared identifiers that must agree across repos, and the external services they rely on. For a team under `other-teams/`, it covers only the integration with ours.

When asked anything about a team's repos, services, or infrastructure, read both first:

- [my-team]: [`my-team/README.md`](./my-team/README.md), [`my-team/ARCHITECTURE.md`](./my-team/ARCHITECTURE.md)
- [other-teams]: [`other-teams/README.md`](./other-teams/README.md), then each team's own pair

For a repo that has its own `ARCHITECTURE.md`, read it as well: it covers that repo's internals, while the team-level one covers how the repos fit together. When a change alters how the team's projects depend on or talk to each other (a new repo, API, event, queue or shared identifier), update the team's `ARCHITECTURE.md` in the same piece of work. The rules for both levels are in [docs.md](./.agents/rules/docs.md#team-level-architecture-for-multi-repo-systems).

## Skills

Workspace skills live in `.agents/skills/<name>/SKILL.md`, one per area of work. There are no separate slash commands: skills are the single home for reusable workflows. Codex reads `.agents/skills/` directly (invoke with `$<name>` or `/skills`); Claude Code reads it through the `.claude/skills` symlink (invoke with `/<name>`). Either tool also picks a skill on its own when a request matches its description, so "pull everything for my-team" works without naming one.

| Skill | Covers | Scripts |
|---|---|---|
| [workspace-repos](./.agents/skills/workspace-repos/SKILL.md) | Clone all, update one or all, add a repo, delete local clones; how repos are discovered from `meta.yaml` | `repo.sh` |
| [workspace-prs](./.agents/skills/workspace-prs/SKILL.md) | Your open PRs and PRs waiting for your review, across every cloned repo | `git.sh` |
| [workspace-setup](./.agents/skills/workspace-setup/SKILL.md) | Customizing a fresh copy of the template, Homebrew prerequisites, pinned dev tools, MCP server checks, the Claude Code statusline | `brew-install.sh`, `install-tools.sh`, `mcp-setup.sh`, `install-statusline.sh` |

Each skill checks its arguments, asks for confirmation before anything that installs system-wide, deletes, or touches config outside the workspace, then runs a script in `.agents/scripts/`. The scripts also run directly from a terminal. When adding a workflow, extend the skill whose area it belongs to, or add a new skill for a new area, and add a row here. See [.agents/skills/README.md](./.agents/skills/README.md) for the authoring rules that keep a skill working in both tools.

## Session setup

MCP credentials live in `.claude/settings.local.json` under the `env` key - this file is gitignored. The developer runs `.agents/scripts/mcp-setup.sh` in a terminal before starting Claude Code: it asks which `.mcp.json` servers to use, asks for their variables, saves them there and validates each server (see [README.md](./README.md#mcp-setup.sh)). `mcp-setup.sh update` handles only disabled or incomplete servers. Claude Code reads this file only at launch, so restart a running session after changing it.

Never run `mcp-setup.sh` without `check` from an agent session: it is interactive and asks for secrets, which must not pass through the conversation. The [workspace-setup](#skills) skill validates from inside a session.

Codex does not read `.mcp.json`. It reads `[mcp_servers]` in `.codex/config.toml`, only once the developer trusts the project, and takes tokens from environment variables exported in the shell (`bearer_token_env_var`, `env_vars`, `env_http_headers`). `mcp-setup.sh` does not configure Codex.

### MCP servers

The workspace registers these servers, in `.mcp.json` (Claude Code) and `.codex/config.toml` (Codex):

| Server | Kind | Purpose |
|---|---|---|
| `example` | remote (HTTP) | Placeholder showing a secret bearer token. Replace it with your own servers. Claude Code needs `EXAMPLE_MCP_URL` and `EXAMPLE_MCP_TOKEN`; Codex has the URL in its config (disabled by default) and needs `EXAMPLE_MCP_TOKEN` in the shell. |

Keep this table, `.mcp.json` and `.codex/config.toml` in sync when you add or remove a server.

## Conventions

### Categories

Repos are organized into categories within each team folder. Categories are declared in the root `meta.yaml`; teams may adjust them:

| Category | Description |
|---|---|
| `web` | Deployed web services and APIs |
| `apps` | Desktop and CLI applications installed on developer machines |
| `libs` | Shared libraries and SDKs |
| `demos` | Runnable demo, example, and reference applications |
| `docs` | Documentation sites and internal knowledge bases |
| `infra` | Infrastructure, deployment and cluster configuration |
| `ai` | AI skill/plugin marketplaces and Model Context Protocol servers |
| `freestyle` | Everything else - tools, scripts, planning repos |

### meta.yaml

There is no single workspace-wide repo registry - each team folder has its own `meta.yaml` (e.g. `my-team/meta.yaml`) with:

- `team:` - the team's name.
- `git_base:` - clone URL prefix; each repo clones from `<git_base>/<repo>.git`.
- `repos:` - a map from category name to a plain list of repo names, e.g. `web: [my-service, my-api]`. The local folder for each is always the bare repo name.
- `tools:` (optional) - pinned dev tools beyond the root `meta.yaml` common set, as installer (`go`, `npm`, `cargo`, `pipx`, `uv`) -> specs.

### Adding a new repo

Ask the agent to add it (the [workspace-repos](#skills) skill): it adds the repo name under the right category in the team's `meta.yaml`, clones it, and reminds you to commit the `meta.yaml` change.

### Adding a new team

1. Copy `my-team/` (or `other-teams/other-team/` for a grouped team) to the new folder and edit its `meta.yaml`, `README.md` and `ARCHITECTURE.md`.
2. Add the folder's clone pattern to `.gitignore` (`<team>/*/*/`, or `<group>/*/*/*/` for a grouped team).
3. Add both documents to the [Architecture](#architecture) list above.

### Repo dirs are local-only

Cloned repos under the team folders are gitignored (see `.gitignore`); only each team's `meta.yaml`, `README.md`, `ARCHITECTURE.md` and optional `Brewfile` are committed. Each developer clones the workspace and runs the clone-all operation of the [workspace-repos](#skills) skill to get the repos locally. No commit hashes are pinned - every clone takes the latest HEAD of each repo's default branch.

### Symlinks

**Important:** this workspace relies on committed symlinks (`.claude/agents`, `.claude/skills`, `.codex/agents`, `CLAUDE.md`). With `core.symlinks=false`, git checks each one out as a plain text file holding the link target, and the tools silently stop loading what is behind it: Claude Code loses the skills, agents and instructions, Codex loses the agents. Codex reads `AGENTS.md` and `.agents/skills/` directly, so those keep working there.

Whenever you create, move or check out a symlink, first run `git config --show-origin core.symlinks`. It must print `true`. If it prints `false` (a global `~/.gitconfig` setting can cause it), run `git config --local core.symlinks true` in this repo, then recreate any symlink that became a text file (`ls -la` shows `-rw-` and a few bytes instead of `lrwxr-xr-x`) with `ln -sfn <target> <link>`. Do not change the user's global git config without asking.

### Worktrees

When creating a git worktree for a repo, place it as a sibling of that repo's directory, named `<repo>-worktrees/`, with one subfolder per worktree - not inside the repo's own `.claude/worktrees/` subfolder. For example, for `my-service`:

```
my-team/web/
├── my-service/
└── my-service-worktrees/
    └── <branch-name>/
```

Sibling dirs are already covered by the existing gitignore patterns, same as the repo dirs themselves.

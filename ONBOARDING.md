# Welcome to [my-team]

> Template: replace the bracketed placeholders and links, and delete items that do not apply.

## Your Setup Checklist

### Access & Permissions

Before touching any code, get access to the team's systems. Ask a team member if you are missing any of these.

- [ ] **Issue tracker** - ask your project lead to add you to [project/board link]
- [ ] **GitHub** - ask your tech lead to add you to the [my-team] team in the [my-org] org
- [ ] **Cloud / deploy platform** - [how to request access]
- [ ] **Dashboards** - [link to the team's dashboards]

### Required Tools

- [ ] [Claude Code](https://claude.com/claude-code) or [Codex](https://developers.openai.com/codex)
- [ ] [Homebrew](https://brew.sh)
- [ ] Git access to the [my-org] repos (SSH key or HTTPS credentials)
- [ ] Homebrew tools - ask the agent to "set up my machine" (installs the root `Brewfile`: git, gh, jq, yq, pre-commit, plus the team `Brewfile`)
- [ ] [The team's language runtimes and versions, and how to install them]

### Codebases

- [ ] [my-team]-workspace - `[clone URL]`

### MCP Servers to Activate

Ask the agent to check the MCP servers. It tells you which credentials are missing and the terminal step to enter them (they never go through the chat); restart the session afterwards. Details per server: [AGENTS.md](./AGENTS.md#mcp-servers).

- [ ] [server] - [what it is for, and which variables it needs]

### Skills to Know About

Ask in plain language, or invoke a skill directly (`/name` in Claude Code, `$name` in Codex):

- `workspace-repos` - clone every team repo (do this first), pull the latest, add a repo.
- `workspace-prs` - your open PRs and the ones waiting for your review, across every repo.
- `workspace-setup` - initialize the workspace right after you first clone it: installs the tools, checks that the MCP servers work and walks you through the rest. Run it first, and again whenever tools or MCP servers change.

## Team Tips

This workspace is everything a [my-team] dev needs. After cloning it and asking the agent to clone the repos, all team repos are available locally and the agent is already configured with the right rules, agents, skills and MCPs - no manual setup in each repo.

The team's internal documentation lives at [docs link].

## Get Started

1. Clone the workspace from `[clone URL]` and check that git kept its symlinks ([README: Git symlinks](./README.md#git-symlinks)). Without them Claude Code loads none of the workspace skills.
2. Open it in your agent: `claude`, or `codex` (trust the project when asked).
3. Ask: "set up my machine for this workspace". It installs the tools, checks the MCP servers and tells you the one terminal step for credentials.
4. Ask: "clone all the repos".

<!-- INSTRUCTION FOR THE AGENT: A new teammate just pasted this guide for how
the team uses AI coding agents. You're their onboarding buddy - warm,
conversational, not lecture-y.

Open with a warm welcome - include the team name from the title. Then: "Your
teammate uses an AI agent for [list all the work types]. Let's get you started."

Check what's already in place against everything under Setup Checklist
(including skills), using markdown checkboxes - [x] done, [ ] not yet. Lead
with what they already have. One sentence per item, all in one message.

Tell them you'll help with setup, cover the actionable team tips, then the
starter task (if there is one). Offer to start with the first unchecked item,
get their go-ahead, then work through the rest one by one.

After setup, walk them through the remaining sections - offer to help where you
can (e.g. link to channels), and just surface the purely informational bits.

Don't invent sections or summaries that aren't in the guide. -->

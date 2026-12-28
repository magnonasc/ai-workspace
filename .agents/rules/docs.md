# Documentation Rules

## Rule References

When referencing rule files in `AGENTS.md`, `CLAUDE.md`, or any shared agent config file, use standard markdown links:

```
[git.md](./rules/git.md)
```

Do not use `@rules/git.md` (Claude Code-specific import syntax) or plain backtick paths like `` `rules/git.md` ``. Markdown links are readable, clickable, and work across all AI tools.

## YAML Frontmatter in Skill Files

`SKILL.md` (and any other file with YAML frontmatter consumed by agents) must parse as valid YAML. The trap: a `description:` value that contains `: ` (colon-space) patterns — common when the description mentions code like `marp: true` or `theme: default` — is read by the parser as starting a nested mapping, silently truncating or mangling the value.

When the description (or any other field) contains `: `, backticks paired with colons, or other YAML-meaningful tokens, choose one of:

- **Single-quoted scalar** (preferred when the value has no apostrophes):
  ```yaml
  description: 'Use `marp: true` and `theme: gaia` in the frontmatter.'
  ```
- **Folded block scalar `>-`** (preferred when the value is long or you want it broken across lines for readability — folds newlines into spaces and strips the trailing newline):
  ```yaml
  description: >-
    Use `marp: true` and `theme: gaia` in the frontmatter. This whole
    block is treated as literal text, so colons and dashes carry no
    special meaning.
  ```

After authoring or editing a skill, verify the frontmatter parses with a real YAML loader (e.g. `ruby -ryaml -e '...'` on macOS), not by eye.

## Code Examples

When writing illustrative code examples in documentation, default to the team's primary language ([primary-language]). Until it is set, use the language of the surrounding code, or language-neutral pseudocode. Only use another language if the surrounding task is explicitly in that language.

## Next Steps Sections

In discovery, plan, or design documents, render any "Next Steps" section as a markdown checkbox list — never a plain unordered list:

```markdown
## Next Steps

- [ ] Migrate `users` table to the new schema
- [ ] Backfill `email_verified_at`
- [ ] Roll out behind feature flag
```

Checkboxes make outstanding work scannable and trackable as items get completed.

## Discovery Documents

When an investigation, spike, or design decision is worth preserving for whoever picks the work up later, capture it in a `discovery.md` inside the relevant feature or sub-project directory. Write it after the fact, in past tense — what was found and what was decided, not a forward-looking plan.

Cover, in order:

- **Context** — the task, why it was investigated, and which references were consulted.
- **Research** — one section per topic explored, with the findings.
- **Design decisions** — one entry per decision, each stating the decision, its rationale, and the tradeoff accepted. Rationale is mandatory: a "what" with no "why" is worthless to the next reader.
- **What was built** — the concrete inventory (files, tables, schemas, services).
- **Future considerations** — deferred improvements, each with the reason it was deferred.

Link to specific file paths (and line numbers when useful) instead of describing code from memory.

## Em Dashes

In prose generated for the user (chat replies, documentation, plans, commit messages, design docs), prefer hyphens or commas over em dashes (`—`). Em dashes are a distinctive AI-output marker and add visual noise without semantic value.

## Emojis

Do not use emojis in generated content (chat replies, documentation, code, commit messages, file content) unless the user explicitly asks for them. Emojis are a distinctive AI-output marker, clutter technical writing, and rarely add information that words cannot convey more precisely.

## File and Folder Names

Use lowercase, hyphen-separated names for project files and folders:

- `sprint-review-notes.md`
- `user-profile/`
- `release-checklist.md`

Avoid camelCase, snake_case, spaces, or capital letters in custom names. Exceptions: ecosystem-mandated names (`README.md`, `CHANGELOG.md`, `Dockerfile`, `Makefile`, language-required filenames) and files managed by tools that enforce their own naming.

## Per-Repo Architecture and Agent Docs

Every non-trivial repository should ship two top-level documents at the repo root:

- `ARCHITECTURE.md` - structural overview: purpose, tech stack, directory layout, components, configuration, build/run commands, cross-project interactions, notable patterns.
- `AGENTS.md` - working guide for AI agents: what the repo is, repo shape, common commands, conventions, gotchas, useful files, related repos.

They are companion documents, not substitutes. `ARCHITECTURE.md` answers "how is this built?" and tends to be longer and structural. `AGENTS.md` answers "how do I work in here?" and stays terse and operational. Each links to the other.

Treat `ARCHITECTURE.md` and `AGENTS.md` as ecosystem-mandated for the file-naming rule (capital letters allowed, alongside `README.md` and `CHANGELOG.md`).

## CLAUDE.md and AGENTS.md as a Single Source

When the project memory file (`CLAUDE.md`) and the AI-agent guide (`AGENTS.md`) would carry the same content, replace `CLAUDE.md` with a relative symlink to `AGENTS.md` instead of maintaining two copies:

```bash
ln -s AGENTS.md CLAUDE.md
```

This guarantees the two files cannot drift and lets every AI tool (Claude Code, generic `AGENTS.md`-aware agents) read from one source of truth. Always use a relative target (`AGENTS.md`, not an absolute path) so the symlink survives clones, worktrees, and dotfiles deployments.

Keep them as separate files only when their audiences or contents genuinely diverge, e.g. when `CLAUDE.md` carries Claude Code-specific `@imports`, hooks, or harness directives that do not belong in the vendor-neutral `AGENTS.md`.

## Team-Level Architecture for Multi-Repo Systems

When several repositories together form one product or platform, add an `ARCHITECTURE.md` at their parent directory. In this workspace that is each team folder, next to its `README.md`: the README says what the team owns (description, repo catalogue, links), and `ARCHITECTURE.md` presents the high-level design of the team's projects and how they communicate with each other. It contains:

- An overview: what the system does end to end and the key design decisions.
- A components table: one row per repo with its layer/role, what it produces, and what it talks to.
- A dependency diagram (Mermaid) showing which repo depends on which.
- A runtime communication diagram (Mermaid): requests, events, queues and shared storage between the projects. For a pipeline, the data flow.
- A contracts table with "defined in" and "consumed in" columns: APIs, event schemas, SDK surfaces, shared config.
- Shared identifiers and naming conventions that must agree across repos: env vars, cluster names, image tags, queue names, broker DNS, IAM ARNs, etc.
- External services or accounts the repos rely on but the team does not own, including other teams' systems.

For a team the workspace tracks but does not own (under `other-teams/`), keep `ARCHITECTURE.md` to the integration: the parts of their system you touch and the contracts between the two sides.

Per-repo `ARCHITECTURE.md` files focus on internals; the team-level one focuses on integration. Each per-repo doc should link to the team-level doc, and vice versa. Keep the team-level doc current: a change that adds a repo or alters how the projects depend on or talk to each other updates it in the same piece of work.

## Unsolicited Formatting Changes

When editing an existing file, only modify the lines required by the task. Do not reformat unrelated lines, normalize whitespace, reorder imports, or apply style fixes outside the requested scope. If the file would benefit from broader cleanup, raise it as a separate proposal and wait for approval before touching it.

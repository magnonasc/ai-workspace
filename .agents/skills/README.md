# Workspace skills

This folder holds the workspace's local skills, one folder per skill as `<name>/SKILL.md`. It is the single home for reusable workflows, shared by both tools:

- **Codex** scans `.agents/skills/` directly. Invoke a skill with `$<name>` or pick one from `/skills`.
- **Claude Code** reads it through the `.claude/skills` symlink. Invoke a skill with `/<name>`.

Either tool can also choose a skill on its own when a request matches its `description`.

Keep the frontmatter to `name` (matching the folder name) and `description`, the two fields both tools document. Arguments come from the request text, so write "the arguments given with the request" instead of a tool-specific placeholder such as `$ARGUMENTS`.

When adding a skill, also add a row to the Skills table in [AGENTS.md](../../AGENTS.md#skills).

The symlink needs `core.symlinks=true`; see the Symlinks section of AGENTS.md.

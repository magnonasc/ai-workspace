# Brewfile (root, general)
#
# Only what the workspace itself needs, whatever your stack. Language runtimes,
# version managers, containers and other stack-specific tools belong in each
# team's own Brewfile (see my-team/Brewfile).
#
# Usage:
#   bash .agents/scripts/brew-install.sh my-team   # this file + one team (recommended)
#   bash .agents/scripts/brew-install.sh --all     # this file + every team
#   brew bundle                                    # this file only
# or ask the agent to set up the machine (workspace-setup skill).

# ---- Workspace tooling ----
brew "git"
brew "gh"              # GitHub CLI: workspace-prs skill (.agents/scripts/git.sh)
brew "jq"              # .agents/scripts/mcp-setup.sh, install-statusline.sh
brew "yq"              # mikefarah yq: reads the meta.yaml files in .agents/scripts/*.sh
brew "pre-commit"      # .pre-commit-config.yaml (commitlint)

# ---- Fonts ----
# Nerd Font glyphs for the Claude Code statusline (.claude/statusline-command.sh).
# Set it as the terminal font or the glyphs render as boxes.
cask "font-jetbrains-mono-nerd-font"

#!/usr/bin/env bash
# Backs the workspace-setup skill: copies the workspace statusline into ~/.claude and
# points the global Claude Code settings at it, backing up both first.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

command -v jq >/dev/null 2>&1 || die "jq is required: brew install jq"
root=$(resolve_root)
src="$root/.claude/statusline-command.sh"
dest="$HOME/.claude/statusline-command.sh"
settings="$HOME/.claude/settings.json"
[ -f "$src" ] || die "missing $src"

mkdir -p "$HOME/.claude"
stamp=$(date +%Y%m%d%H%M%S)
if [ -f "$dest" ] && ! diff -q "$src" "$dest" >/dev/null 2>&1; then
    cp "$dest" "$dest.bak.$stamp"
    echo "Backed up existing script to $dest.bak.$stamp"
fi
cp "$src" "$dest"
chmod +x "$dest"
echo "Installed statusline script to $dest"

cmd="bash $dest"
if [ -f "$settings" ]; then
    cp "$settings" "$settings.bak.$stamp"
    tmp=$(mktemp)
    jq --arg cmd "$cmd" '.statusLine = {type: "command", command: $cmd}' "$settings" >"$tmp" && mv "$tmp" "$settings"
    echo "Backed up existing settings to $settings.bak.$stamp"
else
    jq -n --arg cmd "$cmd" '{statusLine: {type: "command", command: $cmd}}' >"$settings"
fi
echo "Set statusLine in $settings. Restart Claude Code to pick it up."

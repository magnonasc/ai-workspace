#!/usr/bin/env bash
# Backs the workspace-setup skill: installs the root Brewfile plus one team folder's
# Brewfile, or every team's with --all.
# Usage: brew-install.sh <team folder> | --all
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[ "$#" -eq 1 ] || die "usage: brew-install.sh <team folder> | --all"
command -v brew >/dev/null 2>&1 || die "Homebrew is required: https://brew.sh"
root=$(resolve_root)
cd -- "$root"

case $1 in
    --all)
        brew bundle --file=Brewfile
        for f in */Brewfile */*/Brewfile; do
            [ -f "$f" ] || continue
            brew bundle --file="$f"
        done
        ;;
    *)
        validate_repo_path "$1"
        [ -d "$1" ] && [ ! -L "$1" ] || die "unknown team folder '$1'"
        brew bundle --file=Brewfile
        if [ -f "$1/Brewfile" ]; then brew bundle --file="$1/Brewfile"; fi
        ;;
esac

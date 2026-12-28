#!/usr/bin/env bash
# Backs the workspace-setup skill: installs the pinned dev tools declared under
# `tools:` in the root meta.yaml plus one team's extras.
# Usage: install-tools.sh <installer>|all [team]
# `tools:` maps an installer to a list of pinned specs, e.g.
#   tools:
#     go: [github.com/go-delve/delve/cmd/dlv@v1.28.0]
#     uv: [ruff==0.17.8]
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# The only installers this script runs, and the version marker their specs must
# carry: "@" for <package>@<version>, "==" for <package>==<version>.
INSTALLERS="go npm cargo pipx uv"
marker_of() {
    case $1 in
        go | npm | cargo) echo '@' ;;
        pipx | uv) echo '==' ;;
    esac
}

# Runs one install. Specs never start with "-" (check_spec), so each one is a
# plain positional argument for every installer.
install_one() {
    local installer=$1 spec=$2
    case $installer in
        go) go install "$spec" ;;
        npm) npm install -g "$spec" ;;
        cargo) cargo install "$spec" ;;
        pipx) pipx install "$spec" ;;
        uv) uv tool install "$spec" ;;
    esac
}

usage() { die "usage: install-tools.sh <installer>|all [team]  (installers: $INSTALLERS)"; }

[ "$#" -ge 1 ] && [ "$#" -le 2 ] || usage
want=$1
team=${2:-}
case " $INSTALLERS all " in *" $want "*) ;; *) usage ;; esac
require_yq
root=$(resolve_root)

# Prints "<installer>\t<spec>" for every tool of one meta.yaml. The structure is
# validated before it is flattened: tools is a map of known installers to lists
# of single-line strings, so one YAML value can never become several installs.
tools_of() {
    local file=$1 tag bad keys key
    tag=$(yq -r '.tools | tag' "$file" 2>/dev/null) || die "reading $file"
    case $tag in '!!null' | '!!map') ;; *) die "$file: invalid configuration: tools must map installers to lists of specs" ;; esac
    keys=$(yq -r '.tools // {} | keys | .[]' "$file") || die "reading $file"
    while IFS= read -r key; do
        [ -n "$key" ] || continue
        case " $INSTALLERS " in *" $key "*) ;; *) die "$file: unknown installer '$key' under tools (supported: $INSTALLERS)" ;; esac
    done <<<"$keys"
    bad=$(yq -r '[.tools // {} | .[] | select(tag != "!!seq" and tag != "!!null")] | length' "$file" 2>/dev/null) || die "reading $file"
    [ "$bad" = 0 ] || die "$file: invalid configuration: every installer under tools must hold a list of specs"
    bad=$(yq -r '[.tools // {} | .[] | select(tag == "!!seq") | .[] | select(tag != "!!str" or test("[\\x00-\\x1f\\x7f]"))] | length' "$file" 2>/dev/null) ||
        die "reading $file"
    [ "$bad" = 0 ] || die "$file: invalid configuration: tool specs must be strings without control characters"
    yq -r '.tools // {} | to_entries | .[] | .key as $i | (.value // [])[] | [$i, .] | @tsv' "$file" || die "reading $file"
}

# A spec starting with "-" would be read as a flag, and an unpinned one would
# install whatever is latest that day.
check_spec() {
    local installer=$1 spec=$2 marker
    case $spec in '' | -* | *[[:space:]]*) die "invalid $installer tool spec '$spec'" ;; esac
    marker=$(marker_of "$installer")
    # ${spec#?} skips a leading "@", which starts a scoped npm package name.
    case ${spec#?} in *"$marker"?*) ;; *) die "$installer tool spec '$spec' is not pinned: use <package>$marker<version>" ;; esac
}

# Every read below is a checked assignment: a configuration failure must stop
# the command before anything is installed.
lines=$(tools_of "$root/meta.yaml") || exit 1
if [ -n "$team" ]; then
    found=0
    files=$(find_team_files "$root") || exit 1
    while IFS= read -r file; do
        [ -n "$file" ] || continue
        name=$(yq -r '.team // ""' "$file") || die "reading $file"
        if [ "$name" = "$team" ]; then
            found=1
            team_lines=$(tools_of "$file") || exit 1
            lines=$(printf '%s\n%s' "$lines" "$team_lines")
            break
        fi
    done <<<"$files"
    [ "$found" -eq 1 ] || die "unknown team '$team'"
fi
if [ "$want" != all ]; then
    lines=$(printf '%s\n' "$lines" | W=$want awk -F'\t' '$1 == ENVIRON["W"]')
fi

# Validate every spec, and that every installer needed is on PATH, before the first install.
needed=""
while IFS=$'\t' read -r installer spec; do
    [ -n "$installer" ] || continue
    check_spec "$installer" "$spec"
    case " $needed " in *" $installer "*) ;; *) needed="$needed $installer" ;; esac
done <<<"$lines"
for installer in $needed; do
    command -v "$installer" >/dev/null 2>&1 || die "$installer is not on PATH; install it first (e.g. in a Brewfile) or drop its tools"
done
if [ -z "$needed" ]; then
    [ "$want" = all ] && scope="" || scope=" for $want"
    echo "No tools declared${scope}${team:+ (team '$team')}."
    exit 0
fi

while IFS=$'\t' read -r installer spec; do
    [ -n "$installer" ] || continue
    echo "==> $installer: $spec"
    install_one "$installer" "$spec"
done <<<"$lines"

#!/usr/bin/env bash
# Backs the workspace-repos skill: clone-all, update, update-all, cleanup and add.
# Usage: repo.sh clone-all [team] | update <project> | update-all [team]
#        | cleanup [team] | add <app> [category]
# [team] matches any path segment of a repo path exactly.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# Prints a FAIL line and fails when a component of the repo path is a symlink.
# Every mutating callback runs this first: a symlinked category or repo dir
# would send the write or delete outside the workspace.
confine() {
    local root=$1 path=$2 link
    link=$(find_symlink_component "$root" "$path")
    if [ -n "$link" ]; then
        echo "FAIL $path: $link is a symlink, refusing to touch it"
        return 1
    fi
}

# Prints the git_base of the team that owns repo path "$2" (its meta.yaml sits
# two segments above the repo: <team dir>/<category>/<app>), trailing "/" removed.
team_git_base() {
    local root=$1 path=$2 base
    base=$(yq -r '.git_base // ""' "$root/${path%/*/*}/meta.yaml") || return 1
    printf '%s\n' "${base%/}"
}

# Clone one repo with `git clone <git_base>/<app>.git`. Already cloned repos are skipped.
# NOTE: run_by_team calls these callbacks on the left of `||`, which disables
# errexit inside them, so every step that can fail is checked explicitly.
clone_repo() {
    local root=$1 path=$2 app=$3 dest category_dir base out
    dest=$(repo_dest "$root" "$path") || return 1
    confine "$root" "$path" || return 1
    if [ -e "$dest/.git" ]; then
        echo "skip $path (already cloned)"
        return 0
    fi
    if ! base=$(team_git_base "$root" "$path"); then
        echo "FAIL $path: cannot read git_base from its team meta.yaml"
        return 1
    fi
    case $base in
        '') echo "FAIL $path: its team meta.yaml has no git_base"; return 1 ;;
        -*) echo "FAIL $path: git_base must not start with '-'"; return 1 ;;
    esac
    echo "Cloning $path"
    category_dir=${dest%/*}
    if ! mkdir -p -- "$category_dir"; then
        echo "FAIL $path: cannot create $category_dir"
        return 1
    fi
    if ! out=$(git clone --quiet -- "$base/$app.git" "$dest" </dev/null 2>&1); then
        echo "FAIL $path: $(printf '%s\n' "$out" | first_line)"
        return 1
    fi
    echo "ok $path"
}

update_repo() {
    local root=$1 path=$2 dest out
    dest=$(repo_dest "$root" "$path") || return 1
    confine "$root" "$path" || return 1
    # Without this check git would walk up and pull the workspace itself.
    if [ ! -e "$dest/.git" ]; then
        echo "FAIL $path: not cloned"
        return 1
    fi
    echo "Updating $path"
    if ! out=$(git -C "$dest" pull --quiet 2>&1); then
        echo "FAIL $path: $(printf '%s\n' "$out" | first_line)"
        return 1
    fi
    echo "ok $path"
}

delete_repo() {
    local root=$1 path=$2 dest
    dest=$(repo_dest "$root" "$path") || return 1
    confine "$root" "$path" || return 1
    echo "Deleting $path"
    if ! rm -rf -- "$dest"; then
        echo "FAIL $path: could not delete $dest"
        return 1
    fi
    echo "ok $path"
}

# Run "$2" over the repos in "$3" by team; nothing to do is not an error.
run_all() {
    local root=$1 fn=$2 lines=$3
    if [ -z "$lines" ]; then
        echo "No repositories matched."
        return 0
    fi
    run_by_team "$root" "$fn" "$lines"
}

usage() {
    echo "usage: repo.sh clone-all [team] | update <project> | update-all [team] | cleanup [team] | add <app> [category]" >&2
    exit 1
}

# Fails unless "$1" arguments are left, counted from "$2".
want_args() {
    local max=$1 cmd=$2
    shift 2
    [ "$#" -le "$max" ] || die "$cmd: too many arguments: $*"
}

main() {
    [ "$#" -ge 1 ] || usage
    local cmd=$1 root lines
    shift
    require_yq
    root=$(resolve_root)
    case $cmd in
        clone-all)
            want_args 1 "$cmd" "$@"
            lines=$(discover_repos "$root" | filter_segment "${1:-}")
            run_all "$root" clone_repo "$lines"
            ;;
        update)
            want_args 1 "$cmd" "$@"
            [ -n "${1:-}" ] || die "update: missing required <project> argument"
            # ENVIRON, not awk -v: -v would interpret backslash escapes in the value.
            lines=$(discover_repos "$root" | P=$1 awk -F'\t' '$1 == ENVIRON["P"]')
            [ -n "$lines" ] || die "no repo entry found for '$1'"
            IFS=$'\t' read -r path _ <<<"$lines"
            update_repo "$root" "$path"
            ;;
        update-all)
            want_args 1 "$cmd" "$@"
            lines=$(discover_repos "$root" | filter_segment "${1:-}" | filter_cloned "$root")
            run_all "$root" update_repo "$lines"
            ;;
        cleanup)
            want_args 1 "$cmd" "$@"
            lines=$(discover_repos "$root" | filter_segment "${1:-}" | filter_cloned "$root")
            if [ -z "${1:-}" ]; then
                printf 'This will delete all cloned repos. Continue? [y/N] '
            else
                printf 'This will delete all cloned repos matching team "%s". Continue? [y/N] ' "$1"
            fi
            local answer=""
            read -r answer || true
            if [ "$answer" != y ] && [ "$answer" != Y ]; then
                echo "Aborted."
                exit 0
            fi
            run_all "$root" delete_repo "$lines"
            ;;
        add)
            want_args 2 "$cmd" "$@"
            local want=${1:-} category=${2:-} cats
            [ -n "$want" ] || die "add: missing required <app> argument"
            if [ -n "$category" ]; then
                # Captured first: grep -q exiting early would SIGPIPE yq under pipefail.
                cats=$(yq -r '.categories // [] | .[]' "$root/meta.yaml")
                printf '%s\n' "$cats" | grep -Fxq -- "$category" ||
                    die "add: category '$category' is not declared in the root meta.yaml categories"
            fi
            lines=$(discover_repos "$root" | A=$want C=$category awk -F'\t' \
                '!seen && $2 == ENVIRON["A"] && (ENVIRON["C"] == "" || index($1, "/" ENVIRON["C"] "/")) { print; seen = 1 }')
            if [ -z "$lines" ]; then
                echo "error: no entry found for app '$want'" >&2
                echo "Add it under \"repos: ${category:-<category>}:\" in the team's meta.yaml first, then re-run." >&2
                exit 1
            fi
            IFS=$'\t' read -r path app _ <<<"$lines"
            clone_repo "$root" "$path" "$app"
            ;;
        *) usage ;;
    esac
}

main "$@"

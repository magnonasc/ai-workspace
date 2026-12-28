#!/usr/bin/env bash
# Backs the workspace-prs skill. Read-only: one `gh pr list`
# per cloned repo, sequentially.
# Usage: git.sh my-prs|pending-reviews [team] [repo]
# [team] matches a path prefix, [repo] a substring of the repo name.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# gh pr list for one cloned repo, run inside it so gh resolves the GitHub repo
# from its own remote. Output goes to $OUT.
gh_pr_list() {
    local dir=$1 err rc=0
    shift
    err=$(mktemp)
    OUT=$(cd -- "$dir" && gh pr list "$@" 2>"$err") || rc=$?
    if [ "$rc" -ne 0 ]; then
        OUT=$(first_line <"$err")
    fi
    rm -f -- "$err"
    return "$rc"
}

# scan <root> <empty message> <gh args...>: reads repo lines on stdin.
scan() {
    local root=$1 empty=$2 path _app _t rows found=0 failed=0
    shift 2
    while IFS=$'\t' read -r path _app _t; do
        [ -n "$path" ] || continue
        if ! gh_pr_list "$(repo_dest "$root" "$path")" "$@"; then
            echo "FAIL $path: $OUT"
            failed=$((failed + 1))
            continue
        fi
        [ -n "$OUT" ] || continue
        found=1
        echo "$path"
        rows=$(printf '%s\n' "$OUT" | LC_ALL=C tr -d '\000-\010\013-\037\177')
        printf '%s\n' "$rows" | sed 's/^/  /'
    done
    if [ "$failed" -gt 0 ]; then
        echo "$failed repo(s) failed to scan."
        return 1
    fi
    [ "$found" -eq 1 ] || echo "$empty"
}

main() {
    [ "$#" -ge 1 ] || die "usage: git.sh my-prs|pending-reviews [team] [repo]"
    local cmd=$1 root
    shift
    [ "$#" -le 2 ] || die "$cmd: too many arguments: $*"
    command -v gh >/dev/null 2>&1 || die "gh is required: brew install gh"
    require_yq
    root=$(resolve_root)
    local repos
    repos=$(discover_repos "$root" | filter_prefix_substring "${1:-}" "${2:-}" | filter_cloned "$root")
    case $cmd in
        my-prs)
            scan "$root" "No open PRs found." --author @me --state open --json title,url,createdAt \
                --jq '.[] | "\(.title)  \(.url)  \(.createdAt)"' <<<"$repos"
            ;;
        pending-reviews)
            scan "$root" "No pending reviews found." --search "review-requested:@me" --state open \
                --json title,url,createdAt,author \
                --jq '.[] | "\(.title)  \(.url)  \(.createdAt)  (requested by \(.author.login))"' <<<"$repos"
            ;;
        *) die "unknown command: $cmd" ;;
    esac
}

main "$@"

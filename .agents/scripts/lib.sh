# shellcheck shell=bash
# Shared helpers sourced by repo.sh, git.sh and install-tools.sh.
# Bash 3.2 compatible (macOS default). Every value read from a meta.yaml or from
# the command line is untrusted: it is validated, always quoted, never eval'd
# and always passed after `--` to git and gh.

set -euo pipefail

die() {
    echo "error: $*" >&2
    exit 1
}

# Absolute workspace root. WORKSPACE_ROOT is a testing knob: it points the
# mutating commands (update, update-all, cleanup, add, clone-all) at a scratch
# directory instead of the real workspace.
resolve_root() {
    local root=${WORKSPACE_ROOT:-}
    if [ -z "$root" ]; then
        root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)
    fi
    [ -d "$root" ] || die "workspace root '$root' is not a directory"
    (cd "$root" && pwd -P)
}

require_yq() {
    command -v yq >/dev/null 2>&1 || die "yq (mikefarah) is required to read meta.yaml files: brew install yq"
    yq --version 2>&1 | grep -q mikefarah || die "yq on PATH is not mikefarah/yq (the Go one): brew install yq"
}

# Names that end up in paths, command lines or terminal output. The leading
# alphanumeric rules out flags ("-x"), "." and "..".
valid_name() {
    local LC_ALL=C
    case $1 in
        '' | [!A-Za-z0-9]* | *[!A-Za-z0-9._-]*) return 1 ;;
    esac
    return 0
}

# True when "$1" holds a control character (tab, newline, CR, ...). Those are
# the record delimiters of discover_repos, so they can never be part of a value.
has_control() {
    local LC_ALL=C
    case $1 in *[[:cntrl:]]*) return 0 ;; esac
    return 1
}

# Fails when any scalar the repo discovery serializes (team, git base, category
# names, app names, root categories) holds a control character. Checked on the
# structured YAML value, before it becomes a tab/newline-delimited record.
reject_control_scalars() {
    local file=$1 bad
    bad=$(yq -r '[[.team, .git_base, .categories, .repos, (.repos | select(tag == "!!map") | keys)] | .. | select(kind == "scalar") | tostring | select(test("[\\x00-\\x1f\\x7f]"))] | length' "$file" 2>/dev/null) ||
        die "reading $file"
    [ "$bad" = 0 ] || die "$file: a team, git_base, category or app value contains a control character (tab or newline)"
}

# Prints the first component of "$2" (relative to "$1", from the top down) that
# is a symlink, or nothing. A path that does not exist yet is fine.
find_symlink_component() {
    local root=$1 path=$2 cur seg rest
    cur=$root
    rest=$path
    while [ -n "$rest" ]; do
        seg=${rest%%/*}
        if [ "$seg" = "$rest" ]; then rest=""; else rest=${rest#*/}; fi
        cur="$cur/$seg"
        if [ -L "$cur" ]; then
            printf '%s\n' "${cur#"$root"/}"
            return 0
        fi
        [ -e "$cur" ] || return 0
    done
}

# A repo path is relative, with no empty, "." or ".." segment.
validate_repo_path() {
    local path=$1
    [ -n "$path" ] || die "empty repo path"
    case $path in /*) die "repo path '$path' is absolute" ;; esac
    case "/$path/" in
        *//* | */./* | */../*) die "repo path '$path' has an invalid segment" ;;
    esac
}

# First non-empty line of stdin, control characters stripped (the text comes
# from subprocesses and PR titles, so it must not reach the terminal raw).
first_line() {
    LC_ALL=C tr -d '\000-\010\013-\037\177' | awk 'NF { print; exit }'
}

is_team_meta() {
    local team
    [ -f "$1" ] || return 1
    team=$(yq -r '.team // ""' "$1" 2>/dev/null) || return 1
    [ -n "$team" ]
}

# Path of every team meta.yaml, sorted: depth 1 ("my-team/meta.yaml") or depth 2
# under a grouping folder ("other-teams/other-team/meta.yaml"). A
# meta.yaml only counts with a non-empty `team:`. Symlinked dirs and dot dirs
# are skipped. The paths are newline-delimited, so a team path holding a control
# character (newline, tab, CR, ...) fails here, before anything is printed:
# callers must capture the output with a checked assignment, never read it
# through a process substitution, which would hide that failure.
find_team_files() {
    local root=$1 d1 d2 meta
    for d1 in "$root"/*/; do
        d1=${d1%/}
        [ -d "$d1" ] && [ ! -L "$d1" ] || continue
        if is_team_meta "$d1/meta.yaml"; then
            meta="$d1/meta.yaml"
            if has_control "$meta"; then die "a team path contains a control character"; fi
            echo "$meta"
            continue
        fi
        for d2 in "$d1"/*/; do
            d2=${d2%/}
            [ -d "$d2" ] && [ ! -L "$d2" ] || continue
            if is_team_meta "$d2/meta.yaml"; then
                meta="$d2/meta.yaml"
                if has_control "$meta"; then die "a team path contains a control character"; fi
                echo "$meta"
            fi
        done
    done | LC_ALL=C sort
}

# Fails with "invalid configuration" unless the team, git_base and repos of "$1"
# have the documented shape: a string team, an optional string git_base, and
# repos as a map of category to a list of string app names.
validate_team_schema() {
    local file=$1 tag bad
    tag=$(yq -r '.team | tag' "$file" 2>/dev/null) || die "reading $file"
    [ "$tag" = '!!str' ] || die "$file: invalid configuration: team must be a string"
    tag=$(yq -r '.git_base | tag' "$file" 2>/dev/null) || die "reading $file"
    case $tag in '!!null' | '!!str') ;; *) die "$file: invalid configuration: git_base must be a string" ;; esac
    tag=$(yq -r '.repos | tag' "$file" 2>/dev/null) || die "reading $file"
    case $tag in
        '!!null' | '!!map') ;;
        *) die "$file: invalid configuration: repos must map each category to a list of app names" ;;
    esac
    bad=$(yq -r '[(.repos | select(tag == "!!map") | .[] | select(tag != "!!seq" and tag != "!!null")), (.repos | select(tag == "!!map") | .[] | select(tag == "!!seq") | .[] | select(tag != "!!str"))] | length' "$file" 2>/dev/null) ||
        die "reading $file"
    [ "$bad" = 0 ] || die "$file: invalid configuration: every category under repos must be a list of string app names"
}

# Same for the root meta.yaml: categories is a list of strings.
validate_root_schema() {
    local file=$1 tag bad
    tag=$(yq -r '.categories | tag' "$file" 2>/dev/null) || die "reading $file"
    case $tag in '!!null' | '!!seq') ;; *) die "$file: invalid configuration: categories must be a list of names" ;; esac
    bad=$(yq -r '[.categories | select(tag == "!!seq") | .[] | select(tag != "!!str")] | length' "$file" 2>/dev/null) ||
        die "reading $file"
    [ "$bad" = 0 ] || die "$file: invalid configuration: categories must be a list of names"
}

# One line per declared repo, in discovery order (team files by path,
# categories by name, apps as listed): "<path>\t<app>\t<team>", where path is
# "<team dir>/<category>/<app>" relative to the root. Categories must be
# declared in the root meta.yaml.
discover_repos() {
    local root=$1 cats file files team rel line category app path
    reject_control_scalars "$root/meta.yaml"
    validate_root_schema "$root/meta.yaml"
    cats=$(yq -r '.categories // [] | .[]' "$root/meta.yaml") || die "reading $root/meta.yaml"
    # Checked assignment: a process substitution would swallow a rejected path.
    files=$(find_team_files "$root") || exit 1
    local entries keys
    while IFS= read -r file; do
        [ -n "$file" ] || continue
        reject_control_scalars "$file"
        validate_team_schema "$file"
        team=$(yq -r '.team' "$file") || die "reading $file"
        valid_name "$team" || die "$file: invalid team name '$team'"
        # Every category key is checked, even one with no apps.
        keys=$(yq -r '.repos // {} | keys | .[]' "$file") || die "reading the repos of $file"
        while IFS= read -r category; do
            [ -n "$category" ] || continue
            printf '%s\n' "$cats" | grep -Fxq -- "$category" ||
                die "$file: invalid configuration: category '$category' is not declared in the root meta.yaml categories"
            valid_name "$category" || die "$file: invalid category name '$category'"
        done <<<"$keys"
        entries=$(yq -r '.repos // {} | to_entries | sort_by(.key) | .[] | .key as $c | (.value // [])[] | [$c, .] | @tsv' "$file") ||
            die "reading the repos of $file"
        rel=${file#"$root"/}
        rel=${rel%/meta.yaml}
        while IFS= read -r line; do
            [ -n "$line" ] || continue
            case $line in *$'\t'*) ;; *) die "$file: malformed repos entry" ;; esac
            category=${line%%$'\t'*}
            app=${line#*$'\t'}
            printf '%s\n' "$cats" | grep -Fxq -- "$category" ||
                die "$file: category '$category' is not declared in the root meta.yaml categories"
            valid_name "$category" || die "$file: invalid category name '$category'"
            valid_name "$app" || die "$file: invalid app name '$app'"
            path="$rel/$category/$app"
            validate_repo_path "$path"
            printf '%s\t%s\t%s\n' "$path" "$app" "$team"
        done <<<"$entries"
    done <<<"$files"
}

# stdin -> stdout: keep repos where some path segment equals $1 exactly.
filter_segment() {
    local team=$1 line path
    case $team in */*) die "team filter '$team' must not contain '/'" ;; esac
    while IFS= read -r line; do
        path=${line%%$'\t'*}
        if [ -z "$team" ]; then
            printf '%s\n' "$line"
            continue
        fi
        case "/$path/" in *"/$team/"*) printf '%s\n' "$line" ;; esac
    done
}

# stdin -> stdout: keep repos whose path starts with $1 and whose name (last
# segment) contains $2. Empty filters match everything.
filter_prefix_substring() {
    local team=$1 repo=$2 line path base
    while IFS= read -r line; do
        path=${line%%$'\t'*}
        base=${path##*/}
        [ -z "$team" ] || [[ $path == "$team"* ]] || continue
        [ -z "$repo" ] || [[ $base == *"$repo"* ]] || continue
        printf '%s\n' "$line"
    done
}

# stdin -> stdout: keep repos already cloned under $1 (a .git entry exists).
filter_cloned() {
    local root=$1 line path
    while IFS= read -r line; do
        path=${line%%$'\t'*}
        if [ -e "$root/$path/.git" ]; then printf '%s\n' "$line"; fi
    done
}

# Absolute destination for a repo path, confined to the root: the path was
# validated at discovery, this re-checks right before a write or delete.
repo_dest() {
    local root=$1 path=$2
    validate_repo_path "$path"
    printf '%s/%s\n' "$root" "$path"
}

# Run "$2 <root> <path> <app>" for every repo line in "$3", one background job
# per team (repos sequential within a team). "$2" prints its own result lines
# and returns non-zero on failure. Returns the number of failed repos via exit
# status 1 and a summary line.
run_by_team() {
    local root=$1 fn=$2 lines=$3 team pid total failed=0 status
    local pids=""
    total=$(printf '%s\n' "$lines" | grep -c .)
    trap 'kill $(jobs -p) 2>/dev/null; exit 130' INT TERM
    while IFS= read -r team; do
        (
            fails=0
            while IFS=$'\t' read -r path app t; do
                [ "$t" = "$team" ] || continue
                "$fn" "$root" "$path" "$app" || fails=$((fails + 1))
            done <<<"$lines"
            exit $((fails > 255 ? 255 : fails))
        ) &
        pids="$pids $!"
    done < <(printf '%s\n' "$lines" | cut -f3 | awk '!seen[$0]++')
    for pid in $pids; do
        status=0
        wait "$pid" || status=$?
        failed=$((failed + status))
    done
    trap - INT TERM
    if [ "$failed" -gt 0 ]; then
        echo "$failed of $total failed."
        return 1
    fi
}

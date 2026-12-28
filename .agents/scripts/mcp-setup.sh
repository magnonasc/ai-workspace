#!/usr/bin/env bash
# Configures the MCP servers of the workspace .mcp.json before a Claude Code
# session starts. Claude Code reads .claude/settings.local.json only at launch:
# its "env" fills the ${VAR} placeholders of .mcp.json, and
# enabledMcpjsonServers / disabledMcpjsonServers / enableAllProjectMcpServers say
# which servers start (a disabled entry always wins). When
# a variable is missing, the server starts with the literal placeholder (for
# example API_TOKEN='${API_TOKEN}') and fails on its first call.
# A server defined in .mcp.json also wins over one with the same name in
# ~/.claude.json, so a global config does not help inside the workspace.
#
# usage: mcp-setup.sh [update|check]
#   (none)  ask about every server, then ask for each variable it needs
#   update  ask only about servers that are disabled, undecided or missing a variable
#   check   no prompts and no writes: report and validate the enabled servers
# Without a terminal on stdin it runs as check. MCP_SETUP_INTERACTIVE=1 forces
# prompts on a non-terminal stdin (tests). MCP_SETUP_ROOT overrides the
# workspace root (defaults to the root this script lives in).
#
# Values never go to argv: jq reads them from the environment and curl from a
# config on stdin. Secrets (names with PASSWORD, TOKEN, SECRET, API_KEY or PRIVATE_KEY)
# are read without echo and never printed. Exit status is 1 when an enabled server is
# missing a variable or fails its check.
set -euo pipefail

usage() {
    echo "usage: mcp-setup.sh [update|check]" >&2
    exit 2
}

mode=${1:-full}
[[ $# -le 1 ]] || usage
case "$mode" in full | "" ) mode=full ;; update | check) ;; *) usage ;; esac

root=${MCP_SETUP_ROOT:-$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)}
mcp="$root/.mcp.json"
settings="$root/.claude/settings.local.json"

for tool in jq curl; do
    command -v "$tool" >/dev/null 2>&1 || { echo "mcp-setup.sh: $tool is required (brew bundle --file=Brewfile)" >&2; exit 1; }
done
[[ -f $mcp ]] || { echo "mcp-setup.sh: no .mcp.json at $root" >&2; exit 1; }
jq -e '.mcpServers | type == "object"' "$mcp" >/dev/null || { echo "mcp-setup.sh: $mcp has no mcpServers" >&2; exit 1; }
if [[ -f $settings ]] && ! jq -e 'type == "object"' "$settings" >/dev/null 2>&1; then
    echo "mcp-setup.sh: $settings is not a JSON object; fix it before running setup" >&2
    exit 1
fi

interactive=0
# Ctrl-C while a secret is typed must not leave the terminal without echo.
if [[ -t 0 ]]; then trap 'stty echo 2>/dev/null; exit 130' INT TERM; fi
if [[ $mode != check ]]; then
    if [[ -t 0 || ${MCP_SETUP_INTERACTIVE:-} == 1 ]]; then
        interactive=1
    else
        echo "No terminal on stdin: running 'check' (no prompts, no writes)." >&2
        mode=check
    fi
fi

settings_json() { if [[ -f $settings ]]; then cat "$settings"; else echo '{}'; fi; }
in_list() { grep -qxF -- "$1" <<<"$2"; }
is_secret() { [[ $1 =~ (PASSWORD|TOKEN|SECRET|API_KEY|PRIVATE_KEY) ]]; }   # not *_KEY: a name like PROJECT_KEY is public
# GNU stat -f is the filesystem mode and prints before failing, so pick one variant.
file_mode() { if stat -c %a / >/dev/null 2>&1; then stat -c %a "$1"; else stat -f %Lp "$1"; fi; }
# Values live in V_<NAME> shell variables (names are [A-Z0-9_] only), sources in S_<NAME>.
val() { local v="V_$1"; printf '%s' "${!v-}"; }
set_val() { printf -v "V_$1" '%s' "$2"; printf -v "S_$1" '%s' "$3"; }

servers=$(jq -r '.mcpServers | keys_unsorted[]' "$mcp")
enabled=$(settings_json | jq -r '.enabledMcpjsonServers // [] | .[]')
disabled=$(settings_json | jq -r '.disabledMcpjsonServers // [] | .[]')
enable_all=$(settings_json | jq -r '.enableAllProjectMcpServers // false')

# Claude Code: disabledMcpjsonServers always rejects; enableAllProjectMcpServers
# approves every other server in .mcp.json.
is_enabled() {
    in_list "$1" "$disabled" && return 1
    in_list "$1" "$enabled" || [[ $enable_all == true ]]
}

# Variables a server needs: every ${VAR} without a :- default, anywhere in its entry.
server_vars() {
    jq -r --arg s "$1" '.mcpServers[$s] | tostring
        | [scan("\\$\\{([A-Z0-9_]+)(:-[^}]*)?\\}") | select(.[1] == null) | .[0]]
        | (reduce .[] as $x ([]; if index([$x]) then . else . + [$x] end))[]   # first-seen order' "$mcp"
}
missing_vars() {
    local n out=""
    for n in $(server_vars "$1"); do [[ -n $(val "$n") ]] || out+="$n "; done
    printf '%s' "${out% }"
}

# Load the current values: the settings file first, then the shell environment.
all_vars=$(for s in $servers; do server_vars "$s"; done | sort -u)
for n in $all_vars; do
    v=$(settings_json | jq -r --arg k "$n" '.env[$k] // "" | tostring')
    if [[ -n $v ]]; then
        set_val "$n" "$v" file
    elif [[ -n ${!n-} ]]; then
        set_val "$n" "${!n}" shell
    else
        set_val "$n" "" none
    fi
done

ask_yes_no() {  # $1 prompt, $2 default (y|n); returns 0 for yes
    local answer hint
    if [[ $2 == y ]]; then hint="Y/n"; else hint="y/N"; fi
    while true; do
        printf '%s [%s] ' "$1" "$hint" >&2
        IFS= read -r answer || answer=""
        answer=$(tr '[:upper:]' '[:lower:]' <<<"$answer")
        case "${answer:-$2}" in y | yes) return 0 ;; n | no) return 1 ;; esac
    done
}

ask_var() {  # $1 name; keeps the current value on Enter
    local n=$1 cur hint input
    cur=$(val "$n")
    if [[ -z $cur ]]; then
        hint="required"
    elif is_secret "$n"; then
        hint="set, Enter keeps it"
    else
        hint="Enter keeps: $cur"
    fi
    if is_secret "$n" && [[ -t 0 ]]; then
        # Echo goes off before the prompt, so keys typed or pasted early are hidden too.
        stty -echo
        printf '  %s (%s): ' "$n" "$hint" >&2
        IFS= read -r input || input=""
        stty echo
        echo >&2
    else
        printf '  %s (%s): ' "$n" "$hint" >&2
        IFS= read -r input || input=""
    fi
    if [[ -n $input ]]; then
        set_val "$n" "$input" new
    elif [[ -n $cur ]]; then
        local src="S_$n"
        # copy a value found only in the shell into the file
        if [[ ${!src} == shell ]]; then set_val "$n" "$cur" new; fi
    else
        echo "  ! $n left empty; the server will fail until it is set" >&2
    fi
}

chosen_yes=""
chosen_no=""
asked=" "
if [[ $interactive == 1 ]]; then
    visited=0
    for s in $servers; do
        miss=$(missing_vars "$s")
        if is_enabled "$s"; then state=enabled; elif in_list "$s" "$disabled"; then state=disabled; else state=undecided; fi
        if [[ $mode == update && $state == enabled && -z $miss ]]; then continue; fi
        visited=1
        if [[ $state == disabled ]]; then def=n; else def=y; fi
        echo >&2
        if ask_yes_no "Use $s ($state${miss:+, missing $miss})?" "$def"; then
            chosen_yes+="$s"$'\n'
            for n in $(server_vars "$s"); do
                # a variable shared by several servers is asked once per run
                if [[ $asked == *" $n "* ]]; then continue; fi
                if [[ $mode == full || -z $(val "$n") ]]; then
                    ask_var "$n"
                    asked+="$n "
                fi
            done
        else
            chosen_no+="$s"$'\n'
        fi
    done

    if [[ $visited == 0 ]]; then
        echo "Nothing to update: every enabled server has its variables." >&2
    else
        new_names=""
        for n in $all_vars; do
            src="S_$n"
            if [[ ${!src} == new ]]; then new_names+="$n "; export "V_$n"; fi
        done
        mkdir -p "$root/.claude"
        tmp=$(mktemp "$root/.claude/.settings.local.json.XXXXXX")
        trap 'rm -f -- "$tmp"' EXIT
        chmod 600 "$tmp"
        settings_json | jq --arg names "$new_names" --arg yes "$chosen_yes" --arg no "$chosen_no" '
            def lines($s): $s | split("\n") | map(select(. != ""));
            def add_unique($xs): reduce $xs[] as $x (.; if index([$x]) then . else . + [$x] end);
            (lines($yes)) as $y | (lines($no)) as $n
            | .env = ((.env // {}) + (reduce ($names | split(" ") | map(select(. != "")))[] as $k ({}; .[$k] = $ENV["V_" + $k])))
            | .enabledMcpjsonServers = ((.enabledMcpjsonServers // []) - $n | add_unique($y))
            | .disabledMcpjsonServers = ((.disabledMcpjsonServers // []) - $y | add_unique($n))
            ' >"$tmp"
        if [[ -f $settings ]]; then cp -p "$settings" "$settings.bkp"; chmod 600 "$settings.bkp"; fi
        mv -f "$tmp" "$settings"
        trap - EXIT
        chmod 600 "$settings"
        enabled=$(jq -r '.enabledMcpjsonServers[]' "$settings")
        disabled=$(jq -r '.disabledMcpjsonServers[]' "$settings")
        echo >&2
        echo "Saved $settings (mode 600)${new_names:+; updated: ${new_names% }}." >&2
        if [[ -f $settings.bkp ]]; then echo "Previous version: $settings.bkp" >&2; fi
    fi
elif [[ -f $settings ]]; then
    perms=$(file_mode "$settings")
    [[ $perms == 600 ]] || echo "warning: $settings is mode $perms; run '.agents/scripts/mcp-setup.sh' to set 600" >&2
fi

# ---- validation -------------------------------------------------------------

# Expands every ${VAR} and ${VAR:-default} inside a string of a server entry.
resolve() {
    local rest=$1 out="" name def v
    while [[ $rest =~ \$\{([A-Z0-9_]+)(:-([^}]*))?\} ]]; do
        name=${BASH_REMATCH[1]}
        def=${BASH_REMATCH[3]}
        v=$(val "$name")
        [[ -n $v ]] || v=${!name-}   # a defaulted variable only lives in the shell
        out+=${rest%%"${BASH_REMATCH[0]}"*}${v:-$def}
        rest=${rest#*"${BASH_REMATCH[0]}"}
    done
    printf '%s' "$out$rest"
}
cfg_quote() { local s=$1; s=${s//\\/\\\\}; s=${s//\"/\\\"}; printf '"%s"' "$s"; }

body=$(mktemp)
trap 'rm -f -- "$body"' EXIT

# Prints the HTTP status; the response body goes to $body. The config (with
# any credential) reaches curl on stdin, never on argv.
http() {  # $1 curl config lines
    printf '%s\n' "$1" | curl -sS -K - -o "$body" -w '%{http_code}' --max-time 10 2>/dev/null || true
}

# A remote (http or sse) server is probed for reachability only: no header or
# credential is sent, so any HTTP answer (401 included) counts as reachable.
check_http() {
    local s=$1 url code
    url=$(resolve "$(jq -r --arg s "$s" '.mcpServers[$s].url // ""' "$mcp")")
    [[ -n $url ]] || { echo "fail|no url in its .mcp.json entry"; return; }
    code=$(http "url = $(cfg_quote "$url")")
    if [[ $code == 000 ]]; then
        echo "reask|no answer from $url"
    else
        echo "ok|$url answers (HTTP $code); any login happens when Claude Code starts it"
    fi
}

# A local (stdio) server only needs its command on PATH; it is never started here.
check_stdio() {
    local s=$1 cmd
    cmd=$(jq -r --arg s "$s" '.mcpServers[$s].command // ""' "$mcp")
    [[ -n $cmd ]] || { echo "fail|no command in its .mcp.json entry"; return; }
    if command -v -- "$cmd" >/dev/null 2>&1; then
        echo "ok|configured ($cmd found on PATH)"
    else
        echo "fail|$cmd not on PATH, so Claude Code cannot launch this server"
    fi
}

check_server() {
    local s=$1 type
    type=$(jq -r --arg s "$s" '.mcpServers[$s] | .type // (if has("url") then "http" else "stdio" end)' "$mcp")
    case $type in
        http | sse) check_http "$s" ;;
        *) check_stdio "$s" ;;
    esac
}

echo
echo "MCP servers (.mcp.json):"
failed=0
for s in $servers; do
    if is_enabled "$s"; then
        miss=$(missing_vars "$s")
        if [[ -n $miss ]]; then
            echo "  ✗ $s: missing $miss"
            echo "      fix: .agents/scripts/mcp-setup.sh update"
            failed=1
            continue
        fi
        result=$(check_server "$s")
        shell_only=""
        for n in $(server_vars "$s"); do src="S_$n"; if [[ ${!src} == shell ]]; then shell_only+="$n "; fi; done
        if [[ $result == ok* ]]; then
            echo "  ✓ $s: ${result#*|}"
            [[ -z $shell_only ]] || echo "      note: ${shell_only% } only in your shell, not in settings.local.json (.agents/scripts/mcp-setup.sh saves it)"
        else
            echo "  ✗ $s: ${result#*|}"
            # A login or connection failure means a value already set may be wrong or
            # expired. update skips a server that has every variable, so it cannot fix it.
            if [[ $result == reask* ]]; then
                echo "      fix: .agents/scripts/mcp-setup.sh (it asks again for the values already set; Enter keeps the ones that are right)"
            fi
            failed=1
        fi
    elif in_list "$s" "$disabled"; then
        echo "  - $s: disabled (.agents/scripts/mcp-setup.sh update to turn it on)"
    else
        echo "  ? $s: not decided (.agents/scripts/mcp-setup.sh update; otherwise Claude Code asks at startup)"
    fi
done
echo
if [[ $failed == 1 ]]; then
    echo "Fix the ✗ servers as shown under each one, then start Claude Code."
else
    echo "Done. Start Claude Code now: it reads these settings only at launch (restart a running session)."
fi
exit "$failed"

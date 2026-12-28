#!/bin/bash
input=$(cat)

MODEL=$(echo "$input" | jq -r '.model.display_name')
DIR=$(echo "$input" | jq -r '.workspace.current_dir')
COST=$(echo "$input" | jq -r '.cost.total_cost_usd // 0')
PCT=$(echo "$input" | jq -r '.context_window.used_percentage // 0' | cut -d. -f1)
DURATION_MS=$(echo "$input" | jq -r '.cost.total_duration_ms // 0')
IN_TOK=$(echo "$input" | jq -r '.context_window.total_input_tokens // 0')
OUT_TOK=$(echo "$input" | jq -r '.context_window.total_output_tokens // 0')
CACHE_READ_TOK=$(echo "$input" | jq -r '.context_window.current_usage.cache_read_input_tokens // 0')
CACHE_WRITE_TOK=$(echo "$input" | jq -r '.context_window.current_usage.cache_creation_input_tokens // 0')
TRANSCRIPT=$(echo "$input" | jq -r '.transcript_path // empty')
TURNS=0
if [ -n "$TRANSCRIPT" ] && [ -f "$TRANSCRIPT" ]; then
  TURNS=$(grep -c '"type":"user"' "$TRANSCRIPT" 2>/dev/null || echo 0)
fi

# 256-color helpers
fg() { printf '\033[38;5;%sm' "$1"; }
RESET='\033[0m'

# Nerd Font icons need JetBrains Mono Nerd Font installed; without it the statusline shows text only
ICONS=0
for font_dir in "$HOME/Library/Fonts" "/Library/Fonts" "$HOME/.local/share/fonts" "/usr/share/fonts"; do
  if ls "$font_dir"/JetBrainsMono*NerdFont*.ttf >/dev/null 2>&1; then ICONS=1; break; fi
done
icon() { [ "$ICONS" = 1 ] && printf '%s ' "$1"; return 0; }

# Colors
C_MODEL=117    # cyan-blue
C_DIR=75       # sky blue
C_GIT=114      # soft green
C_DIRTY=215    # orange
C_IN=183       # lavender
C_OUT=222      # pale yellow
C_COST=82      # green
C_TIME=159     # light ice-cyan
C_SEP=238      # dark grey
C_SKILLS=148   # yellow-green/chartreuse
C_MCP=177      # soft purple
C_CACHE=87     # bright aqua (cache read)
C_CACHE_W=208  # bright orange (cache write/creation)
C_TURNS=209    # salmon/coral (turn count)

# Bar colors by threshold
if   [ "$PCT" -ge 90 ]; then C_BAR=196; C_PCT=198   # red / hot pink
elif [ "$PCT" -ge 70 ]; then C_BAR=220; C_PCT=226   # yellow / bright yellow
else                          C_BAR=114; C_PCT=120   # green / light green
fi

SEP="$(fg $C_SEP) | ${RESET}"

# ── Line 1: model | dir | git ─────────────────────────────────────────────────
seg_model="$(fg $C_MODEL)$(icon )${MODEL}${RESET}"
seg_dir=" $(fg $C_DIR)$(icon )${DIR##*/}${RESET}"

seg_git=""
if git -C "$DIR" rev-parse --is-inside-work-tree --no-optional-locks 2>/dev/null | grep -q true; then
  BRANCH=$(git -C "$DIR" symbolic-ref --short HEAD 2>/dev/null \
           || git -C "$DIR" rev-parse --short HEAD 2>/dev/null)
  if [ -n "$BRANCH" ]; then
    DIRTY=$(git -C "$DIR" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
    DIRTY_STR=""
    [ "$DIRTY" -gt 0 ] && DIRTY_STR=" $(fg $C_DIRTY)±${DIRTY}${RESET}"
    seg_git="${SEP}$(fg $C_GIT)$(icon )${BRANCH}${RESET}${DIRTY_STR}"
  fi
fi

# ── Skills & MCPs ─────────────────────────────────────────────────────────────
seg_tools=""
if [ -n "$TRANSCRIPT" ] && [ -f "$TRANSCRIPT" ]; then
  SKILLS_COUNT=$(grep -o '"skill":"[^"]*"' "$TRANSCRIPT" 2>/dev/null \
    | sed 's/"skill":"//;s/"//' | sort -u | wc -l | tr -d ' ')
  MCP_COUNT=$(grep -o '"mcp__[a-zA-Z0-9_]*__' "$TRANSCRIPT" 2>/dev/null \
    | sed 's/"mcp__//;s/__$//' | sort -u | wc -l | tr -d ' ')
  if [ "$SKILLS_COUNT" -gt 0 ] || [ "$MCP_COUNT" -gt 0 ]; then
    seg_tools="${SEP}$(fg $C_SKILLS)$(icon )${SKILLS_COUNT} skills$(fg $C_SEP) · $(fg $C_MCP)$(icon )${MCP_COUNT} mcps${RESET}"
  fi
fi

seg_turns=""
[ "$TURNS" -gt 0 ] && seg_turns="${SEP}$(fg $C_TURNS)$(icon )${TURNS} turns${RESET}"

# ── Token-saver indicator ──────────────────────────────────────────────────────
TOKEN_SAVER_FILE="$HOME/.claude/rules/token-saver.md"
seg_tokensaver=""
if [ -f "$TOKEN_SAVER_FILE" ]; then
  TS_LEVEL=$(grep -oiE 'lite|full|ultra' "$TOKEN_SAVER_FILE" 2>/dev/null | head -1 | tr '[:upper:]' '[:lower:]')
  case "$TS_LEVEL" in
    lite)  seg_tokensaver="${SEP}$(fg 82)$(icon )token-saver:lite${RESET}" ;;
    full)  seg_tokensaver="${SEP}$(fg 226)$(icon )token-saver:full${RESET}" ;;
    ultra) seg_tokensaver="${SEP}$(fg 196)$(icon )token-saver:ultra${RESET}" ;;
    *)     seg_tokensaver="${SEP}$(fg 240)$(icon )token-saver:on${RESET}" ;;
  esac
else
  seg_tokensaver="${SEP}$(fg 240)$(icon )token-saver:off${RESET}"
fi

printf '%b\n' "${seg_model}${seg_dir}${seg_git}${seg_tools}${seg_turns}"

# ── Line 2: bar | tokens | cost | time ───────────────────────────────────────
FILLED=$((PCT / 10)); EMPTY=$((10 - FILLED))
BAR=$(printf "%${FILLED}s" | tr ' ' '█')$(printf "%${EMPTY}s" | tr ' ' '░')

MINS=$((DURATION_MS / 60000)); SECS=$(((DURATION_MS % 60000) / 1000))

fmt_tok() {
  local n=$1
  if [ "$n" -ge 1000000 ]; then printf '%.1fM' "$(echo "scale=1; $n/1000000" | bc)"
  elif [ "$n" -ge 1000 ]; then printf '%.1fk' "$(echo "scale=1; $n/1000" | bc)"
  else printf '%d' "$n"; fi
}
IN_FMT=$(fmt_tok "$IN_TOK"); OUT_FMT=$(fmt_tok "$OUT_TOK")
CACHE_R_FMT=$(fmt_tok "$CACHE_READ_TOK"); CACHE_W_FMT=$(fmt_tok "$CACHE_WRITE_TOK")
COST_FMT=$(printf '$%.2f' "$COST")

seg_cache=""
if [ "$CACHE_READ_TOK" -gt 0 ] || [ "$CACHE_WRITE_TOK" -gt 0 ]; then
  seg_cache=" $(fg $C_SEP)·${RESET} $(fg $C_CACHE)$(icon )${RESET}cache-r:$(fg $C_CACHE)${CACHE_R_FMT}${RESET} $(fg $C_CACHE_W)$(icon )${RESET}cache-w:$(fg $C_CACHE_W)${CACHE_W_FMT}${RESET}"
fi

printf '%b\n' "$(fg $C_BAR)${BAR}${RESET} $(fg $C_PCT)${PCT}%${RESET}${SEP}$(fg $C_IN)$(icon )${RESET}in:$(fg $C_IN)${IN_FMT}${RESET} $(fg $C_OUT)$(icon )${RESET}out:$(fg $C_OUT)${OUT_FMT}${RESET}${seg_cache}${SEP}$(fg $C_COST)$(icon )${RESET}$(fg $C_COST)${COST_FMT}${RESET}${SEP}$(fg $C_TIME)$(icon )${MINS}m ${SECS}s${RESET}${seg_tokensaver}"

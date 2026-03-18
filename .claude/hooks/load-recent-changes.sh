#!/usr/bin/env bash
set -euo pipefail

# ──────────────────────────────────────────────────────────────
# SessionStart Hook: Load project context for new sessions
#
# Outputs JSON with recent commits and changelog entries
# so Claude starts each session with project awareness.
# ──────────────────────────────────────────────────────────────

find_git_root() {
  local dir="${CLAUDE_PROJECT_DIR:-.}"

  if git -C "$dir" rev-parse --show-toplevel 2>/dev/null; then
    return
  fi

  for sub in "$dir"/*/; do
    if [ -d "$sub/.git" ]; then
      echo "$sub"
      return
    fi
  done

  echo ""
}

GIT_ROOT=$(find_git_root)
CONTEXT=""

# ── Recent commits ──
if [ -n "$GIT_ROOT" ]; then
  COMMITS=$(git -C "$GIT_ROOT" log --oneline -10 2>/dev/null || true)
  if [ -n "$COMMITS" ]; then
    CONTEXT="${CONTEXT}## Recent commits\n${COMMITS}\n\n"
  fi

  # Current branch info
  BRANCH=$(git -C "$GIT_ROOT" branch --show-current 2>/dev/null || true)
  if [ -n "$BRANCH" ]; then
    CONTEXT="${CONTEXT}## Current branch\n${BRANCH}\n\n"
  fi
fi

# ── CHANGELOG ──
CHANGELOG="${CLAUDE_PROJECT_DIR:-./}/docs/CHANGELOG.md"
if [ -f "$CHANGELOG" ]; then
  RECENT=$(tail -20 "$CHANGELOG" 2>/dev/null || true)
  if [ -n "$RECENT" ]; then
    CONTEXT="${CONTEXT}## Recent CHANGELOG entries\n${RECENT}\n\n"
  fi
fi

# ── Output as JSON ──
if [ -z "$CONTEXT" ]; then
  echo '{"additionalContext": "No recent project context available."}'
  exit 0
fi

# Use Python for safe JSON escaping, with fallback
if command -v python3 &>/dev/null; then
  JSON_VALUE=$(printf '%b' "$CONTEXT" | python3 -c 'import sys,json; print(json.dumps(sys.stdin.read()))')
elif command -v python &>/dev/null; then
  JSON_VALUE=$(printf '%b' "$CONTEXT" | python -c 'import sys,json; print(json.dumps(sys.stdin.read()))')
else
  # Simple fallback: escape quotes and newlines
  JSON_VALUE=$(printf '%b' "$CONTEXT" | sed 's/\\/\\\\/g; s/"/\\"/g; s/$/\\n/' | tr -d '\n')
  JSON_VALUE="\"${JSON_VALUE}\""
fi

echo "{\"additionalContext\": ${JSON_VALUE}}"

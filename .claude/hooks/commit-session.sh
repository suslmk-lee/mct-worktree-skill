#!/usr/bin/env bash
set -euo pipefail

# ──────────────────────────────────────────────────────────────
# Stop Hook: Auto-commit session changes with AI-generated message
#
# Improvements over kimoring-ai-skills original:
#   1. Selective staging instead of `git add -A` (safety)
#   2. Respects pre-commit hooks (no --no-verify)
#   3. Dangerous file guard (.env, secrets, credentials)
#   4. Handles monorepo structure (git in subdirectory)
# ──────────────────────────────────────────────────────────────

# Find git root - check subdirectories if project root isn't a git repo
find_git_root() {
  local dir="${CLAUDE_PROJECT_DIR:-.}"

  if git -C "$dir" rev-parse --show-toplevel 2>/dev/null; then
    return
  fi

  # Check immediate subdirectories for a git repo
  for sub in "$dir"/*/; do
    if [ -d "$sub/.git" ]; then
      echo "$sub"
      return
    fi
  done

  echo ""
}

GIT_ROOT=$(find_git_root)
if [ -z "$GIT_ROOT" ]; then
  echo "No git repository found. Skipping auto-commit."
  exit 0
fi

cd "$GIT_ROOT"

# ── Dangerous file patterns that should NEVER be auto-committed ──
DANGEROUS_PATTERNS=(
  '\.env'
  '\.env\.'
  'credentials'
  '\.pem$'
  '\.key$'
  '\.secret'
  '\.p12$'
  '\.pfx$'
  'service.account'
  'firebase.*config'
)

# Build grep pattern from array
DANGER_REGEX=$(printf '|%s' "${DANGEROUS_PATTERNS[@]}")
DANGER_REGEX="${DANGER_REGEX:1}"  # remove leading |

# ── Stage only tracked-modified and new safe files ──
# Get modified/deleted tracked files
MODIFIED=$(git diff --name-only 2>/dev/null || true)
# Get untracked files (excluding dangerous patterns)
UNTRACKED=$(git ls-files --others --exclude-standard 2>/dev/null || true)

# Combine and filter out dangerous files
ALL_FILES=$(printf '%s\n%s' "$MODIFIED" "$UNTRACKED" | sort -u | grep -v '^\s*$' || true)

if [ -z "$ALL_FILES" ]; then
  echo "No changes to commit."
  exit 0
fi

SAFE_FILES=$(echo "$ALL_FILES" | grep -Ev "$DANGER_REGEX" || true)
DANGEROUS_FILES=$(echo "$ALL_FILES" | grep -E "$DANGER_REGEX" || true)

if [ -n "$DANGEROUS_FILES" ]; then
  echo "⚠ Skipping potentially sensitive files:"
  echo "$DANGEROUS_FILES" | sed 's/^/  - /'
fi

if [ -z "$SAFE_FILES" ]; then
  echo "No safe files to commit after filtering."
  exit 0
fi

# Stage safe files only
echo "$SAFE_FILES" | xargs git add --

# Check if there's anything staged
if git diff --cached --quiet 2>/dev/null; then
  echo "Nothing staged to commit."
  exit 0
fi

# ── Generate commit message ──
DIFF=$(git diff --cached --stat 2>/dev/null || true)
DIFF_DETAIL=$(git diff --cached 2>/dev/null | head -3000 || true)

COMMIT_MSG=""

# Try Claude headless for smart commit message
if command -v claude &>/dev/null; then
  COMMIT_MSG=$(printf '%s\n\n%s' "$DIFF" "$DIFF_DETAIL" | claude -p \
    "Generate a conventional commit message for these changes.
Format: type(scope): concise summary

Types: feat, fix, refactor, docs, style, test, chore
- Keep the summary under 72 characters
- If there are many changes, add bullet points (max 5) after a blank line
- Output ONLY the commit message, nothing else" 2>/dev/null || true)
fi

# Fallback: generate a descriptive generic message
if [ -z "$COMMIT_MSG" ]; then
  FILE_COUNT=$(echo "$SAFE_FILES" | wc -l | tr -d ' ')
  COMMIT_MSG="wip: update ${FILE_COUNT} files"
fi

# ── Commit (respecting pre-commit hooks) ──
echo "$COMMIT_MSG" | git commit -F - || {
  echo "Commit failed (possibly pre-commit hook). Unstaging changes."
  git reset HEAD -- . 2>/dev/null || true
  exit 0
}

# ── Update CHANGELOG if it exists ──
CHANGELOG="docs/CHANGELOG.md"
if [ -f "$CHANGELOG" ]; then
  TIMESTAMP=$(date '+%Y-%m-%d %H:%M')
  FIRST_LINE=$(echo "$COMMIT_MSG" | head -1)
  ENTRY="- ${TIMESTAMP} — ${FIRST_LINE}"

  if grep -q '## \[Unreleased\]' "$CHANGELOG" 2>/dev/null; then
    # Cross-platform sed: insert after [Unreleased] line
    if sed --version 2>/dev/null | grep -q GNU; then
      sed -i "/## \[Unreleased\]/a\\${ENTRY}" "$CHANGELOG"
    else
      sed -i '' "/## \[Unreleased\]/a\\
${ENTRY}" "$CHANGELOG"
    fi
    git add "$CHANGELOG"
    git commit --amend --no-edit 2>/dev/null || true
  fi
fi

echo "Session committed successfully."

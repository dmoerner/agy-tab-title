#!/usr/bin/env bash
set -euo pipefail

FORCE=0
if [ "${1:-}" = "--force" ]; then
  FORCE=1
fi

TARGET_DIR="$HOME/.gemini/antigravity-cli"
TARGET_SCRIPT="$TARGET_DIR/title.sh"
SETTINGS_FILE="$TARGET_DIR/settings.json"
TITLE_CMD="~/.gemini/antigravity-cli/title.sh"
CACHE_DIR="${TMPDIR:-/tmp}/agy-title-cache-${UID:-$(id -u)}"

if [ -f "$TARGET_SCRIPT" ]; then
  rm -f "$TARGET_SCRIPT"
  echo "Removed $TARGET_SCRIPT"
fi

if [ -f "$SETTINGS_FILE" ] && command -v jq >/dev/null 2>&1; then
  EXISTING_CMD="$(jq -r '.title.command // ""' "$SETTINGS_FILE" 2>/dev/null || true)"
  if [ "$EXISTING_CMD" = "$TITLE_CMD" ] || [ "$FORCE" = "1" ]; then
    TMP_SETTINGS="$(mktemp "$TARGET_DIR/settings.json.XXXXXX")"
    trap 'rm -f "$TMP_SETTINGS"' EXIT
    jq 'del(.title)' "$SETTINGS_FILE" > "$TMP_SETTINGS"
    mv "$TMP_SETTINGS" "$SETTINGS_FILE"
    echo "Removed \"title\" block from $SETTINGS_FILE"
  elif [ -n "$EXISTING_CMD" ]; then
    echo "Left \"title\" block in $SETTINGS_FILE untouched (points to $EXISTING_CMD; pass --force to remove)."
  fi
fi

if [ -d "$CACHE_DIR" ]; then
  rm -rf "$CACHE_DIR"
  echo "Removed cache directory $CACHE_DIR"
fi

#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_DIR="$HOME/.gemini/antigravity-cli"
TARGET_SCRIPT="$TARGET_DIR/title.sh"
SETTINGS_FILE="$TARGET_DIR/settings.json"
TITLE_CMD="~/.gemini/antigravity-cli/title.sh"

if ! command -v jq >/dev/null 2>&1; then
  echo "Error: jq is required but not installed." >&2
  echo "Install it with: brew install jq (macOS) or your system package manager." >&2
  exit 1
fi

if ! command -v agy >/dev/null 2>&1 && [ ! -x "$HOME/.local/bin/agy" ]; then
  echo "Warning: agy binary not found in PATH or ~/.local/bin/agy. Continuing anyway." >&2
fi

mkdir -p "$TARGET_DIR"
cp "$SCRIPT_DIR/title.sh" "$TARGET_SCRIPT"
chmod +x "$TARGET_SCRIPT"

TMP_SETTINGS="$(mktemp "$TARGET_DIR/settings.json.XXXXXX")"
trap 'rm -f "$TMP_SETTINGS"' EXIT

if [ -f "$SETTINGS_FILE" ]; then
  if ! jq empty "$SETTINGS_FILE" >/dev/null 2>&1; then
    echo "Error: $SETTINGS_FILE is not valid JSON. Please fix it before running install.sh." >&2
    exit 1
  fi

  EXISTING_CMD="$(jq -r '.title.command // ""' "$SETTINGS_FILE")"
  if [ -n "$EXISTING_CMD" ] && [ "$EXISTING_CMD" != "$TITLE_CMD" ]; then
    BACKUP="$SETTINGS_FILE.bak.$(date +%Y%m%d%H%M%S)"
    cp "$SETTINGS_FILE" "$BACKUP"
    echo "Backed up existing settings (previous title.command: $EXISTING_CMD) to $BACKUP"
  fi

  jq --arg cmd "$TITLE_CMD" \
    '.title = {"type": "command", "command": $cmd, "enabled": true}' \
    "$SETTINGS_FILE" > "$TMP_SETTINGS"
else
  jq -n --arg cmd "$TITLE_CMD" \
    '{title: {type: "command", command: $cmd, enabled: true}}' > "$TMP_SETTINGS"
fi

mv "$TMP_SETTINGS" "$SETTINGS_FILE"

SAMPLE="$(printf '{"conversation_title":"Refactor auth flow","agent_state":"idle"}\n' | "$TARGET_SCRIPT")"

echo "Installed $TARGET_SCRIPT"
echo "Updated   $SETTINGS_FILE"
echo "Test run: $SAMPLE"
echo ""
echo "Next: restart running agy sessions (or run /title on inside agy)."

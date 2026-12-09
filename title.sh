#!/usr/bin/env bash
set -u

export PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin"

IDLE_ICON="${AGY_TITLE_IDLE_ICON:-✓}"
ACTIVE_ICON="${AGY_TITLE_ACTIVE_ICON:-●}"

DATA=$(cat)

# 1. Fast path: use native conversation_title when agy provides it
#    (resumed sessions, /rename, or once google-antigravity/antigravity-cli#2188 is fixed)
FAST=$(printf '%s' "$DATA" | jq -r --arg idle "$IDLE_ICON" --arg active "$ACTIVE_ICON" '
  if (.conversation_title // "") != "" then
    (if .agent_state == "idle" then $idle else $active end) + " " + .conversation_title
  else
    empty
  end
' 2>/dev/null || true)

if [ -n "$FAST" ]; then
  printf '%s\n' "$FAST"
  exit 0
fi

STATE=$(printf '%s' "$DATA" | jq -r '.agent_state // ""' 2>/dev/null || true)
CONV_ID=$(printf '%s' "$DATA" | jq -r '.conversation_id // .session_id // ""' 2>/dev/null || true)
CWD=$(printf '%s' "$DATA" | jq -r '.cwd // .workspace.current_dir // .workspace.project_dir // ""' 2>/dev/null || true)
TRANSCRIPT=$(printf '%s' "$DATA" | jq -r '.transcript_path // ""' 2>/dev/null || true)

ICON="$ACTIVE_ICON"
if [ "$STATE" = "idle" ]; then
  ICON="$IDLE_ICON"
fi

TITLE=""
CACHE_DIR="${TMPDIR:-/tmp}/agy-title-cache-${UID:-$(id -u)}"
CACHE_FILE="$CACHE_DIR/$CONV_ID"

# 2. Check cached auto-generated title
if [ -n "$CONV_ID" ] && [ -s "$CACHE_FILE" ]; then
  TITLE=$(cat "$CACHE_FILE" 2>/dev/null || true)
fi

# 3. Workaround for google-antigravity/antigravity-cli#2188:
#    query `agy conversations list` until the background auto-generated title is ready, then cache it.
if [ -z "$TITLE" ] && [ -n "$CONV_ID" ]; then
  AGY_BIN=$(command -v agy 2>/dev/null || true)
  if [ -n "$AGY_BIN" ] && [ -x "$AGY_BIN" ]; then
    TITLE=$("$AGY_BIN" conversations list --limit 0 2>/dev/null | awk -v id="$CONV_ID" '
      $1 == id {
        for (i = 1; i <= 6; i++) sub(/^[^[:space:]]+[[:space:]]+/, "")
        if ($0 != "(untitled)") print
        exit
      }
    ' || true)
    if [ -n "$TITLE" ]; then
      mkdir -p "$CACHE_DIR" 2>/dev/null || true
      TMP_CACHE="$CACHE_FILE.$$.tmp"
      if printf '%s' "$TITLE" > "$TMP_CACHE" 2>/dev/null; then
        mv -f "$TMP_CACHE" "$CACHE_FILE" 2>/dev/null || rm -f "$TMP_CACHE" 2>/dev/null || true
      fi
    fi
  fi
fi

# 4. Early fallback while still (untitled): opening prompt snippet from transcript.jsonl
if [ -z "$TITLE" ] && [ -n "$CONV_ID" ]; then
  TFILE=""
  if [ -n "$TRANSCRIPT" ] && [ -f "$TRANSCRIPT" ]; then
    TFILE="$TRANSCRIPT"
  elif [ -f "$HOME/.gemini/antigravity-cli/brain/$CONV_ID/.system_generated/logs/transcript.jsonl" ]; then
    TFILE="$HOME/.gemini/antigravity-cli/brain/$CONV_ID/.system_generated/logs/transcript.jsonl"
  elif [ -f "$HOME/.gemini/antigravity/brain/$CONV_ID/.system_generated/logs/transcript.jsonl" ]; then
    TFILE="$HOME/.gemini/antigravity/brain/$CONV_ID/.system_generated/logs/transcript.jsonl"
  fi
  if [ -n "$TFILE" ]; then
    TITLE=$(grep -m1 '"type":"USER_INPUT"' "$TFILE" 2>/dev/null | jq -r '
      (.content // "")
      | gsub("(?s)^.*<USER_REQUEST>\\s*"; "")
      | gsub("(?s)\\s*</USER_REQUEST>.*$"; "")
      | gsub("[\\r\\n\\t]+"; " ")
      | gsub("  +"; " ")
      | sub("^ "; "")
      | sub(" $"; "")
      | .[0:50]
    ' 2>/dev/null || true)
  fi
fi

# 5. Final fallback: directory name
if [ -z "$TITLE" ] && [ -n "$CWD" ]; then
  TITLE=$(basename "${CWD%/}")
fi
if [ -z "$TITLE" ]; then
  TITLE="agy"
fi

printf '%s %s\n' "$ICON" "$TITLE"

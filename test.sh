#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TITLE_SH="$SCRIPT_DIR/title.sh"
TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

assert_eq() {
  local expected="$1"
  local actual="$2"
  local label="$3"
  if [ "$expected" != "$actual" ]; then
    echo "FAIL [$label]: expected '$expected', got '$actual'" >&2
    exit 1
  fi
  echo "PASS [$label]: $actual"
}

export TMPDIR="$TMP_ROOT/tmp"
mkdir -p "$TMPDIR"

# 1. Native conversation_title fast path (idle & working)
OUT="$(printf '{"conversation_title":"Fix OAuth refresh","agent_state":"idle"}\n' | "$TITLE_SH")"
assert_eq "✓ Fix OAuth refresh" "$OUT" "native title idle"

OUT="$(printf '{"conversation_title":"Fix OAuth refresh","agent_state":"working"}\n' | "$TITLE_SH")"
assert_eq "● Fix OAuth refresh" "$OUT" "native title working"

# 2. Custom icons via env vars
OUT="$(AGY_TITLE_IDLE_ICON="OK" AGY_TITLE_ACTIVE_ICON="..." printf '{"conversation_title":"Custom","agent_state":"idle"}\n' | AGY_TITLE_IDLE_ICON="OK" "$TITLE_SH")"
assert_eq "OK Custom" "$OUT" "custom idle icon"

# 3. Mock agy binary returning auto-generated title (workaround for #2188)
MOCK_BIN="$TMP_ROOT/bin"
mkdir -p "$MOCK_BIN"
cat <<'EOF' > "$MOCK_BIN/agy"
#!/usr/bin/env bash
cat <<'OUT'
Saved conversations: 2 (total 5.0 MB)

ID                                    SIZE     MODIFIED          STATUS  TITLE
11111111-1111-1111-1111-111111111111  1.2 MB   2026-12-09 10:00  active  Investigating Error Spike Threshold
22222222-2222-2222-2222-222222222222  512 KB   2026-12-09 10:01  active  (untitled)
OUT
EOF
chmod +x "$MOCK_BIN/agy"

OUT="$(PATH="$MOCK_BIN:$PATH" printf '{"conversation_id":"11111111-1111-1111-1111-111111111111","cwd":"/tmp/clerk_go","agent_state":"working"}\n' | PATH="$MOCK_BIN:$PATH" "$TITLE_SH")"
assert_eq "● Investigating Error Spike Threshold" "$OUT" "agy conversations list lookup"

# Verify cache hit (even without mock agy in PATH)
OUT="$(PATH="/usr/bin:/bin:/opt/homebrew/bin" HOME="$TMP_ROOT/empty-home" "$TITLE_SH" <<< '{"conversation_id":"11111111-1111-1111-1111-111111111111","cwd":"/tmp/clerk_go","agent_state":"idle"}')"
assert_eq "✓ Investigating Error Spike Threshold" "$OUT" "cached title hit"

# 4. (untitled) falls back to transcript.jsonl USER_INPUT (skipping non-USER_INPUT lines)
FAKE_HOME="$TMP_ROOT/fake-home"
TDIR="$FAKE_HOME/.gemini/antigravity-cli/brain/22222222-2222-2222-2222-222222222222/.system_generated/logs"
mkdir -p "$TDIR"
cat <<'EOF' > "$TDIR/transcript.jsonl"
{"step_index":0,"type":"SYSTEM","content":"init"}
{"step_index":1,"type":"USER_INPUT","content":"<USER_REQUEST>\n  investigate flaky webhook tests\n  in staging\n</USER_REQUEST>\n<ADDITIONAL_METADATA>ignored</ADDITIONAL_METADATA>"}
EOF

OUT="$(HOME="$FAKE_HOME" PATH="$MOCK_BIN:$PATH" "$TITLE_SH" <<< '{"conversation_id":"22222222-2222-2222-2222-222222222222","cwd":"/Users/test/clerk_go","agent_state":"working"}')"
assert_eq "● investigate flaky webhook tests in staging" "$OUT" "untitled transcript fallback"

# 5. Directory basename fallback (including trailing slash)
OUT="$(HOME="$FAKE_HOME" PATH="$MOCK_BIN:$PATH" "$TITLE_SH" <<< '{"cwd":"/Users/test/clerk_go/","agent_state":"idle"}')"
assert_eq "✓ clerk_go" "$OUT" "directory basename fallback"

# 6. install.sh + uninstall.sh end-to-end against isolated HOME
INST_HOME="$TMP_ROOT/inst-home"
mkdir -p "$INST_HOME/.gemini/antigravity-cli"
printf '{"theme":"dark"}\n' > "$INST_HOME/.gemini/antigravity-cli/settings.json"

HOME="$INST_HOME" "$SCRIPT_DIR/install.sh" >/dev/null
assert_eq "dark" "$(jq -r '.theme' "$INST_HOME/.gemini/antigravity-cli/settings.json")" "install preserves existing settings"
assert_eq "~/.gemini/antigravity-cli/title.sh" "$(jq -r '.title.command' "$INST_HOME/.gemini/antigravity-cli/settings.json")" "install sets title.command"
assert_eq "true" "$(jq -r '.title.enabled' "$INST_HOME/.gemini/antigravity-cli/settings.json")" "install enables title"

HOME="$INST_HOME" "$SCRIPT_DIR/uninstall.sh" >/dev/null
assert_eq "dark" "$(jq -r '.theme' "$INST_HOME/.gemini/antigravity-cli/settings.json")" "uninstall preserves existing settings"
assert_eq "null" "$(jq -r '.title' "$INST_HOME/.gemini/antigravity-cli/settings.json")" "uninstall removes title block"
if [ -e "$INST_HOME/.gemini/antigravity-cli/title.sh" ]; then
  echo "FAIL [uninstall]: title.sh still exists" >&2
  exit 1
fi
echo "PASS [uninstall]: removed title.sh"

echo "All tests passed."

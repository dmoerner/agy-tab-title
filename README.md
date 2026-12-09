# agy-tab-title

Dynamic terminal/tab titles for the [Antigravity CLI (`agy`)](https://antigravity.google/docs/cli/reference), designed for vertical tab bars (such as Rex) and multi-session workflows.

Sets your tab title to a compact status icon + short conversation summary — e.g.:

```text
● Investigating Error Spike Threshold
✓ Refactor auth middleware
```

- `●` — agent is working / thinking / running tools
- `✓` — agent is idle and waiting for input

Putting the title first (without a long workspace/model prefix) keeps the useful words visible even in a narrow vertical tab bar.

## Requirements

- `agy` (Antigravity CLI)
- `jq` (`brew install jq` on macOS)

## Install

```bash
git clone <repo-url> agy-tab-title
cd agy-tab-title
./install.sh
```

`install.sh` copies `title.sh` to `~/.gemini/antigravity-cli/title.sh` and adds the `"title"` block to `~/.gemini/antigravity-cli/settings.json` without clobbering your existing settings.

After installing, restart any running `agy` sessions (or run `/title on`).

## How it works

Whenever `agy` changes state, it pipes a JSON payload into `title.sh` and emits whatever `title.sh` prints as the terminal title. `title.sh` resolves the title in order:

1. **Native `conversation_title`** from `agy`'s `stdin` payload (used immediately on resumed sessions, after `/rename`, and once [google-antigravity/antigravity-cli#2188](https://github.com/google-antigravity/antigravity-cli/issues/2188) is fixed).
2. **Per-user temp cache** (`$TMPDIR/agy-title-cache-<uid>/<conversation_id>`).
3. **Workaround for [#2188](https://github.com/google-antigravity/antigravity-cli/issues/2188):** on brand-new sessions, `agy` currently omits `conversation_title` from the payload even after generating it in the background. `title.sh` queries `agy conversations list --limit 0` until the title appears (ignoring `(untitled)`), then caches it so subsequent updates are instant.
4. **Opening-prompt fallback:** while a brand-new session is still `(untitled)`, shows the first 50 characters of your first prompt from `transcript.jsonl`.
5. **Final fallback:** current directory name (e.g. `clerk_go`), or `agy`.

## Tips

- Toggle titles at any time inside `agy` with `/title on` or `/title off`.
- Override a session's title immediately with `/rename <short name>` (takes priority over the cached auto-generated title).
- Customize icons by setting `AGY_TITLE_IDLE_ICON` and `AGY_TITLE_ACTIVE_ICON` in your shell environment, or editing the defaults at the top of `title.sh`.

## Uninstall

```bash
./uninstall.sh
```

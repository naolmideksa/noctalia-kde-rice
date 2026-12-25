#!/usr/bin/env bash
# Adds working rules to OpenCode's global AGENTS.md (keeps what you already have).
set -euo pipefail
FILE="${XDG_CONFIG_HOME:-$HOME/.config}/opencode/AGENTS.md"
mkdir -p "$(dirname "$FILE")"
if grep -q '## Working habits' "$FILE" 2>/dev/null; then
    echo "Already installed: $FILE"; exit 0
fi
[[ -f "$FILE" ]] && cp "$FILE" "$FILE.bak"
cat >> "$FILE" <<'RULES'

## Working habits
- Before coding, check the installed version of each tool (`--version`, `--help`).
- Never invent commands, flags or APIs. Confirm them in `--help` or official docs. If you cannot, say so.
- Read existing scripts and config before writing new ones. Do not reuse names that would overwrite earlier work.
- Make the smallest change that solves the problem.
- After writing code, run a syntax check and a test. Say what you did not test.
- When something fails, read the logs and find the cause before changing code. Add logging if needed.
- After two failed attempts at the same fix, stop, list what you know, and try a different approach.
- Back up files before editing them. Ask before running anything destructive or using sudo.
RULES
echo "Added rules to $FILE"

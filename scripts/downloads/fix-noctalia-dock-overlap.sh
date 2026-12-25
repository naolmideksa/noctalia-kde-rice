#!/usr/bin/env bash
set -euo pipefail

CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/noctalia/settings.toml"

if [[ ! -f "$CONFIG" ]]; then
  printf 'Error: Noctalia settings not found: %s\n' "$CONFIG" >&2
  exit 1
fi

BACKUP="${CONFIG}.bak.$(date +%Y%m%d-%H%M%S)"
cp -a "$CONFIG" "$BACKUP"

python3 - "$CONFIG" <<'PY'
from pathlib import Path
import re
import sys

path = Path(sys.argv[1])
text = path.read_text()

# Locate the existing [dock] table without touching similarly named tables.
header = re.search(r'(?m)^\[dock\]\s*(?:#.*)?$', text)
if header:
    start = header.end()
    next_table = re.search(r'(?m)^\[+[^\]]+\]\s*(?:#.*)?$', text[start:])
    end = start + next_table.start() if next_table else len(text)
    section = text[start:end]

    key = re.search(r'(?m)^\s*reserve_space\s*=.*$', section)
    if key:
        section = section[:key.start()] + 'reserve_space = false' + section[key.end():]
    else:
        section = '\nreserve_space = false\n' + section
    text = text[:start] + section + text[end:]
else:
    if text and not text.endswith('\n'):
        text += '\n'
    text += '\n[dock]\nreserve_space = false\n'

path.write_text(text)
PY

if command -v noctalia >/dev/null 2>&1; then
  noctalia msg dock-reload >/dev/null 2>&1 || true
fi

printf 'Updated dock.reserve_space = false\nBackup: %s\n' "$BACKUP"
printf 'The existing Noctalia/KWin dodge script is unchanged.\n'

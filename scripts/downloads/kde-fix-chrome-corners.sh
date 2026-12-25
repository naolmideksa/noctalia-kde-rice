#!/usr/bin/env bash
# CLOSE Chrome/Brave/Chromium first. Run as your user, NOT with sudo.
set -euo pipefail

if pgrep -x 'chrome|chromium|brave|msedge' >/dev/null; then
  echo "A browser is still running. Quit it fully (check the tray), then rerun."
  exit 1
fi

# 1. browsers: use the system title bar, so they stop drawing their own shadow
python3 - <<'EOF'
import json, shutil
from pathlib import Path
base = Path.home() / ".config"
count = 0
for app in ("google-chrome", "chromium", "BraveSoftware/Brave-Browser", "microsoft-edge"):
    for f in (base / app).glob("*/Preferences"):
        data = json.loads(f.read_text(encoding="utf-8"))
        shutil.copy(f, f.with_name("Preferences.bak"))
        data.setdefault("browser", {})["custom_chrome_frame"] = False
        f.write_text(json.dumps(data), encoding="utf-8")
        count += 1
        print("fixed", f.parent)
if not count:
    print("No browser profiles found")
EOF

# 2. GTK apps: square corners so they sit flush under the bar
for v in 3.0 4.0; do
  d="$HOME/.config/gtk-$v"
  mkdir -p "$d"
  if ! grep -q 'square-corners' "$d/gtk.css" 2>/dev/null; then
    cat >> "$d/gtk.css" <<'EOF'

/* square-corners */
window, window.csd, decoration, .titlebar, headerbar {
  border-radius: 0;
}
EOF
  fi
done
echo "Done. Reopen your apps."

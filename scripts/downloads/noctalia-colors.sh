#!/usr/bin/env bash
# Apply the top bar colors from windowized-hyprland to Noctalia v5.
# Run inside your KDE session, with Noctalia running. No sudo.
set -euo pipefail

for c in noctalia git python3; do
  command -v "$c" >/dev/null || { echo "Missing: $c (this script needs Noctalia v5)"; exit 1; }
done
python3 -c 'import tomllib' || { echo "Need Python 3.11+"; exit 1; }

CFG="${XDG_CONFIG_HOME:-$HOME/.config}/noctalia"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/noctalia"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

git clone --depth 1 https://github.com/naolmideksa/windowized-hyprland.git "$TMP/repo"
noctalia config export full > "$TMP/current.toml" || { echo "Couldn't read your Noctalia config."; exit 1; }

# --- backup + undo ---
BK="$HOME/noctalia-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BK" "$CFG"
cp -a "$CFG" "$BK/config"
[ -d "$STATE" ] && cp -a "$STATE" "$BK/state"
{
  echo '#!/usr/bin/env bash'
  printf 'rm -rf %q && cp -a %q %q\n' "$CFG" "$BK/config" "$CFG"
  [ -d "$BK/state" ] && printf 'rm -rf %q && cp -a %q %q\n' "$STATE" "$BK/state" "$STATE"
  echo 'echo "Restored. Restart Noctalia."'
} > "$BK/undo.sh"

python3 - "$TMP/repo" "$TMP/current.toml" "$CFG" <<'PY'
import json, re, shutil, subprocess, sys, tomllib
from pathlib import Path

repo, current, cfg = map(Path, sys.argv[1:])

def merge(a, b):
    for k, v in b.items():
        if isinstance(v, dict) and isinstance(a.get(k), dict):
            merge(a[k], v)
        else:
            a[k] = v

# hand-written config first, GUI settings.toml last (it wins)
files = [p for p in repo.rglob("*.toml") if "noctalia" in p.parts]
data = {}
for p in sorted(files, key=lambda p: (p.name == "settings.toml", str(p))):
    try:
        merge(data, tomllib.loads(p.read_text()))
        print("read", p.relative_to(repo))
    except Exception as e:
        print("skipped", p.name, e)

def msg(*args):
    print("noctalia msg", *args)
    subprocess.run(["noctalia", "msg", *args], check=True)

theme = data.get("theme", {})
source = theme.get("source", "wallpaper")
if not theme:
    print("No theme section found, using Material You from the repo wallpaper.")

msg("theme-mode-set", theme.get("mode", "dark"))

if source == "wallpaper":
    wanted = data.get("wallpaper", {}).get("default", {}).get("path", "")
    name = Path(wanted).name or "vimal-s-GBg3jyGS-Ug-unsplash.jpg"
    found = next(repo.rglob(name), None)
    if not found:
        sys.exit(f"Wallpaper {name} isn't in the repo, so I can't recreate the colors.")
    dest = Path.home() / "Pictures" / name
    dest.parent.mkdir(exist_ok=True)
    shutil.copy(found, dest)
    msg("wallpaper-set", str(dest))
    msg("color-scheme-set", "wallpaper", theme.get("wallpaper_scheme", "m3-tonal-spot"))
else:
    key = {"builtin": "builtin", "community": "community_palette",
           "custom": "custom_palette"}[source]
    name = theme.get(key, "Noctalia")
    if source == "custom":
        found = next(repo.rglob(name + ".json"), None)
        if not found:
            sys.exit(f"Palette {name}.json isn't in the repo.")
        (cfg / "palettes").mkdir(exist_ok=True)
        shutil.copy(found, cfg / "palettes" / found.name)
    msg("color-scheme-set", source, name)

# bar color/transparency keys, only for bars you already have
mine = tomllib.loads(current.read_text()).get("bar", {})
out = []
for bar, opts in data.get("bar", {}).items():
    if not isinstance(opts, dict) or not isinstance(mine.get(bar), dict):
        continue
    keys = {k: v for k, v in opts.items()
            if re.search("color|opacity|fill|foreground|border", k)
            and isinstance(v, (str, int, float, bool))}
    if keys:
        out.append(f"[bar.{bar}]")
        out += [f"{k} = {json.dumps(v)}" for k, v in keys.items()]
if out:
    (cfg / "zz-repo-bar.toml").write_text("\n".join(out) + "\n")
    print("Bar settings written:", *out, sep="\n  ")
else:
    print("No matching bar color overrides to copy.")
PY

echo "Done. Undo with: bash $BK/undo.sh"

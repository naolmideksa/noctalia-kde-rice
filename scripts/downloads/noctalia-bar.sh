#!/usr/bin/env bash
# Copy the repo's top bar look into Noctalia's settings.toml (colors, border, shape, spacing).
set -euo pipefail
F="${XDG_STATE_HOME:-$HOME/.local/state}/noctalia/settings.toml"
[ -f "$F" ] || { echo "Not found: $F"; exit 1; }
B="$F.bak-$(date +%Y%m%d-%H%M%S)"
cp "$F" "$B"

python3 - "$F" <<'PY'
import re, sys, tomllib
path = sys.argv[1]
lines = open(path).read().splitlines()
HEADER = re.compile(r'^\s*\[{1,2}[\w."-]+\]{1,2}\s*(#.*)?$')

def end_of(i):
    j = i + 1
    while j < len(lines) and not HEADER.match(lines[j]):
        j += 1
    return j

def put(i, values):
    for key, val in values.items():
        for n in range(i + 1, end_of(i)):
            m = re.match(rf'(\s*){key}\s*=', lines[n])
            if m:
                lines[n] = f"{m[1]}{key} = {val}"
                break
        else:
            lines.insert(i + 1, f"{key} = {val}")

bar = {
    "border": '"#FFFFFF"', "background_opacity": "0.0",
    "capsule_border_width": "0.0", "thickness": "26",
    "widget_spacing": "12", "scale": "1.0",
    "radius": "24", "radius_top_left": "0", "radius_top_right": "0",
    "radius_bottom_left": "12", "radius_bottom_right": "12",
}
i = next((n for n, l in enumerate(lines) if l.strip() == "[bar.default]"), None)
if i is None:
    lines += ["", "[bar.default]"]
    i = len(lines) - 1
put(i, bar)

found = False
for n in range(len(lines) - 1, -1, -1):
    if lines[n].strip() == "[[bar.default.capsule_group]]":
        if any(re.match(r'\s*id\s*=\s*"g1"', l) for l in lines[n:end_of(n)]):
            put(n, {"fill": '"#12151A"', "border": '""', "opacity": "1.0"})
            found = True

text = "\n".join(lines) + "\n"
tomllib.loads(text)  # refuse to save a broken file
open(path, "w").write(text)
print("Bar updated." if found else "Bar updated (capsule group g1 not in this file, left as is).")
PY

rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/noctalia/zz-repo-bar.toml"
echo "Undo with: cp '$B' '$F'"

#!/usr/bin/env bash
# Dodge-windows behavior for the Noctalia v5 dock on KDE Plasma 6 (Wayland).
# Install:   bash noctalia-dock-dodge.sh
# Uninstall: bash noctalia-dock-dodge.sh remove
set -euo pipefail

# ---- settings (edit, then run the script again) ----
POSITION=bottom   # bottom | top | left | right  (same as your dock)
THICKNESS=72      # dock height (or width if left/right) plus edge margin, in px
LENGTH=0          # dock width (or height) in px, centered. 0 = the whole edge
# ----------------------------------------------------

ID=noctalia-dodge
SCRIPT_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/kwin/scripts/$ID"
UNIT_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

unload() {
  busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s "$ID" >/dev/null 2>&1 || true
}
reconfigure() {
  busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null
}

if [[ "${1:-}" == remove ]]; then
  kwriteconfig6 --file kwinrc --group Plugins --key "${ID}Enabled" false
  unload; reconfigure
  rm -rf "$SCRIPT_DIR"
  rm -f "$UNIT_DIR/$ID-show.service" "$UNIT_DIR/$ID-hide.service"
  systemctl --user daemon-reload
  noctalia msg config-set dock.auto_hide false || true
  echo "Removed."
  exit 0
fi

NOCTALIA=$(command -v noctalia) || { echo "noctalia not found in PATH" >&2; exit 1; }
command -v kwriteconfig6 >/dev/null || { echo "kwriteconfig6 not found (Plasma 6 needed)" >&2; exit 1; }

mkdir -p "$SCRIPT_DIR/contents/code" "$UNIT_DIR"

# KWin scripts cannot run commands, but they can start systemd units over D-Bus
# "hide" turns on Noctalia's pointer auto-hide, so the screen edge still reveals the dock
for action in show hide; do
  value=false; [[ $action == hide ]] && value=true
  cat > "$UNIT_DIR/$ID-$action.service" <<UNIT
[Unit]
Description=Noctalia dock $action
StartLimitIntervalSec=0

[Service]
Type=oneshot
ExecStart="$NOCTALIA" msg config-set dock.auto_hide $value
UNIT
done

cat > "$SCRIPT_DIR/metadata.json" <<JSON
{
  "KPackageStructure": "KWin/Script",
  "KPlugin": { "Id": "$ID", "Name": "Noctalia Dock Dodge" },
  "X-Plasma-API": "javascript",
  "X-Plasma-MainScript": "code/main.js"
}
JSON

cat > "$SCRIPT_DIR/contents/code/main.js" <<JS
const POSITION = "$POSITION", THICKNESS = $THICKNESS, LENGTH = $LENGTH;
let hidden = null;

function dockRect(s) {
    const side = POSITION === "left" || POSITION === "right";
    const full = side ? s.height : s.width;
    const len = LENGTH > 0 ? LENGTH : full;
    const off = (full - len) / 2;
    if (side) {
        const x = POSITION === "left" ? s.x : s.x + s.width - THICKNESS;
        return { x: x, y: s.y + off, width: THICKNESS, height: len };
    }
    const y = POSITION === "top" ? s.y : s.y + s.height - THICKNESS;
    return { x: s.x + off, y: y, width: len, height: THICKNESS };
}

// Noctalia's own surfaces (and other shell surfaces) are not real windows
function isShell(w) {
    const id = (w.resourceClass + " " + w.resourceName).toLowerCase();
    return id.indexOf("noctalia") >= 0 || !w.closeable;
}

function overlaps(w) {
    if (isShell(w)) return false;
    if (!(w.normalWindow || w.dialog) || w.minimized || !w.output) return false;
    const desk = workspace.currentDesktop;
    if (!w.onAllDesktops && !w.desktops.some(d => d.id === desk.id)) return false;
    if (w.activities.length && w.activities.indexOf(workspace.currentActivity) < 0) return false;
    const a = w.frameGeometry, b = dockRect(w.output.geometry);
    return a.x < b.x + b.width && a.x + a.width > b.x &&
           a.y < b.y + b.height && a.y + a.height > b.y;
}

function update() {
    const blocker = workspace.windowList().find(overlaps);
    const hide = blocker !== undefined;
    if (hide === hidden) return;
    hidden = hide;
    console.warn("noctalia-dodge: " + (hide ? "hide, blocked by class=" + blocker.resourceClass
        + " title=" + blocker.caption : "show"));
    callDBus("org.freedesktop.systemd1", "/org/freedesktop/systemd1",
             "org.freedesktop.systemd1.Manager", "StartUnit",
             "$ID-" + (hide ? "hide" : "show") + ".service", "replace");
}

function watch(w) {
    w.frameGeometryChanged.connect(update);
    w.minimizedChanged.connect(update);
    w.desktopsChanged.connect(update);
    w.activitiesChanged.connect(update);
    w.outputChanged.connect(update);
}

workspace.windowList().forEach(watch);
workspace.windowAdded.connect(w => { watch(w); update(); });
workspace.windowRemoved.connect(update);
workspace.currentDesktopChanged.connect(update);
workspace.currentActivityChanged.connect(update);
update();
JS

"$NOCTALIA" msg config-set dock.smart_auto_hide false
"$NOCTALIA" msg config-set dock.reserve_space false
"$NOCTALIA" msg dock-show   # clears the saved "hidden" state from the old version

systemctl --user daemon-reload
kwriteconfig6 --file kwinrc --group Plugins --key "${ID}Enabled" true
unload; reconfigure

echo "Installed."
echo "Move the mouse to the dock's screen edge to reveal it while a window covers it."

#!/usr/bin/env bash
# Dodge windows for the Noctalia top bar AND dock on KDE Plasma 6 (Wayland).
# Install:   bash noctalia-dodge-all.sh
# Uninstall: bash noctalia-dodge-all.sh remove
set -euo pipefail

BAR_NAME="default"
BAR_HEIGHT=26        # match your top bar thickness
DOCK_POSITION=bottom # bottom | left | right
DOCK_THICKNESS=72    # dock height (or width) plus edge margin, in px
DOCK_LENGTH=0        # dock width (or height) in px, centered. 0 = the whole edge

ID="noctalia-dodge"
SCRIPT_DIR="$HOME/.local/share/kwin/scripts/$ID"
UNIT_DIR="$HOME/.config/systemd/user"
NOCTALIA="$(command -v noctalia)" || { echo "noctalia not found in PATH"; exit 1; }

unload() {
    busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s "$ID" >/dev/null 2>&1 || true
}
reconfigure() { busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure; }
remove_units() { rm -f "$UNIT_DIR/$ID"-*.service; }

if [[ "${1:-}" == remove ]]; then
    kwriteconfig6 --file kwinrc --group Plugins --key "${ID}Enabled" false
    unload; reconfigure
    rm -rf "$SCRIPT_DIR"; remove_units
    systemctl --user daemon-reload
    "$NOCTALIA" msg config-set dock.auto_hide false || true
    "$NOCTALIA" msg bar-show "$BAR_NAME" || true
    "$NOCTALIA" msg bar-auto-hide-set off "$BAR_NAME" || true
    echo "Removed."; exit 0
fi

remove_units   # clears units from the earlier separate installers
mkdir -p "$SCRIPT_DIR/contents/code" "$UNIT_DIR"

cat > "$SCRIPT_DIR/metadata.json" <<JSON
{
    "KPackageStructure": "KWin/Script",
    "KPlugin": { "Id": "$ID", "Name": "Noctalia Dodge Windows", "Version": "3.0" },
    "X-Plasma-API": "javascript",
    "X-Plasma-MainScript": "code/main.js"
}
JSON

cat > "$SCRIPT_DIR/contents/code/main.js" <<JS
const BAR_HEIGHT = $BAR_HEIGHT, POSITION = "$DOCK_POSITION";
const THICKNESS = $DOCK_THICKNESS, LENGTH = $DOCK_LENGTH;
JS

cat >> "$SCRIPT_DIR/contents/code/main.js" <<'JS'
const state = {};   // "bar:<output>" or "dock" -> currently hidden?

function isRealWindow(w) {
    if (!w || w.deleted || w.minimized || w.hidden || w.skipTaskbar || w.opacity === 0) return false;
    const id = (w.resourceClass + " " + w.resourceName).toLowerCase();
    if (id.indexOf("noctalia") >= 0 || !w.closeable) return false;
    if (!(w.normalWindow || w.dialog || w.utility)) return false;
    if (w.activities.length && w.activities.indexOf(workspace.currentActivity) < 0) return false;
    return w.onAllDesktops || w.desktops.some(d => d.id === workspace.currentDesktop.id);
}

function intersects(a, b) {
    return a.x < b.x + b.width && a.x + a.width > b.x &&
           a.y < b.y + b.height && a.y + a.height > b.y;
}

function barRect(s) {
    return { x: s.x, y: s.y, width: s.width, height: BAR_HEIGHT };
}

function dockRect(s) {
    const side = POSITION !== "bottom";
    const full = side ? s.height : s.width;
    const len = LENGTH > 0 ? LENGTH : full;
    const off = (full - len) / 2;
    if (!side)
        return { x: s.x + off, y: s.y + s.height - THICKNESS, width: len, height: THICKNESS };
    const x = POSITION === "left" ? s.x : s.x + s.width - THICKNESS;
    return { x: x, y: s.y + off, width: THICKNESS, height: len };
}

function apply(key, hide, unit) {
    if (state[key] === hide) return;
    state[key] = hide;
    console.warn("noctalia-dodge:", key, hide ? "hide" : "show");
    callDBus("org.freedesktop.systemd1", "/org/freedesktop/systemd1",
             "org.freedesktop.systemd1.Manager", "StartUnit", unit, "replace");
}

function update() {
    const windows = workspace.windowList().filter(isRealWindow);
    let dockHide = false;
    for (const screen of workspace.screens) {
        const g = screen.geometry;
        const hide = windows.some(w => intersects(w.frameGeometry, barRect(g)));
        apply("bar:" + screen.name, hide,
              "noctalia-dodge-bar-" + (hide ? "hide" : "show") + "@" + screen.name + ".service");
        if (windows.some(w => intersects(w.frameGeometry, dockRect(g)))) dockHide = true;
    }
    apply("dock", dockHide, "noctalia-dodge-dock-" + (dockHide ? "hide" : "show") + ".service");
}

function watch(w) {
    w.frameGeometryChanged.connect(update);
    w.minimizedChanged.connect(update);
    w.desktopsChanged.connect(update);
    w.activitiesChanged.connect(update);
}

workspace.windowList().forEach(watch);
workspace.windowAdded.connect(w => { watch(w); update(); });
workspace.windowRemoved.connect(update);
workspace.currentDesktopChanged.connect(update);
workspace.currentActivityChanged.connect(update);
workspace.screensChanged.connect(update);
update();
JS

unit() {   # unit <file> <conflicting unit> <ExecStart lines...>
    local file="$1" other="$2"; shift 2
    { printf '[Unit]\nStartLimitIntervalSec=0\nConflicts=%s\n\n[Service]\nType=oneshot\n' "$other"
      printf 'ExecStart=%s\n' "$@"; } > "$UNIT_DIR/$file"
}

unit "$ID-bar-hide@.service" "$ID-bar-show@%i.service" \
    "$NOCTALIA msg bar-auto-hide-set on $BAR_NAME %i" \
    "$NOCTALIA msg bar-hide $BAR_NAME %i"
unit "$ID-bar-show@.service" "$ID-bar-hide@%i.service" \
    "$NOCTALIA msg bar-auto-hide-set on $BAR_NAME %i" \
    "$NOCTALIA msg bar-show $BAR_NAME %i" \
    "$(command -v sleep) 1" \
    "$NOCTALIA msg bar-auto-hide-set off $BAR_NAME %i"
unit "$ID-dock-hide.service" "$ID-dock-show.service" "$NOCTALIA msg config-set dock.auto_hide true"
unit "$ID-dock-show.service" "$ID-dock-hide.service" "$NOCTALIA msg config-set dock.auto_hide false"

"$NOCTALIA" msg config-set dock.smart_auto_hide false
"$NOCTALIA" msg config-set dock.reserve_space false
"$NOCTALIA" msg dock-show

systemctl --user daemon-reload
unload
kwriteconfig6 --file kwinrc --group Plugins --key "${ID}Enabled" true
reconfigure
echo "Installed."

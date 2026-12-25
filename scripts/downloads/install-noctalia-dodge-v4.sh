#!/usr/bin/env bash
# Noctalia Dodge Windows v4 — KDE Plasma 6 / KWin Wayland
# Keeps the existing top-bar behavior and adds a bottom-dock collision detector.
# KWin script -> D-Bus -> systemd user units -> Noctalia IPC.
set -euo pipefail

BAR_NAME="default"
BAR_HEIGHT=26
DOCK_HEIGHT=64       # Noctalia default: icon_size 48 + cross_axis_padding 8*2
DOCK_MARGIN=0        # Match [dock].margin_edge
ID="noctalia-dodge"

NOCTALIA="$(command -v noctalia)" || { echo "error: noctalia not found in PATH"; exit 1; }
BUSCTL="$(command -v busctl)" || { echo "error: busctl not found"; exit 1; }
KWCONFIG="$(command -v kwriteconfig6)" || { echo "error: kwriteconfig6 not found"; exit 1; }
SLEEP="$(command -v sleep)"
SCRIPT_DIR="$HOME/.local/share/kwin/scripts/$ID"
UNIT_DIR="$HOME/.config/systemd/user"

# Back up the previous version instead of deleting it.
if [[ -d "$SCRIPT_DIR" ]]; then
    mv "$SCRIPT_DIR" "$HOME/${ID}.backup.$(date +%Y%m%d-%H%M%S)"
fi
mkdir -p "$SCRIPT_DIR/contents/code" "$UNIT_DIR"

cat > "$SCRIPT_DIR/metadata.json" <<EOF
{
    "KPackageStructure": "KWin/Script",
    "KPlugin": {
        "Id": "$ID",
        "Name": "Noctalia Dodge Windows",
        "Description": "Hide Noctalia bar and bottom dock when windows overlap them",
        "Version": "4.0",
        "License": "MIT"
    },
    "X-Plasma-API": "javascript",
    "X-Plasma-MainScript": "code/main.js"
}
EOF

cat > "$SCRIPT_DIR/contents/code/main.js" <<EOF
const BAR_HEIGHT = $BAR_HEIGHT;
const DOCK_HEIGHT = $DOCK_HEIGHT;
const DOCK_MARGIN = $DOCK_MARGIN;
const BAR_NAME = "$BAR_NAME";

const barState = {};
let dockHidden = null;

function onCurrentDesktop(w) {
    if (w.onAllDesktops)
        return true;
    return Array.isArray(w.desktops) &&
        w.desktops.some(d => d.id === workspace.currentDesktop.id);
}

function isRelevantWindow(w) {
    if (!w || w.deleted || w.minimized || w.hidden)
        return false;
    if (w.skipTaskbar || w.opacity === 0)
        return false;
    if (!(w.normalWindow || w.dialog || w.utility))
        return false;
    return onCurrentDesktop(w);
}

function overlapsRect(g, r) {
    return g.x < r.x + r.width &&
           g.x + g.width > r.x &&
           g.y < r.y + r.height &&
           g.y + g.height > r.y;
}

function touchesBar(w, screen) {
    if (!isRelevantWindow(w))
        return false;
    const g = w.frameGeometry;
    const s = screen.geometry;
    const barRect = {
        x: s.x,
        y: s.y,
        width: s.width,
        height: BAR_HEIGHT
    };
    return overlapsRect(g, barRect);
}

function touchesBottomDockZone(w, screen) {
    if (!isRelevantWindow(w))
        return false;
    const g = w.frameGeometry;
    const s = screen.geometry;
    const dockTop = s.y + s.height - DOCK_MARGIN - DOCK_HEIGHT;
    const dockRect = {
        x: s.x,
        y: dockTop,
        width: s.width,
        height: DOCK_HEIGHT
    };
    return overlapsRect(g, dockRect);
}

function startUnit(unit) {
    callDBus(
        "org.freedesktop.systemd1",
        "/org/freedesktop/systemd1",
        "org.freedesktop.systemd1.Manager",
        "StartUnit",
        unit,
        "replace"
    );
}

function update() {
    const windows = workspace.windowList();
    let anyDockCollision = false;

    for (const screen of workspace.screens) {
        const barBlocker = windows.find(w => touchesBar(w, screen));
        const hideBar = barBlocker !== undefined;

        if (barState[screen.name] !== hideBar) {
            barState[screen.name] = hideBar;
            const action = hideBar ? "hide" : "show";
            startUnit("noctalia-dodge-" + action + "@" + screen.name + ".service");
            console.warn("noctalia-dodge:", screen.name, "bar", action);
        }

        if (!anyDockCollision &&
            windows.some(w => touchesBottomDockZone(w, screen))) {
            anyDockCollision = true;
        }
    }

    // Noctalia's dock-hide/dock-show IPC controls all dock instances globally.
    // Therefore one collision on any output hides the dock on every output.
    if (dockHidden !== anyDockCollision) {
        dockHidden = anyDockCollision;
        startUnit(anyDockCollision
            ? "noctalia-dodge-dock-hide.service"
            : "noctalia-dodge-dock-show.service");
        console.warn("noctalia-dodge: dock", anyDockCollision ? "hide" : "show");
    }
}

function watch(w) {
    if (!w || w.__noctaliaDodgeWatched)
        return;
    w.__noctaliaDodgeWatched = true;
    w.frameGeometryChanged.connect(update);
    w.minimizedChanged.connect(update);
    w.desktopsChanged.connect(update);
}

workspace.windowList().forEach(watch);
workspace.windowAdded.connect(w => {
    watch(w);
    update();
});
workspace.windowRemoved.connect(update);
workspace.currentDesktopChanged.connect(update);
workspace.screensChanged.connect(update);
update();
EOF

# Existing top-bar units, retaining the proven v3 reveal/pin sequence.
cat > "$UNIT_DIR/noctalia-dodge-hide@.service" <<EOF
[Unit]
StartLimitIntervalSec=0
Conflicts=noctalia-dodge-show@%i.service

[Service]
Type=oneshot
ExecStart=$NOCTALIA msg bar-auto-hide-set on $BAR_NAME %i
ExecStart=$NOCTALIA msg bar-hide $BAR_NAME %i
EOF

cat > "$UNIT_DIR/noctalia-dodge-show@.service" <<EOF
[Unit]
StartLimitIntervalSec=0
Conflicts=noctalia-dodge-hide@%i.service

[Service]
Type=oneshot
ExecStart=$NOCTALIA msg bar-auto-hide-set on $BAR_NAME %i
ExecStart=$NOCTALIA msg bar-show $BAR_NAME %i
ExecStart=$SLEEP 1
ExecStart=$NOCTALIA msg bar-auto-hide-set off $BAR_NAME %i
EOF

# Dock IPC is global in Noctalia 5.8.0 (not per-monitor).
cat > "$UNIT_DIR/noctalia-dodge-dock-hide.service" <<EOF
[Unit]
StartLimitIntervalSec=0
Conflicts=noctalia-dodge-dock-show.service

[Service]
Type=oneshot
ExecStart=$NOCTALIA msg dock-hide
EOF

cat > "$UNIT_DIR/noctalia-dodge-dock-show.service" <<EOF
[Unit]
StartLimitIntervalSec=0
Conflicts=noctalia-dodge-dock-hide.service

[Service]
Type=oneshot
ExecStart=$NOCTALIA msg dock-show
EOF

systemctl --user daemon-reload

# Disable dock's own auto-hide modes; the KWin collision script owns visibility.
"$NOCTALIA" msg config-set dock.auto_hide false >/dev/null
"$NOCTALIA" msg config-set dock.smart_auto_hide false >/dev/null
"$NOCTALIA" msg config-set dock.reserve_space false >/dev/null

# Reload/enable the KWin script.
"$BUSCTL" --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s "$ID" >/dev/null 2>&1 || true
"$KWCONFIG" --file kwinrc --group Plugins --key "${ID}Enabled" true
"$BUSCTL" --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null

echo
echo "Installed Noctalia Dodge Windows v4."
echo "Top bar: ${BAR_HEIGHT}px; bottom dock collision zone: ${DOCK_HEIGHT}px."
echo "Dock auto-hide/smart-auto-hide disabled; reserve_space disabled."
echo "NOTE: dock-hide/dock-show are global Noctalia commands, so a collision on any monitor hides all dock instances."
echo "If your dock uses different dimensions, edit DOCK_HEIGHT and DOCK_MARGIN in this installer and rerun it."

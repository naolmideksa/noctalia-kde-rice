#!/usr/bin/env bash
# Noctalia "Dodge Windows" for KDE Plasma 6 (Wayland).
# KWin script -> D-Bus -> systemd user unit -> noctalia msg
set -euo pipefail

BAR_NAME="default"
BAR_HEIGHT=26          # match your bar thickness
ID="noctalia-dodge"

NOCTALIA="$(command -v noctalia)" || { echo "noctalia not found in PATH"; exit 1; }
SCRIPT_DIR="$HOME/.local/share/kwin/scripts/$ID"
UNIT_DIR="$HOME/.config/systemd/user"

# back up any earlier attempt
if [ -d "$SCRIPT_DIR" ]; then
    mv "$SCRIPT_DIR" "$HOME/$ID.bak.$(date +%s)"
fi
mkdir -p "$SCRIPT_DIR/contents/code" "$UNIT_DIR"

cat > "$SCRIPT_DIR/metadata.json" <<EOF
{
    "KPackageStructure": "KWin/Script",
    "KPlugin": {
        "Id": "$ID",
        "Name": "Noctalia Dodge Windows",
        "Version": "2.0",
        "License": "MIT"
    },
    "X-Plasma-API": "javascript",
    "X-Plasma-MainScript": "code/main.js"
}
EOF

cat > "$SCRIPT_DIR/contents/code/main.js" <<EOF
const BAR_HEIGHT = $BAR_HEIGHT;
EOF

cat >> "$SCRIPT_DIR/contents/code/main.js" <<'EOF'
const state = {};   // output name -> currently hidden?

function onCurrentDesktop(w) {
    return w.onAllDesktops ||
        w.desktops.some(d => d.id === workspace.currentDesktop.id);
}

function touchesBar(w, screen) {
    if (!w || w.deleted || w.minimized) return false;
    // ignore invisible helper windows (e.g. xwaylandvideobridge)
    if (w.hidden || w.skipTaskbar || w.opacity === 0) return false;
    if (!(w.normalWindow || w.dialog || w.utility)) return false;
    if (!onCurrentDesktop(w)) return false;

    const g = w.frameGeometry;
    const s = screen.geometry;
    return g.x < s.x + s.width && g.x + g.width > s.x &&
           g.y < s.y + BAR_HEIGHT && g.y + g.height > s.y;
}

function update() {
    const windows = workspace.windowList();
    for (const screen of workspace.screens) {
        const blocker = windows.find(w => touchesBar(w, screen));
        const hide = blocker !== undefined;
        if (state[screen.name] === hide) continue;
        state[screen.name] = hide;
        console.warn("noctalia-dodge:", screen.name, hide ?
            "hide for " + blocker.resourceClass + " " + JSON.stringify(blocker.caption) : "show");

        const unit = "noctalia-dodge-" + (hide ? "hide" : "show") +
                     "@" + screen.name + ".service";
        callDBus("org.freedesktop.systemd1", "/org/freedesktop/systemd1",
                 "org.freedesktop.systemd1.Manager", "StartUnit",
                 unit, "replace");
    }
}

function watch(w) {
    w.frameGeometryChanged.connect(update);
    w.minimizedChanged.connect(update);
    w.desktopsChanged.connect(update);
}

workspace.windowList().forEach(watch);
workspace.windowAdded.connect(w => { watch(w); update(); });
workspace.windowRemoved.connect(update);
workspace.currentDesktopChanged.connect(update);
workspace.screensChanged.connect(update);
update();
EOF

# hide: retract with animation, top-edge hover still reveals it
cat > "$UNIT_DIR/noctalia-dodge-hide@.service" <<EOF
[Unit]
StartLimitIntervalSec=0
Conflicts=noctalia-dodge-show@%i.service

[Service]
Type=oneshot
ExecStart=$NOCTALIA msg bar-auto-hide-set on $BAR_NAME %i
ExecStart=$NOCTALIA msg bar-hide $BAR_NAME %i
EOF

# show: fully reveal FIRST, then pin. Turning auto-hide off while the bar
# is still hidden can leave Noctalia ignoring later show commands.
cat > "$UNIT_DIR/noctalia-dodge-show@.service" <<EOF
[Unit]
StartLimitIntervalSec=0
Conflicts=noctalia-dodge-hide@%i.service

[Service]
Type=oneshot
ExecStart=$NOCTALIA msg bar-auto-hide-set on $BAR_NAME %i
ExecStart=$NOCTALIA msg bar-show $BAR_NAME %i
ExecStart=$(command -v sleep) 1
ExecStart=$NOCTALIA msg bar-auto-hide-set off $BAR_NAME %i
EOF

systemctl --user daemon-reload

# reload KWin script
busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s "$ID" >/dev/null 2>&1 || true
kwriteconfig6 --file kwinrc --group Plugins --key "${ID}Enabled" true
busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure

echo "Installed. Maximize a window to test."

#!/usr/bin/env bash
# Safe Qylock-inspired styling for KDE Plasma's native KScreenLocker.
# Does not replace PAM, the lock-screen controller, or the password field.
# Run as your normal user, never with sudo.
set -Eeuo pipefail

SRC="/usr/share/plasma/shells/org.kde.plasma.desktop"
DST="$HOME/.local/share/plasma/shells/org.kde.plasma.desktop"
FONT_DIR="$HOME/.local/share/fonts"
FONT="$FONT_DIR/GoogleSansFlex.ttf"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP=""

if [[ "${1:-}" == "--uninstall" ]]; then
    rm -rf -- "$DST"
    echo "Removed the custom overlay. The next lock uses the stock Plasma lock screen."
    echo "Any previous overlay backups were left untouched in your home directory."
    exit 0
fi

if [[ ! -d "$SRC/contents/lockscreen" || ! -f "$SRC/contents/lockscreen/LockScreenUi.qml" ]]; then
    echo "ERROR: Plasma's desktop shell was not found at $SRC" >&2
    exit 1
fi
command -v python3 >/dev/null || { echo "ERROR: python3 is required." >&2; exit 1; }
command -v curl >/dev/null || { echo "ERROR: curl is required to install Google Sans Flex." >&2; exit 1; }

SUCCESS=0
rollback() {
    status=$?
    if [[ "$SUCCESS" != "1" && "$status" -ne 0 ]]; then
        echo "Installation failed; rolling back the overlay." >&2
        rm -rf -- "$DST"
        if [[ -n "$BACKUP" && -d "$BACKUP" ]]; then
            mv -- "$BACKUP" "$DST"
        fi
    fi
}
trap rollback EXIT

mkdir -p "$FONT_DIR"
if [[ ! -s "$FONT" ]]; then
    TMP_ZIP="$(mktemp)"
    echo "Downloading Google Sans Flex from Google Fonts..."
    curl -fL --retry 2 --connect-timeout 15 \
        'https://fonts.google.com/download?family=Google%20Sans%20Flex' -o "$TMP_ZIP"
    python3 - "$TMP_ZIP" "$FONT" <<'PY'
import sys, zipfile, pathlib, shutil
archive, target = map(pathlib.Path, sys.argv[1:])
with zipfile.ZipFile(archive) as z:
    fonts = [n for n in z.namelist() if n.lower().endswith((".ttf", ".otf"))]
    if not fonts:
        raise SystemExit("Google Fonts archive contained no TTF/OTF font.")
    chosen = next((n for n in fonts if "GoogleSansFlex[" in n), fonts[0])
    with z.open(chosen) as src, target.open("wb") as dst:
        shutil.copyfileobj(src, dst)
PY
    rm -f "$TMP_ZIP"
    command -v fc-cache >/dev/null && fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || true
fi

mkdir -p "${DST%/*}"
if [[ -e "$DST" || -L "$DST" ]]; then
    BACKUP="$HOME/plasma-shell-backup-materialyou-$STAMP"
    mv -- "$DST" "$BACKUP"
fi

# Dereference all system-shell symlinks into a complete user copy.
# The previous cp -rs approach left config.xml resolving outside the overlay,
# which Plasma rejects as a path-traversal attempt.
mkdir -p "$DST"
cp -aL "$SRC/." "$DST/"

python3 - "$DST/contents/lockscreen/LockScreenUi.qml" <<'PY'
from pathlib import Path
import re, sys

path = Path(sys.argv[1])
qml = path.read_text(encoding="utf-8")
pattern = re.compile(
    r"(?m)^(?P<i>[ \t]*)Clock\s*\{\s*\n"
    r"(?P=i)[ \t]*id:\s*clock\b.*?"
    r"^(?P=i)\}",
    re.S,
)
matches = list(pattern.finditer(qml))
if len(matches) != 1:
    raise SystemExit(
        "Could not safely identify exactly one native Clock { id: clock } block. "
        "No authentication QML was modified."
    )

i = matches[0].group("i")
clock = f'''{i}Item {{
{i}    id: clock
{i}    property Item shadow: clockShadow
{i}    property date now: new Date()
{i}    visible: y > 0 && config.alwaysShowClock
{i}    anchors.horizontalCenter: parent.horizontalCenter
{i}    y: (mainBlock.userList.y + mainStack.y) / 2 - height / 2
{i}    width: clockColumn.implicitWidth
{i}    height: clockColumn.implicitHeight

{i}    Timer {{
{i}        interval: 1000
{i}        running: true
{i}        repeat: true
{i}        onTriggered: clock.now = new Date()
{i}    }}

{i}    Column {{
{i}        id: clockColumn
{i}        anchors.horizontalCenter: parent.horizontalCenter
{i}        spacing: -16

{i}        Text {{
{i}            text: Qt.formatTime(clock.now, "HH")
{i}            color: "#FFFFFF"
{i}            font.family: "Google Sans Flex"
{i}            font.pixelSize: Math.min(lockScreenRoot.height * 0.153, 166)
{i}            font.weight: Font.Light
{i}            horizontalAlignment: Text.AlignHCenter
{i}        }}

{i}        Text {{
{i}            text: Qt.formatTime(clock.now, "mm")
{i}            color: "#FFFFFF"
{i}            font.family: "Google Sans Flex"
{i}            font.pixelSize: Math.min(lockScreenRoot.height * 0.153, 166)
{i}            font.weight: Font.Light
{i}            horizontalAlignment: Text.AlignHCenter
{i}        }}

{i}        Rectangle {{
{i}            anchors.horizontalCenter: parent.horizontalCenter
{i}            width: dateLabel.implicitWidth + 42
{i}            height: 42
{i}            radius: height / 2
{i}            color: "#292929"
{i}            border.width: 1
{i}            border.color: "#555555"

{i}            Text {{
{i}                id: dateLabel
{i}                anchors.centerIn: parent
{i}                text: Qt.formatDate(clock.now, "dddd, d MMMM")
{i}                color: "#FFFFFF"
{i}                font.family: "Google Sans Flex"
{i}                font.pixelSize: 15
{i}                font.weight: Font.Medium
{i}            }}
{i}        }}
{i}    }}
{i}}}'''
qml = qml[:matches[0].start()] + clock + qml[matches[0].end():]
path.write_text(qml, encoding="utf-8")
PY

SUCCESS=1
trap - EXIT
echo
echo "Installed corrected Qylock-inspired styling."
echo "Google Sans Flex; all clock/date text white; clock size reduced by 10%."
echo "Native Plasma password UI, controller and PAM authentication were left untouched."
if [[ -n "$BACKUP" ]]; then
    echo "Previous overlay backup: $BACKUP"
fi
echo
echo "Preview: /usr/lib/kscreenlocker_greet --testing"
echo "Uninstall: bash \"$0\" --uninstall"

#!/usr/bin/env bash
# Qylock-inspired Material You clock for KDE Plasma's native KScreenLocker.
# Keeps Plasma's native MainBlock/password field/PAM authentication untouched.
# Run as your normal user, NOT with sudo.

set -Eeuo pipefail

SRC="/usr/share/plasma/shells/org.kde.plasma.desktop"
DST="$HOME/.local/share/plasma/shells/org.kde.plasma.desktop"
FONT_DIR="$HOME/.local/share/fonts"
FONT="$FONT_DIR/GoogleSansFlex.ttf"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP=""
OVERLAY_MUTATED=0
SUCCESS=0

FONT_URL_OFFICIAL='https://raw.githubusercontent.com/google/fonts/main/ofl/googlesansflex/GoogleSansFlex%5BGRAD%2CROND%2Copsz%2Cslnt%2Cwdth%2Cwght%5D.ttf'
FONT_URL_FALLBACK='https://raw.githubusercontent.com/he1zu/google-sans-flex/main/GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf'

restore_latest_backup() {
    local latest
    latest="$(find "$HOME" -maxdepth 1 -mindepth 1 -type d \
        -name 'plasma-shell-backup-materialyou-*' -printf '%T@ %p\n' 2>/dev/null \
        | sort -nr | head -n1 | cut -d' ' -f2- || true)"
    if [[ -n "$latest" && -d "$latest" ]]; then
        mkdir -p "${DST%/*}"
        mv -- "$latest" "$DST"
        echo "Restored previous overlay: $latest"
    else
        echo "No previous overlay backup found; Plasma will use its system shell."
    fi
}

if [[ "${1:-}" == "--uninstall" ]]; then
    rm -rf -- "$DST"
    restore_latest_backup
    echo "Uninstall complete."
    exit 0
fi

if [[ ! -d "$SRC/contents/lockscreen" || ! -f "$SRC/contents/lockscreen/LockScreenUi.qml" ]]; then
    echo "ERROR: Plasma's native lock-screen files were not found at:"
    echo "  $SRC/contents/lockscreen"
    exit 1
fi

command -v python3 >/dev/null || { echo "ERROR: python3 is required."; exit 1; }
command -v curl >/dev/null || { echo "ERROR: curl is required to download Google Sans Flex."; exit 1; }

rollback() {
    if [[ "$SUCCESS" != "1" && "$OVERLAY_MUTATED" == "1" ]]; then
        echo "Install failed after changing the overlay; restoring the previous state." >&2
        rm -rf -- "$DST"
        if [[ -n "$BACKUP" && -d "$BACKUP" ]]; then
            mv -- "$BACKUP" "$DST"
        fi
    fi
}
trap rollback EXIT

mkdir -p "$FONT_DIR"
TMP_FONT="$(mktemp "$FONT_DIR/.GoogleSansFlex.XXXXXX.ttf")"
cleanup() { rm -f -- "${TMP_FONT:-}"; }
trap 'cleanup; rollback' EXIT

font_is_valid() {
    python3 - "$1" <<'PY'
import pathlib, sys
p = pathlib.Path(sys.argv[1])
try:
    with p.open("rb") as f:
        signature = f.read(4)
    valid = signature in (b"\x00\x01\x00\x00", b"OTTO", b"ttcf", b"true")
    raise SystemExit(0 if valid and p.stat().st_size > 100_000 else 1)
except OSError:
    raise SystemExit(1)
PY
}

if ! font_is_valid "$FONT"; then
    echo "Downloading Google Sans Flex directly as a TTF..."
    DOWNLOADED=0

    for URL in "$FONT_URL_OFFICIAL" "$FONT_URL_FALLBACK"; do
        : > "$TMP_FONT"
        if curl -fL --retry 2 --connect-timeout 15 "$URL" -o "$TMP_FONT" \
            && font_is_valid "$TMP_FONT"; then
            DOWNLOADED=1
            break
        fi
        echo "That source did not return a valid TTF; trying the fallback source..."
    done

    if [[ "$DOWNLOADED" != "1" ]]; then
        echo "ERROR: Neither source returned a valid TrueType font."
        echo "No Plasma files were changed."
        exit 1
    fi

    install -m 0644 "$TMP_FONT" "$FONT"
    echo "Google Sans Flex installed."
else
    echo "Google Sans Flex is already installed."
fi

command -v fc-cache >/dev/null && fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || true

# Create a complete dereferenced shell copy. A symlink-only overlay causes
# Plasma's package loader to reject linked files such as contents/lockscreen/config.xml.
mkdir -p "${DST%/*}"
if [[ -e "$DST" || -L "$DST" ]]; then
    BACKUP="$HOME/plasma-shell-backup-materialyou-$STAMP"
    mv -- "$DST" "$BACKUP"
fi
OVERLAY_MUTATED=1
mkdir -p "$DST"
cp -aL "$SRC/." "$DST/"

# Replace only the visual Clock item in LockScreenUi.qml.
# MainBlock.qml and all native authentication code remain unchanged.
python3 - "$DST/contents/lockscreen/LockScreenUi.qml" <<'PY'
from pathlib import Path
import re
import sys
import textwrap

path = Path(sys.argv[1])
qml = path.read_text(encoding="utf-8")

# Safety checks: refuse to edit an unexpected Plasma file.
if "authenticator.respond(" not in qml or "MainBlock" not in qml:
    raise SystemExit(
        "This LockScreenUi.qml does not match the expected native Plasma structure. "
        "No QML changes were written."
    )

pattern = re.compile(
    r"(?m)^(?P<indent>[ \t]*)Clock[ \t]*\{[ \t]*\r?\n"
    r"(?P=indent)[ \t]*id:[ \t]*clock\b.*?"
    r"^(?P=indent)\}",
    re.DOTALL,
)
matches = list(pattern.finditer(qml))
if len(matches) != 1:
    raise SystemExit(
        f"Expected exactly one native Clock {{ id: clock }} block; found {len(matches)}. "
        "No QML changes were written."
    )

indent = matches[0].group("indent")
replacement = textwrap.dedent(r'''
    Item {
        id: clock
        property Item shadow: clockShadow
        property date now: new Date()

        visible: y > 0 && config.alwaysShowClock
        anchors.horizontalCenter: parent.horizontalCenter
        y: (mainBlock.userList.y + mainStack.y) / 2 - height / 2
        width: clockColumn.implicitWidth
        height: clockColumn.implicitHeight

        Timer {
            interval: 1000
            running: true
            repeat: true
            onTriggered: clock.now = new Date()
        }

        Column {
            id: clockColumn
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: -16

            Text {
                text: Qt.formatTime(clock.now, "HH")
                color: "#FFFFFF"
                font.family: "Google Sans Flex"
                // Original clock used 0.24 × screen height; 0.216 is 10% smaller.
                font.pixelSize: Math.min(lockScreenRoot.height * 0.216, 234)
                font.weight: Font.Light
                horizontalAlignment: Text.AlignHCenter
            }

            Text {
                text: Qt.formatTime(clock.now, "mm")
                color: "#FFFFFF"
                font.family: "Google Sans Flex"
                font.pixelSize: Math.min(lockScreenRoot.height * 0.216, 234)
                font.weight: Font.Light
                horizontalAlignment: Text.AlignHCenter
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: dateLabel.implicitWidth + 42
                height: 42
                radius: height / 2
                color: "#292929"
                border.width: 1
                border.color: "#555555"

                Text {
                    id: dateLabel
                    anchors.centerIn: parent
                    text: Qt.formatDate(clock.now, "dddd, d MMMM")
                    color: "#FFFFFF"
                    font.family: "Google Sans Flex"
                    font.pixelSize: 15
                    font.weight: Font.Medium
                }
            }
        }
    }
''').strip("\n")

replacement = textwrap.indent(replacement, indent)
patched = qml[:matches[0].start()] + replacement + qml[matches[0].end():]

# Verify the password submission code survived the visual-only edit.
if "authenticator.respond(" not in patched or "onPasswordResult" not in patched:
    raise SystemExit("Authentication callback verification failed; refusing to write QML.")

path.write_text(patched, encoding="utf-8")
PY

SUCCESS=1
trap - EXIT
cleanup

echo
echo "Installed the Qylock-inspired Material You clock."
echo "Font: Google Sans Flex | Clock/date text: white | Clock: 10% smaller."
echo "Plasma's native password field and authenticator callback were preserved."
if [[ -n "$BACKUP" ]]; then
    echo "Previous overlay backup: $BACKUP"
fi
echo
echo "Preview first:"
echo "  /usr/lib/kscreenlocker_greet --testing"
echo
echo "Uninstall:"
echo "  bash \"$0\" --uninstall"

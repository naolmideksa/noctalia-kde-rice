#!/usr/bin/env bash
# Qylock-inspired Material You styling for KDE Plasma's NATIVE KScreenLocker.
# Installs as a user-only Plasma shell overlay; does not replace PAM/authentication.
# Uninstall: bash this-script.sh --uninstall
set -Eeuo pipefail

SRC="/usr/share/plasma/shells/org.kde.plasma.desktop"
DST="$HOME/.local/share/plasma/shells/org.kde.plasma.desktop"
FONT_DIR="$HOME/.local/share/fonts"
FONT="$FONT_DIR/Outfit[wght].ttf"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP=""
SUCCESS=0

if [[ "${1:-}" == "--uninstall" ]]; then
    rm -rf -- "$DST"
    echo "Removed the custom Plasma shell overlay. The system lock screen is restored on the next lock."
    exit 0
fi

if [[ ! -d "$SRC/contents/lockscreen" ]]; then
    echo "ERROR: Plasma's desktop shell was not found at: $SRC" >&2
    exit 1
fi
for file in LockScreen.qml LockScreenUi.qml MainBlock.qml; do
    if [[ ! -f "$SRC/contents/lockscreen/$file" ]]; then
        echo "ERROR: Required Plasma lock-screen file is missing: $file" >&2
        exit 1
    fi
done
command -v python3 >/dev/null || { echo "ERROR: python3 is required." >&2; exit 1; }

rollback() {
    status=$?
    if [[ "$SUCCESS" != "1" && "$status" -ne 0 ]]; then
        echo "Installation failed; restoring the previous overlay." >&2
        rm -rf -- "$DST"
        if [[ -n "$BACKUP" && ( -e "$BACKUP" || -L "$BACKUP" ) ]]; then
            mv -- "$BACKUP" "$DST"
        fi
    fi
}
trap rollback EXIT

# Outfit is optional: the lock screen remains usable if the font download fails.
mkdir -p "$FONT_DIR"
if [[ ! -f "$FONT" ]]; then
    if command -v curl >/dev/null; then
        if curl -fL --retry 2 --connect-timeout 10 \
            -o "$FONT.tmp" \
            'https://raw.githubusercontent.com/google/fonts/main/ofl/outfit/Outfit%5Bwght%5D.ttf'; then
            mv -- "$FONT.tmp" "$FONT"
            command -v fc-cache >/dev/null && fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || true
        else
            rm -f -- "$FONT.tmp"
            echo "WARNING: Outfit could not be downloaded; Plasma's current font will be used." >&2
        fi
    else
        echo "WARNING: curl is unavailable; Plasma's current font will be used." >&2
    fi
fi

mkdir -p "${DST%/*}"
if [[ -e "$DST" || -L "$DST" ]]; then
    BACKUP="$HOME/plasma-shell-backup-materialyou-$STAMP"
    mv -- "$DST" "$BACKUP"
fi

# Link the stock shell into the user overlay. Copy the stock LockScreen.qml
# entry point unchanged so its relative QML components resolve inside this overlay.
mkdir -p "$DST"
cp -rs "$SRC/." "$DST/"
for file in LockScreen.qml LockScreenUi.qml MainBlock.qml; do
    target="$DST/contents/lockscreen/$file"
    rm -f -- "$target"       # remove the symlink; never write through it into /usr/share
    cp -- "$SRC/contents/lockscreen/$file" "$target"
done

python3 - "$DST/contents/lockscreen/LockScreenUi.qml" "$DST/contents/lockscreen/MainBlock.qml" <<'PY'
from pathlib import Path
import re
import sys

ui_path = Path(sys.argv[1])
block_path = Path(sys.argv[2])
ui = ui_path.read_text(encoding="utf-8")
block = block_path.read_text(encoding="utf-8")

# Replace only Plasma's visual Clock component. The surrounding lock-screen
# controller, fade timers, authenticator connections, StackView and wallpaper
# handling remain the exact copies shipped by the installed Plasma version.
clock_re = re.compile(
    r"(?m)^(?P<indent>[ \t]*)Clock\s*\{\s*\n"
    r"(?P=indent)[ \t]*id:\s*clock\b.*?"
    r"^(?P=indent)\}",
    re.DOTALL,
)
matches = list(clock_re.finditer(ui))
if len(matches) != 1:
    raise SystemExit(
        "Could not identify exactly one stock Clock { id: clock } block in LockScreenUi.qml; "
        "nothing was force-patched."
    )
indent = matches[0].group("indent")
replacement = f'''{indent}Item {{
{indent}    id: clock
{indent}    property Item shadow: clockShadow
{indent}    property date now: new Date()
{indent}    visible: y > 0 && config.alwaysShowClock
{indent}    anchors.horizontalCenter: parent.horizontalCenter
{indent}    y: (mainBlock.userList.y + mainStack.y) / 2 - height / 2
{indent}    width: clockColumn.implicitWidth
{indent}    height: clockColumn.implicitHeight

{indent}    Timer {{
{indent}        interval: 1000
{indent}        running: true
{indent}        repeat: true
{indent}        onTriggered: clock.now = new Date()
{indent}    }}

{indent}    Column {{
{indent}        id: clockColumn
{indent}        anchors.horizontalCenter: parent.horizontalCenter
{indent}        spacing: -18

{indent}        Text {{
{indent}            text: Qt.formatTime(clock.now, "HH")
{indent}            color: "#EADDFF"
{indent}            font.family: "Outfit"
{indent}            font.pixelSize: Math.min(lockScreenRoot.height * 0.17, 184)
{indent}            font.weight: Font.Light
{indent}            horizontalAlignment: Text.AlignHCenter
{indent}        }}

{indent}        Text {{
{indent}            text: Qt.formatTime(clock.now, "mm")
{indent}            color: "#D0BCFF"
{indent}            font.family: "Outfit"
{indent}            font.pixelSize: Math.min(lockScreenRoot.height * 0.17, 184)
{indent}            font.weight: Font.Light
{indent}            horizontalAlignment: Text.AlignHCenter
{indent}        }}

{indent}        Rectangle {{
{indent}            anchors.horizontalCenter: parent.horizontalCenter
{indent}            width: dateLabel.implicitWidth + 42
{indent}            height: 46
{indent}            radius: height / 2
{indent}            color: "#3A314D"
{indent}            border.width: 1
{indent}            border.color: "#75678F"

{indent}            Text {{
{indent}                id: dateLabel
{indent}                anchors.centerIn: parent
{indent}                text: Qt.formatDate(clock.now, "dddd, d MMMM")
{indent}                color: "#F0E8FF"
{indent}                font.family: "Outfit"
{indent}                font.pixelSize: 17
{indent}                font.weight: Font.Medium
{indent}            }}
{indent}        }}
{indent}    }}
{indent}}}'''
ui = ui[:matches[0].start()] + replacement + ui[matches[0].end():]
ui_path.write_text(ui, encoding="utf-8")

# Restyle Plasma's existing password field and unlock button without changing
# startLogin(), passwordResult(), PasswordSync or authenticator.respond().
field_needle = (
    "                Layout.fillWidth: true\n"
    "                text: PasswordSync.password"
)
field_style = (
    "                Layout.fillWidth: true\n"
    "                font.family: \"Outfit\"\n"
    "                color: \"#F4EFFA\"\n"
    "                leftPadding: 24\n"
    "                rightPadding: 18\n"
    "                background: Rectangle {\n"
    "                    implicitWidth: 340\n"
    "                    implicitHeight: 58\n"
    "                    radius: height / 2\n"
    "                    color: \"#302A40\"\n"
    "                    border.width: passwordBox.activeFocus ? 2 : 1\n"
    "                    border.color: passwordBox.activeFocus ? \"#D0BCFF\" : \"#655B7A\"\n"
    "                }\n"
    "                text: PasswordSync.password"
)
if field_needle in block:
    block = block.replace(field_needle, field_style, 1)
else:
    print("WARNING: Plasma's password field layout differs; leaving its native styling unchanged.")

button_needle = '                icon.name: LayoutMirroring.enabled ? "go-previous" : "go-next"\n'
button_style = (
    button_needle
    + '                icon.color: "#381E72"\n'
    + '                background: Rectangle {\n'
    + '                    implicitWidth: 58\n'
    + '                    implicitHeight: 58\n'
    + '                    radius: width / 2\n'
    + '                    color: loginButton.down ? "#BBA6EF" : "#D0BCFF"\n'
    + '                }\n'
)
if button_needle in block:
    block = block.replace(button_needle, button_style, 1)
block_path.write_text(block, encoding="utf-8")
PY

# Keep the user-space overlay only; no system files, SDDM config or PAM files touched.
SUCCESS=1
printf '\nInstalled: Qylock-inspired Material You KScreenLocker.\n'
printf 'The stock Plasma entry point and native PAM authentication path were preserved.\n'
if [[ -n "$BACKUP" ]]; then
    printf 'Previous overlay backup: %s\n' "$BACKUP"
fi
printf '\nSafe preview (does not lock your active desktop):\n'
printf '  /usr/lib/kscreenlocker_greet --testing\n'
printf '\nUninstall and return to the stock Plasma lock screen:\n'
printf '  bash %q --uninstall\n' "$0"

#!/usr/bin/env bash
set -Eeuo pipefail

SRC=/usr/share/plasma/shells/org.kde.plasma.desktop
BASE="$HOME/.local/share/plasma/shells"
DST="$BASE/org.kde.plasma.desktop"
STAMP="$(date +%Y%m%d-%H%M%S)-$$"
BACKUP=""
STAGE=""

if [[ "${1:-}" == "--uninstall" ]]; then
    rm -rf "$DST"
    LATEST="$(find "$HOME" -maxdepth 1 -type d \
        -name 'plasma-shell-backup-qylock-*' -printf '%T@ %p\n' \
        | sort -nr | head -n1 | cut -d' ' -f2- || true)"
    if [[ -n "$LATEST" && -d "$LATEST" ]]; then
        mkdir -p "$BASE"
        mv "$LATEST" "$DST"
    fi
    echo "Custom lock screen removed."
    exit 0
fi

for f in \
    "$SRC/contents/lockscreen/LockScreenUi.qml" \
    "$SRC/contents/lockscreen/MainBlock.qml"; do
    [[ -f "$f" ]] || { echo "Missing: $f"; exit 1; }
done

command -v python3 >/dev/null
command -v fc-match >/dev/null

GOOGLE="$(fc-match -f '%{family[0]}' 'Google Sans Flex' | head -n1)"

if [[ "$GOOGLE" == "Google Sans Flex"* ]]; then
    FONT="Google Sans Flex"
else
    FONT="Adwaita Sans"
fi

echo "Font selected: $FONT"

cleanup() {
    local rc=$?
    trap - EXIT
    [[ -n "$STAGE" && -d "$STAGE" ]] && rm -rf "$STAGE"

    if (( rc != 0 )) && [[ -n "$BACKUP" && -d "$BACKUP" && ! -e "$DST" ]]; then
        mv "$BACKUP" "$DST"
        echo "Previous shell restored."
    fi
    exit "$rc"
}
trap cleanup EXIT

mkdir -p "$BASE"
STAGE="$(mktemp -d "$BASE/.qylock-stage.XXXXXX")"

# Complete copy: no external symlinks or Plasma path traversal.
cp -aL "$SRC/." "$STAGE/"

python3 - "$STAGE/contents/lockscreen" "$FONT" <<'PY'
from pathlib import Path
import re
import sys
import json
import textwrap

directory = Path(sys.argv[1])
font = json.dumps(sys.argv[2])

def code_mask(s):
    """Blank comments and strings so braces are counted only in QML code."""
    a = list(s)
    i = 0
    state = "code"
    quote = ""
    escaped = False

    def blank(n):
        for k in range(n):
            if i + k < len(a) and a[i+k] != "\n":
                a[i+k] = " "

    while i < len(s):
        c = s[i]
        n = s[i+1] if i+1 < len(s) else ""

        if state == "code":
            if c == "/" and n == "/":
                blank(2)
                state = "line"
                i += 2
                continue
            if c == "/" and n == "*":
                blank(2)
                state = "block"
                i += 2
                continue
            if c in ("'", '"'):
                quote = c
                blank(1)
                state = "string"
        elif state == "line":
            if c == "\n":
                state = "code"
            else:
                blank(1)
        elif state == "block":
            if c == "*" and n == "/":
                blank(2)
                state = "code"
                i += 2
                continue
            blank(1)
        elif state == "string":
            blank(1)
            if escaped:
                escaped = False
            elif c == "\\":
                escaped = True
            elif c == quote:
                state = "code"

        i += 1

    return "".join(a)

def locate(s, pattern, wanted_id):
    mask = code_mask(s)
    found = []

    for m in re.finditer(pattern, mask):
        opening = mask.find("{", m.start(), m.end())
        depth = 0
        closing = -1

        for i in range(opening, len(mask)):
            if mask[i] == "{":
                depth += 1
            elif mask[i] == "}":
                depth -= 1
                if depth == 0:
                    closing = i + 1
                    break

        if closing < 0:
            continue

        block = mask[m.start():closing]
        if re.search(r"\bid\s*:\s*" + re.escape(wanted_id) + r"\b", block):
            found.append((m.start(), closing))

    if len(found) != 1:
        raise SystemExit(
            f"Expected one {wanted_id} component; found {len(found)}. "
            "No installation was committed."
        )

    return found[0]

def replace_clock(s):
    start, end = locate(s, r"\bClock\s*\{", "clock")
    line_start = s.rfind("\n", 0, start) + 1
    indent = s[line_start:start]

    if indent.strip():
        raise SystemExit("Unexpected clock indentation.")

    replacement = r'''
Item {
    id: clock
    property Item shadow: clockShadow
    property date currentTime: new Date()

    visible: config.alwaysShowClock
    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.max(24, (mainBlock.userList.y + mainStack.y) / 2 - height / 2)

    width: qylockColumn.implicitWidth
    height: qylockColumn.implicitHeight

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: clock.currentTime = new Date()
    }

    Column {
        id: qylockColumn
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: -20

        Text {
            text: Qt.formatTime(clock.currentTime, "HH")
            color: "#FFFFFF"
            font.family: FONT_FAMILY
            font.pixelSize: Math.min(lockScreenRoot.height * 0.216, 234)
            font.weight: Font.Light
            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            text: Qt.formatTime(clock.currentTime, "mm")
            color: "#FFFFFF"
            font.family: FONT_FAMILY
            font.pixelSize: Math.min(lockScreenRoot.height * 0.216, 234)
            font.weight: Font.Light
            horizontalAlignment: Text.AlignHCenter
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: qylockDate.implicitWidth + 44
            height: 44
            radius: 22
            color: "#292929"
            border.width: 1
            border.color: "#777777"

            Text {
                id: qylockDate
                anchors.centerIn: parent
                text: Qt.formatDate(clock.currentTime, "dddd, d MMMM")
                color: "#FFFFFF"
                font.family: FONT_FAMILY
                font.pixelSize: 16
                font.weight: Font.Medium
            }
        }
    }
}
'''.replace("FONT_FAMILY", font).strip()

    replacement = textwrap.indent(replacement, indent)
    return s[:line_start] + replacement + s[end:]

def style_component(s, pattern, wanted_id, style, remove_point_size=False):
    start, end = locate(s, pattern, wanted_id)
    block = s[start:end]

    # Make rerunning the installer safe.
    block = re.sub(
        r"(?ms)^[ \t]*// QYLOCK_STYLE_START.*?"
        r"^[ \t]*// QYLOCK_STYLE_END[^\n]*(?:\n|$)",
        "",
        block
    )

    if remove_point_size:
        block = re.sub(
            r"(?m)^[ \t]*font\.pointSize\s*:[^\n]*\n",
            "",
            block
        )

    line_start = s.rfind("\n", 0, start) + 1
    indent = re.match(r"[ \t]*", s[line_start:start]).group()
    inner = indent + "    "

    styled = textwrap.indent(style.strip("\n"), inner)
    # The final character of the located component block is its closing brace.
    block = block[:-1] + "\n" + styled + "\n" + indent + "}"
    return s[:start] + block + s[end:]

ui_path = directory / "LockScreenUi.qml"
main_path = directory / "MainBlock.qml"

ui = ui_path.read_text()
main = main_path.read_text()

# Preserve the real lock-screen authentication controller.
required_ui = ["authenticator.startAuthenticating()", "function onFailed"]
for token in required_ui:
    if token not in ui:
        raise SystemExit(f"Lock-screen safety check failed: {token}")

ui = replace_clock(ui)

# Style the existing password control without changing its event handlers.
password_style = r'''
// QYLOCK_STYLE_START
font.family: FONT_FAMILY
font.pixelSize: 20
font.weight: Font.Medium
color: "#FFFFFF"
implicitHeight: 58

background: Rectangle {
    radius: 29
    color: passwordBox.activeFocus ? "#353535" : "#252525"
    border.width: passwordBox.activeFocus ? 2 : 1
    border.color: passwordBox.activeFocus ? "#FFFFFF" : "#777777"
}
// QYLOCK_STYLE_END
'''.replace("FONT_FAMILY", font)

main = style_component(
    main, r"\bPasswordField\s*\{", "passwordBox",
    password_style, remove_point_size=True
)

button_style = r'''
// QYLOCK_STYLE_START
icon.color: "#FFFFFF"
background: Rectangle {
    radius: height / 2
    color: loginButton.down ? "#4A4A4A" : "#303030"
    border.width: 1
    border.color: "#777777"
}
// QYLOCK_STYLE_END
'''

main = style_component(
    main, r"\bButton\s*\{", "loginButton", button_style
)

# Authentication behavior must still be present.
for token in ("function startLogin()", "passwordResult(password)", "onAccepted", "onClicked"):
    if token not in main:
        raise SystemExit(f"Password-control safety check failed: {token}")

ui_path.write_text(ui)
main_path.write_text(main)

print("Clock and password UI customized.")
print("Native authenticator and password submission logic preserved.")
PY

# Only replace the current overlay after every patch has succeeded.
if [[ -e "$DST" || -L "$DST" ]]; then
    BACKUP="$HOME/plasma-shell-backup-qylock-$STAMP"
    mv "$DST" "$BACKUP"
fi

mv "$STAGE" "$DST"
STAGE=""

echo
echo "Qylock-inspired Material You styling installed."
echo "Font: $FONT"
echo "Clock: white, 10% smaller."
echo "Password field: rounded Material-style surface."
echo "Authentication callbacks: preserved."
echo
echo "Preview before locking:"
echo "  /usr/lib/kscreenlocker_greet --testing"
echo
echo "Uninstall:"
echo "  bash ~/Downloads/qylock-material-you.sh --uninstall"

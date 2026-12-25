#!/usr/bin/env bash
# Claude-style Material lock screen for KDE Plasma 6.8.x.
# Native Plasma lock/authentication controller is preserved.
# Run as the logged-in user; do not use sudo.
set -Eeuo pipefail

SRC="${QYLOCK_SOURCE_ROOT:-/usr/share/plasma/shells/org.kde.plasma.desktop}"
BASE="$HOME/.local/share/plasma/shells"
DST="$BASE/org.kde.plasma.desktop"
STAMP="$(date +%Y%m%d-%H%M%S)-$$"
BACKUP=""
STAGE=""
COMMITTED=0

restore_latest_backup() {
    local latest
    latest="$(find "$HOME" -maxdepth 1 -mindepth 1 -type d \
        -name 'plasma-shell-backup-claude-material-*' -printf '%T@ %p\n' 2>/dev/null \
        | sort -nr | head -n1 | cut -d' ' -f2- || true)"
    if [[ -n "$latest" && -d "$latest" ]]; then
        mkdir -p "$BASE"
        mv -- "$latest" "$DST"
        echo "Restored previous shell overlay: $latest"
    else
        echo "No previous overlay backup found. Plasma will use its stock shell."
    fi
}

if [[ "${1:-}" == "--uninstall" ]]; then
    rm -rf -- "$DST"
    restore_latest_backup
    echo "Uninstalled Claude-style lock-screen customization."
    exit 0
fi

for f in \
    "$SRC/contents/lockscreen/LockScreenUi.qml" \
    "$SRC/contents/lockscreen/MainBlock.qml"; do
    [[ -f "$f" ]] || { echo "ERROR: Missing Plasma lock-screen file: $f" >&2; exit 1; }
done
command -v python3 >/dev/null || { echo "ERROR: python3 is required." >&2; exit 1; }

cleanup() {
    local status=$?
    if [[ -n "$STAGE" && -d "$STAGE" ]]; then
        rm -rf -- "$STAGE"
    fi
    if [[ "$status" -ne 0 && "$COMMITTED" -eq 0 && -n "$BACKUP" && -d "$BACKUP" && ! -e "$DST" ]]; then
        mv -- "$BACKUP" "$DST"
        echo "Restored your previous shell overlay after the failed install." >&2
    fi
    exit "$status"
}
trap cleanup EXIT

mkdir -p "$BASE"
STAGE="$(mktemp -d "$BASE/.claude-material-stage.XXXXXX")"

# Make a complete user-owned copy. Symlinking package files outside the overlay
# triggers Plasma's package path-traversal rejection.
cp -aL "$SRC/." "$STAGE/"

python3 - "$STAGE/contents/lockscreen/LockScreenUi.qml" "$STAGE/contents/lockscreen/MainBlock.qml" <<'PY'
from pathlib import Path
import re
import sys
import textwrap

ui_path = Path(sys.argv[1])
main_path = Path(sys.argv[2])
ui = ui_path.read_text(encoding="utf-8")
main = main_path.read_text(encoding="utf-8")
FONT = '"Bebas Neue"'


def mask_qml(source: str) -> str:
    """Mask comments and quoted strings while preserving every character offset."""
    out = list(source)
    i = 0
    mode = "code"
    quote = ""
    escaped = False

    def blank(pos: int) -> None:
        if out[pos] != "\n":
            out[pos] = " "

    while i < len(source):
        ch = source[i]
        nxt = source[i + 1] if i + 1 < len(source) else ""
        if mode == "code":
            if ch == "/" and nxt == "/":
                blank(i); blank(i + 1); i += 2; mode = "line"; continue
            if ch == "/" and nxt == "*":
                blank(i); blank(i + 1); i += 2; mode = "block"; continue
            if ch in ("'", '"'):
                quote = ch; blank(i); mode = "string"
        elif mode == "line":
            if ch == "\n":
                mode = "code"
            else:
                blank(i)
        elif mode == "block":
            blank(i)
            if ch == "*" and nxt == "/":
                blank(i + 1); i += 2; mode = "code"; continue
        elif mode == "string":
            blank(i)
            if escaped:
                escaped = False
            elif ch == "\\":
                escaped = True
            elif ch == quote:
                mode = "code"
        i += 1
    return "".join(out)


def component_ranges(source: str, type_pattern: str):
    masked = mask_qml(source)
    for match in re.finditer(type_pattern, masked):
        opening = masked.find("{", match.start(), match.end())
        if opening < 0:
            continue
        depth = 0
        closing = None
        for pos in range(opening, len(masked)):
            if masked[pos] == "{":
                depth += 1
            elif masked[pos] == "}":
                depth -= 1
                if depth == 0:
                    closing = pos + 1
                    break
        if closing is None:
            continue
        line_start = source.rfind("\n", 0, match.start()) + 1
        prefix = source[line_start:match.start()]
        indent = re.match(r"[ \t]*", prefix).group(0)
        # Most QML objects start on their own line. Some, such as
        # `initialItem: MainBlock {`, start after a property prefix.
        # Keep that prefix outside the returned range.
        component_start = line_start if not prefix.strip() else match.start()
        yield component_start, closing, source[component_start:closing], indent


def find_component(source: str, type_pattern: str, object_id: str | None = None):
    found = []
    for start, end, block, indent in component_ranges(source, type_pattern):
        code = mask_qml(block)
        if object_id is None or re.search(r"\bid\s*:\s*" + re.escape(object_id) + r"\b", code):
            found.append((start, end, block, indent))
    if len(found) != 1:
        target = f"{object_id!r}" if object_id else type_pattern
        raise SystemExit(f"Expected exactly one {target} component; found {len(found)}. No files were committed.")
    return found[0]


# 1. Replace only Plasma's real clock Text { id: clock } with a centered-colon clock.
# Keep the id and shadow property because Plasma's WallpaperFader and DropShadow use them.
clock_start, clock_end, old_clock, clock_indent = find_component(ui, r"\bText\s*\{", "clock")
clock_qml = r'''Item {
    id: clock
    property Item shadow: clockShadow
    property date now: new Date()

    visible: config.alwaysShowClock
    anchors.fill: parent
    y: 0
    z: 1

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: clock.now = new Date()
    }

    // Keep the colon fixed on the screen's horizontal centerline.
    // Hours and minutes occupy equal-width halves around it.
    Row {
        id: timeRow
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: lockScreenRoot.height * 0.065
        spacing: 0
        width: Math.min(lockScreenRoot.width * 0.78, 920)
        height: Math.min(lockScreenRoot.height * 0.174, 188)

        Text {
            id: hoursText
            width: (timeRow.width - colonText.width) / 2
            height: timeRow.height
            text: Qt.formatTime(clock.now, "HH")
            color: "#000000"
            font.family: FONT_FAMILY
            font.pixelSize: Math.min(lockScreenRoot.height * 0.1728, 187)
            font.weight: Font.Normal
            font.letterSpacing: -1.8
            font.hintingPreference: Font.PreferFullHinting
            renderType: Text.NativeRendering
            antialiasing: true
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignRight
        }

        Text {
            id: colonText
            width: Math.min(lockScreenRoot.width * 0.075, 82)
            height: timeRow.height
            text: ":"
            color: "#000000"
            font.family: FONT_FAMILY
            font.pixelSize: Math.min(lockScreenRoot.height * 0.1728, 187)
            font.weight: Font.Normal
            font.letterSpacing: -1.8
            font.hintingPreference: Font.PreferFullHinting
            renderType: Text.NativeRendering
            antialiasing: true
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            id: minutesText
            width: (timeRow.width - colonText.width) / 2
            height: timeRow.height
            text: Qt.formatTime(clock.now, "mm")
            color: "#000000"
            font.family: FONT_FAMILY
            font.pixelSize: Math.min(lockScreenRoot.height * 0.1728, 187)
            font.weight: Font.Normal
            font.letterSpacing: -1.8
            font.hintingPreference: Font.PreferFullHinting
            renderType: Text.NativeRendering
            antialiasing: true
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignLeft
        }
    }

    Rectangle {
        id: dateCapsule
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: timeRow.bottom
        anchors.topMargin: 16
        width: dateLabel.implicitWidth + 40
        height: 40
        radius: 20
        color: "#EFFFFFFF"
        border.width: 1
        border.color: "#55000000"

        Text {
            id: dateLabel
            anchors.centerIn: parent
            text: Qt.formatDate(clock.now, "dddd, d MMMM")
            color: "#000000"
            font.family: "Adwaita Sans"
            font.pixelSize: 18
            font.weight: Font.Black
            renderType: Text.NativeRendering
            antialiasing: true
        }
    }
}'''.replace("FONT_FAMILY", FONT)
clock_qml = textwrap.indent(clock_qml, clock_indent)
ui = ui[:clock_start] + clock_qml + ui[clock_end:]

# 2. Move Plasma's native prompt StackView into the bottom part of the screen.
# SessionManagementScreen anchors its prompt column at its own verticalCenter;
# this puts the real password control in the same lower-screen position as Claude's.
stack_start, stack_end, stack_block, stack_indent = find_component(ui, r"\bStackView\s*\{", "mainStack")
height_pattern = re.compile(
    r"(?m)^(?P<i>[ \t]*)height:\s*lockScreenRoot\.height\s*\+\s*Kirigami\.Units\.gridUnit\s*\*\s*3\s*$"
)
stack_block_new, replacements = height_pattern.subn(
    lambda m: m.group("i") + "y: lockScreenRoot.height * 0.60\n" + m.group("i") + "height: lockScreenRoot.height * 0.40",
    stack_block,
)
if replacements != 1:
    raise SystemExit("Could not safely locate the native prompt StackView height. No files were committed.")
ui = ui[:stack_start] + stack_block_new + ui[stack_end:]

# 3. Hide KDE's avatar/name block: Claude's layout is just the clock and password pill.
mainblock_start, mainblock_end, mainblock_block, mainblock_indent = find_component(
    ui, r"\bMainBlock\s*\{", "mainBlock"
)
show_user_pattern = re.compile(
    r"(?m)^(?P<i>[ \t]*)showUserList:\s*userList\.y\s*\+\s*mainStack\.y\s*>\s*0\s*$"
)
mainblock_new, replacements = show_user_pattern.subn(
    lambda m: m.group("i") + "showUserList: false",
    mainblock_block,
)
if replacements != 1:
    raise SystemExit("Could not safely locate the native user-list visibility property. No files were committed.")
ui = ui[:mainblock_start] + mainblock_new + ui[mainblock_end:]

# Slight light veil behind the black typography, inserted immediately above the wallpaper.
wallpaper_start, wallpaper_end, wallpaper_block, wallpaper_indent = find_component(
    ui, r"\bWallpaperFader\s*\{"
)
veil = r'''Rectangle {
    anchors.fill: parent
    color: "#FFFFFF"
    opacity: 0.13
    z: 0
}'''
veil = textwrap.indent(veil, wallpaper_indent)
ui = ui[:wallpaper_end] + "\n" + veil + ui[wallpaper_end:]

# 4. Style the *existing* native password field; do not replace its signal handlers.
password_start, password_end, password_block, password_indent = find_component(
    main, r"\bPlasmaExtras\.PasswordField\s*\{", "passwordBox"
)
# Replace the original point size with Adwaita Sans Black.
point_pattern = re.compile(r"(?m)^(?P<i>[ \t]*)font\.pointSize:\s*Kirigami\.Theme\.defaultFont\.pointSize\s*\+\s*1\s*$")
password_block, replacements = point_pattern.subn(
    lambda m: (
        m.group("i") + 'font.family: "Adwaita Sans"\n' +
        m.group("i") + 'font.pixelSize: 18\n' +
        m.group("i") + 'font.weight: Font.Black\n' +
        m.group("i") + 'color: "#000000"'
    ),
    password_block,
)
if replacements != 1:
    raise SystemExit("Could not locate the native password font declaration. No files were committed.")

password_style = r'''
// CLAUDE_MATERIAL_STYLE
implicitHeight: 58
Layout.preferredHeight: 58
leftPadding: 24
rightPadding: 24
placeholderTextColor: "#77000000"
background: Rectangle {
    radius: 29
    color: "#EFFFFFFF"
    border.width: passwordBox.activeFocus ? 2 : 1
    border.color: passwordBox.activeFocus ? "#000000" : "#55000000"
}
'''.strip()
password_style = textwrap.indent(password_style, password_indent + "    ")
password_block = password_block[:-1] + "\n" + password_style + "\n" + password_indent + "}"
main = main[:password_start] + password_block + main[password_end:]

# Tighten the existing row so the rounded field and round unlock button read as one pill.
row_start, row_end, row_block, row_indent = find_component(main, r"\bRowLayout\s*\{", "passwordLayout")
row_block, row_count = re.subn(
    r"(?m)^(?P<i>[ \t]*)Layout\.fillWidth:\s*true\s*$",
    lambda m: m.group(0) + "\n" + m.group("i") + "spacing: 0",
    row_block,
    count=1,
)
if row_count != 1:
    raise SystemExit("Could not safely find the password row layout. No files were committed.")
main = main[:row_start] + row_block + main[row_end:]

# 5. Style the existing unlock button as the circular arrow at the end of the pill.
button_start, button_end, button_block, button_indent = find_component(
    main, r"\bPlasmaComponents3\.Button\s*\{", "loginButton"
)
button_style = r'''
// CLAUDE_MATERIAL_STYLE
padding: 0
icon.color: "#000000"
icon.width: 24
icon.height: 24
background: Rectangle {
    radius: width / 2
    color: "#EFFFFFFF"
    border.width: 1
    border.color: "#55000000"
}
'''.strip()
button_style = textwrap.indent(button_style, button_indent + "    ")
button_block = button_block[:-1] + "\n" + button_style + "\n" + button_indent + "}"
main = main[:button_start] + button_block + main[button_end:]

# Guard rails: these native authentication pathways must still be present verbatim.
for token in (
    "function startLogin()",
    "passwordResult(password)",
    "onAccepted:",
    "onClicked: sessionManager.startLogin()",
):
    if token not in main:
        raise SystemExit(f"Authentication safety check failed: {token!r} disappeared.")
for token in (
    "authenticator.respond(password)",
    "authenticator.startAuthenticating()",
    "function onSucceeded()",
    "function onFailed(kind)",
):
    if token not in ui:
        raise SystemExit(f"Authentication safety check failed: {token!r} disappeared.")

ui_path.write_text(ui, encoding="utf-8")
main_path.write_text(main, encoding="utf-8")
print("Patched the actual Plasma 6.8 Text clock, StackView, password field and unlock button.")
print("Kept the native PAM/authenticator callbacks intact.")
PY

# Commit only after all QML transformations and safety checks succeeded.
if [[ -e "$DST" || -L "$DST" ]]; then
    BACKUP="$HOME/plasma-shell-backup-claude-material-$STAMP"
    mv -- "$DST" "$BACKUP"
fi
mv -- "$STAGE" "$DST"
STAGE=""
COMMITTED=1

# A previous copy may contain symlinks from an older installer; this copy does not.
echo
echo "Installed Claude-style Material lock screen for Plasma 6.8.x."
echo "Time font: Bebas Neue | Qt native text rendering | Tight letter spacing | Text: black"
echo "20% smaller horizontal clock with screen-centered colon, date capsule, bottom password pill."
echo "The native Plasma password field and PAM submission logic are preserved."
if [[ -n "$BACKUP" ]]; then
    echo "Previous overlay backup: $BACKUP"
fi
echo
echo "Preview first: /usr/lib/kscreenlocker_greet --testing"
echo "Uninstall: bash \"$0\" --uninstall"

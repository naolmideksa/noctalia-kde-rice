#!/usr/bin/env bash
# Qylock-inspired Material You styling for KDE Plasma 6.8's native KScreenLocker.
# Uses installed Google Sans Flex; falls back to Adwaita Sans.
# Does not modify LockScreen.qml, authentication handlers, PAM, or password submission.
# Run as your normal user, NOT with sudo.
set -Eeuo pipefail

SRC="/usr/share/plasma/shells/org.kde.plasma.desktop"
DST="$HOME/.local/share/plasma/shells/org.kde.plasma.desktop"
BASE="${DST%/*}"
STAMP="$(date +%Y%m%d-%H%M%S)-$$"
STAGE=""
BACKUP=""

restore_latest_backup() {
    local latest
    latest="$(find "$HOME" -maxdepth 1 -mindepth 1 -type d \
        -name 'plasma-shell-backup-qylock-*' -printf '%T@ %p\n' 2>/dev/null \
        | sort -nr | head -n1 | cut -d' ' -f2- || true)"
    if [[ -n "$latest" && -d "$latest" ]]; then
        mkdir -p "$BASE"
        mv -- "$latest" "$DST"
        echo "Restored backup: $latest"
    else
        echo "No Qylock backup found; Plasma will use its system shell."
    fi
}

if [[ "${1:-}" == "--uninstall" ]]; then
    rm -rf -- "$DST"
    restore_latest_backup
    echo "Qylock styling removed."
    exit 0
fi

LOCK="$SRC/contents/lockscreen"
for file in LockScreenUi.qml MainBlock.qml config.xml qmldir; do
    [[ -f "$LOCK/$file" ]] || { echo "ERROR: Missing Plasma file: $LOCK/$file" >&2; exit 1; }
done
command -v python3 >/dev/null || { echo "ERROR: python3 is required." >&2; exit 1; }
command -v fc-match >/dev/null || { echo "ERROR: fontconfig (fc-match) is required." >&2; exit 1; }

# Choose a font already available to fontconfig. Do not download or install fonts.
GOOGLE_FAMILY="$(fc-match -f '%{family[0]}' 'Google Sans Flex' 2>/dev/null | head -n1 || true)"
if [[ "$GOOGLE_FAMILY" == "Google Sans Flex"* ]]; then
    FONT_FAMILY="Google Sans Flex"
else
    FONT_FAMILY="Adwaita Sans"
fi
echo "Using lock-screen font: $FONT_FAMILY"

cleanup() {
    local rc=$?
    trap - EXIT
    if [[ -n "$STAGE" && -d "$STAGE" ]]; then
        rm -rf -- "$STAGE"
    fi
    if [[ $rc -ne 0 && -n "$BACKUP" && -d "$BACKUP" && ! -e "$DST" ]]; then
        mv -- "$BACKUP" "$DST"
        echo "Restored previous shell overlay." >&2
    fi
    exit "$rc"
}
trap cleanup EXIT

mkdir -p "$BASE"
STAGE="$(mktemp -d "$BASE/.qylock-stage.XXXXXX")"
# Make a complete local copy, dereferencing symlinks so Plasma cannot reject
# package files as escaping the user overlay (the old path-traversal error).
cp -RL --preserve=mode,timestamps "$SRC/." "$STAGE/"

python3 - "$STAGE/contents/lockscreen/LockScreenUi.qml" "$STAGE/contents/lockscreen/MainBlock.qml" "$FONT_FAMILY" <<'PY'
from pathlib import Path
import json
import re
import sys

ui_path = Path(sys.argv[1])
main_path = Path(sys.argv[2])
font = json.dumps(sys.argv[3])


def mask_qml(source: str) -> str:
    """Mask strings and comments, preserving indexes and newlines."""
    chars = list(source)
    i = 0
    state = "code"
    quote = ""
    escaped = False

    def blank(pos):
        if chars[pos] != "\n":
            chars[pos] = " "

    while i < len(source):
        ch = source[i]
        nxt = source[i + 1] if i + 1 < len(source) else ""
        if state == "code":
            if ch == "/" and nxt == "/":
                blank(i); blank(i + 1)
                state = "line"
                i += 2
                continue
            if ch == "/" and nxt == "*":
                blank(i); blank(i + 1)
                state = "block"
                i += 2
                continue
            if ch in ("'", '"'):
                quote = ch
                blank(i)
                state = "string"
        elif state == "line":
            if ch == "\n":
                state = "code"
            else:
                blank(i)
        elif state == "block":
            if ch == "*" and nxt == "/":
                blank(i); blank(i + 1)
                state = "code"
                i += 2
                continue
            blank(i)
        elif state == "string":
            blank(i)
            if escaped:
                escaped = False
            elif ch == "\\":
                escaped = True
            elif ch == quote:
                state = "code"
        i += 1
    return "".join(chars)


def find_object(source: str, type_pattern: str, object_id: str):
    masked = mask_qml(source)
    matches = []
    for match in re.finditer(type_pattern + r"\s*\{", masked):
        opening = masked.find("{", match.start(), match.end())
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
        block_mask = masked[match.start():closing]
        if re.search(r"\bid\s*:\s*" + re.escape(object_id) + r"\b", block_mask):
            matches.append((match.start(), closing))
    if len(matches) != 1:
        raise SystemExit(
            f"Expected exactly one {object_id!r} QML object; found {len(matches)}. "
            "No source file was committed."
        )
    return matches[0]


def replace_block(source, type_pattern, object_id, transform):
    start, end = find_object(source, type_pattern, object_id)
    return source[:start] + transform(source[start:end]) + source[end:]


# --- Plasma 6.8.4 clock: this is a Text object with id 'clock', NOT Clock {}. ---
ui = ui_path.read_text(encoding="utf-8")
required_auth_tokens = (
    "authenticator.respond(password)",
    "authenticator.startAuthenticating()",
    "function onFailed(kind)",
    "mainBlock.mainPasswordBox.forceActiveFocus()",
)
for token in required_auth_tokens:
    if token not in ui:
        raise SystemExit(f"Safety check failed: native lock-screen token missing: {token}")


def style_clock(block):
    # Preserve Plasma's Text root, object id, shadow and WallpaperFader references.
    # The oversized clock is top-aligned so the original center-gap formula cannot hide it.
    block = re.sub(
        r'(?m)^(\s*)font\.family\s*:[^\n]*$',
        lambda m: m.group(1) + "font.family: " + font,
        block,
        count=1,
    )
    if 'font.family: ' + font not in block:
        raise SystemExit("Could not locate the native clock font property.")

    block = re.sub(
        r'(?m)^(\s*)font\.pointSize\s*:[^\n]*$',
        lambda m: m.group(1) + "font.pixelSize: lockScreenRoot.height * 0.216\n"
                  + m.group(1) + "font.weight: Font.Light\n"
                  + m.group(1) + "font.letterSpacing: -2",
        block,
        count=1,
    )
    if "font.pixelSize:" not in block:
        raise SystemExit("Could not locate the native clock point-size property.")

    # The lock-screen clock must use white regardless of the active color scheme.
    weight_line = re.search(r'(?m)^(\s*)font\.weight\s*:[^\n]*$', block)
    if not weight_line:
        raise SystemExit("Could not locate the clock font weight for styling.")
    block = block[:weight_line.end()] + '\n' + weight_line.group(1) + 'color: "#FFFFFF"\n' + weight_line.group(1) + 'horizontalAlignment: Text.AlignHCenter' + block[weight_line.end():]

    block = re.sub(
        r'(?m)^(\s*)text\s*:\s*new Date\(\)\.toLocaleTimeString\([^\n]*$',
        lambda m: m.group(1) + 'text: Qt.formatTime(clock.currentTime, "HH\\nmm")',
        block,
        count=1,
    )
    if 'Qt.formatTime(clock.currentTime' not in block:
        raise SystemExit("Could not locate the native clock text property.")

    # Replace only the existing one-second clock timer's assignment.
    block, timer_count = re.subn(
        r'(?m)^(\s*)onTriggered\s*:\s*clock\.text\s*=.*$',
        lambda m: m.group(1) + "onTriggered: clock.currentTime = new Date()",
        block,
        count=1,
    )
    if timer_count != 1:
        raise SystemExit("Could not safely update the native clock timer.")

    # Position the larger two-line clock at the top instead of the stock small-clock gap.
    block, y_count = re.subn(
        r'(?m)^(\s*)y\s*:\s*\(mainBlock\.userList\.y \+ mainStack\.y\)/2 - height/2\s*$',
        lambda m: m.group(1) + "y: lockScreenRoot.height * 0.06",
        block,
        count=1,
    )
    if y_count != 1:
        raise SystemExit("Could not locate the stock clock position property.")

    # A date property makes date text update with the existing clock timer.
    id_line = re.search(r'(?m)^(\s*)id\s*:\s*clock\s*$', block)
    if not id_line:
        raise SystemExit("Clock id was not found after parsing.")
    indent = id_line.group(1)
    block = block[:id_line.end()] + "\n" + indent + "property date currentTime: new Date()" + block[id_line.end():]

    # Add a Qylock-style date chip as a child; it does not replace the Text clock root.
    date_chip = r'''
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.implicitHeight + 12
            width: dateLabel.implicitWidth + 42
            height: 42
            radius: 21
            color: "#292929"
            border.width: 1
            border.color: "#666666"

            Text {
                id: dateLabel
                anchors.centerIn: parent
                text: Qt.formatDate(clock.currentTime, "dddd, d MMMM")
                color: "#FFFFFF"
                font.family: FONT_FAMILY_PLACEHOLDER
                font.pixelSize: 15
                font.weight: Font.Medium
            }
        }
'''.replace("FONT_FAMILY_PLACEHOLDER", font)

    # Insert before the closing brace of the Text object, after its timer.
    close = block.rfind("}")
    if close < 0:
        raise SystemExit("Clock object closing brace not found.")
    block = block[:close] + date_chip + block[close:]
    return block

ui = replace_block(ui, r"\bText", "clock", style_clock)

# --- Password input: retain PlasmaExtras.PasswordField and all existing handlers. ---
main = main_path.read_text(encoding="utf-8")
required_main_tokens = (
    "function startLogin()",
    "passwordResult(password)",
    "onAccepted:",
    "onClicked: sessionManager.startLogin()",
    "text: PasswordSync.password",
)
for token in required_main_tokens:
    if token not in main:
        raise SystemExit(f"Safety check failed: native password token missing: {token}")


def style_password(block):
    block, n = re.subn(
        r'(?m)^(\s*)font\.pointSize\s*:[^\n]*$',
        lambda m: m.group(1) + "font.family: " + font + "\n"
                  + m.group(1) + "font.pixelSize: 19\n"
                  + m.group(1) + "font.weight: Font.Medium\n"
                  + m.group(1) + 'color: "#FFFFFF"\n'
                  + m.group(1) + 'placeholderTextColor: "#FFFFFF"\n'
                  + m.group(1) + "implicitHeight: 58",
        block,
        count=1,
    )
    if n != 1:
        raise SystemExit("Could not locate the native password field font property.")
    if "background:" in block:
        raise SystemExit("Password field already has a custom background; refusing duplicate styling.")
    background = r'''
        background: Rectangle {
            radius: height / 2
            color: passwordBox.activeFocus ? "#303030" : "#242424"
            border.width: passwordBox.activeFocus ? 2 : 1
            border.color: passwordBox.activeFocus ? "#FFFFFF" : "#666666"
        }
'''
    close = block.rfind("}")
    if close < 0:
        raise SystemExit("Password field closing brace not found.")
    return block[:close] + background + block[close:]

main = replace_block(main, r"\bPlasmaExtras\.PasswordField", "passwordBox", style_password)

# --- Unlock button: preserve onClicked and keyboard activation. ---

def style_button(block):
    if "onClicked: sessionManager.startLogin()" not in block:
        raise SystemExit("Native unlock-button click handler was not found.")
    if "background:" in block:
        raise SystemExit("Unlock button already has a custom background; refusing duplicate styling.")
    extra = r'''
        icon.color: "#FFFFFF"
        background: Rectangle {
            radius: height / 2
            color: loginButton.down ? "#444444" : "#292929"
            border.width: 1
            border.color: "#666666"
        }
'''
    close = block.rfind("}")
    if close < 0:
        raise SystemExit("Unlock button closing brace not found.")
    return block[:close] + extra + block[close:]

main = replace_block(main, r"\bPlasmaComponents3\.Button", "loginButton", style_button)

# Final invariants: the password/authentication callbacks must remain byte-for-byte present.
for token in required_auth_tokens:
    if token not in ui:
        raise SystemExit(f"Post-patch authentication check failed: {token}")
for token in required_main_tokens:
    if token not in main:
        raise SystemExit(f"Post-patch password-flow check failed: {token}")

ui_path.write_text(ui, encoding="utf-8")
main_path.write_text(main, encoding="utf-8")
print("Patched the actual Plasma 6.8.4 Text clock, PasswordField and unlock Button.")
print("Native lock controller, PAM callbacks and password submission were preserved.")
PY

# Atomic commit: keep the current overlay as a dated backup.
if [[ -e "$DST" || -L "$DST" ]]; then
    BACKUP="$HOME/plasma-shell-backup-qylock-$STAMP"
    mv -- "$DST" "$BACKUP"
fi
if ! mv -- "$STAGE" "$DST"; then
    if [[ -n "$BACKUP" && -d "$BACKUP" ]]; then
        mv -- "$BACKUP" "$DST"
        BACKUP=""
    fi
    echo "ERROR: Could not activate the new overlay." >&2
    exit 1
fi
STAGE=""
BACKUP=""

trap - EXIT
echo
echo "Installed Qylock-inspired Material You styling for Plasma 6.8.4."
echo "Font: $FONT_FAMILY"
echo "Clock: top-aligned stacked HH / mm, white, 10% smaller than the earlier 0.24-height design."
echo "Date: rounded dark chip with white text."
echo "Password field and unlock button: rounded dark Material surfaces."
echo "Native password field, PAM flow and authenticator callbacks preserved."
echo
echo "Preview first: /usr/lib/kscreenlocker_greet --testing"
echo "Uninstall: bash \"$0\" --uninstall"

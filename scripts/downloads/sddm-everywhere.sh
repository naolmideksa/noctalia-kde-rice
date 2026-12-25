#!/usr/bin/env bash
# SDDM Everywhere for KDE Plasma + Noctalia
# Installs a common SDDM greeter handoff and wires supported lock actions to it.
# The actual SwitchToGreeter handoff is SDDM/version/VT dependent; see final notes.

set -Eeuo pipefail

APP_ID="sddm-everywhere"
BIN_DIR="${HOME}/.local/bin"
APP_DIR="${HOME}/.local/share/applications"
CONFIG_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}"
STATE_HOME="${NOCTALIA_STATE_HOME:-${XDG_STATE_HOME:-${HOME}/.local/state}}"
NOCTALIA_SETTINGS="${STATE_HOME}/noctalia/settings.toml"
NOCTALIA_CONFIG_DIR="${NOCTALIA_CONFIG_HOME:-${XDG_CONFIG_HOME:-${HOME}/.config}}/noctalia"
SHORTCUTS_FILE="${CONFIG_DIR}/kglobalshortcutsrc"
STATE_DIR="${STATE_HOME}/${APP_ID}"

say() { printf '\n[%s] %s\n' "$APP_ID" "$*"; }
die() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }

uninstall() {
    local latest manifest status path backup
    latest="${STATE_DIR}/latest-backup"
    [[ -f "$latest" ]] || die "No backup record found at $latest"
    local backup_dir
    backup_dir="$(<"$latest")"
    manifest="${backup_dir}/manifest"
    [[ -f "$manifest" ]] || die "Backup manifest missing: $manifest"

    while IFS='|' read -r status path backup; do
        [[ -n "$path" ]] || continue
        if [[ "$status" == "PRESENT" ]]; then
            mkdir -p "$(dirname "$path")"
            cp -a -- "$backup" "$path"
        elif [[ "$status" == "MISSING" ]]; then
            rm -f -- "$path"
        fi
    done < "$manifest"

    if command -v kbuildsycoca6 >/dev/null 2>&1; then
        kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
    fi
    say "Restored the files recorded in $manifest"
    say "Log out and back in to reload Plasma global shortcuts."
}

case "${1:-install}" in
    --uninstall|uninstall)
        uninstall
        exit 0
        ;;
    install|--install)
        ;;
    *)
        echo "Usage: $0 [install|--uninstall]" >&2
        exit 2
        ;;
esac

[[ "$EUID" -ne 0 ]] || die "Run this as your normal desktop user, not with sudo."
command -v dbus-send >/dev/null 2>&1 || die "dbus-send is missing. Install the dbus tools first."
command -v loginctl >/dev/null 2>&1 || die "loginctl is missing."

mkdir -p "$BIN_DIR" "$APP_DIR" "$STATE_DIR"

# Preserve every file this installer may modify or create.
backup_dir="${STATE_DIR}/backups/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$backup_dir/originals"
: > "${backup_dir}/manifest"
backup_file() {
    local path="$1" key="$2" dest="${backup_dir}/originals/$2"
    if [[ -e "$path" || -L "$path" ]]; then
        cp -a -- "$path" "$dest"
        printf 'PRESENT|%s|%s\n' "$path" "$dest" >> "${backup_dir}/manifest"
    else
        printf 'MISSING|%s|\n' "$path" >> "${backup_dir}/manifest"
    fi
}

backup_file "$SHORTCUTS_FILE" "kglobalshortcutsrc"
backup_file "$NOCTALIA_SETTINGS" "noctalia-settings.toml"
backup_file "$BIN_DIR/sddm-lock" "bin-sddm-lock"
backup_file "$BIN_DIR/sddm-logout" "bin-sddm-logout"
backup_file "$BIN_DIR/sddm-lock-suspend" "bin-sddm-lock-suspend"
backup_file "$APP_DIR/net.local.sddm-everywhere-superl.desktop" "shortcut-superl.desktop"
backup_file "$APP_DIR/net.local.sddm-everywhere-lockkey.desktop" "shortcut-lockkey.desktop"
backup_file "$APP_DIR/net.local.sddm-everywhere-lockkey2.desktop" "shortcut-lockkey2.desktop"

cat > "$BIN_DIR/sddm-lock" <<'LOCK_EOF'
#!/usr/bin/env bash
# Locks the active logind session, then asks SDDM to show its greeter.
set -u

if ! command -v dbus-send >/dev/null 2>&1; then
    echo "sddm-lock: dbus-send is unavailable." >&2
    exit 1
fi
if ! command -v loginctl >/dev/null 2>&1; then
    echo "sddm-lock: loginctl is unavailable." >&2
    exit 1
fi

session_id="${XDG_SESSION_ID:-}"
seat=""
if [[ -n "$session_id" ]]; then
    seat="$(loginctl show-session "$session_id" -p Seat --value 2>/dev/null || true)"
fi
if [[ -z "$seat" ]]; then
    seat="seat0"
fi
seat_path="/org/freedesktop/DisplayManager/${seat^}"

# Lock first. If the SDDM handoff fails, the regular session lock remains active.
if [[ -n "$session_id" ]]; then
    loginctl lock-session "$session_id" >/dev/null 2>&1 || loginctl lock-session >/dev/null 2>&1 || true
else
    loginctl lock-session >/dev/null 2>&1 || true
fi
sleep 0.5

# --print-reply is intentional: SDDM has had cases where a no-reply D-Bus
# call is acknowledged but the greeter switch is not actually performed.
if ! dbus-send --system --print-reply \
    --dest=org.freedesktop.DisplayManager \
    "$seat_path" \
    org.freedesktop.DisplayManager.Seat.SwitchToGreeter >/dev/null 2>&1; then
    echo "sddm-lock: SDDM rejected SwitchToGreeter. Your session should remain locked by KDE." >&2
    exit 1
fi
LOCK_EOF

cat > "$BIN_DIR/sddm-logout" <<'LOGOUT_EOF'
#!/usr/bin/env bash
# Requests a normal, graceful Plasma logout. SDDM should reappear after the
# session closes. This closes applications; unsaved work can be lost.
set -u

for qdbus in qdbus6 qdbus-qt6 qdbus; do
    if command -v "$qdbus" >/dev/null 2>&1; then
        exec "$qdbus" org.kde.ksmserver /KSMServer logout 0 0 1
    fi
done

# Fallback that does not require the qdbus command-line client.
exec dbus-send --session --print-reply \
    --dest=org.kde.ksmserver /KSMServer \
    org.kde.KSMServerInterface.logout int32:0 int32:0 int32:1
LOGOUT_EOF

cat > "$BIN_DIR/sddm-lock-suspend" <<'SUSPEND_EOF'
#!/usr/bin/env bash
# Show the SDDM greeter first, then suspend. If SDDM rejects the handoff,
# do not suspend; the KDE lock should remain in place instead.
set -euo pipefail
"$HOME/.local/bin/sddm-lock"
sleep 2
exec systemctl suspend
SUSPEND_EOF

chmod 755 "$BIN_DIR/sddm-lock" "$BIN_DIR/sddm-logout" "$BIN_DIR/sddm-lock-suspend"

# KDE Plasma custom command shortcuts. KDE loads these on the next login.
write_shortcut() {
    local desktop_file="$1" label="$2" command_path="$3" key="$4" group="$5"
    cat > "$APP_DIR/$desktop_file" <<DESKTOP_EOF
[Desktop Entry]
Type=Application
Name=$label
Exec=$command_path
StartupNotify=false
X-KDE-GlobalAccel-CommandShortcut=true
DESKTOP_EOF
    chmod 644 "$APP_DIR/$desktop_file"
    kwriteconfig6 --file kglobalshortcutsrc \
        --group services --group "$desktop_file" --key _launch "$key"
}

if command -v kwriteconfig6 >/dev/null 2>&1; then
    # Disable Plasma's native lock action so it does not intercept Meta+L.
    kwriteconfig6 --file kglobalshortcutsrc \
        --group ksmserver --key "Lock Session" "none,,Lock Session"

    write_shortcut "net.local.sddm-everywhere-superl.desktop" \
        "SDDM Greeter (Super+L)" "$BIN_DIR/sddm-lock" "Meta+L" \
        "net.local.sddm-everywhere-superl.desktop"
    write_shortcut "net.local.sddm-everywhere-lockkey.desktop" \
        "SDDM Greeter (Lock Key)" "$BIN_DIR/sddm-lock" "XF86ScreenSaver" \
        "net.local.sddm-everywhere-lockkey.desktop"
    write_shortcut "net.local.sddm-everywhere-lockkey2.desktop" \
        "SDDM Greeter (Alternate Lock Key)" "$BIN_DIR/sddm-lock" "XF86Lock" \
        "net.local.sddm-everywhere-lockkey2.desktop"
else
    say "kwriteconfig6 not found; helper commands were installed, but Plasma shortcuts were not changed."
fi

# Patch Noctalia's GUI-managed settings file. Preserve existing action rows and
# custom labels; only redirect lock/logout/suspend-related entries.
mkdir -p "$(dirname "$NOCTALIA_SETTINGS")"
python3 - "$NOCTALIA_SETTINGS" "$BIN_DIR" "$NOCTALIA_CONFIG_DIR" <<'PY'
from pathlib import Path
import re
import sys

settings_path = Path(sys.argv[1])
bin_dir = Path(sys.argv[2])
config_dir = Path(sys.argv[3])

commands = {
    "lock": str(bin_dir / "sddm-lock"),
    "logout": str(bin_dir / "sddm-logout"),
    "lock_and_suspend": str(bin_dir / "sddm-lock-suspend"),
    "suspend": str(bin_dir / "sddm-lock-suspend"),
}

def action_blocks(text: str):
    lines = text.splitlines(keepends=True)
    starts = [i for i, line in enumerate(lines)
              if re.match(r"^\s*\[\[shell\.session\.actions\]\]\s*(?:#.*)?$", line)]
    blocks = []
    for pos, start in enumerate(starts):
        end = starts[pos + 1] if pos + 1 < len(starts) else len(lines)
        # A different TOML table ends the current action table.
        for j in range(start + 1, end):
            if re.match(r"^\s*\[{1,2}[^\]]+\]\s*(?:#.*)?$", lines[j]):
                end = j
                break
        blocks.append("".join(lines[start:end]))
    return blocks

def get_field(block: str, key: str):
    m = re.search(rf"(?m)^\s*{re.escape(key)}\s*=\s*['\"](.*?)['\"]", block)
    return m.group(1) if m else ""

def set_command(block: str, command: str):
    encoded = 'command = ' + repr(command)
    if re.search(r"(?m)^\s*command\s*=", block):
        return re.sub(r"(?m)^\s*command\s*=.*$", encoded, block, count=1)
    # Insert before the block's trailing blank lines.
    return block.rstrip("\n") + "\n" + encoded + "\n\n"

def patch_blocks(blocks):
    patched = []
    present = set()
    for block in blocks:
        action = get_field(block, "action")
        label = get_field(block, "label")
        command = commands.get(action)
        if action == "command" and "kill" in label.casefold():
            command = commands["logout"]
        if command:
            block = set_command(block, command)
        if action:
            present.add(action)
        patched.append(block)
    return patched, present

settings_text = settings_path.read_text() if settings_path.exists() else ""
blocks = action_blocks(settings_text)

# When the UI settings file has no action array yet, carry forward any
# hand-written Noctalia action rows so adding the override does not erase them.
if not blocks:
    source_blocks = []
    if config_dir.is_dir():
        for path in sorted(config_dir.glob("*.toml")):
            try:
                source_blocks.extend(action_blocks(path.read_text()))
            except OSError:
                pass
    # Keep the last definition of an action/label pair while retaining order.
    merged = {}
    for block in source_blocks:
        key = (get_field(block, "action"), get_field(block, "label"))
        if key != ("", ""):
            merged[key] = block
    blocks = list(merged.values())

patched, present = patch_blocks(blocks)

# Keep the standard Noctalia session actions available if there was no custom
# list, and add suspend as an explicit SDDM-first option.
def row(action: str, command: str | None = None, label: str | None = None):
    out = ["[[shell.session.actions]]", f'action = "{action}"']
    if label:
        out.append(f'label = "{label}"')
    if command:
        # Paths here have no TOML-sensitive characters on normal Linux homes;
        # use JSON-style quoting via Python's repr-compatible double quote form.
        import json
        out.append("command = " + json.dumps(command))
    return "\n".join(out) + "\n\n"

additions = []
for action in ("lock", "logout", "lock_and_suspend", "suspend", "reboot", "shutdown"):
    if action not in present:
        additions.append(row(action, commands.get(action)))

# Avoid creating malformed TOML if an unusual inline actions assignment exists.
if re.search(r"(?m)^\s*actions\s*=", settings_text) and not action_blocks(settings_text):
    settings_text = re.sub(r"(?m)^\s*actions\s*=.*\n?", "", settings_text)

# Replace only the existing action-array blocks in the settings file; preserve
# every unrelated setting. If rows were inherited from config files, append
# those rows to the settings layer as the higher-priority override.
if action_blocks(settings_text):
    old_blocks = action_blocks(settings_text)
    iterator = iter(patched)
    settings_text = re.sub(
        r"(?ms)^\s*\[\[shell\.session\.actions\]\]\s*(?:#.*)?\n.*?(?=^\s*\[|\Z)",
        lambda _m: next(iterator, _m.group(0)),
        settings_text,
    )
else:
    if patched:
        settings_text = settings_text.rstrip() + "\n\n" + "".join(patched)

if additions:
    settings_text = settings_text.rstrip() + "\n\n" + "".join(additions)

settings_path.parent.mkdir(parents=True, exist_ok=True)
settings_path.write_text(settings_text.rstrip() + "\n")
PY

# Record backup location for a clean rollback.
printf '%s\n' "$backup_dir" > "${STATE_DIR}/latest-backup"

if command -v kbuildsycoca6 >/dev/null 2>&1; then
    kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
fi

say "Installed helper commands in $BIN_DIR"
say "Noctalia actions were redirected in $NOCTALIA_SETTINGS"
say "Plasma shortcuts were written to $SHORTCUTS_FILE"
say "Backup: $backup_dir"
cat <<'NOTICE'

IMPORTANT:
- The lock handoff uses SDDM's SwitchToGreeter D-Bus method. SDDM builds/setups
  differ: the method can fail, and some single-seat/VT configurations have
  frozen or failed during this switch. The installer does NOT run that handoff.
- A successful greeter switch is not a guarantee that logging in will resume
  the old Plasma session. It may start a second session. Test with work saved.
- Noctalia's Logout action performs a normal Plasma logout and closes apps.
- Super+L and the keyboard lock-key shortcuts take effect after you log out
  and back in. The physical key is usually XF86ScreenSaver; XF86Lock is added
  as an alternate mapping.
- To undo the changes, run this same script with --uninstall.
NOTICE

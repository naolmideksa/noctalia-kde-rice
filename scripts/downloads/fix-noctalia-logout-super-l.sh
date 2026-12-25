#!/usr/bin/env bash
set -Eeuo pipefail

# Repair Noctalia's KDE Plasma 6 session actions and force Meta+L to KScreenLocker.
# Run as the logged-in desktop user, without sudo.

fail() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }
for cmd in noctalia qdbus6 kwriteconfig6; do
  command -v "$cmd" >/dev/null 2>&1 || fail "Missing command: $cmd"
done
[[ "$EUID" -ne 0 ]] || fail "Run this as your normal desktop user, not with sudo."

BACKUP_DIR="$HOME/.local/state/noctalia-kde-fix-backups/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"
for file in "$HOME/.local/state/noctalia/settings.toml" "$HOME/.config/noctalia/settings.toml" "$HOME/.config/kglobalshortcutsrc"; do
  if [[ -f "$file" ]]; then
    cp -a "$file" "$BACKUP_DIR/$(basename "$(dirname "$file")")-$(basename "$file")"
  fi
done

printf '[1/2] Fixing Noctalia Lock and Log out actions...\n'
ACTIONS='[
  { action = "lock", command = "qdbus6 org.freedesktop.ScreenSaver /ScreenSaver Lock", label = "Lock" },
  { action = "logout", command = "qdbus6 org.kde.Shutdown /Shutdown org.kde.Shutdown.logout", label = "Log out" },
  { action = "lock_and_suspend", command = "qdbus6 org.freedesktop.ScreenSaver /ScreenSaver Lock && sleep 2 && systemctl suspend", label = "Lock & Sleep" },
  { action = "reboot", label = "Restart" },
  { action = "shutdown", label = "Shut down", variant = "destructive" }
]'
noctalia msg config-set shell.session.actions "$ACTIONS"
noctalia msg config-reload >/dev/null
printf 'Applied Noctalia actions:\n'
noctalia msg config-get shell.session.actions

printf '\n[2/2] Assigning Super+L (Meta+L) to KDE Screen Locker...\n'
kwriteconfig6 --file kglobalshortcutsrc --group ksmserver --key "Lock Session" \
  $'Meta+L\tScreensaver,Meta+L\tScreensaver,Lock Session'
# Request a live KWin configuration refresh. The shortcut setting is persisted regardless.
qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure >/dev/null 2>&1 || true

printf '\nFinished.\n'
printf '• Noctalia Lock uses KDE Screen Locker.\n'
printf '• Noctalia Log out uses Plasma 6’s supported Shutdown D-Bus action.\n'
printf '• Super+L is assigned to KDE’s Lock Session action.\n'
printf '• Backups: %s\n' "$BACKUP_DIR"

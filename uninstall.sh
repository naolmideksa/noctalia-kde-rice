#!/usr/bin/env bash
# Roll back noctalia-kde-rice: restore the backup install.sh made.
# Packages are NOT auto-removed (removing them could break your system);
# KDE bloat removal is not auto-reversed. Config + system drop-ins are.
set -uo pipefail
LAST="$HOME/.local/share/noctalia-kde-rice-last-backup"
BACKUP_DIR="${1:-$(cat "$LAST" 2>/dev/null || true)}"
[ -n "$BACKUP_DIR" ] && [ -d "$BACKUP_DIR" ] || { echo "No backup found. Usage: ./uninstall.sh [backup-dir]"; exit 1; }
echo "Restoring config from $BACKUP_DIR"
read -r -p "Continue? [y/N] " ans; [[ "$ans" =~ ^[Yy]$ ]] || exit 1
systemctl --user disable noctalia.service windowized-hotkeys.service 2>/dev/null || true
cp -a "$BACKUP_DIR/." "$HOME/"
sudo rm -f /etc/systemd/logind.conf.d/10-lid-ignore.conf /etc/sddm.conf.d/10-theme.conf
echo "Restored. Log out/in. Packages/bloat changes were left as-is on purpose."

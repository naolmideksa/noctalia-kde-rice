#!/usr/bin/env bash
# Roll back noctalia-kde-rice using the install manifest.
# Restores replaced files, deletes files the installer added, disables
# rice user units, restores dconf. Packages/bloat removal are NOT reversed
# (reinstall KDE defaults with pacman if wanted).
# Usage: ./uninstall.sh [--yes] [--backup DIR]
set -uo pipefail
ASSUME_YES=0; BACKUP_DIR=""
while [ $# -gt 0 ]; do
  case "$1" in
    --yes|-y) ASSUME_YES=1 ;;
    --backup) shift; BACKUP_DIR="${1:?--backup needs a directory}" ;;
    -h|--help) grep '^#' "$0" | head -n 7; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done
if [ -z "$BACKUP_DIR" ]; then
  # Prefer the FIRST (stock) backup pointer.
  for ptr in "$HOME/.local/share/noctalia-kde-rice-first-backup" \
             "$HOME/.local/share/noctalia-kde-rice-last-backup"; do
    [ -f "$ptr" ] && { BACKUP_DIR="$(cat "$ptr")"; break; }
  done
fi
[ -n "$BACKUP_DIR" ] && [ -d "$BACKUP_DIR" ] || { echo "No backup found." >&2; exit 1; }
MANIFEST="$BACKUP_DIR/manifest.tsv"
[ -f "$MANIFEST" ] || { echo "No manifest in $BACKUP_DIR (old backup format; restore manually)." >&2; exit 1; }
echo "Rolling back using $BACKUP_DIR"
if [ "$ASSUME_YES" = 0 ]; then
  read -r -p "Restore replaced files and delete installer-added files? [y/N] " ans
  [[ "$ans" =~ ^[Yy]$ ]] || { echo "Aborted."; exit 1; }
fi
systemctl --user disable noctalia.service windowized-hotkeys.service 2>/dev/null || true
while IFS=$'\t' read -r kind path; do
  case "$path" in
    /etc/*|/usr/*)
      if [ "$kind" = added ]; then sudo rm -rf "$path"
      else sudo cp -a "$BACKUP_DIR/files/${path#/}" "$path" 2>/dev/null || echo "WARN restore $path"; fi ;;
    *)
      if [ "$kind" = added ]; then rm -rf "$path"
      else mkdir -p "$(dirname "$path")"; cp -a "$BACKUP_DIR/files/${path#/}" "$path" 2>/dev/null || echo "WARN restore $path"; fi ;;
  esac
done < "$MANIFEST"
if [ -f "$BACKUP_DIR/dconf-gnome-backup.ini" ] && command -v dconf >/dev/null; then
  dconf load /org/gnome/ < "$BACKUP_DIR/dconf-gnome-backup.ini" || echo "WARN dconf restore"
fi
systemctl --user daemon-reload 2>/dev/null || true
echo "Rollback done. Packages and removed KDE bloat were not reversed."
echo "Log out/in or reboot to apply."

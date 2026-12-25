#!/usr/bin/env bash
# noctalia-kde-rice installer — Naol's KDE + Noctalia setup, as-is.
# Target: stock CachyOS KDE (Plasma 6.8 Wayland). Arch-based may work.
# Usage: ./install.sh [--dry-run] [--yes] [--no-packages] [--no-system]
#                     [--keep-bloat] [--verify-only]
set -uo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY_RUN=0; ASSUME_YES=0; DO_PACKAGES=1; DO_SYSTEM=1; REMOVE_BLOAT=1; VERIFY_ONLY=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --yes|-y) ASSUME_YES=1 ;;
    --no-packages) DO_PACKAGES=0 ;;
    --no-system) DO_SYSTEM=0 ;;
    --keep-bloat) REMOVE_BLOAT=0 ;;
    --verify-only) VERIFY_ONLY=1 ;;
    -h|--help) grep '^#' "$0" | head -n 8; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

TS="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$HOME/.local/share/noctalia-kde-rice-backup-$TS"
LOG() { printf '[rice] %s\n' "$*"; }
RUN() { if [ "$DRY_RUN" = 1 ]; then printf '[dry-run] %s\n' "$*"; else "$@"; fi; }
confirm() {
  [ "$ASSUME_YES" = 1 ] && return 0
  [ "$DRY_RUN" = 1 ] && return 0
  read -r -p "$1 [y/N] " ans; [[ "$ans" =~ ^[Yy]$ ]]
}

verify() {
  local fail=0
  check() { if eval "$2" >/dev/null 2>&1; then LOG "OK   $1"; else LOG "FAIL $1"; fail=1; fi; }
  check "Noctalia settings"        "test -f ~/.local/state/noctalia/settings.toml"
  check "Noctalia binary"          "command -v noctalia"
  check "Dodge KWin script"        "test -d ~/.local/share/kwin/scripts/noctalia-dodge"
  check "WindowizedBars theme"     "test -d ~/.local/share/aurorae/themes/WindowizedBars"
  check "Hotkeys daemon"           "test -x ~/.config/windowized-hotkeys/hotkeys.py"
  check "Right-click off (desktop)" "grep -q containmentActionsEnabled=false ~/.config/plasmashellrc"
  check "Right-click off (titlebar)" "grep -q rightClickMenu=false ~/.config/kwinrc"
  check "No KDE panel config"      "test -f ~/.config/plasma-org.kde.plasma.desktop-appletsrc"
  check "Wallpaper"                "test -f ~/Pictures/mywallpaper.jpg"
  check "Cursor Bibata-Modern-Ice" "test -d ~/.local/share/icons/Bibata-Modern-Ice"
  check "Fonts (local)"            "test -d ~/.local/share/fonts"
  check "Noctalia unit enabled"    "systemctl --user is-enabled noctalia.service"
  check "Hotkeys unit enabled"     "systemctl --user is-enabled windowized-hotkeys.service"
  check "Lid-close ignore"         "grep -rq HandleLidSwitch=ignore /etc/systemd/logind.conf /etc/systemd/logind.conf.d/ 2>/dev/null"
  check "SDDM theme"               "test -d /usr/share/sddm/themes/material-you-dark"
  check "KDE bloat absent (dolphin)" "! pacman -Qq dolphin"
  return $fail
}

if [ "$VERIFY_ONLY" = 1 ]; then verify; exit $?; fi

LOG "Naol's KDE + Noctalia rice installer"
LOG "Repo: $REPO_DIR  Dry-run: $DRY_RUN"
grep -qi cachyos /etc/os-release 2>/dev/null || LOG "WARNING: not CachyOS — packages may differ."
confirm "Install the full rice (backup first, packages, configs, system pieces)?" || { LOG "Aborted."; exit 1; }

# ---------- 1. Backup ----------
LOG "Backing up current config to $BACKUP_DIR"
RUN mkdir -p "$BACKUP_DIR"
for p in .config/kdeglobals .config/kwinrc .config/kwinrulesrc \
         .config/kglobalshortcutsrc .config/plasmashellrc \
         .config/plasma-org.kde.plasma.desktop-appletsrc \
         .config/kscreenlockerrc .config/autostart .config/systemd/user \
         .local/state/noctalia/settings.toml .icons/default; do
  if [ -e "$HOME/$p" ]; then
    RUN mkdir -p "$BACKUP_DIR/$(dirname "$p")"
    RUN cp -a "$HOME/$p" "$BACKUP_DIR/$p"
  fi
done
[ "$DRY_RUN" = 0 ] && echo "$BACKUP_DIR" > "$HOME/.local/share/noctalia-kde-rice-last-backup"

# ---------- 2. Packages ----------
if [ "$DO_PACKAGES" = 1 ]; then
  LOG "Installing packages (pacman)…"
  # explicit minus AUR/foreign = repo packages
  mapfile -t PKGS < <(comm -23 <(sort "$REPO_DIR/packages/pacman-explicit.txt") \
                               <(sort "$REPO_DIR/packages/pacman-foreign-aur.txt"))
  # tailscale/openssh were project access tools, still listed as-is; keep.
  RUN sudo pacman -S --needed --noconfirm "${PKGS[@]}" || LOG "WARNING: some pacman packages failed (see above)."
  LOG "Installing AUR packages…"
  mapfile -t AUR < <(cat "$REPO_DIR/packages/pacman-foreign-aur.txt")
  if command -v paru >/dev/null; then RUN paru -S --needed --noconfirm "${AUR[@]}" || LOG "WARNING: some AUR packages failed."
  elif command -v yay >/dev/null; then RUN yay -S --needed --noconfirm "${AUR[@]}" || LOG "WARNING: some AUR packages failed."
  else LOG "WARNING: no paru/yay — install AUR manually: ${AUR[*]}"; fi
  LOG "Installing Flatpak apps…"
  RUN flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
  while read -r app; do [ -n "$app" ] && RUN flatpak install -y flathub "$app"; done \
    < "$REPO_DIR/packages/flatpak-apps.txt"
fi

# ---------- 3. Remove KDE bloat ----------
if [ "$REMOVE_BLOAT" = 1 ]; then
  mapfile -t BLOAT < <(cat "$REPO_DIR/packages/kde-bloat-remove.txt")
  INSTALLED=()
  for p in "${BLOAT[@]}"; do pacman -Qq "$p" >/dev/null 2>&1 && INSTALLED+=("$p"); done
  if [ "${#INSTALLED[@]}" -gt 0 ]; then
    LOG "KDE bloat to remove: ${INSTALLED[*]}"
    if confirm "Remove these KDE default apps?"; then
      RUN sudo pacman -Rns --noconfirm "${INSTALLED[@]}" || LOG "WARNING: bloat removal partially failed (dependencies?)."
    fi
  else LOG "No KDE bloat installed — nothing to remove."; fi
fi

# ---------- 4. Deploy home/ tree with templating ----------
LOG "Deploying configs to $HOME (templating @HOME@/@USER@)…"
if [ "$DRY_RUN" = 1 ]; then
  find "$REPO_DIR/home" -type f | wc -l | xargs echo "[dry-run] files to deploy:"
else
  (cd "$REPO_DIR/home" && find . -type d -exec mkdir -p "$HOME/{}" \;)
  (cd "$REPO_DIR/home" && find . -type l -print0) | while IFS= read -r -d '' rel; do
    ln -sfn "$(readlink "$REPO_DIR/home/$rel")" "$HOME/$rel"
  done
  (cd "$REPO_DIR/home" && find . -type f -print0) | while IFS= read -r -d '' rel; do
    mkdir -p "$HOME/$(dirname "$rel")"
    if grep -Iq . "$REPO_DIR/home/$rel" 2>/dev/null && [ "$(stat -c%s "$REPO_DIR/home/$rel")" -lt 3000000 ]; then
      sed -e "s|@HOME@|$HOME|g" -e "s|@USER@|$USER|g" "$REPO_DIR/home/$rel" > "$HOME/$rel"
      chmod --reference="$REPO_DIR/home/$rel" "$HOME/$rel" 2>/dev/null || true
    else
      cp -a "$REPO_DIR/home/$rel" "$HOME/$rel"
    fi
  done
fi

# GNOME app settings via dconf
if [ -f "$REPO_DIR/home/.config/dconf/gnome-settings.ini" ] && command -v dconf >/dev/null; then
  LOG "Loading GNOME (dconf) settings…"
  if [ "$DRY_RUN" = 0 ]; then
    sed -e "s|@HOME@|$HOME|g" -e "s|@USER@|$USER|g" \
      "$REPO_DIR/home/.config/dconf/gnome-settings.ini" | dconf load /org/gnome/ || \
      LOG "WARNING: dconf load failed."
  else LOG "[dry-run] dconf load /org/gnome/ < gnome-settings.ini"; fi
fi

# VS Code / IntelliJ / ONLYOFFICE settings
VS_USER="$HOME/.var/app/com.visualstudio.code/config/Code/User"
RUN mkdir -p "$VS_USER"
[ -f "$REPO_DIR/apps/vscode/settings.json" ] && RUN cp -a "$REPO_DIR/apps/vscode/settings.json" "$VS_USER/"
[ -d "$REPO_DIR/apps/vscode/snippets" ] && RUN cp -a "$REPO_DIR/apps/vscode/snippets" "$VS_USER/"
if command -v code >/dev/null && [ -f "$REPO_DIR/apps/vscode/extensions.txt" ]; then
  while read -r ext; do [ -n "$ext" ] && RUN code --install-extension "$ext"; done \
    < "$REPO_DIR/apps/vscode/extensions.txt"
else LOG "VS Code extensions list: apps/vscode/extensions.txt (install via code CLI if available)."; fi
JB="$HOME/.var/app/com.jetbrains.IntelliJ-IDEA-Community/config/JetBrains"
if [ -d "$REPO_DIR/apps/intellij" ]; then
  for prod in "$REPO_DIR/apps/intellij"/*/; do
    RUN mkdir -p "$JB/$(basename "$prod")"
    RUN cp -a "$prod/options" "$JB/$(basename "$prod")/"
  done
fi
OO="$HOME/.var/app/org.onlyoffice.desktopeditors/config/onlyoffice"
if [ -d "$REPO_DIR/apps/onlyoffice" ]; then RUN mkdir -p "$OO"; RUN cp -a "$REPO_DIR/apps/onlyoffice/." "$OO/"; fi

# ---------- 5. System pieces (sudo) ----------
if [ "$DO_SYSTEM" = 1 ]; then
  LOG "System pieces need sudo: SDDM theme, lid-close, qylock helpers."
  if confirm "Apply system pieces with sudo?"; then
    RUN sudo mkdir -p /usr/share/sddm/themes /etc/sddm.conf.d /etc/systemd/logind.conf.d
    RUN sudo cp -a "$REPO_DIR/system/sddm/themes/material-you-dark" /usr/share/sddm/themes/
    RUN sudo cp -a "$REPO_DIR/system/sddm/10-theme.conf" /etc/sddm.conf.d/
    RUN sudo cp -a "$REPO_DIR/system/systemd/logind-lid.conf" /etc/systemd/logind.conf.d/10-lid-ignore.conf
    for f in "$REPO_DIR"/system/usr-local-bin/*; do
      [ -f "$f" ] && RUN sudo install -m755 "$f" "/usr/local/bin/$(basename "$f")"
    done
    # hotkeys.py reads keyboards via evdev -> input group
    if ! id -nG "$USER" | grep -qw input; then
      RUN sudo usermod -aG input "$USER"
      LOG "Added $USER to 'input' group — log out/in for shortcuts daemon."
    fi
  fi
fi

# ---------- 6. Services + caches ----------
LOG "Enabling user services…"
RUN systemctl --user daemon-reload
RUN systemctl --user enable noctalia.service windowized-hotkeys.service
RUN fc-cache -f >/dev/null 2>&1 || true
LOG "NOTE: log out and back in (or reboot) for SDDM/lid/env changes."

# ---------- 7. Verify ----------
LOG "Verification:"
if [ "$DRY_RUN" = 1 ]; then LOG "[dry-run] verification skipped (nothing installed).";
else verify || LOG "Some checks FAILED — see above. Backup: $BACKUP_DIR"; fi
LOG "Done. Backup: $BACKUP_DIR  Rollback: ./uninstall.sh"

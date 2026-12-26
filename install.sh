#!/usr/bin/env bash
# noctalia-kde-rice installer — Naol's KDE + Noctalia setup, as-is.
# Target: stock CachyOS KDE (Plasma 6.8 Wayland, x86-64-v3 CPU).
# Usage: ./install.sh [--dry-run] [--yes] [--no-packages] [--no-system]
#                     [--keep-bloat] [--with-optional] [--verify-only]
#                     [--remove-old-desktops] [--skip-extensions]
#                     [--config-only --target-home DIR]
# --yes = fully automated: no prompts after sudo password.
# --remove-old-desktops removes Hyprland/GNOME/greetd sessions after verify.
# --config-only deploys configs into DIR only: no packages, bloat, dconf,
# extensions, systemd, caches or system changes. Safe for testing.
set -uo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY_RUN=0; ASSUME_YES=0; DO_PACKAGES=1; DO_SYSTEM=1; REMOVE_BLOAT=1
VERIFY_ONLY=0; WITH_OPTIONAL=0; CONFIG_ONLY=0; TARGET_HOME="$HOME"
REMOVE_OLD=0; SKIP_EXT=0; STEP=0; TOTAL_STEPS=8
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --yes|-y) ASSUME_YES=1 ;;
    --no-packages) DO_PACKAGES=0 ;;
    --no-system) DO_SYSTEM=0 ;;
    --keep-bloat) REMOVE_BLOAT=0 ;;
    --with-optional) WITH_OPTIONAL=1 ;;
    --verify-only) VERIFY_ONLY=1 ;;
    --remove-old-desktops) REMOVE_OLD=1 ;;
    --skip-extensions) SKIP_EXT=1 ;;
    --config-only) CONFIG_ONLY=1 ;;
    --target-home) shift; TARGET_HOME="${1:?--target-home needs a directory}" ;;
    -h|--help) grep '^#' "$0" | head -n 12; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done
if [ "$CONFIG_ONLY" = 1 ]; then
  DO_PACKAGES=0; DO_SYSTEM=0; REMOVE_BLOAT=0
  [ "$TARGET_HOME" = "$HOME" ] && { echo "--config-only requires --target-home DIR (not your real HOME)" >&2; exit 2; }
fi
if [ "$EUID" -eq 0 ] && [ "$CONFIG_ONLY" = 0 ]; then
  echo "Do not run as root/sudo. Run as your user; sudo is called where needed." >&2; exit 2
fi

TS="$(date +%Y%m%d-%H%M%S)-$$"
BACKUP_DIR="$TARGET_HOME/.local/share/noctalia-kde-rice-backup-$TS"
MANIFEST="$BACKUP_DIR/manifest.tsv"
FAILURES=()
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_ACC=$'\033[38;5;114m'; C_DIM=$'\033[2m'; C_B=$'\033[1m'; C_R=$'\033[0m'; C_RED=$'\033[31m'
else C_ACC=""; C_DIM=""; C_B=""; C_R=""; C_RED=""; fi
LOG() { printf '%s[rice]%s %s\n' "$C_ACC" "$C_R" "$*"; }
STEP() { STEP=$((STEP+1)); local filled=$((STEP*24/TOTAL_STEPS)) bar="" i
  for i in $(seq 1 24); do [ "$i" -le "$filled" ] && bar="${bar}█" || bar="${bar}░"; done
  printf '\n%s%s[%s] %d/%d  %s%s\n' "$C_B" "$C_ACC" "$bar" "$STEP" "$TOTAL_STEPS" "$*" "$C_R"; }
BANNER() {
  printf '%s%s' "$C_ACC" "$C_B"
  cat <<'EOF'
   ███╗   ██╗ ██████╗  ██████╗████████╗ █████╗ ██╗     ██╗ █████╗
   ████╗  ██║██╔═══██╗██╔════╝╚══██╔══╝██╔══██╗██║     ██║██╔══██╗
   ██╔██╗ ██║██║   ██║██║        ██║   ███████║██║     ██║███████║
   ██║╚██╗██║██║   ██║██║        ██║   ██╔══██║██║     ██║██╔══██║
   ██║ ╚████║╚██████╔╝╚██████╗   ██║   ██║  ██║███████╗██║██║  ██║
   ╚═╝  ╚═══╝ ╚═════╝  ╚═════╝   ╚═╝   ╚═╝  ╚═╝╚══════╝╚═╝╚═╝  ╚═╝
              KDE + Noctalia rice — Naol's setup, as-is
EOF
  printf '%s' "$C_R"
}
FAIL() { FAILURES+=("$*"); printf '%s[rice] FAILED: %s%s\n' "$C_RED" "$*" "$C_R"; }
RUN() { if [ "$DRY_RUN" = 1 ]; then printf '[dry-run] %s\n' "$*"; else "$@"; fi; }
confirm() {
  [ "$ASSUME_YES" = 1 ] && return 0
  [ "$DRY_RUN" = 1 ] && return 0
  [ "$CONFIG_ONLY" = 1 ] && return 0
  read -r -p "$1 [y/N] " ans; [[ "$ans" =~ ^[Yy]$ ]]
}
read_list() { grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$1" 2>/dev/null; }

verify() {
  local fail=0
  check() { if eval "$2" >/dev/null 2>&1; then LOG "OK   $1"; else LOG "FAIL $1"; fail=1; fi; }
  check "Noctalia settings"        "test -f '$TARGET_HOME/.local/state/noctalia/settings.toml'"
  check "Dodge KWin script"        "test -d '$TARGET_HOME/.local/share/kwin/scripts/noctalia-dodge'"
  check "WindowizedBars theme"     "test -d '$TARGET_HOME/.local/share/aurorae/themes/WindowizedBars'"
  check "Hotkeys daemon"           "test -x '$TARGET_HOME/.config/windowized-hotkeys/hotkeys.py'"
  check "Right-click off (desktop)" "grep -q containmentActionsEnabled=false '$TARGET_HOME/.config/plasmashellrc'"
  check "Right-click off (titlebar)" "grep -q rightClickMenu=false '$TARGET_HOME/.config/kwinrc'"
  check "No KDE panel containment" "! grep -q 'org.kde.panel' '$TARGET_HOME/.config/plasma-org.kde.plasma.desktop-appletsrc'"
  check "Wallpaper"                "test -f '$TARGET_HOME/Pictures/mywallpaper.jpg'"
  check "Earthrise lockscreen"     "test -f '$TARGET_HOME/.local/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen/earth.jpg'"
  check "Cursor Bibata-Modern-Ice" "test -d '$TARGET_HOME/.local/share/icons/Bibata-Modern-Ice'"
  check "Default file manager Nautilus" "grep -q 'inode/directory=org.gnome.Nautilus.desktop' '$TARGET_HOME/.config/mimeapps.list'"
  check "No unreplaced placeholders" "! grep -rl '@HOME@\|@USER@' '$TARGET_HOME/.config' '$TARGET_HOME/.local/share/applications' 2>/dev/null | grep -q ."
  if [ "$CONFIG_ONLY" = 0 ]; then
    check "Noctalia binary"        "command -v noctalia"
    check "Noctalia unit enabled"  "systemctl --user is-enabled noctalia.service"
    check "Hotkeys unit enabled"   "systemctl --user is-enabled windowized-hotkeys.service"
    check "Login shell fish"       "getent passwd '$USER' | grep -q fish"
    if [ "$DO_SYSTEM" = 1 ]; then
      check "Lid-close ignore drop-in" "grep -q HandleLidSwitch=ignore /etc/systemd/logind.conf.d/10-lid-ignore.conf"
      check "SDDM theme"           "test -d /usr/share/sddm/themes/material-you-dark"
      check "SDDM is display manager" "readlink /etc/systemd/system/display-manager.service | grep -q sddm"
    fi
    check "Plasma shell contents complete" "test -f '$TARGET_HOME/.local/share/plasma/shells/org.kde.plasma.desktop/contents/views/Desktop.qml' -o -d '$TARGET_HOME/.local/share/plasma/shells/org.kde.plasma.desktop/contents/views'"
    check "Fallback restore autostart off" "grep -q Hidden=true '$TARGET_HOME/.config/autostart/org.kde.plasma-fallback-session-restore.desktop'"
    if [ "$REMOVE_BLOAT" = 1 ]; then
      check "Dolphin absent"       "! pacman -Qq dolphin"
      check "Discover absent"      "! pacman -Qq discover"
      check "Spectacle absent"     "! pacman -Qq spectacle"
      check "Klassy absent"        "! pacman -Qq klassy"
    fi
  fi
  return $fail
}
if [ "$VERIFY_ONLY" = 1 ]; then verify; exit $?; fi

BANNER
printf '%s' "$C_DIM"
  cat <<'EOF'
  ╭──────────────────────────────────────────────────────────────╮
  │ ● 10:24   ░░░░░░░░░░  Noctalia bar      dodge windows  ▓▓▓  │
  │ ╭────────────────────────╮  ╭────────────────────────╮       │
  │ │ ● ● ●  WindowizedBars  │  │ ● ● ●  hyprbars        │       │
  │ │                        │  │      no CSD anywhere   │       │
  │ ╰────────────────────────╯  ╰────────────────────────╯       │
  │        Earthrise lockscreen · SDDM · 12h LockClock           │
  │     ╭──────────────────────────────────────────────────╮     │
  │     │  ▣  ▣  ▣  ▣  ▣  ▣      Noctalia dock             │     │
  │     ╰──────────────────────────────────────────────────╯     │
  ╰──────────────────────────────────────────────────────────────╯
EOF
printf '%s' "$C_R"
LOG "Naol's KDE + Noctalia rice installer"
LOG "Repo: $REPO_DIR  Target: $TARGET_HOME  Dry-run: $DRY_RUN  Config-only: $CONFIG_ONLY"
grep -qi cachyos /etc/os-release 2>/dev/null || LOG "WARNING: not CachyOS — packages may differ."
PLASMA_VER="$(plasmashell --version 2>/dev/null | grep -o '[0-9]*\.[0-9]*' | head -1)"
case "$PLASMA_VER" in
  6.8|"") : ;;
  *) LOG "WARNING: Plasma $PLASMA_VER detected; rice captured on 6.8.4. Lockscreen/KWin pieces may need rebase." ;;
esac
# Preflight (lessons from first real install): power, disk, network.
for ac in /sys/class/power_supply/A*/online; do
  [ -e "$ac" ] && [ "$(cat "$ac" 2>/dev/null)" = 0 ] && LOG "WARNING: not plugged in. Plug in before a long install."
done
AVAIL_GB=$(df -BG --output=avail "$TARGET_HOME" 2>/dev/null | tail -1 | tr -dc '0-9')
[ -n "$AVAIL_GB" ] && [ "$AVAIL_GB" -lt 15 ] && LOG "WARNING: only ${AVAIL_GB}G free; packages need room."
confirm "Install the full rice (backup first, packages, configs, system pieces)?" || { LOG "Aborted."; exit 1; }
LOG "NOTE: run from a TTY or expect to log out/in after; a running Plasma may rewrite configs on logout."
LOG "Reboot after install for SDDM/lid/group/shell changes."

# ---------- 1. Manifest backup of everything deploy will touch ----------
STEP "Backup"
LOG "Backing up to $BACKUP_DIR"
RUN mkdir -p "$BACKUP_DIR"
backup_path() { # $1 = absolute destination path
  local dest="$1" rel
  [ "$DRY_RUN" = 1 ] && return 0
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    rel="${dest#/}"
    mkdir -p "$BACKUP_DIR/files/$(dirname "$rel")"
    cp -a "$dest" "$BACKUP_DIR/files/$rel" 2>/dev/null || FAIL "backup $dest"
    printf 'replaced\t%s\n' "$dest" >> "$MANIFEST"
  else
    printf 'added\t%s\n' "$dest" >> "$MANIFEST"
  fi
}
if [ "$DRY_RUN" = 0 ]; then
  mkdir -p "$TARGET_HOME/.local/share"
  (cd "$REPO_DIR/home" && find . \( -type f -o -type l \) -print0) |
    while IFS= read -r -d '' rel; do backup_path "$TARGET_HOME/${rel#./}"; done
  backup_path "$TARGET_HOME/.config/Code/User/settings.json"
  if [ "$DO_SYSTEM" = 1 ]; then
    for p in /etc/sddm.conf.d/10-theme.conf /etc/systemd/logind.conf.d/10-lid-ignore.conf \
             /usr/share/sddm/themes/material-you-dark /usr/local/bin/code; do backup_path "$p"; done
  fi
  if [ "$CONFIG_ONLY" = 0 ] && command -v dconf >/dev/null; then
    dconf dump /org/gnome/ > "$BACKUP_DIR/dconf-gnome-backup.ini" 2>/dev/null || true
  fi
  # First backup pointer is the stock restore point; never overwrite it.
  [ -f "$TARGET_HOME/.local/share/noctalia-kde-rice-first-backup" ] || \
    echo "$BACKUP_DIR" > "$TARGET_HOME/.local/share/noctalia-kde-rice-first-backup"
  echo "$BACKUP_DIR" > "$TARGET_HOME/.local/share/noctalia-kde-rice-last-backup"
fi

# ---------- 2. Packages ----------
if [ "$DO_PACKAGES" = 1 ]; then
  if [ "$DRY_RUN" = 0 ]; then
    sudo -v || FAIL "sudo authentication"
    ( while true; do sudo -n true 2>/dev/null; sleep 50; done ) & KEEPALIVE=$!
    trap 'kill $KEEPALIVE 2>/dev/null' EXIT
  fi
  STEP "Packages"
  if ! pacman -Qq plasma-desktop >/dev/null 2>&1; then
    LOG "Plasma not installed (Hyprland start?): staging KDE first, like Naol did."
    RUN sudo pacman -Syu --needed --noconfirm plasma-meta konsole dolphin </dev/null || FAIL "KDE staging install"
    LOG "KDE staged. Reboot, pick Plasma (Wayland) at SDDM, log in, re-run installer."
    LOG "Hyprland stays as escape hatch until rice verifies."
    exit 0
  fi
  LOG "Full system upgrade first (no partial upgrades)…"
  RUN sudo pacman -Syu --noconfirm || FAIL "pacman -Syu"
  mapfile -t PKGS < <(comm -23 <(read_list "$REPO_DIR/packages/pacman-explicit.txt" | sort) \
                               <(read_list "$REPO_DIR/packages/pacman-foreign-aur.txt" | sort))
  # AUR helpers ship as -bin variants on stock CachyOS; they conflict with
  # the source packages in the list and --noconfirm defaults to keeping them.
  for binpkg in yay-bin paru-bin; do
    base="${binpkg%-bin}"
    if pacman -Qq "$binpkg" >/dev/null 2>&1 && printf '%s\n' "${PKGS[@]}" | grep -qx "$base"; then
      LOG "Removing $binpkg (conflicts with $base in package list)…"
      RUN sudo pacman -Rns --noconfirm "$binpkg" || FAIL "remove $binpkg"
    fi
  done
  # Catch packages dropped from repos before the big transaction aborts.
  if [ "$DRY_RUN" = 0 ] && ! sudo pacman -S --needed --noconfirm --print "${PKGS[@]}" >/dev/null 2>/tmp/rice-pkg-check.err; then
    LOG "Package resolution failed:"; cat /tmp/rice-pkg-check.err
    FAIL "package resolution (see above; dropped packages move to AUR list)"; exit 1
  fi
  LOG "Installing ${#PKGS[@]} repo packages…"
  if ! RUN sudo pacman -S --needed --noconfirm "${PKGS[@]}"; then
    FAIL "core pacman packages"
    LOG "Core package install failed — aborting before config deploy."
    exit 1
  fi
  # --needed does not mark pre-installed deps explicit; without this the
  # bloat stage's recursive meta removal takes Plasma itself with it.
  RUN sudo pacman -D --asexplicit "${PKGS[@]}" || FAIL "mark core packages explicit"
  if [ "$WITH_OPTIONAL" = 1 ]; then
    mapfile -t OPT < <(read_list "$REPO_DIR/packages/pacman-optional.txt")
    RUN sudo pacman -S --needed --noconfirm "${OPT[@]}" || FAIL "optional packages"
  else
    LOG "Optional packages skipped (servers/access tools/alt DMs; --with-optional to include)."
  fi
  LOG "Hardware/bootloader packages are NOT auto-installed; see packages/pacman-hardware-optional.txt"
  HELPER=""
  command -v paru >/dev/null && HELPER=paru
  [ -z "$HELPER" ] && command -v yay >/dev/null && HELPER=yay
  if [ -n "$HELPER" ]; then
    while read -r p; do
      [ -n "$p" ] && { RUN "$HELPER" -S --needed --noconfirm "$p" </dev/null || FAIL "AUR package $p"; }
    done < <(read_list "$REPO_DIR/packages/pacman-foreign-aur.txt")
  else FAIL "no paru/yay for AUR packages"; fi
  LOG "Installing Flatpak apps (user scope)…"
  RUN flatpak remote-add --user --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo || FAIL "flathub remote"
  while read -r app; do
    [ -n "$app" ] && { RUN flatpak install --user -y flathub "$app" </dev/null || FAIL "flatpak $app"; }
  done < <(read_list "$REPO_DIR/packages/flatpak-apps.txt")
fi

# ---------- 3. Remove KDE bloat ----------
STEP "Remove KDE bloat"
if [ "$REMOVE_BLOAT" = 1 ]; then
  # Meta packages depend on bloat; remove metas first or pacman refuses all.
  for meta in cachyos-hypr-noctalia plasma-meta kde-applications-meta kde-system-meta kde-utilities-meta \
              kde-network-meta kde-multimedia-meta kde-graphics-meta kde-education-meta kde-games-meta; do
    if pacman -Qq "$meta" >/dev/null 2>&1; then
      LOG "Removing meta package $meta (it pulls KDE bloat back in)…"
      RUN sudo pacman -Rn --noconfirm "$meta" || FAIL "remove meta $meta"
    fi
  done
  if confirm "Remove all KDE default apps in packages/kde-bloat-remove.txt?"; then
    while read -r p; do
      if [ -n "$p" ] && pacman -Qq "$p" >/dev/null 2>&1; then
        RUN sudo pacman -Rns --noconfirm "$p" </dev/null || FAIL "remove bloat $p"
      fi
    done < <(read_list "$REPO_DIR/packages/kde-bloat-remove.txt")
  fi
fi

# ---------- 4. Deploy home/ tree ----------
STEP "Deploy configs"
LOG "Deploying configs to $TARGET_HOME (templating @HOME@/@USER@)…"
if [ "$DRY_RUN" = 1 ]; then
  find "$REPO_DIR/home" -type f | wc -l | xargs echo "[dry-run] files to deploy:"
else
  mkdir -p "$TARGET_HOME"
  (cd "$REPO_DIR/home" && find . -type d -print0) | while IFS= read -r -d '' rel; do
    mkdir -p "$TARGET_HOME/${rel#./}"
  done
  (cd "$REPO_DIR/home" && find . -type l -print0) | while IFS= read -r -d '' rel; do
    dest="$TARGET_HOME/${rel#./}"; mkdir -p "$(dirname "$dest")"
    [ -d "$dest" ] && [ ! -L "$dest" ] && rm -rf "$dest"
    ln -sfn "$(readlink "$REPO_DIR/home/$rel")" "$dest"
  done
  (cd "$REPO_DIR/home" && find . -type f -print0) | while IFS= read -r -d '' rel; do
    src="$REPO_DIR/home/$rel"; dest="$TARGET_HOME/${rel#./}"
    mkdir -p "$(dirname "$dest")"
    # Never write through a pre-existing symlink (e.g. quickshell imports
    # pointing at root-owned /usr/lib files): replace the link itself.
    [ -L "$dest" ] && rm -f "$dest"
    if grep -Iq -e '@HOME@' -e '@USER@' "$src" 2>/dev/null; then
      tmp="$(mktemp "$(dirname "$dest")/.rice-tmp.XXXXXX")"
      sed -e "s|@HOME@|$TARGET_HOME|g" -e "s|@USER@|$USER|g" "$src" > "$tmp"
      chmod --reference="$src" "$tmp" 2>/dev/null || true
      mv -f "$tmp" "$dest"
    else
      cp -a "$src" "$dest"
    fi
  done
  # Plasma shell override in home/ only carries lockscreen; its
  # metadata.json shadows the system shell package, so fill the rest of
  # contents/ from the system copy or plasmashell loads an empty URL.
  SHELL_OVERRIDE="$TARGET_HOME/.local/share/plasma/shells/org.kde.plasma.desktop"
  if [ -f "$SHELL_OVERRIDE/metadata.json" ] && [ -d /usr/share/plasma/shells/org.kde.plasma.desktop/contents ]; then
    cp -a /usr/share/plasma/shells/org.kde.plasma.desktop/contents/. "$SHELL_OVERRIDE/contents/"
    cp -a "$REPO_DIR/home/.local/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen/." "$SHELL_OVERRIDE/contents/lockscreen/"
  fi
  # Appletsrc carries Naol's activity UUID; plasmashell recreates a stock
  # panel when it does not match this machine's activity. Rewrite it.
  ACT_ID=$(grep -rhoE '[0-9a-f]{8}-[0-9a-f-]{27}' "$TARGET_HOME/.config/kactivitymanagerdrc" 2>/dev/null | head -1)
  APPLETSRC="$TARGET_HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
  if [ -n "$ACT_ID" ] && [ -f "$APPLETSRC" ]; then
    sed -i -E "s/^activityId=[0-9a-f-]{36}/activityId=$ACT_ID/" "$APPLETSRC"
  fi
  # Rice is captured at scale 1; stock CachyOS may default to 1.35.
  if [ "$CONFIG_ONLY" = 0 ] && command -v kscreen-doctor >/dev/null && [ -n "${WAYLAND_DISPLAY:-}" ]; then
    kscreen-doctor output.eDP-1.scale.1 >/dev/null 2>&1 || true
  fi
  # User dirs referenced by user-dirs.dirs
  mkdir -p "$TARGET_HOME"/{Desktop,Documents,Downloads,Music,Pictures,Projects,Videos}
fi

if [ "$CONFIG_ONLY" = 0 ]; then
  if [ -f "$REPO_DIR/home/.config/dconf/gnome-settings.ini" ] && command -v dconf >/dev/null; then
    LOG "Loading GNOME (dconf) settings…"
    if [ "$DRY_RUN" = 0 ]; then
      sed -e "s|@HOME@|$TARGET_HOME|g" -e "s|@USER@|$USER|g" \
        "$REPO_DIR/home/.config/dconf/gnome-settings.ini" | dconf load /org/gnome/ || FAIL "dconf load"
    else LOG "[dry-run] dconf load /org/gnome/"; fi
  fi
  VS_USER="$TARGET_HOME/.config/Code/User"
  RUN mkdir -p "$VS_USER"
  [ -f "$REPO_DIR/apps/vscode/settings.json" ] && RUN cp -a "$REPO_DIR/apps/vscode/settings.json" "$VS_USER/"
  CODE_BIN=""
  command -v code >/dev/null && CODE_BIN=code
  [ -z "$CODE_BIN" ] && [ -x /var/lib/flatpak/exports/bin/com.visualstudio.code ] && CODE_BIN=/var/lib/flatpak/exports/bin/com.visualstudio.code
  if [ "$SKIP_EXT" = 1 ]; then LOG "VS Code extensions skipped (--skip-extensions)."
  elif [ -n "$CODE_BIN" ] && [ -f "$REPO_DIR/apps/vscode/extensions.txt" ]; then
    while read -r ext; do
      [ -n "$ext" ] && { RUN "$CODE_BIN" --install-extension "$ext" </dev/null >/dev/null || FAIL "VS Code extension $ext"; }
    done < <(read_list "$REPO_DIR/apps/vscode/extensions.txt")
  else
    FAIL "VS Code CLI not found; extensions not installed (list: apps/vscode/extensions.txt)"
  fi
fi

# ---------- 5. System pieces ----------
if [ "$DO_SYSTEM" = 1 ]; then
  STEP "System pieces"
  LOG "System pieces need sudo: SDDM theme+enable, lid-close, code wrapper, groups, shell."
  if confirm "Apply system pieces with sudo?"; then
    RUN sudo mkdir -p /usr/share/sddm/themes /etc/sddm.conf.d /etc/systemd/logind.conf.d
    RUN sudo cp -a "$REPO_DIR/system/sddm/themes/material-you-dark" /usr/share/sddm/themes/
    RUN sudo chown -R root:root /usr/share/sddm/themes/material-you-dark
    RUN sudo install -m644 -o root -g root "$REPO_DIR/system/sddm/10-theme.conf" /etc/sddm.conf.d/10-theme.conf
    RUN sudo install -m644 -o root -g root "$REPO_DIR/system/systemd/logind-lid.conf" /etc/systemd/logind.conf.d/10-lid-ignore.conf
    RUN sudo install -m755 -o root -g root "$REPO_DIR/system/usr-local-bin/code" /usr/local/bin/code
    # qylock helpers are archived history (quickshell absent, password-file
    # design unsafe): deliberately NOT installed. See docs/PROBLEMS.md.
    RUN sudo systemctl disable plasmalogin.service ly@tty2.service greetd.service 2>/dev/null || true
    RUN sudo systemctl enable sddm.service || FAIL "enable sddm"
    for g in input video audio storage network; do
      id -nG "$USER" | grep -qw "$g" || RUN sudo usermod -aG "$g" "$USER" || FAIL "group $g"
    done
    if ! getent passwd "$USER" | grep -q fish; then
      if confirm "Set login shell to fish?"; then
        RUN sudo chsh -s "$(command -v fish)" "$USER" || FAIL "chsh fish"
      fi
    fi
  fi
fi

# ---------- 6. Services + caches ----------
if [ "$CONFIG_ONLY" = 0 ]; then
  STEP "Services + caches"
  LOG "Enabling user services…"
  RUN systemctl --user daemon-reload || FAIL "daemon-reload"
  for unit in noctalia.service windowized-hotkeys.service plasma-plasmashell.service; do
    RUN systemctl --user enable "$unit" || FAIL "enable $unit"
  done
  RUN fc-cache -f >/dev/null 2>&1 || true
  command -v update-desktop-database >/dev/null && RUN update-desktop-database "$TARGET_HOME/.local/share/applications" 2>/dev/null || true
  command -v gtk-update-icon-cache >/dev/null && RUN gtk-update-icon-cache -q "$TARGET_HOME/.local/share/icons/hicolor" 2>/dev/null || true
  command -v kbuildsycoca6 >/dev/null && RUN kbuildsycoca6 >/dev/null 2>&1 || true
  command -v update-mime-database >/dev/null && RUN update-mime-database "$TARGET_HOME/.local/share/mime" 2>/dev/null || true
fi

# ---------- 7. Verify ----------
STEP "Verify"
LOG "Verification:"
if [ "$DRY_RUN" = 1 ]; then LOG "[dry-run] verification skipped."
else verify || FAIL "verification checks"; fi
if [ "$REMOVE_OLD" = 1 ] && [ "$CONFIG_ONLY" = 0 ]; then
  STEP "Remove old desktops"
  if confirm "Remove Hyprland/GNOME/greetd sessions (KDE rice verified)?"; then
    OLD_PKGS=()
    for p in hyprland gnome-shell gnome-control-center gnome-session mutter greetd noctalia-greeter xdg-desktop-portal-hyprland; do
      pacman -Qq "$p" >/dev/null 2>&1 && OLD_PKGS+=("$p")
    done
    if [ "${#OLD_PKGS[@]}" -gt 0 ]; then
      RUN sudo pacman -Rns --noconfirm "${OLD_PKGS[@]}" </dev/null || FAIL "remove old desktops"
    else LOG "No old desktop sessions installed."; fi
  fi
fi
LOG "Backup: $BACKUP_DIR  Rollback: ./uninstall.sh"
if [ "${#FAILURES[@]}" -gt 0 ]; then
  LOG "Finished WITH ${#FAILURES[@]} FAILURE(S):"
  printf '[rice]   - %s\n' "${FAILURES[@]}"
  exit 1
fi
printf '%s%s  ✓ RICE SERVED%s  reboot, login Plasma, enjoy.\n' "$C_B" "$C_ACC" "$C_R"
LOG "Done. Reboot (or log out/in) for SDDM/lid/group/shell changes."

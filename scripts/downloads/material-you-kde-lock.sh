#!/usr/bin/env bash
set -Eeuo pipefail

# Material You SDDM artwork + KDE's real PAM-backed screen locker + Noctalia actions.
# Safe to run from a Fish terminal: bash ~/Downloads/material-you-kde-lock.sh

THEME_NAME="material-you-dark"
SDDM_CONF_DIR="/etc/sddm.conf.d"
BACKUP_ROOT="$HOME/.local/state/material-you-kde-lock-backups"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$BACKUP_ROOT/$STAMP"
mkdir -p "$BACKUP"

fail() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || fail "Missing command: $1"; }

[[ "$EUID" -ne 0 ]] || fail "Run this as your normal desktop user, not with sudo. The script uses sudo only for SDDM service configuration."
need sudo
need systemctl
need qdbus6
need kwriteconfig6
need noctalia

printf '\n[1/4] Finding your installed Material You SDDM theme...\n'
CURRENT_THEME="$(grep -hE '^[[:space:]]*Current[[:space:]]*=' /etc/sddm.conf "$SDDM_CONF_DIR"/*.conf 2>/dev/null | tail -n1 | cut -d= -f2- | xargs || true)"
[[ -n "$CURRENT_THEME" ]] && THEME_NAME="$CURRENT_THEME"
THEME_DIR="/usr/share/sddm/themes/$THEME_NAME"
[[ -d "$THEME_DIR" ]] || fail "SDDM theme directory not found: $THEME_DIR. Your configured SDDM theme is '${THEME_NAME}'."

# Prefer a theme-provided background/wallpaper image. Leave the existing lock
# wallpaper untouched if the theme has no obvious background asset.
WALLPAPER="$(find "$THEME_DIR" -type f \( \
  -iname 'background.png' -o -iname 'background.jpg' -o -iname 'background.jpeg' -o -iname 'background.webp' -o \
  -iname 'wallpaper.png' -o -iname 'wallpaper.jpg' -o -iname 'wallpaper.jpeg' -o -iname 'wallpaper.webp' \
  \) -print -quit 2>/dev/null || true)"

printf '\n[2/4] Applying the theme artwork to KDE Screen Locker...\n'
mkdir -p "$HOME/.config"
if [[ -f "$HOME/.config/kscreenlockerrc" ]]; then
  cp -a "$HOME/.config/kscreenlockerrc" "$BACKUP/kscreenlockerrc"
fi
if [[ -n "$WALLPAPER" ]]; then
  kwriteconfig6 --file kscreenlockerrc \
    --group Greeter --group Wallpaper --group org.kde.image --group General \
    --key Image "$WALLPAPER"
  printf 'Using: %s\n' "$WALLPAPER"
else
  printf 'No obvious background.* or wallpaper.* asset found; preserving your current lock-screen wallpaper.\n'
fi

printf '\n[3/4] Wiring Noctalia session buttons to KDE...\n'
# Noctalia's documented per-action command override is used so its buttons
# invoke KDE's actual locker/session manager, not an insecure fullscreen overlay.
NOCTALIA_SETTINGS="$HOME/.local/state/noctalia/settings.toml"
if [[ -f "$NOCTALIA_SETTINGS" ]]; then
  cp -a "$NOCTALIA_SETTINGS" "$BACKUP/noctalia-settings.toml"
fi
ACTIONS='[
  { action = "lock", command = "qdbus6 org.freedesktop.ScreenSaver /ScreenSaver Lock", label = "Lock" },
  { action = "logout", command = "qdbus6 org.kde.ksmserver /KSMServer logout 0 0 1", label = "Log out" },
  { action = "lock_and_suspend", command = "qdbus6 org.freedesktop.ScreenSaver /ScreenSaver Lock && sleep 1 && systemctl suspend", label = "Lock & Sleep" },
  { action = "reboot", label = "Restart" },
  { action = "shutdown", label = "Shut down", variant = "destructive" }
]'
noctalia msg config-set shell.session.actions "$ACTIONS"
noctalia msg config-reload >/dev/null 2>&1 || true

printf '\n[4/4] Making SDDM the persistent display manager...\n'
# Disable competing display managers if installed/enabled. Do not stop or
# restart the current graphical session; SDDM takes over on the next logout/boot.
for service in ly.service greetd.service; do
  state="$(systemctl is-enabled "$service" 2>/dev/null || true)"
  if [[ "$state" == enabled || "$state" == enabled-runtime || "$state" == linked ]]; then
    sudo systemctl disable "$service"
    printf 'Disabled competing display manager: %s\n' "$service"
  fi
done
sudo systemctl set-default graphical.target
sudo systemctl enable sddm.service
LY_ACTIVE="$(systemctl is-active ly.service 2>/dev/null || true)"

printf '\nFinished.\n'
printf '• Lock: Noctalia now calls KDE Screen Locker (PAM-backed).\n'
printf '• Logout: Noctalia now asks KDE to end the Plasma session; SDDM should present its greeter.\n'
printf '• Lock & Sleep: locks first, then suspends.\n'
printf '• SDDM is enabled as the system display manager; the current session was not restarted.\n'
if [[ "$LY_ACTIVE" == active ]]; then
  printf 'IMPORTANT: Ly is still running this session. SDDM will take over after a reboot; switching display managers now would terminate your desktop.\n'
fi
printf '\nBackups: %s\n' "$BACKUP"
printf '\nTest the lock button first. Do not log out until you have confirmed that the SDDM greeter appears on your next login transition.\n'

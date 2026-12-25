#!/usr/bin/env bash
# Usage:  bash kde-fonts.sh          apply
#         bash kde-fonts.sh undo     restore your previous settings
#         SIZE=11 bash kde-fonts.sh  bigger text (default 10)
set -u

[ "$(id -u)" -eq 0 ] && { echo "Run as your normal user, not with sudo."; exit 1; }

SIZE="${SIZE:-10}"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP="$HOME/.kde-fonts-backup"
FILES="kdeglobals kcmfonts fontconfig/fonts.conf gtk-3.0/settings.ini gtk-4.0/settings.ini"

if [ "${1:-}" = "undo" ]; then
  [ -d "$BACKUP" ] || { echo "No backup found."; exit 1; }
  for f in $FILES; do
    if [ -f "$BACKUP/$f" ]; then cp "$BACKUP/$f" "$CFG/$f"; else rm -f "$CFG/$f"; fi
  done
  fc-cache -f
  echo "Restored. Log out and back in."
  exit 0
fi

KW="$(command -v kwriteconfig6 || command -v kwriteconfig5)"
[ -n "$KW" ] || { echo "kwriteconfig not found. Is this KDE?"; exit 1; }

# Back up only once, so running again keeps your original settings
if [ ! -d "$BACKUP" ]; then
  for f in $FILES; do
    if [ -f "$CFG/$f" ]; then
      mkdir -p "$BACKUP/$(dirname "$f")"
      cp "$CFG/$f" "$BACKUP/$f"
    fi
  done
  mkdir -p "$BACKUP"
fi

echo "Installing fonts (may ask for your password)..."
if command -v pacman >/dev/null; then
  sudo pacman -S --needed inter-font ttf-jetbrains-mono-nerd noto-fonts noto-fonts-emoji
elif command -v dnf >/dev/null; then
  sudo dnf install -y rsms-inter-fonts jetbrains-mono-fonts google-noto-sans-fonts google-noto-color-emoji-fonts
elif command -v apt-get >/dev/null; then
  sudo apt-get install -y fonts-inter fonts-jetbrains-mono fonts-noto-core fonts-noto-color-emoji
elif command -v zypper >/dev/null; then
  sudo zypper install -y inter-fonts jetbrains-mono-fonts noto-sans-fonts noto-coloremoji-fonts
else
  echo "Unknown distro: install Inter and JetBrains Mono yourself, then rerun."
fi
fc-cache -f

has() { fc-list : family | tr ',' '\n' | grep -qx "$1"; }

SANS=""
for f in "Inter" "Inter Variable" "Noto Sans"; do has "$f" && { SANS="$f"; break; }; done
MONO=""
for f in "Adwaita Mono" "JetBrainsMono Nerd Font" "JetBrains Mono" "Noto Sans Mono"; do has "$f" && { MONO="$f"; break; }; done
[ -n "$SANS" ] && [ -n "$MONO" ] || { echo "Fonts are missing, nothing changed."; exit 1; }

mkdir -p "$CFG/fontconfig" "$CFG/gtk-3.0" "$CFG/gtk-4.0"

# Rendering: smooth, light hinting, grayscale antialiasing
cat > "$CFG/fontconfig/fonts.conf" <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <match target="font">
    <edit name="antialias" mode="assign"><bool>true</bool></edit>
    <edit name="hinting" mode="assign"><bool>true</bool></edit>
    <edit name="hintstyle" mode="assign"><const>hintslight</const></edit>
    <edit name="rgba" mode="assign"><const>none</const></edit>
    <edit name="lcdfilter" mode="assign"><const>lcddefault</const></edit>
    <edit name="embeddedbitmap" mode="assign"><bool>false</bool></edit>
  </match>
  <alias binding="strong"><family>sans-serif</family><prefer><family>$SANS</family><family>Noto Color Emoji</family></prefer></alias>
  <alias binding="strong"><family>system-ui</family><prefer><family>$SANS</family></prefer></alias>
  <alias binding="strong"><family>monospace</family><prefer><family>$MONO</family></prefer></alias>
</fontconfig>
EOF

set_kde() { "$KW" --file kdeglobals --group "$1" --key "$2" "$3"; }
font() { echo "$1,$2,-1,5,50,0,0,0,0,0"; }

set_kde General font "$(font "$SANS" "$SIZE")"
set_kde General menuFont "$(font "$SANS" "$SIZE")"
set_kde General toolBarFont "$(font "$SANS" "$SIZE")"
set_kde General smallestReadableFont "$(font "$SANS" $((SIZE - 2)))"
set_kde General fixed "$(font "$MONO" "$SIZE")"
set_kde WM activeFont "$(font "$SANS" "$SIZE")"
set_kde General XftAntialias true
set_kde General XftHintStyle hintslight
set_kde General XftSubPixel none

for v in gtk-3.0 gtk-4.0; do
  "$KW" --file "$CFG/$v/settings.ini" --group Settings --key gtk-font-name "$SANS, $SIZE"
done
command -v gsettings >/dev/null && {
  gsettings set org.gnome.desktop.interface font-name "$SANS $SIZE" 2>/dev/null
  gsettings set org.gnome.desktop.interface monospace-font-name "$MONO $SIZE" 2>/dev/null
}

fc-cache -f
echo "Done: $SANS + $MONO at size $SIZE. Log out and back in."

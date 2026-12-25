#!/usr/bin/env bash
# KDE Plasma font fix. Run as your normal user (no sudo).
# Change size with: SIZE=10 bash kde-fontfix.sh
set -euo pipefail

SANS="Adwaita Sans"
MONO="Adwaita Mono"
SIZE="${SIZE:-11}"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"

[ "$EUID" -ne 0 ] || { echo "Don't run this with sudo."; exit 1; }

have() { fc-list : family | grep -i "$1" >/dev/null; }

if ! have "$SANS" || ! have "$MONO"; then
  if command -v pacman >/dev/null; then
    sudo pacman -S --needed adwaita-fonts
  elif command -v dnf >/dev/null; then
    sudo dnf install -y adwaita-sans-fonts adwaita-mono-fonts
  else
    echo "Install Adwaita Sans and Adwaita Mono, then run this again."; exit 1
  fi
fi

KW=$(command -v kwriteconfig6 || command -v kwriteconfig5) || { echo "kwriteconfig not found"; exit 1; }

# --- backup + undo script ---
BK="$HOME/fontfix-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BK"
UNDO="$BK/undo.sh"
echo '#!/usr/bin/env bash' > "$UNDO"

for f in kdeglobals fontconfig/fonts.conf gtk-3.0/settings.ini gtk-4.0/settings.ini; do
  if [ -e "$CFG/$f" ]; then
    mkdir -p "$BK/$(dirname "$f")"
    cp -L "$CFG/$f" "$BK/$f"
    printf 'cp %q %q\n' "$BK/$f" "$CFG/$f" >> "$UNDO"
  else
    printf 'rm -f %q\n' "$CFG/$f" >> "$UNDO"
  fi
done

# --- fontconfig (used by Chrome and most apps) ---
mkdir -p "$CFG/fontconfig"
cat > "$CFG/fontconfig/fonts.conf" <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <match target="font">
    <edit name="antialias" mode="assign"><bool>true</bool></edit>
    <edit name="hinting" mode="assign"><bool>true</bool></edit>
    <edit name="hintstyle" mode="assign"><const>hintslight</const></edit>
    <edit name="rgba" mode="assign"><const>none</const></edit>
    <edit name="embeddedbitmap" mode="assign"><bool>false</bool></edit>
  </match>
  <alias binding="strong"><family>sans-serif</family><prefer><family>$SANS</family></prefer></alias>
  <alias binding="strong"><family>system-ui</family><prefer><family>$SANS</family></prefer></alias>
  <alias binding="strong"><family>monospace</family><prefer><family>$MONO</family></prefer></alias>
</fontconfig>
EOF

# --- KDE / Qt ---
kde() { "$KW" --file kdeglobals --group "$1" --key "$2" "$3"; }
qfont() { echo "$1,$2,-1,5,50,0,0,0,0,0"; }

for k in font menuFont toolBarFont; do kde General "$k" "$(qfont "$SANS" "$SIZE")"; done
kde General smallestReadableFont "$(qfont "$SANS" $((SIZE - 2)))"
kde General fixed "$(qfont "$MONO" "$SIZE")"
kde WM activeFont "$(qfont "$SANS" "$SIZE")"
kde General XftAntialias true
kde General XftHintStyle hintslight
kde General XftSubPixel none

# --- GTK ---
for v in 3.0 4.0; do
  ini="$CFG/gtk-$v/settings.ini"
  mkdir -p "$(dirname "$ini")"
  set_ini() { "$KW" --file "$ini" --group Settings --key "$1" "$2"; }
  set_ini gtk-font-name "$SANS, $SIZE"
  set_ini gtk-xft-antialias 1
  set_ini gtk-xft-hinting 1
  set_ini gtk-xft-hintstyle hintslight
  set_ini gtk-xft-rgba none
done

if command -v gsettings >/dev/null; then
  S=org.gnome.desktop.interface
  gs() {
    old=$(gsettings get $S "$1" 2>/dev/null) || return 0
    printf 'gsettings set %s %q %q\n' "$S" "$1" "$old" >> "$UNDO"
    gsettings set $S "$1" "$2" || true
  }
  gs font-name "$SANS $SIZE"
  gs document-font-name "$SANS $SIZE"
  gs monospace-font-name "$MONO $SIZE"
  gs font-antialiasing grayscale
  gs font-hinting slight
fi

fc-cache -f
echo "Done. Log out and back in."
echo "Undo with: bash $UNDO"

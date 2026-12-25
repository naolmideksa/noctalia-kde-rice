#!/usr/bin/env bash
# Run as your user, NOT with sudo. Run kde-hyprbars-v3.sh first.
set -euo pipefail

# 1. bar on every normal window and dialog (drops the Chrome/Firefox skip list)
kwriteconfig6 --file kwinrulesrc --group windowized-bars --key wmclassmatch 0
kwriteconfig6 --file kwinrulesrc --group windowized-bars --key wmclass --delete

# 2. GTK apps: no in-app buttons, no shadows
kwriteconfig6 --file kded6rc --group Module-gtkconfig --key autoload false
qdbus6 org.kde.kded6 /kded org.kde.kded6.unloadModule gtkconfig >/dev/null 2>&1 || true
gsettings set org.gnome.desktop.wm.preferences button-layout ':' || true

for v in 3.0 4.0; do
  d="$HOME/.config/gtk-$v"
  mkdir -p "$d"
  kwriteconfig6 --file "$d/settings.ini" --group Settings --key gtk-decoration-layout ':'
  if ! grep -q 'no-shadows' "$d/gtk.css" 2>/dev/null; then
    cat >> "$d/gtk.css" <<'EOF'

/* no-shadows */
decoration, decoration:backdrop, window.csd, window.csd:backdrop {
  box-shadow: none;
  margin: 0;
}
EOF
  fi
done

X="$HOME/.config/xsettingsd/xsettingsd.conf"
if [[ -f $X ]]; then
  sed -i 's|^Gtk/DecorationLayout .*|Gtk/DecorationLayout ":"|' "$X"
  pkill -HUP xsettingsd || true
fi

# 3. other toolkits, including apps you install later
mkdir -p "$HOME/.config/environment.d"
cat > "$HOME/.config/environment.d/90-no-csd.conf" <<'EOF'
QT_WAYLAND_DISABLE_WINDOWDECORATION=1
SDL_VIDEO_WAYLAND_PREFER_LIBDECOR=0
GTK_CSD=0
EOF

qdbus6 org.kde.KWin /KWin reconfigure
echo "Done. Log out and back in."

#!/usr/bin/env bash

D="$HOME/.local/share/aurorae/themes/WindowizedBars"

# Keep your custom theme modifications
sed -i 's/^ButtonSpacing=.*/ButtonSpacing=3/' "$D/WindowizedBarsrc"
sed -i 's/ r="5.75"/ r="6"/g; s/ r="6.75"/ r="7"/g' "$D"/*.svg

# Wait for KDE and KWin to finish starting
sleep 8

# Switch through Breeze first
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.breeze
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme Breeze
qdbus6 org.kde.KWin /KWin reconfigure

sleep 2

# Force WindowizedBars
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.kwin.aurorae.v2
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme __aurorae__svg__WindowizedBars
qdbus6 org.kde.KWin /KWin reconfigure
